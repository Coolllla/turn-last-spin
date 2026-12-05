extends Control

signal online_selected
signal classic_selected
signal greed_selected
signal settings_requested

const Ink = preload("res://scripts/ui/editorial_ink.gd")
const DialOption = preload("res://scripts/ui/mode_dial_option.gd")
const ModeDial = preload("res://scripts/ui/mode_dial.gd")
const MatchView = preload("res://scripts/ui/match_view.gd")
const SPLIT_ANGLES := [198.0, 14.0, 90.0]
const SPLIT_SIZES := [Vector2(352.0, 115.0), Vector2(352.0, 115.0), Vector2(259.0, 58.0)]

enum Transition { LEAVE, KEEP_DIAL, STRIKE_ONLY, START_MATCH }

var match_view: MatchView

@onready var _stage: Control = $Stage
@onready var _dial: ModeDial = $Stage/Dial
@onready var _online: DialOption = %OnlineGame
@onready var _local: DialOption = %LocalGame
@onready var _settings: DialOption = %Settings
@onready var _classic: DialOption = %ClassicMode
@onready var _greed: DialOption = %GreedMode
@onready var _back: DialOption = %Back
@onready var _quit: DialOption = %QuitGame
@onready var _heading: Label = $Stage/Heading
@onready var _options: Control = $Stage/Options
@onready var _local_modes: Control = $Stage/LocalModes
@onready var _wipe: Control = $Transition/InkWipe
@onready var _carry: Control = $Transition/DialCarry
@onready var _title_buttons: Array[DialOption] = [_online, _local, _settings, _quit]
@onready var _split_buttons: Array[DialOption] = [_classic, _greed, _back]

var _switching := false
var _cut_axis := Vector2.RIGHT
var _cut_socket := Vector2.ZERO
var _title_sockets := PackedVector2Array()
var _stacked_rects: Array[Rect2] = []
var _split_rects: Array[Rect2] = []
var _match_transition := false
var _match_mix := 0.0:
	set(value):
		_match_mix = value
		if _match_transition:
			match_view.set_entry_blend(_gameplay_opacity())
			_update_carry_opacity()
			_carry.queue_redraw()
var _split_layout := 0.0:
	set(value):
		_split_layout = value
		_apply_layout(value)
var _wipe_progress := 0.0:
	set(value):
		_wipe_progress = value
		_wipe.queue_redraw()
		_carry.queue_redraw()
		_update_carry_opacity()

func _ready() -> void:
	_online.pressed.connect(_select.bind(_online, func() -> void: online_selected.emit()))
	_local.pressed.connect(_select.bind(_local, _show_local_modes.bind(true), Transition.KEEP_DIAL))
	_settings.pressed.connect(_select.bind(_settings, func() -> void: settings_requested.emit(), Transition.STRIKE_ONLY))
	_classic.pressed.connect(_select.bind(_classic, func() -> void: classic_selected.emit(), Transition.START_MATCH))
	_greed.pressed.connect(_select.bind(_greed, func() -> void: greed_selected.emit(), Transition.START_MATCH))
	_back.pressed.connect(_select.bind(_back, _show_local_modes.bind(false), Transition.KEEP_DIAL))
	_quit.pressed.connect(_select.bind(_quit, get_tree().quit, Transition.STRIKE_ONLY))
	resized.connect(_fit_stage)
	visibility_changed.connect(_focus_default)
	_wipe.draw.connect(_draw_wipe)
	_carry.draw.connect(_draw_carried_dial)
	set_process_input(false)
	_fit_stage()
	_prepare_layout()
	_update_sockets()
	_local_modes.modulate.a = 0.82
	_focus_default()

func _fit_stage() -> void:
	var fit := minf(size.x / _stage.size.x, size.y / _stage.size.y)
	if fit <= 0.0:
		return
	var centered := (size - _stage.size * fit) * 0.5
	var right_edge := (size.x - centered.x) / fit
	# Keep a slice of the title dial beyond the right edge on ultrawide screens.
	var title_crop := _stage.size.x * ModeDial.TITLE_HUB.x + ModeDial.RIM - 32.0
	var shift := maxf(0.0, right_edge - title_crop) * fit * (1.0 - _split_layout)
	_stage.scale = Vector2.ONE * fit
	_stage.position = centered + Vector2(shift, 0.0)
	_dial.visible_bounds = Rect2(-_stage.position / fit, size / fit)
	_carry.queue_redraw()

