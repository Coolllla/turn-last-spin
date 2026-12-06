extends SceneTree
## 离线规则冒烟测试（不用安装第三方测试框架）。
const Rules = preload("res://scripts/core/game_rules.gd")

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> bool:
	if not condition:
		push_error("TURN_TEST_FAIL: " + description)
		return false
	return true

func _run() -> void:
	var ok: bool = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261118
	var ids: Array = []
	for p in range(1, 13):
		ids.append(p)
	var state: Dictionary = Rules.make_state(ids)
	for current_n in range(12, 1, -1):
		Rules.begin_round(state, rng)
		ok = _check(state["alive"].size() == current_n, "alive before resolve") and ok
		for p in state["alive"]:
			var hand: Array = state["hands"][p]
			ok = _check(hand.map(func(card): return card["value"]) == [1, -1], "fresh signed pair") and ok
			ok = _check(hand.size() <= Rules.MAX_NORMAL_CARDS, "normal hand cap") and ok
		var outcome: Dictionary = Rules.finish_round(state, {})
		ok = _check(bool(outcome.get("ok", false)), "PASS round resolves") and ok
		ok = _check(int(outcome.get("delta", 123)) == 0, "PASS movement zero") and ok
		ok = _check(bool(outcome.get("stats_valid", false)), "card conservation") and ok
	ok = _check(state["alive"].size() == 1, "one survivor") and ok
	var totals: Dictionary = Rules.statistics(state)
	ok = _check(int(totals["issued"]) == 154, "12 players total 154 issued cards") and ok
	ok = _check(int(totals["played"]) == 0, "all PASS no played cards") and ok
	# 负牌只能向后移动，剩下的普通牌全部弃置。
	var state2: Dictionary = Rules.make_state([1, 2, 3])
	state2["round"] = 1
	state2["initial_index"] = 1
	state2["hands"][1] = [{"id": 11, "value": 1}, {"id": 12, "value": -1}]
	state2["hands"][2] = [{"id": 21, "value": 1}]
	state2["hands"][3] = [{"id": 31, "value": -1}]
	state2["issued"] = {1: 2, -1: 2}
	ok = _check(not Rules.valid_action(state2, 1, {"type":"play", "card_id":12, "sign":1}), "wrong sign rejected") and ok
	var r: Dictionary = Rules.finish_round(state2, {
		1: {"type": "play", "card_id": 12, "sign": -1},
		2: {"type": "pass"},
		3: {"type": "pass"}
	})
	ok = _check(bool(r.get("ok", false)), "one card played") and ok
	ok = _check(int(r["delta"]) == -1 and int(r["target_index"]) == 0, "negative and wrap") and ok
	ok = _check(int(r["eliminated"]) == 1, "played player eliminated") and ok
	ok = _check(int(state2["played"].get(-1, 0)) == 1, "one negative card played") and ok
	ok = _check(int(Rules.statistics(state2)["discarded"]) == 3, "all unused cards discarded") and ok
	ok = _check(bool(r["stats_valid"]), "statistics preserved") and ok
	# 每轮普通手牌上限为两张（+1/-1），回合结束弃置；特殊牌独立保留。
	var capped: Dictionary = Rules.make_state([1, 2], 5)
	capped["special_cards"][1] = {"defense": 3, "change": 2}
	for turn in range(3):
		Rules.begin_round(capped, rng)
		capped["initial_index"] = 1
		ok = _check(capped["hands"][1].size() == Rules.MAX_NORMAL_CARDS, "normal capacity") and ok
		ok = _check(capped["hands"][1].back()["dealt_round"] == turn + 1, "dealt_round tracks current round") and ok
		var actions := {} if turn < 2 else {1: {"type": "play", "card_id": capped["hands"][1][0]["id"], "sign": 1}}
		ok = _check(Rules.finish_round(capped, actions)["stats_valid"], "capped hand statistics") and ok
		ok = _check(capped["hands"][1].is_empty(), "ordinary cards discarded after round") and ok
	Rules.begin_round(capped, rng)
	ok = _check(capped["hands"][1].size() == Rules.MAX_NORMAL_CARDS and capped["special_cards"][1]["defense"] == 3, "refill independent of specials") and ok
	ok = _check(capped["hands"][1].back()["dealt_round"] == 4, "replacement card is newly issued") and ok
	ok = _check(Rules.stats_hold(capped), "refill conservation") and ok
	if ok:
		print("TURN_RULES_OK rounds=11 issued=154 fixed_pair=pass negative=pass")
		quit(0)
	else:
		quit(2)
