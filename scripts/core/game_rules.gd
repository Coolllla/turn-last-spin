extends RefCounted
## TURN 的纯规则层。无节点、网络或动画依赖。
const Economy = preload("res://scripts/core/economy.gd")
enum Mode { CLASSIC = 1, GREED }
const COIN_GOAL := 1000
const MAX_PLAYERS := 12
const MAX_NORMAL_CARDS := 2
const MAX_INITIAL_LIVES := 5

static func make_state(player_ids: Array, initial_lives: int = 1, economy: Dictionary = {}, mode: Mode = Mode.CLASSIC) -> Dictionary:
	var hands: Dictionary = {}
	var lives: Dictionary = {}
	var starting_lives: int = clampi(initial_lives, 1, MAX_INITIAL_LIVES)
	for raw_id in player_ids:
		hands[int(raw_id)] = []
		if mode == Mode.CLASSIC:
			lives[int(raw_id)] = starting_lives
	var state: Dictionary = {
		"mode": mode, "ranking": [], "escalating_prices": mode == Mode.GREED,
		"alive": player_ids.duplicate(),
		"hands": hands,
		"lives": lives,
		"initial_lives": starting_lives,
		"round": 0,
		"initial_index": -1,
		"next_card_id": 1,
		"issued": {},
		"played": {},
		"discarded": {},
		"phase": "waiting"
	}
	Economy.initialize(state, economy)
	if mode == Mode.GREED:
		var prices: Dictionary = state["economy"]["prices"]
		for kind in prices:
			@warning_ignore("integer_division")
			prices[kind] = int(prices[kind]) / 2
		_rank_greed(state)
	return state

static func add_count(counts: Dictionary, value: int, amount: int = 1) -> void:
	counts[value] = int(counts.get(value, 0)) + amount

static func begin_round(state: Dictionary, rng: RandomNumberGenerator) -> void:
	var alive: Array = state["alive"]
	var count: int = alive.size()
	if count < 2:
		return
	state["round"] = int(state["round"]) + 1
	for peer_id in alive:
		var hand: Array = state["hands"][peer_id]
		for value in [1, -1]:
			if hand.size() >= MAX_NORMAL_CARDS:
				break
			var card_id: int = int(state["next_card_id"])
			state["next_card_id"] = card_id + 1
			hand.append({"id": card_id, "value": value, "dealt_round": state["round"]})
			add_count(state["issued"], value)
	state["initial_index"] = rng.randi_range(0, count - 1)
	state["phase"] = "choosing"

static func valid_action(state: Dictionary, peer_id: int, action: Dictionary, private_cards: Dictionary = {}) -> bool:
	var alive: Array = state.get("alive", [])
	if not alive.has(peer_id):
		return false
	var kind: String = str(action.get("type", ""))
	if kind == "pass":
		return true
	if kind in ["defense", "change"]:
		var inventory: Dictionary = state.get("special_cards", {}).get(peer_id, private_cards)
		if int(inventory.get(kind, 0)) < 1:
			return false
		if kind == "defense":
			return true
		var value: Variant = action.get("value")
		var direction: Variant = action.get("sign", 1)
		return value is int and value >= 1 and value <= alive.size() and direction is int and direction in [1, -1]
	if kind != "play":
		return false
	var sign_value: Variant = action.get("sign")
	var wanted_id: Variant = action.get("card_id")
	if not sign_value is int or sign_value not in [1, -1] or not wanted_id is int:
		return false
	var hand: Array = state["hands"].get(peer_id, [])
	for card in hand:
		if int(card["id"]) == wanted_id:
			return sign_value == int(card["value"])
	return false

static func public_state(state: Dictionary) -> Dictionary:
	var hands: Dictionary = {}
	var lives: Dictionary = {}
	for peer_id in state["alive"]:
		hands[peer_id] = state["hands"][peer_id].duplicate(true)
		if state["mode"] == Mode.CLASSIC:
			lives[peer_id] = int(state["lives"][peer_id])
	return {
		"mode": state["mode"], "ranking": state["ranking"].duplicate(),
		"alive": state["alive"].duplicate(),
		"hands": hands,
		"lives": lives,
		"initial_lives": state["initial_lives"],
		"hidden_card_counts": Economy.hidden_card_counts(state),
		"balances": state["balances"].duplicate(),
		"greed_pool": state["greed_pool"],
		"round": state["round"],
		"initial_index": state["initial_index"],
		"stats": statistics(state),
		"phase": state["phase"]
	}

