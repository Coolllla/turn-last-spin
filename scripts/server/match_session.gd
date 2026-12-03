extends Node
## 权威对局：PR1 专服生命周期 + PR2 玩法、经济、承诺揭晓及结算。
signal room_update(kind: String, payload: Dictionary)
signal player_update(player_id: int, kind: String, payload: Dictionary)

const Rules = preload("res://scripts/core/game_rules.gd")
const Commit = preload("res://scripts/network/action_commit.gd")
const Economy = preload("res://scripts/core/economy.gd")
const PresentationTiming = preload("res://scripts/core/round_presentation_timing.gd")
const CHOOSE_SECONDS := 15.0
const RESULT_SYNC_MARGIN := 0.15

var _presentation_timing = preload("res://ui/round_presentation_timing.tres")
var _match_id := 0
var _state: Dictionary = {}
var _commits: Dictionary = {}
var _actions: Dictionary = {}
var _super_choices: Dictionary = {}
var _preview: Dictionary = {}
var _offline: Dictionary = {}
var _last_result: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _timer := Timer.new()
var _deadline_ms := 0
var _local_player_id := 0

func _ready() -> void:
	_rng.randomize()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_timer)

func start(match_id: int, player_ids: Array, initial_lives: int, mode: Rules.Mode = Rules.Mode.CLASSIC, economy_values: Dictionary = {}, local_player_id: int = 0) -> void:
	_match_id = match_id
	_local_player_id = local_player_id
	_state = Rules.make_state(player_ids, initial_lives, economy_values, mode)
	_last_result.clear()
	room_update.emit("match_started", {
		"match_id": _match_id, "mode": mode, "card_prices": _state["economy"]["prices"].duplicate(),
		"batch_purchases": true
	})
	_sync_wallets()
	if _state["phase"] == "ended":
		room_update.emit("round_result", {"round": 0, "winner": _state["ranking"][0], "public": Rules.public_state(_state)})
		return
	_begin_intro()

func is_finished() -> bool:
	return _state.get("phase") in ["ended", "aborted"]

func submit_action(player_id: int, payload: Dictionary) -> void:
	# 旧 action RPC 不允许绕过权威提交阶段。
	_reject(player_id, payload, "请使用承诺提交协议。")

func submit_commit(player_id: int, payload: Dictionary) -> void:
	if _state.get("phase") != "choosing" or _expired() or not _allowed(player_id, payload) or _offline.has(player_id):
		return
	if _commits.has(player_id):
		_player(player_id, "commit_ack", {"round": _state["round"]})
		return
	var hash_text: Variant = payload.get("hash")
	var action: Variant = payload.get("action")
	var nonce: Variant = payload.get("nonce")
	if not hash_text is String or not action is Dictionary or not nonce is String:
		_reject(player_id, payload, "行动提交无效，请重试。")
		return
	if not hash_text.is_valid_hex_number() or not Rules.valid_action(_state, player_id, action) or not Commit.valid_reveal(hash_text, _match_id, int(_state["round"]), player_id, action, nonce):
		_reject(player_id, payload, "行动提交校验失败，请重试。")
		return
	# ACK 仅在服务器持有可结算的行动后发送；断线也不会丢失已锁定的出牌。
	_commits[player_id] = hash_text
	_actions[player_id] = action.duplicate(true)
	_player(player_id, "commit_ack", {"round": _state["round"]})
	_publish_confirmations(_commits.keys())
	_finish_if_ready()

func purchase(player_id: int, payload: Dictionary) -> void:
	if payload.get("match_id") != _match_id or _state.get("phase") not in ["choosing", "result"]:
		return
	if _offline.has(player_id):
		return
	var success := false
	var order: Variant = payload.get("order")
	var kind: Variant = payload.get("kind")
	if order is Dictionary:
		success = Economy.purchase_many(_state, player_id, order)
	elif kind is String:
		success = Economy.purchase(_state, player_id, kind)
	_send_wallet(player_id, "已加入我的手牌。" if success else "购买失败：余额不足或不能购买。")
	if success:
		room_update.emit("hidden_cards", {"match_id": _match_id, "round": _state["round"],
			"counts": Economy.hidden_card_counts(_state), "balances": _state["balances"].duplicate(),
			"greed_pool": _state["greed_pool"]})

