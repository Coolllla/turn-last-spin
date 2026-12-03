extends SceneTree
## 测试 Godot 实际场景的商店输入、固定手牌、复利价格和超级卡窗口。
const ClientScene = preload("res://scenes/main.tscn")
const Rules = preload("res://scripts/core/game_rules.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 820)
	var scene := ClientScene.instantiate()
	root.add_child(scene)
	var game = scene.game
	var view = scene.match_view
	var shop = view.shop
	var stop_hold: float = view.presentation_timing.wheel_stop_hold
	var intro_seconds: float = view.presentation_timing.turn_intro_seconds
	game.start_local_test(8, 1)
	if not await _until(func(): return view.round_announcement.visible and view.round_announcement.modulate.a > 0.9, intro_seconds + 0.5):
		_fail("首轮缺少居中的回合提示")
		return
	if view.round_announcement.text != "TURN 1" or game.phase != "round_intro":
		_fail("首轮回合提示的数字或时机错误")
		return
	await _capture("round_one_intro")
	if not await _until(func(): return game.phase == "choosing" and view._initial_spin and absf(view.wheel.needle_angle - view.wheel.seat_angle(view.wheel.start_index)) < 0.001, intro_seconds + 2.5):
		_fail("开局没有转到定位点")
		return
	if stop_hold >= 0.1:
		await create_timer(stop_hold * 0.45).timeout
		if not view._initial_spin or not view.primary_button.disabled:
			_fail("开局停盘时提前进入出牌阶段")
			return
		if not view.wheel.self_deals.is_empty() or not is_zero_approx(view.wheel.deal_progress):
			_fail("俯视停盘时不应发牌")
			return
	if not await _until(func(): return view.wheel.deal_progress > 0.52, stop_hold + 2.0):
		_fail("回到正视后未发牌")
		return
	if view.wheel.self_deals.size() != 2:
		_fail("发牌必须从正视镜头下的牌堆起飞")
		return
	await _capture("deck_deal")
	if not await _until(func(): return game.can_act() and not view._initial_spin, intro_seconds + stop_hold + 3.5):
		_fail("经典模式未进入出牌视角")
		return
	if view.round_announcement.visible or not view.round_label.visible:
		_fail("进入出牌阶段后未恢复顶部回合号")
		return
	if game.balance != 50 or game.card_prices != {"defense": 100, "change": 100, "super": 500}:
		_fail("经典模式原始钱包或定价丢失")
		return
	await _click(shop.entry)
	if not await _until(func(): return is_equal_approx(shop.progress, 1.0), 1.5):
		_fail("商店未推镜")
		return
	if not shop.pickup_buttons.all(func(button): return button.disabled):
		_fail("经典模式 50r 不足以购买特殊牌")
		return
	await _capture("shop_classic")
	await _click_at(Vector2(300, 165), MOUSE_BUTTON_RIGHT)
	if not await _until(func(): return is_zero_approx(shop.progress), 1.5):
		_fail("右键未退出商店")
		return

	game.economy_settings.starting_balance = 450
	game.start_local_test(8, 1, Rules.Mode.GREED)
	if not await _until(func(): return game.can_act() and not view._initial_spin, intro_seconds + stop_hold + 3.5):
		_fail("贪婪模式未进入出牌视角")
		return
	if game.card_prices != {"defense": 50, "change": 50, "super": 250} or int(view.coins.reading) != 450:
		_fail("贪婪模式定价或钱包显示错误")
		return
	await _click(shop.entry)
	if not await _until(func(): return is_equal_approx(shop.progress, 1.0), 1.5):
		_fail("贪婪模式未推镜")
		return
	await _click(shop.add_buttons[1])
	var listing: Button = shop.card_buttons[1]
	var motion := InputEventMouseMotion.new()
	motion.position = _button_center(listing)
	Input.parse_input_event(motion)
	await process_frame
	await _capture("shop")
	await _click(shop.pickup_buttons[1])
	if game.balance != 325 or game.shop_price("change") != 113 or game.special_cards != {"change": 2}:
		_fail("单槽多张购买没有按逐张复利一次扣款并入暗牌库存")
		return
	if game.public.hands[game.local_id()].size() != 2 or game.public.hidden_card_counts[game.local_id()] != 2:
		_fail("购买的特殊牌改变了公开手牌")
		return
	await create_timer(0.42).timeout
	await _capture("chips")
	await create_timer(1.21).timeout
	await _capture("delivery")
	await _click(shop.back)
	if not await _until(func(): return is_zero_approx(shop.progress), 1.5):
		_fail("左下角返回按钮未退出商店")
		return
	await _capture("table")
	if view.wheel.countdown_seconds != game.seconds_left() or view.wheel.confirmed_ids.size() != 7:
		_fail("出牌倒计时或各玩家勾号未同步")
		return
	if not view.wheel.table_cards.is_empty():
		_fail("其他玩家确认时应只显示勾号")
		return
	game.buy_special_card("super")
	var own: int = game.local_id()
	var hand: Array = game.public.hands[own]
	if hand.map(func(card): return card.value) != [1, -1]:
		_fail("普通牌应为 +1 和 -1")
		return
	await _click(view.hand_fan.get_node("HandCard_%d" % hand[1].id))
	if game.phase != "round_preview" or view.action_overlay.visible or game.round_preview.actions[0].sign != -1:
		_fail("点击 -1 未直接出牌或未公开基础位移")
		return
	var preview_seconds: float = view.presentation_timing.result_seconds(game.round_preview)
	var first_landing: float = view.wheel.seat_angle(view.wheel.start_index - 1)
	if not await _until(func(): return (
		view.wheel.counted_card == Vector2i(own, 0) and view.wheel.center_steps == "-1"
		and is_equal_approx(view.wheel.needle_angle, first_landing)
	), preview_seconds):
		_fail("第一张 -1 未单独高亮、移动一格并更新累计位移")
		return
	if view.wheel.target_index != -1:
		_fail("逐张结算时提前显示了最终落点")
		return
	if not await _until(func(): return game.phase == "super_window" and not view._presenting_result, preview_seconds + 1.0):
		_fail("停盘后没有打开超级卡窗口")
		return
	if view.wheel.center_caption != "基础位移" or not view.primary_button.disabled:
		_fail("超级卡窗口应展示基础位移并自动结束")
		return
	var base: int = game.round_preview.delta
	await _click(view.hand_fan.get_node("SpecialCard_super"))
	if not view.action_overlay.visible:
		_fail("超级卡未提供方向选择")
		return
	await _click(view.action_menu.minus_button)
	if game.super_direction != -1:
		_fail("超级卡反向调整未锁定")
		return
	var correction_seconds: float = view.presentation_timing.result_seconds({
		"super_users": [own], "super_choices": {own: -1}
	}, true)
	if not await _until(func(): return game.phase == "result" and not view._presenting_result,
		game.phase_time_left() + correction_seconds + 1.0):
		_fail("倒计时后未自动结算")
		return
	if game.last_result.delta != base - 1 or view.wheel.center_steps != "%+d" % (base - 1):
		_fail("最终位移未包含超级卡调整")
		return
	if not game.public.hands[own].is_empty() or game.special_card_count("change") != 2:
		_fail("应弃置普通牌并保留未使用道具")
		return
	await _capture("super_result")
	print("TURN_SKETCH_MATCH_OK")
	quit()

func _button_center(button: Button) -> Vector2:
	return root.get_final_transform() * (button.get_global_transform() * (button.size * 0.5))

func _click(button: Button) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = _button_center(button)
	Input.parse_input_event(motion)
	await process_frame
	await _click_at(_button_center(button), MOUSE_BUTTON_LEFT)

func _click_at(point: Vector2, index: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = index
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame

func _until(condition: Callable, seconds: float) -> bool:
	var timeout := create_timer(seconds)
	while not condition.call() and timeout.time_left > 0.0:
		await process_frame
	return condition.call()

func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/sketch_" + name + ".png")
	await process_frame

func _fail(reason: String) -> void:
	push_error("TURN_SKETCH_MATCH_FAIL: " + reason)
	quit(2)