func _focus_default() -> void:
	if is_visible_in_tree() and not _switching:
		(_classic if _local_modes.visible else _online).grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and _local_modes.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_select(_back, _show_local_modes.bind(false), Transition.KEEP_DIAL)

func _input(event: InputEvent) -> void:
	# The wipe receives pointer input. Hold keyboard/gamepad input until it clears.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()

func _show_local_modes(show_modes: bool) -> void:
	_options.visible = not show_modes
	_local_modes.visible = show_modes
	_heading.text = "选择本地模式" if show_modes else "选择模式"
	(_classic if show_modes else _local).grab_focus()
	for item in _active_items():
		item.docked = false

func _active_items() -> Array[DialOption]:
	if _local_modes.visible:
		return _split_buttons
	return _title_buttons

func _socket(item: DialOption) -> Vector2:
	var group := item.get_parent() as Control
	return group.position + item.position + item.socket_position() - _dial.position

func _update_sockets() -> void:
	var sockets := PackedVector2Array()
	for item in _active_items():
		sockets.append(_socket(item))
	_dial.set_sockets(sockets)

func _prepare_layout() -> void:
	for item in _title_buttons:
		_title_sockets.append(_socket(item))
	var hub := _dial.size * ModeDial.CENTER_HUB
	var radius := ModeDial.STATION_RADIUS * ModeDial.CENTER_SCALE
	for i in range(_split_buttons.size()):
		var item := _split_buttons[i]
		var bounds: Vector2 = SPLIT_SIZES[i]
		var socket := hub + Vector2.from_angle(deg_to_rad(SPLIT_ANGLES[i])) * radius
		_stacked_rects.append(Rect2(item.position, item.size))
		_split_rects.append(Rect2(socket - item.socket_position(bounds), bounds))

func _apply_layout(value: float) -> void:
	_fit_stage()
	_dial.layout_mix = value
	_options.modulate.a = 1.0 - smoothstep(0.42, 1.0, value)
	_local_modes.modulate.a = lerpf(0.82, 1.0, value)
	for i in range(_split_buttons.size()):
		var item := _split_buttons[i]
		var start := _stacked_rects[i]
		var end := _split_rects[i]
		item.position = start.position.lerp(end.position, value)
		item.size = start.size.lerp(end.size, value)
	if _local_modes.visible:
		_update_sockets()
		return

	# Keep the rim slots moving with the dial as the title options return.
	var sockets := PackedVector2Array()
	var title_hub := _dial.size * ModeDial.TITLE_HUB
	for i in range(_title_sockets.size()):
		var title_angle := (_title_sockets[i] - title_hub).angle()
		var angle := title_angle
		if i < SPLIT_ANGLES.size():
			angle = lerp_angle(title_angle, deg_to_rad(SPLIT_ANGLES[i]), value)
		elif value > 0.62:
			continue
		sockets.append(_dial.hub_position() + Vector2.from_angle(angle) * ModeDial.STATION_RADIUS * _dial.face_scale())
	_dial.set_sockets(sockets if value > 0.0 else _title_sockets)

func _select(item: DialOption, enter: Callable, transition: Transition = Transition.LEAVE) -> void:
	if _switching:
		return
	_switching = true
	set_process_input(true)
	_wipe.show()
	for choice in _active_items():
		choice.docked = choice == item
	item.latched = true

	_cut_socket = _socket(item)
	await _dial.strike(_cut_socket).finished

	if transition != Transition.STRIKE_ONLY:
		await _play_cut(enter, transition == Transition.START_MATCH and match_view != null)
	else:
		enter.call()

	item.latched = false
	_carry.hide()
	_match_transition = false
	_match_mix = 0.0
	_wipe_progress = 0.0
	if transition == Transition.STRIKE_ONLY:
		_dial.settle_impact()
		_dial.resume_idle()
	else:
		item.docked = false
		_dial.return_home()
		if transition == Transition.KEEP_DIAL:
			var split := create_tween()
			var target := 1.0 if _local_modes.visible else 0.0
			split.tween_property(self, "_split_layout", target, 0.46).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			await split.finished
	_wipe.hide()
	set_process_input(false)
	_switching = false