func submit_super(player_id: int, payload: Dictionary) -> void:
	if _state.get("phase") != "super_window" or _expired() or not _allowed(player_id, payload) or _offline.has(player_id):
		return
	if _super_choices.has(player_id):
		return
	var direction: Variant = payload.get("direction")
	if not direction is int or direction not in [-1, 0, 1] or not Economy.owns(_state, player_id, "super"):
		_player(player_id, "super_rejected", {"match_id": _match_id, "round": _state["round"]})
		return
	_super_choices[player_id] = direction

func submit_local_action(player_id: int, action: Dictionary) -> void:
	if _local_player_id != player_id or _state.get("phase") != "choosing" or not Rules.valid_action(_state, player_id, action):
		return
	_actions[player_id] = action.duplicate(true)
	_publish_confirmations(_actions.keys())
	_resolve_actions()

func submit_local_super(player_id: int, direction: int) -> void:
	if _local_player_id == player_id:
		submit_super(player_id, {"match_id": _match_id, "round": _state["round"], "direction": direction})

func player_disconnected(player_id: int) -> void:
	_offline[player_id] = true
	if _state.get("phase") == "choosing":
		_finish_if_ready()

func player_reconnected(player_id: int) -> void:
	_offline.erase(player_id)

func snapshot_for(player_id: int) -> Dictionary:
	return {"match_id": _match_id, "phase": _state["phase"], "public": Rules.public_state(_state),
		"mode": _state["mode"], "card_prices": _state["economy"]["prices"].duplicate(), "batch_purchases": true,
		"wallet": Economy.wallet(_state, player_id),
		"remaining_ms": maxi(0, _deadline_ms - Time.get_ticks_msec()),
		"locked": _commits.has(player_id), "committed_ids": _commits.keys(),
		"super_direction": _super_choices.get(player_id, 0), "super_submitted": _super_choices.has(player_id),
		"preview": _preview.duplicate(true),
		"last_result": _last_result.duplicate(true)}

func _allowed(player_id: int, payload: Dictionary) -> bool:
	return payload.get("match_id") == _match_id and payload.get("round") == _state.get("round") and _state.get("alive", []).has(player_id)

func _expired() -> bool:
	return Time.get_ticks_msec() >= _deadline_ms

func _player(id: int, kind: String, payload: Dictionary) -> void:
	player_update.emit(id, kind, payload)

func _reject(id: int, payload: Dictionary, message: String) -> void:
	_player(id, "action_rejected", {"match_id": payload.get("match_id"), "round": payload.get("round"), "message": message})

func _send_wallet(id: int, notice: String = "") -> void:
	var data: Dictionary = Economy.wallet(_state, id)
	data["match_id"] = _match_id
	data["notice"] = notice
	_player(id, "wallet", data)

func _sync_wallets() -> void:
	for id in _state["balances"]:
		_send_wallet(int(id))

func _begin_intro() -> void:
	if _state["alive"].size() < 2:
		return
	_state["phase"] = "round_intro"
	var duration: float = _presentation_timing.turn_intro_seconds
	_deadline_ms = Time.get_ticks_msec() + roundi(duration * 1000.0)
	_timer.start(duration)
	room_update.emit("round_intro", {"match_id": _match_id,
		"public": Rules.public_state(_state), "duration": duration})

func _begin_round() -> void:
	Rules.begin_round(_state, _rng)
	_commits.clear()
	_actions.clear()
	_super_choices.clear()
	_preview.clear()
	_last_result.clear()
	var duration: float = CHOOSE_SECONDS + _presentation_timing.wheel_stop_hold + PresentationTiming.INITIAL_CAMERA_RETURN_SECONDS
	_timer.start(duration)
	_deadline_ms = Time.get_ticks_msec() + int(duration * 1000)
	room_update.emit("round_started", {"match_id": _match_id, "public": Rules.public_state(_state), "duration": duration})
	if _local_player_id != 0:
		for id in _state["alive"]:
			if id == _local_player_id:
				continue
			_actions[id] = _bot_action(id)
		_publish_confirmations(_actions.keys())
		if not _state["alive"].has(_local_player_id):
			_resolve_actions()
	else:
		_finish_if_ready()

