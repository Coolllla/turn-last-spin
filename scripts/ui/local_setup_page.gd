extends Control

signal start_requested(player_count: int, initial_lives: int, mode: int)
signal back_requested

const Rules = preload("res://scripts/core/game_rules.gd")
const Ink = preload("res://scripts/ui/editorial_ink.gd")
const SettingsBackdrop = preload("res://scripts/ui/settings_backdrop.gd")
const CutRibbonButton = preload("res://scripts/ui/cut_ribbon_button.gd")
const CutOptionStrip = preload("res://scripts/ui/cut_option_strip.gd")
const ModeDial = preload("res://scripts/ui/mode_dial.gd")
const DialOption = preload("res://scripts/ui/mode_dial_option.gd")
const TABLE_ART = preload("res://assets/ui/hero_roundtable.png")
const STAGE_SIZE := Vector2(1280, 820)
const HUB := Vector2(845, 408)
const STRIP_RADIUS := 285.0
const STRIP_SIZE := Vector2(492, 68)

var dial: ModeDial

var _mode := Rules.Mode.CLASSIC
var _player_count := 4
var _initial_lives := 1
var _stage: Control
var _classic_btn: CutRibbonButton
var _greed_btn: CutRibbonButton
var _count_strip: CutOptionStrip
var _lives_strip: CutOptionStrip
var _start_btn: DialOption
var _back_btn: DialOption
var _anim: Tween

func setup(mono_font: Font, subtitle_font: Font) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

	var backdrop := SettingsBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	_stage = Control.new()
	_stage.name = "Stage"
	_stage.size = STAGE_SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	resized.connect(_fit_stage)
	_fit_stage()

	dial = ModeDial.new()
	dial.name = "Dial"
	dial.size = STAGE_SIZE
	dial.layout_mix = 1.0
	dial.scale = Vector2.ONE * 0.69
	dial.position = HUB - dial.hub_position() * dial.scale
	dial.show_ink_field = false
	dial.table_illustration = TABLE_ART
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(dial)

	_add_label("本地对局配置", Vector2(78, 57), 53, Ink.INK)
	_add_label("♦  LOCAL MATCH SETUP", Vector2(82, 131), 22, Ink.CRIMSON, subtitle_font)
	_add_label("01  ♦  对局规则  /  GAME RULES", Vector2(82, 280), 12, Ink.PAPER_CARD, mono_font)

	_classic_btn = _add_button("经典模式", "CLASSIC",
		"被指中即扣生命，归零离席；留到最后的代表获胜。",
		Rect2(78, 298, 490, 100), CutRibbonButton.CutStyle.POINT_RIGHT, mono_font)
	_classic_btn.pressed.connect(_select_mode.bind(Rules.Mode.CLASSIC))
	_greed_btn = _add_button("贪婪模式", "GREED",
		"攒满 1000r 筹码体面退场；被指中则筹码清零，席位保留。",
		Rect2(78, 421, 490, 100), CutRibbonButton.CutStyle.POINT_RIGHT, mono_font)
	_greed_btn.pressed.connect(_select_mode.bind(Rules.Mode.GREED))

	_count_strip = _add_strip("代表人数", "PLAYERS", "点击左右箭头调整本局人数（2～12 人）", mono_font)
	_count_strip.strip_mode = CutOptionStrip.StripMode.CYCLE_LIST
	_count_strip.curve_around(HUB, STRIP_RADIUS)
	for count in range(2, Rules.MAX_PLAYERS + 1):
		_count_strip.add_item("%d 人局" % count, count)
	_count_strip.item_selected.connect(func(count: int) -> void:
		_player_count = count)

	_lives_strip = _add_strip("初始生命", "LIVES", "全员相同，仅经典模式生效", mono_font)
	_lives_strip.strip_mode = CutOptionStrip.StripMode.STEP_PIPS
	_lives_strip.min_value = 1
	_lives_strip.max_value = Rules.MAX_INITIAL_LIVES
	_lives_strip.curve_around(HUB, STRIP_RADIUS, true)
	_lives_strip.value_changed.connect(func(lives: int) -> void:
		_initial_lives = lives)

	_start_btn = _add_dial_action("开始对局", "START", -20.0, mono_font)
	_start_btn.latched = true
	_start_btn.pressed.connect(func() -> void:
		start_requested.emit(_player_count, _initial_lives, _mode))
	_back_btn = _add_dial_action("返回主菜单", "ESC", 20.0, mono_font)
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	_start_btn.focus_neighbor_bottom = _start_btn.get_path_to(_back_btn)
	_back_btn.focus_neighbor_top = _back_btn.get_path_to(_start_btn)
	dial.set_sockets(PackedVector2Array([start_socket(), back_socket()]))

	_sync_ui()

