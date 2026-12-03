extends SceneTree
## 回归：本地对局中，超级卡在指针停稳后弹出同时选择面板，选择 +1 后位移生效。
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
	var timing = view.presentation_timing
	game.economy_settings.starting_balance = 900
	game.start_local_test(3, 3)
	var ready := func() -> bool: return game.phase == "choosing" and not view._initial_spin and game.public.get("alive", []).has(1)
	if not await _until(ready, timing.turn_intro_seconds + timing.wheel_stop_hold + 4.0):
		return _fail("本地对局未进入出牌阶段")

	game.buy_special_card("super")
	if not await _until(func(): return game.special_card_count("super") > 0, 2.0):
		return _fail("购买超级卡后手牌未更新")

	var super_button = view.hand_fan.get_node_or_null("SpecialCard_super")
	if super_button == null:
		return _fail("购买后未出现超级卡手牌")
	view._open_card_menu(super_button)
	view._use_selected_special()
	if not await _until(func(): return game.phase == "settlement", 2.0):
		return _fail("未进入确认结算阶段")
	game.submit_settlement()
	if not await _until(func(): return game.phase == "result", 2.0):
		return _fail("未先进入基础位移的待定结果")
	var base_delta: int = int(game.last_result.get("delta", 0))
	if not bool(game.last_result.get("pending_super", false)):
		return _fail("基础位移阶段错误地包含了超级卡")

	if not await _until(func(): return game.phase == "super" and view.super_choice.visible, 8.0):
		return _fail("指针停稳后未弹出超级卡同时选择面板")
	if not view.super_choice.plus_button.disabled and not game.can_choose_super():
		return _fail("超级卡选择按钮状态错误")
	view.super_choice.plus_button.pressed.emit()
	if not await _until(func(): return game.phase in ["result", "ended"], 3.0):
		return _fail("提交超级卡选择后未完成结算")
	if not bool(game.last_result.get("super_settled", false)):
		return _fail("最终结果缺少超级卡标记")
	if int(game.last_result.get("delta", 0)) != base_delta + 1:
		return _fail("超级卡 +1 未作用到最终位移")
	if game.special_card_count("super") != 0:
		return _fail("超级卡未消耗")

	await create_timer(1.0).timeout
	if view.super_choice.visible:
		return _fail("结算后超级卡面板未关闭")
	scene.queue_free()
	print("TURN_SUPER_UI_OK")
	quit()

func _until(condition: Callable, seconds: float) -> bool:
	var timer := create_timer(seconds)
	while not condition.call() and timer.time_left > 0:
		await process_frame
	return condition.call()

func _fail(message: String) -> void:
	push_error("TURN_SUPER_UI_FAIL " + message)
	quit(2)