func _bot_action(player_id: int) -> Dictionary:
	var hand: Array = _state["hands"].get(player_id, [])
	if hand.is_empty():
		return {"type": "pass"}
	var card: Dictionary = hand[_rng.randi_range(0, hand.size() - 1)]
	return {"type": "play", "card_id": card["id"], "sign": card["value"]}

func _publish_confirmations(ids: Array) -> void:
	room_update.emit("confirmed_actions", {"match_id": _match_id, "round": _state["round"],
		"ids": ids})

func _finish_if_ready() -> void:
	if _state.get("phase") != "choosing":
		return
	for id in _state["alive"]:
		if not _offline.has(id) and not _commits.has(id):
			return
	_resolve_actions()

func _resolve_actions() -> void:
	if _state.get("phase") != "choosing":
		return
	_timer.stop()
	for id in _state["alive"]:
		if not _actions.has(id):
			_actions[id] = {"type": "pass"}
	if not _state["alive"].any(func(id): return Economy.owns(_state, id, "super")):
		_finish_round()
		return
	_preview = Rules.preview_result(_state, _actions)
	_state["phase"] = "round_preview"
	var duration: float = _presentation_timing.result_seconds(_preview) + RESULT_SYNC_MARGIN
	_start_phase_timer(duration)
	room_update.emit("round_preview", {"match_id": _match_id, "round": _state["round"], "preview": _preview, "duration": duration})

func _open_super_window() -> void:
	_state["phase"] = "super_window"
	var duration: float = _state["economy"].get("super_window_seconds", 5.0)
	_start_phase_timer(duration)
	room_update.emit("super_window", {"match_id": _match_id, "round": _state["round"], "preview": _preview, "duration": duration})

func _start_phase_timer(duration: float) -> void:
	_deadline_ms = Time.get_ticks_msec() + roundi(duration * 1000.0)
	_timer.start(duration)

func _finish_round() -> void:
	_timer.stop()
	var correction: bool = _state["phase"] == "super_window"
	var before: Dictionary = _state["balances"].duplicate()
	var played_supers: Dictionary = {}
	for id in _super_choices:
		if _super_choices[id] != 0:
			played_supers[id] = _super_choices[id]
	var outcome: Dictionary = Rules.finish_round(_state, _actions, played_supers)
	_super_choices.clear()
	_actions.clear()
	_preview.clear()
	if not outcome.get("ok", false) or not outcome.get("stats_valid", false):
		_abort("规则结算失败，对局已中止。")
		return
	outcome["match_id"] = _match_id
	_last_result = outcome.duplicate(true)
	room_update.emit("round_result", outcome)
	for id in before:
		_send_wallet(id)
	print("TURN_ROUND match=%d round=%d hit=%d eliminated=%d winner=%d stats_ok=true" % [
		_match_id, outcome["round"], outcome["hit_peer"], outcome["eliminated"], outcome["winner"]])
	if _state["phase"] == "result":
		var paid := false
		for id in _state["balances"]:
			if int(_state["balances"][id]) > int(before.get(id, 0)):
				paid = true
				break
		var presentation: float = _presentation_timing.result_seconds(outcome, correction)
		if int(outcome["eliminated"]) != 0:
			presentation += PresentationTiming.TOMBSTONE_FALL_SECONDS + PresentationTiming.TOMBSTONE_IMPACT_SECONDS
		if paid:
			presentation += PresentationTiming.REWARD_SEQUENCE_SECONDS
		var delay := maxf(float(_state["economy"]["settlement_seconds"]), presentation + RESULT_SYNC_MARGIN)
		_start_phase_timer(delay)

func _abort(message: String) -> void:
	_timer.stop()
	_state["phase"] = "aborted"
	room_update.emit("aborted", {"message": message})
	push_error("TURN_MATCH_ABORT match=%d: %s" % [_match_id, message])

func _on_timer() -> void:
	match _state.get("phase"):
		"round_intro":
			_begin_round()
		"choosing":
			if _local_player_id != 0:
				_actions[_local_player_id] = {"type": "pass"}
			_resolve_actions()
		"round_preview":
			_open_super_window()
		"super_window":
			_finish_round()
		"result":
			_begin_intro()
