extends RefCounted
## 对局货币、逐人复利价格与私有暗牌库存。

const Settings = preload("res://scripts/core/economy_settings.gd")

static func initialize(state: Dictionary, values: Dictionary) -> void:
	state["economy"] = Settings.new().values() if values.is_empty() else values.duplicate(true)
	state["balances"] = {}
	state["greed_pool"] = 0
	state["special_cards"] = {}
	state["purchases"] = {}
	state["greed_pool"] = 0
	for id in state["alive"]:
		state["balances"][id] = state["economy"]["starting_balance"]
		state["special_cards"][id] = {}
		state["purchases"][id] = {}

static func forfeit_balance(state: Dictionary, id: int, greed: bool) -> void:
	if greed:
		state["greed_pool"] += int(state["balances"][id])
	state["balances"][id] = 0

static func wallet(state: Dictionary, id: int) -> Dictionary:
	return {
		"balance": state["balances"].get(id, 0),
		"cards": state["special_cards"].get(id, {}).duplicate(),
		"purchases": state["purchases"].get(id, {}).duplicate()
	}

static func owns(state: Dictionary, id: int, kind: String) -> bool:
	return int(state["special_cards"].get(id, {}).get(kind, 0)) > 0

static func hidden_card_counts(state: Dictionary) -> Dictionary:
	var counts: Dictionary = {}
	for id in state["alive"]:
		var total: int = 0
		for amount in state["special_cards"].get(id, {}).values():
			total += int(amount)
		counts[id] = total
	return counts

static func purchase(state: Dictionary, id: int, kind: String) -> bool:
	return purchase_many(state, id, {kind: 1})

static func quote_price(base: int, bought: int) -> int:
	if base <= 0:
		return base
	# 整数筹码向上取整，复利始终从原价计算。
	var compounded := float(base) * pow(1.5, bought)
	return ceili(compounded) if compounded < 0x4000_0000_0000_0000 else 0x7fff_ffff_ffff_ffff

static func order_cost(prices: Dictionary, purchases: Dictionary, order: Dictionary, budget: int, escalating: bool) -> int:
	return _quote_order(prices, purchases, order, budget, escalating).get("cost", -1)

static func _quote_order(prices: Dictionary, purchases: Dictionary, order: Dictionary, budget: int, escalating: bool) -> Dictionary:
	var remaining := budget
	var pool_contribution := 0
	for kind in order:
		var quantity: Variant = order[kind]
		var base: int = prices.get(kind, -1)
		if not quantity is int or quantity <= 0 or base < 0:
			return {}
		if not escalating or base == 0:
			@warning_ignore("integer_division")
			if base > remaining / quantity:
				return {}
			remaining -= base * quantity
		else:
			var bought: int = purchases.get(kind, 0)
			for index in quantity:
				var price := quote_price(base, bought + index)
				if price > remaining or price == 0x7fff_ffff_ffff_ffff:
					return {}
				remaining -= price
				@warning_ignore("integer_division")
				pool_contribution += price / 2
	return {"cost": budget - remaining, "pool_contribution": pool_contribution}

static func purchase_many(state: Dictionary, id: int, order: Dictionary) -> bool:
	if not state.get("alive", []).has(id) or order.is_empty():
		return false
	var cards: Dictionary = state["special_cards"][id]
	var escalating: bool = state["escalating_prices"]
	var purchases: Dictionary = state["purchases"][id]
	var quote := _quote_order(state["economy"]["prices"], purchases, order, state["balances"][id], escalating)
	if quote.is_empty():
		return false
	var capacity := 0x7fff_ffff_ffff_ffff
	for held in cards.values():
		capacity -= int(held)
	for kind in order:
		if order[kind] > capacity:
			return false
		capacity -= order[kind]
		if escalating and state["economy"]["prices"][kind] > 0:
			if order[kind] > 0x7fff_ffff_ffff_ffff - int(purchases.get(kind, 0)):
				return false
	state["balances"][id] -= quote["cost"]
	state["greed_pool"] += quote["pool_contribution"]
	for kind in order:
		cards[kind] = int(cards.get(kind, 0)) + order[kind]
		if escalating and state["economy"]["prices"][kind] > 0:
			purchases[kind] = int(purchases.get(kind, 0)) + order[kind]
	return true

static func consume(state: Dictionary, id: int, kind: String) -> void:
	state["special_cards"][id][kind] -= 1

static func rotation_steps(delta: int, player_count: int) -> int:
	# 完整一圈按 n 计，零位移按最低一格奖励档计。
	return 1 if delta == 0 else posmod(absi(delta) - 1, player_count) + 1

static func pay_greed_round(state: Dictionary, card_players: Dictionary, defenders: Dictionary, hit_peer: int, steps: int) -> Dictionary:
	var seats: Array = state["alive"]
	var balances: Dictionary = state["balances"]
	if not defenders.has(hit_peer):
		state["greed_pool"] += balances[hit_peer]
		balances[hit_peer] = 0

	var turn: int = state["round"]
	@warning_ignore("integer_division")
	var tier := clampi((turn - 1) / 4, 0, 2)
	var rates := [50, 75, 100] if seats.size() == 2 else [25, 50, 75]
	var base: int = rates[tier]
	var play_reward: int = int(state["economy"]["play_reward_rate"]) * steps
	var payouts: Dictionary = {}
	var players: Array = []
	for id in seats:
		if id == hit_peer or defenders.has(id):
			continue
		var bonus := 0
		if card_players.has(id):
			bonus = play_reward
			players.append(id)
		balances[id] += base + bonus
		payouts[id] = {"base": base, "play": bonus, "pool": 0}

	var recipients: Array = players if not players.is_empty() else payouts.keys()
	if not recipients.is_empty():
		var pool: int = state["greed_pool"]
		@warning_ignore("integer_division")
		var share: int = pool / recipients.size()
		var remainder: int = pool % recipients.size()
		for index in recipients.size():
			var id: int = recipients[index]
			var amount := share + int(index < remainder)
			balances[id] += amount
			payouts[id]["pool"] = amount
		state["greed_pool"] = 0
	return payouts

static func pay_round(state: Dictionary, card_players: Dictionary, hit_peer: int, steps: int) -> int:
	if hit_peer == 0:
		return 0
	var balances: Dictionary = state["balances"]
	var reward: int = 0 if card_players.is_empty() else int(state["economy"]["play_reward_rate"]) * steps
	for id in card_players:
		balances[id] += reward

	var recipients: Array = []
	for id in state["alive"]:
		if id != hit_peer and card_players.has(id):
			recipients.append(id)
	if not recipients.is_empty():
		@warning_ignore("integer_division")
		var inheritance: int = int(balances[hit_peer]) * int(state["economy"]["inheritance_percent"]) / 100
		@warning_ignore("integer_division")
		var share: int = inheritance / recipients.size()
		var remainder: int = inheritance % recipients.size()
		for index in range(recipients.size()):
			balances[recipients[index]] += share + int(index < remainder)
	balances.erase(hit_peer)
	state["special_cards"].erase(hit_peer)
	return reward