static func statistics(state: Dictionary) -> Dictionary:
	var held: Dictionary = {}
	for peer_id in state["alive"]:
		for card in state["hands"][peer_id]:
			add_count(held, int(card["value"]))
	var by_value: Dictionary = {}
	var total_issued := 0
	var total_played := 0
	var total_discarded := 0
	var total_held := 0
	for value in state["issued"].keys():
		var i: int = int(state["issued"][value])
		var p: int = int(state["played"].get(value, 0))
		var d: int = int(state["discarded"].get(value, 0))
		var h: int = int(held.get(value, 0))
		by_value[int(value)] = {"issued": i, "played": p, "discarded": d, "held": h}
		total_issued += i
		total_played += p
		total_discarded += d
		total_held += h
	return {
		"issued": total_issued, "played": total_played,
		"discarded": total_discarded, "held": total_held, "by_value": by_value
	}

static func stats_hold(state: Dictionary) -> bool:
	var stats: Dictionary = statistics(state)
	if int(stats["issued"]) != int(stats["played"]) + int(stats["discarded"]) + int(stats["held"]):
		return false
	for entry in stats["by_value"].values():
		if int(entry["issued"]) != int(entry["played"]) + int(entry["discarded"]) + int(entry["held"]):
			return false
	return true

static func preview_result(state: Dictionary, actions: Dictionary) -> Dictionary:
	var detail := _round_actions(state, actions)
	var delta := _movement(detail)
	return {"initial_index": state["initial_index"], "base_delta": delta, "delta": delta,
		"target_index": posmod(int(state["initial_index"]) + delta, state["alive"].size()), "actions": detail}

static func _movement(detail: Array) -> int:
	var delta: int = 0
	for item in detail:
		delta += int(item.get("value", 0)) * int(item.get("sign", 0))
	return delta

static func _round_actions(state: Dictionary, actions: Dictionary) -> Array:
	var detail: Array = []
	for id in state["alive"]:
		var action: Dictionary = actions.get(id, {"type": "pass"})
		if not valid_action(state, id, action):
			return []
		var kind: String = action["type"]
		if kind == "play":
			var card_id: int = int(action["card_id"])
			for card in state["hands"][id]:
				if int(card["id"]) == card_id:
					detail.append({"peer_id": id, "type": kind, "card_id": card_id,
						"value": absi(int(card["value"])), "sign": action["sign"]})
					break
		elif kind == "change":
			detail.append({"peer_id": id, "type": kind, "value": action["value"], "sign": action.get("sign", 1)})
		else:
			detail.append({"peer_id": id, "type": kind})
	return detail

static func _consume_played_cards(state: Dictionary, detail: Array) -> void:
	for item in detail:
		var id: int = int(item["peer_id"])
		var kind: String = item["type"]
		if kind == "play":
			var hand: Array = state["hands"][id]
			for index in range(hand.size()):
				if int(hand[index]["id"]) == int(item["card_id"]):
					add_count(state["played"], int(hand[index]["value"]))
					hand.remove_at(index)
					break
		elif kind in ["defense", "change"]:
			Economy.consume(state, id, kind)