func _play_cut(enter: Callable, start_match: bool) -> void:
	_match_transition = start_match
	_cut_axis = _dial.hub_position().direction_to(_cut_socket)
	_carry.self_modulate.a = 0.0
	_carry.show()
	var cover := create_tween()
	cover.tween_property(self, "_wipe_progress", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await cover.finished

	if start_match:
		await _dial.spin_for_match(_carry.queue_redraw).finished
		match_view.wheel.needle_angle = _dial.pointer_angle()
		match_view.set_entry_blend(0.0)

	enter.call()
	var reveal := create_tween()
	reveal.tween_interval(0.023)
	var reveal_time := 0.26 if start_match else 0.23
	reveal.tween_property(self, "_wipe_progress", 2.0, reveal_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if start_match:
		reveal.parallel().tween_property(self, "_match_mix", 1.0, 0.41)
	await reveal.finished

func _gameplay_opacity() -> float:
	return smoothstep(0.58, 1.0, _match_mix)

func _update_carry_opacity() -> void:
	if not _carry.visible:
		return
	var incoming := smoothstep(0.72, 0.96, _wipe_progress)
	var outgoing := _gameplay_opacity() if _match_transition else smoothstep(1.0, 1.52, _wipe_progress)
	_carry.self_modulate.a = incoming * (1.0 - outgoing)

func _draw_wipe() -> void:
	if _wipe_progress <= 0.0 or _wipe_progress >= 2.0:
		return
	var axis := _cut_axis.abs()
	var span := _wipe.size.dot(axis)
	var across := _wipe.size.dot(Vector2(axis.y, axis.x))
	var lean := clampf(across * 0.25, 75.0, 270.0)
	var travel := span + lean + 168.0
	var edge := travel * (_wipe_progress - 0.5)
	var back := edge - travel
	_wipe.draw_set_transform(_wipe.size * 0.5, _cut_axis.angle())
	_draw_ink_band(back, edge, across, lean, Ink.INK)
	_draw_ink_band(edge - 12.0, edge + 51.0, across, lean, Ink.CRIMSON)
	_draw_ink_band(edge + 55.0, edge + 70.0, across, lean, Ink.PAPER_CARD)
	_draw_ink_band(back + 11.0, back + 34.0, across, lean, Ink.CRIMSON)
	_draw_ink_band(back + 39.0, back + 45.0, across, lean, Ink.PAPER_CARD)
	_wipe.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_carried_dial() -> void:
	var scene_to_carry := _carry.get_global_transform_with_canvas().affine_inverse()
	var pose := scene_to_carry * _dial.get_global_transform_with_canvas() * _dial.face_pose()
	var angle := _dial.pointer_angle()
	if _match_transition and _match_mix > 0.0:
		var wheel = match_view.wheel
		var scale_to_table: float = wheel.table_radius() / (ModeDial.RIM + 9.0)
		var table_pose := Transform2D(0.0, Vector2.ONE * scale_to_table, 0.0, wheel.table_center())
		var target: Transform2D = scene_to_carry * wheel.get_global_transform_with_canvas() * table_pose
		var geometry := smoothstep(0.0, 0.58, _match_mix)
		pose = pose.interpolate_with(target, geometry)
		angle = lerp_angle(angle, wheel.needle_angle, geometry)
	_dial.draw_face(_carry, pose, angle)

func _draw_ink_band(left: float, right: float, cross_span: float, lean: float, color: Color) -> void:
	var height := cross_span + 8.0
	var top := -height * 0.5
	_wipe.draw_colored_polygon(PackedVector2Array([
		Vector2(left + lean * 0.5, top),
		Vector2(right + lean * 0.5, top),
		Vector2(right + lean * 0.2 - 4.0, top + height * 0.3),
		Vector2(right - lean * 0.18 + 3.0, top + height * 0.68),
		Vector2(right - lean * 0.5, top + height),
		Vector2(left - lean * 0.5, top + height),
		Vector2(left - lean * 0.18 + 3.0, top + height * 0.68),
		Vector2(left + lean * 0.2 - 4.0, top + height * 0.3),
	]), color)