func configure(player_count: int, initial_lives: int, mode: int) -> void:
	_player_count = clampi(player_count, 2, Rules.MAX_PLAYERS)
	_initial_lives = clampi(initial_lives, 1, Rules.MAX_INITIAL_LIVES)
	_mode = mode as Rules.Mode
	_sync_ui()

func play_enter() -> void:
	if is_instance_valid(_anim):
		_anim.kill()
	_anim = create_tween().set_parallel(true)
	var items: Array[Control] = [_classic_btn, _greed_btn, _count_strip, _lives_strip, _back_btn, _start_btn]
	for index in items.size():
		var item := items[index]
		item.modulate.a = 0.0
		_anim.tween_property(item, "modulate:a", 1.0, 0.22).set_delay(float(index) * 0.04)
	_start_btn.grab_focus()

func start_socket() -> Vector2:
	return _dial_socket(_start_btn)

func back_socket() -> Vector2:
	return _dial_socket(_back_btn)

func _dial_socket(button: DialOption) -> Vector2:
	return dial.get_transform().affine_inverse() * (button.get_transform() * button.socket_position())

func _fit_stage() -> void:
	var fit := minf(size.x / STAGE_SIZE.x, size.y / STAGE_SIZE.y)
	if fit > 0.0:
		_stage.scale = Vector2.ONE * fit
		_stage.position = (size - STAGE_SIZE * fit) * 0.5

func _select_mode(mode: Rules.Mode) -> void:
	if _mode != mode:
		_mode = mode
		_sync_ui()

func _sync_ui() -> void:
	var classic := _mode == Rules.Mode.CLASSIC
	_classic_btn.selected = classic
	_greed_btn.selected = not classic
	_count_strip.select_by_id(_player_count)
	_lives_strip.set_value_no_signal(_initial_lives)
	_lives_strip.visible = classic
	var angle := deg_to_rad(194.0 if classic else 166.0)
	var socket := dial.hub_position() + Vector2.from_angle(angle) * ModeDial.STATION_RADIUS * dial.face_scale()
	dial.set_rest_socket(socket)

func _add_label(caption: String, at: Vector2, font_size: int, ink: Color, font: Font = null) -> void:
	var label := Label.new()
	label.text = caption
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	if font != null:
		label.add_theme_font_override("font", font)
	_stage.add_child(label)

func _add_strip(title: String, tag: String, detail: String, mono_font: Font) -> CutOptionStrip:
	var strip := CutOptionStrip.new()
	strip.title_text = title
	strip.accessibility_name = title
	strip.english_tag = tag
	strip.detail = detail
	strip.mono_font = mono_font
	strip.size = STRIP_SIZE
	_stage.add_child(strip)
	return strip

func _add_dial_action(title: String, tag: String, angle: float, mono_font: Font) -> DialOption:
	var button := DialOption.new()
	button.title_text = title
	button.english_tag = tag
	button.mono_font = mono_font
	button.dock = DialOption.Dock.LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size = Vector2(214, 62)
	button.pivot_offset = button.socket_position()
	button.rotation = deg_to_rad(angle * 0.55)
	button.position = HUB + Vector2.from_angle(deg_to_rad(angle)) * 220.0 - button.pivot_offset
	_stage.add_child(button)
	return button

func _add_button(title: String, tag: String, detail: String, bounds: Rect2, style: CutRibbonButton.CutStyle,
		mono_font: Font) -> CutRibbonButton:
	var button := CutRibbonButton.new()
	button.title_text = title
	button.english_tag = tag
	button.detail = detail
	button.cut_style = style
	button.mono_font = mono_font
	button.position = bounds.position
	button.size = bounds.size
	_stage.add_child(button)
	return button
