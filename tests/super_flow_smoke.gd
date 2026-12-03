extends SceneTree
## 回归：超级结算牌在基础位移结束后进入独立阶段，多名持有者同时选择 ±1/0。
const MatchSession = preload("res://scripts/server/match_session.gd")
const Rules = preload("res://scripts/core/game_rules.gd")
const Commit = preload("res://scripts/network/action_commit.gd")

const MATCH_ID := 201

var _events: Array = []
var _results: Array = []
var _aborted := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var session := MatchSession.new()
	root.add_child(session)
	session.room_update.connect(func(kind: String, payload: Dictionary):
		_events.append({"kind": kind, "payload": payload.duplicate(true)})
		if kind == "round_result":
			_results.append(payload.duplicate(true))
		elif kind == "aborted":
			_aborted = true)
	session.start(MATCH_ID, [1, 2, 3], 5, Rules.Mode.CLASSIC)
	if not await _until(func(): return session._state["phase"] == "choosing", 3.0):
		_fail("对局未开始")
		return

	session._state["balances"][1] = 1000
	session._state["balances"][2] = 1000
	session._state["balances"][3] = 1000
	session.purchase(2, {"match_id": MATCH_ID, "kind": "super"})
	session.purchase(3, {"match_id": MATCH_ID, "kind": "super"})
	if not Rules.Economy.owns(session._state, 2, "super") or not Rules.Economy.owns(session._state, 3, "super"):
		_fail("无法购买超级卡")
		return

	var hand: Array = session._state["hands"][1]
	var old_value: int = int(hand[0]["value"])
	Rules.add_count(session._state["issued"], old_value, -1)
	hand[0]["value"] = 1
	Rules.add_count(session._state["issued"], 1)
	var play := {"type": "play", "card_id": int(hand[0]["id"]), "sign": 1}
	session._state["initial_index"] = 0
	session.submit_commit(1, _commit_payload(1, play))
	session.submit_commit(2, _commit_payload(2, {"type": "super"}))
	session.submit_commit(3, _commit_payload(3, {"type": "super"}))
	if session._state["phase"] != "settlement":
		_fail("未进入确认阶段")
		return

	session.submit_settlement(1, {"match_id": MATCH_ID, "round": 1})
	session.submit_settlement(2, {"match_id": MATCH_ID, "round": 1})
	session.submit_settlement(3, {"match_id": MATCH_ID, "round": 1})
	if _aborted or session._state["phase"] != "result":
		_fail("超级卡未进入独立结算前的待定结果")
		return
	if not bool(_last_result().get("pending_super", false)) or int(_last_result().get("delta", -99)) != 1:
		_fail("基础位移未先结算")
		return
	if int(_last_result().get("super_shift", 0)) != 0:
		_fail("基础位移阶段不应包含超级卡位移")
		return

	session._on_timer()
	if session._state["phase"] != "super":
		_fail("未进入超级卡独立阶段")
		return
	var started := _event("super_started")
	if started.is_empty() or started["payload"].get("ids", []) != [2, 3]:
		_fail("超级卡持有者未同时进入问询")
		return

	session.submit_super_choice(2, {"match_id": MATCH_ID, "round": 1, "choice": 1})
	if not _aborted and session._state["phase"] != "super":
		_fail("只提交一人时不应提前结算")
		return
	if _event("super_confirmed").is_empty():
		_fail("缺少超级卡确认回执")
		return
	session.submit_super_choice(3, {"match_id": MATCH_ID, "round": 1, "choice": -1})

	var final := _last_result()
	if _aborted or not final.get("super_settled", false) or not final.get("stats_valid", false):
		_fail("超级卡结算失败")
		return
	if int(final.get("delta", 0)) != 1 or int(final.get("super_shift", 0)) != 0:
		_fail("多名超级卡持有者的选择未同时生效")
		return
	if int(final.get("hit_peer", 0)) != 2 or int(final.get("remaining_lives", 0)) != 4:
		_fail("最终位移目标错误")
		return
	if not final.get("super_users", []).has(2) or not final.get("super_users", []).has(3):
		_fail("超级卡使用者记录缺失")
		return
	var wallet: Dictionary = Rules.Economy.wallet(session._state, 2)
	if int(wallet.get("cards", {}).get("super", -1)) != 0:
		_fail("超级卡未消耗")
		return

	session.queue_free()
	print("TURN_SUPER_FLOW_OK")
	quit()

func _commit_payload(id: int, action: Dictionary) -> Dictionary:
	var nonce := Commit.create_nonce()
	return {"match_id": MATCH_ID, "round": 1, "action": action, "nonce": nonce,
		"hash": Commit.compute(MATCH_ID, 1, id, action, nonce)}

func _last_result() -> Dictionary:
	return _results.back() if not _results.is_empty() else {}

func _event(kind: String) -> Dictionary:
	for item in _events:
		if item["kind"] == kind:
			return item
	return {}

func _until(condition: Callable, seconds: float) -> bool:
	var timer := create_timer(seconds)
	while not condition.call() and timer.time_left > 0:
		await process_frame
	return condition.call()

func _fail(message: String) -> void:
	push_error("TURN_SUPER_FLOW_FAIL " + message)
	quit(2)