static func finish_round(state: Dictionary, actions: Dictionary, super_choices: Dictionary = {}, forfeits: Array = []) -> Dictionary:
	var alive: Array = state["alive"]
	var count: int = alive.size()
	if count < 2:
		return {"ok": false, "error": "人数不足"}
	var detail: Array = _round_actions(state, actions)
	if detail.is_empty():
		return {"ok": false, "error": "行动或特殊牌无效"}

	var card_players: Dictionary = {}
	var defenders: Dictionary = {}
	for item in detail:
		if item["type"] == "defense":
			defenders[item["peer_id"]] = true
		elif item["type"] != "pass":
			card_players[item["peer_id"]] = true
	var base_delta := _movement(detail)
	var delta := base_delta
	for id in super_choices:
		var direction: Variant = super_choices[id]
		if not direction is int or direction not in [-1, 1] or not alive.has(id) or not Economy.owns(state, id, "super"):
			return {"ok": false, "error": "超级卡无效"}
		delta += direction
		if not defenders.has(id):
			card_players[id] = true
	var initial_index: int = int(state["initial_index"])
	var target_index: int = posmod(initial_index + delta, count)
	var hit_peer: int = int(alive[target_index])
	var greed: bool = state["mode"] == Mode.GREED
	var defended: bool = detail[target_index]["type"] == "defense"
	var eliminated: int = 0
	var remaining_lives: int = 0
	if not greed:
		var previous_lives: int = state["lives"][hit_peer]
		defended = defended and previous_lives == 1
		remaining_lives = previous_lives - int(not defended)
		state["lives"][hit_peer] = remaining_lives
		if remaining_lives == 0:
			eliminated = hit_peer

	_consume_played_cards(state, detail)
	for id in super_choices:
		Economy.consume(state, id, "super")
	for id in alive:
		_discard_hand(state, id)
	# 当前回合保持锁定座次与行动，先消费已出的牌，再执行永久退场。
	var retired := retire_players(state, forfeits)
	for id in retired:
		card_players.erase(id)
	var reward_steps: int = Economy.rotation_steps(delta, count)
	var reward: int = 0
	var winner: int = 0
	var payouts: Dictionary = {}
	if greed:
		payouts = Economy.pay_greed_round(state, card_players, defenders, hit_peer, reward_steps)
		for payout in payouts.values():
			reward = maxi(reward, payout["play"])
		_rank_greed(state)
		if alive.is_empty() and not state["ranking"].is_empty():
			winner = state["ranking"][0]
	else:
		if eliminated != 0:
			if not retired.has(eliminated):
				_remove_seat(state, eliminated)
			reward = Economy.pay_round(state, card_players, eliminated, reward_steps)
		if alive.size() == 1:
			winner = alive[0]
	state["phase"] = "ended" if winner != 0 or alive.is_empty() else "result"
	return {
		"ok": true, "round": state["round"], "initial_index": initial_index,
		"target_index": target_index, "delta": delta,
		"hit_peer": hit_peer, "remaining_lives": remaining_lives, "defended": defended,
		"eliminated": eliminated, "forfeited": retired, "base_delta": base_delta, "super_choices": super_choices.duplicate(),
		"super_count": super_choices.size(), "super_users": super_choices.keys(),
		"reward_steps": reward_steps, "play_reward": reward, "greed_payouts": payouts,
		"winner": winner,
		"actions": detail, "public": public_state(state),
		"stats_valid": stats_hold(state)
	}

# 退出与自然死亡共用退场入口；只在回合安全边界改变轮盘座次。
static func retire_players(state: Dictionary, ids: Array) -> Array:
	var retired: Array = []
	for id in ids:
		if not state["alive"].has(id):
			continue
		Economy.forfeit_balance(state, id, state["mode"] == Mode.GREED)
		_remove_seat(state, id)
		retired.append(id)
	return retired

static func retire_between_rounds(state: Dictionary, ids: Array) -> Dictionary:
	var retired := retire_players(state, ids)
	var alive: Array = state["alive"]
	var winner := 0
	if alive.size() < 2:
		if state["mode"] == Mode.GREED:
			_rank_greed(state)
			if state["ranking"].is_empty() and alive.size() == 1:
				state["ranking"] = alive.duplicate()
				_remove_seat(state, alive[0])
			if not state["ranking"].is_empty():
				winner = state["ranking"][0]
		elif alive.size() == 1:
			winner = alive[0]
		state["phase"] = "ended"
	return {"ok": true, "round": state["round"], "winner": winner,
		"forfeited": retired, "public": public_state(state), "stats_valid": stats_hold(state)}

static func _discard_hand(state: Dictionary, id: int) -> void:
	for card in state["hands"][id]:
		add_count(state["discarded"], int(card["value"]))
	state["hands"][id].clear()

static func _remove_seat(state: Dictionary, id: int) -> void:
	if state["mode"] == Mode.CLASSIC:
		state["lives"][id] = 0
	_discard_hand(state, id)
	state["special_cards"].erase(id)
	state["alive"].erase(id)

static func _rank_greed(state: Dictionary) -> void:
	var alive: Array = state["alive"]
	var balances: Dictionary = state["balances"]
	if not alive.any(func(id): return balances[id] >= COIN_GOAL):
		return
	var ranking := alive.duplicate()
	ranking.sort_custom(func(a, b):
		if balances[a] == balances[b]:
			return alive.find(a) < alive.find(b)
		return balances[a] > balances[b])
	state["ranking"] = ranking
	for id in ranking:
		_remove_seat(state, id)
	state["phase"] = "ended"
