extends SceneTree

const Rules = preload("res://scripts/core/game_rules.gd")
const Economy = preload("res://scripts/core/economy.gd")
const Settings = preload("res://scripts/core/economy_settings.gd")
var failures: int = 0

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _initialize() -> void:
	var settings := Settings.new()
	var values: Dictionary = settings.values()
	var game := Rules.make_state([4, 3, 2, 1], 3, values, Rules.Mode.GREED)
	check(game.lives.is_empty() and Rules.public_state(game).lives.is_empty(), "no HP in greed mode")
	check(game.economy.prices == {"change": 50, "defense": 50, "super": 250}, "discounted prices")
	check(values.prices.super == 500, "base configuration remains reusable")
	check(Economy.purchase(game, 4, "defense") and game.balances[4] == 0, "purchase at half price")
	check(not Economy.purchase(game, 4, "change"), "cannot overspend")
	game.initial_index = 0
	game.balances[4] = 800
	var result := Rules.finish_round(game, {4: {"type": "defense"}})
	check(result.defended and game.balances[4] == 800 and game.ranking.is_empty(), "shield protects wallet")
	check(not Economy.owns(game, 4, "defense"), "shield consumed")
	check(Economy.purchase(game, 4, "change"), "target owns a spare item")
	game.hands[4] = [{"id": 1, "value": 1}]
	game.issued = {1: 1}
	result = Rules.finish_round(game, {})
	check(game.balances[4] == 0 and game.alive.size() == 4, "unprotected hit resets balance, even with no card users")
	check(game.hands[4].is_empty() and Economy.owns(game, 4, "change"), "round discards ordinary cards and keeps items")

	# Seat 4 receives exactly 1000; seat 3 receives 999. The hit seat passes.
	game.balances = {4: 960, 3: 960, 2: 9, 1: 10}
	game.special_cards[4] = {"change": 1}
	game.special_cards[3] = {"change": 1}
	game.initial_index = 2
	var actions := {4: {"type": "change", "value": 1, "sign": 1}, 3: {"type": "change", "value": 1, "sign": -1}}
	result = Rules.finish_round(game, actions)
	check(game.balances == {4: 1000, 3: 999, 2: 0, 1: 35}, "reward and remainder paid before checking goal")
	check(result.greed_payouts[4] == {"base": 25, "play": 10, "pool": 5}, "receipt breaks out each income source")
	check(result.greed_payouts[1] == {"base": 25, "play": 0, "pool": 0}, "pass gets base but not priority share")
	check(result.winner == 4 and game.phase == "ended" and game.ranking == [4, 3, 1, 2], "first goal ends the match and ranks by balance")
	check(game.alive.is_empty() and result.stats_valid, "all seats ranked")
	check(not Economy.purchase(game, 4, "change") and not Rules.valid_action(game, 4, {"type": "pass"}), "ended match rejects actions and purchases")
	var round_number: int = game.round
	Rules.begin_round(game, RandomNumberGenerator.new())
	check(game.round == round_number, "no extra round")

	var shop := Rules.make_state([1, 2], 1, values, Rules.Mode.GREED)
	shop.balances[1] = 500
	check(Economy.purchase_many(shop, 1, {"change": 3}), "batch buys at 50 + 75 + 113")
	check(shop.balances[1] == 262 and Economy.wallet(shop, 1).purchases == {"change": 3}, "compounded batch cost and private purchase count")
	check(shop.greed_pool == 118, "half of each paid price is rounded down before adding to the pool")
	check(Economy.quote_price(50, 3) == 169, "rounding does not compound")
	check(Economy.purchase(shop, 2, "change") and shop.balances[2] == 0, "second player still pays initial price")
	check(not Economy.purchase_many(shop, 1, {"change": 2}), "unaffordable compounded batch rejected")
	check(shop.balances[1] == 262 and Economy.wallet(shop, 1).purchases.change == 3 and shop.greed_pool == 143, "failed batch leaves prices, wallet and pool intact")

	var carry := Rules.make_state([1, 2], 1, values, Rules.Mode.GREED)
	var rng := RandomNumberGenerator.new()
	check(Economy.purchase(carry, 1, "defense") and Economy.purchase(carry, 2, "defense"), "buy shields")
	Rules.begin_round(carry, rng)
	carry.initial_index = 0
	result = Rules.finish_round(carry, {1: {"type": "defense"}, 2: {"type": "defense"}})
	check(result.greed_payouts.is_empty() and result.public.greed_pool == 50, "pool rolls forward when every seat is ineligible")
	Rules.begin_round(carry, rng)
	carry.initial_index = 0
	result = Rules.finish_round(carry, {})
	check(result.public.greed_pool == 0 and result.greed_payouts[2] == {"base": 50, "play": 0, "pool": 50}, "eligible pass receives the complete carried pool")

	var defense := Rules.make_state([1, 2, 3], 1, values, Rules.Mode.GREED)
	Rules.begin_round(defense, rng)
	defense.initial_index = 0
	defense.special_cards[2] = {"defense": 1, "super": 1}
	result = Rules.finish_round(defense, {2: {"type": "defense"}}, {2: -1})
	check(result.hit_peer == 3 and defense.balances[2] == 50 and not result.greed_payouts.has(2), "a defender gains nothing even with a super card")
	check(defense.balances[1] == 125, "fallback distributes to the eligible pass")

	var duel := Rules.make_state([1, 2], 1, values, Rules.Mode.GREED)
	for turn in range(1, 13):
		Rules.begin_round(duel, rng)
		duel.initial_index = turn % 2
		result = Rules.finish_round(duel, {})
		check((result.winner != 0) == (turn == 12), "all-pass duel ends naturally on turn 12")
	check(duel.balances[result.winner] == 1000, "all-pass winner reaches the actual target")

	values.starting_balance = Rules.COIN_GOAL
	var finished := Rules.make_state([2, 1], 1, values, Rules.Mode.GREED)
	check(finished.phase == "ended" and finished.ranking == [2, 1], "starting balances can already reach the goal")
	if failures == 0:
		print("TURN_GREED_OK")
	quit(0 if failures == 0 else 2)
