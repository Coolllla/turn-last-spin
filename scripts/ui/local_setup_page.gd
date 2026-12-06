extends Control
## 本地对局独立设置页（#20）：复用 RoomSettingsPage 的斜切报刊风格，配置模式、人数与初始生命。

signal start_requested(player_count: int, initial_lives: int, mode: int)
signal back_requested

const Rules = preload("res://scripts/core/game_rules.gd")
const SettingsBackdrop = preload("res://scripts/ui/settings_backdrop.gd")
const CutRibbonButton = preload("res://scripts/ui/cut_ribbon_button.gd")
const CutOptionStrip = preload("res://scripts/ui/cut_option_strip.gd")

var _mode: int = Rules.Mode.CLASSIC
var _player_count: int = 4
var _initial_lives: int = 1

var _classic_btn: Button
var _greed_btn: Button
var _count_strip: Control
var _lives_strip: Control
var _start_btn: Button
var _back_btn: Button
var _anim: Tween

func setup(mono_font: Font, subtitle_font: Font) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var backdrop := SettingsBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 76)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_right", 76)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)

	var masthead := VBoxContainer.new()
	masthead.add_theme_constant_override("separation", 2)
	layout.add_child(masthead)

	var headline := Label.new()
	headline.text = "本地对局配置"
	headline.add_theme_color_override("font_color", Color(0.0862745, 0.0823529, 0.0784314, 1.0))
	headline.add_theme_font_size_override("font_size", 56)
	masthead.add_child(headline)

	var badge := Label.new()
	badge.text = "♦  LOCAL MATCH SETUP"
	badge.add_theme_color_override("font_color", Color(0.768627, 0.141176, 0.215686, 1.0))
	if subtitle_font != null:
		badge.add_theme_font_override("font", subtitle_font)
	badge.add_theme_font_size_override("font_size", 22)
	masthead.add_child(badge)

	var band_gap := Control.new()
	band_gap.custom_minimum_size = Vector2(0, 22)
	band_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(band_gap)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 42)
	layout.add_child(columns)

	# 左列：对局模式
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.1
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 16)
	columns.add_child(left_col)

	left_col.add_child(_make_eyebrow("01  ♦  对局规则  /  GAME RULES", mono_font))

	_classic_btn = _make_cut_button(mono_font, 0, "经典模式", "CLASSIC",
		"被指中即扣生命，归零离席；留到最后的代表获胜。", 102.0)
	_classic_btn.pressed.connect(func() -> void:
		_mode = Rules.Mode.CLASSIC
		_sync_ui())
	left_col.add_child(_classic_btn)

	_greed_btn = _make_cut_button(mono_font, 0, "贪婪模式", "GREED",
		"攒满 1000r 筹码体面退场；被指中则筹码清零，席位保留。", 102.0)
	_greed_btn.pressed.connect(func() -> void:
		_mode = Rules.Mode.GREED
		_sync_ui())
	left_col.add_child(_greed_btn)

	# 右列：人数与初始生命
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 0.95
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.add_theme_constant_override("separation", 16)
	columns.add_child(right_col)

	right_col.add_child(_make_eyebrow("02  ♦  人数与生命  /  SEATS & HP", mono_font))

	_count_strip = CutOptionStrip.new()
	_count_strip.custom_minimum_size = Vector2(0, 76)
	_count_strip.strip_mode = CutOptionStrip.StripMode.CYCLE_LIST
	_count_strip.title_text = "代表人数"
	_count_strip.english_tag = "PLAYERS"
	_count_strip.detail = "点击左右箭头调整本局人数（2～12 人）"
	_count_strip.mono_font = mono_font
	if _count_strip.get_item_count() == 0:
		for c in range(2, Rules.MAX_PLAYERS + 1):
			_count_strip.add_item("%d 人局" % c, c)
	_count_strip.select_by_id(_player_count)
	_count_strip.item_selected.connect(func(item_id: int) -> void:
		_player_count = clampi(item_id, 2, Rules.MAX_PLAYERS))
	right_col.add_child(_count_strip)

	_lives_strip = CutOptionStrip.new()
	_lives_strip.custom_minimum_size = Vector2(0, 76)
	_lives_strip.strip_mode = CutOptionStrip.StripMode.STEP_PIPS
	_lives_strip.title_text = "初始生命"
	_lives_strip.english_tag = "LIVES"
	_lives_strip.detail = "全员相同，仅经典模式生效"
	_lives_strip.min_value = 1
	_lives_strip.max_value = Rules.MAX_INITIAL_LIVES
	_lives_strip.mono_font = mono_font
	_lives_strip.value_changed.connect(func(v: int) -> void:
		_initial_lives = clampi(v, 1, Rules.MAX_INITIAL_LIVES))
	right_col.add_child(_lives_strip)

	# 底部按钮栏
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 24)
	layout.add_child(footer)

	_back_btn = _make_cut_button(mono_font, 2, "返回主菜单", "ESC", "", 58.0, 240.0)
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	footer.add_child(_back_btn)

	_start_btn = _make_cut_button(mono_font, 0, "开始对局", "START", "", 58.0, 268.0)
	_start_btn.selected = true
	_start_btn.pressed.connect(func() -> void:
		start_requested.emit(_player_count, _initial_lives, _mode))
	footer.add_child(_start_btn)

	_sync_ui()

func configure(player_count: int, initial_lives: int, mode: int) -> void:
	_player_count = clampi(player_count, 2, Rules.MAX_PLAYERS)
	_initial_lives = clampi(initial_lives, 1, Rules.MAX_INITIAL_LIVES)
	_mode = mode
	_sync_ui()

func play_enter() -> void:
	if is_instance_valid(_anim):
		_anim.kill()
	_anim = create_tween().set_parallel(true)
	var items: Array[Control] = [_classic_btn, _greed_btn, _count_strip, _lives_strip, _back_btn, _start_btn]
	for idx in range(items.size()):
		var item := items[idx]
		if item == null or not item.visible:
			continue
		item.modulate.a = 0.0
		_anim.tween_property(item, "modulate:a", 1.0, 0.22).set_delay(float(idx) * 0.04)
	if is_instance_valid(_start_btn):
		_start_btn.grab_focus()

func _sync_ui() -> void:
	if _classic_btn == null:
		return
	var is_classic := _mode == Rules.Mode.CLASSIC
	_classic_btn.selected = is_classic
	_greed_btn.selected = not is_classic
	if _count_strip.get_item_count() == 0:
		for c in range(2, Rules.MAX_PLAYERS + 1):
			_count_strip.add_item("%d 人局" % c, c)
	_count_strip.select_by_id(_player_count)
	_lives_strip.set_value_no_signal(_initial_lives)
	_lives_strip.visible = is_classic

func _make_eyebrow(text_str: String, mono_font: Font) -> Label:
	var lbl := Label.new()
	lbl.text = text_str
	lbl.add_theme_color_override("font_color", Color(0.980392, 0.972549, 0.94902, 1.0))
	if mono_font != null:
		lbl.add_theme_font_override("font", mono_font)
	lbl.add_theme_font_size_override("font_size", 12)
	return lbl

func _make_cut_button(mono_font: Font, cut_style: int, title: String, tag: String, detail_text: String, height: float, width: float = 0.0) -> Button:
	var btn := CutRibbonButton.new()
	btn.custom_minimum_size = Vector2(width, height)
	btn.flat = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "pressed", "hover", "hover_pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(s, empty)
	btn.cut_style = cut_style
	btn.title_text = title
	btn.english_tag = tag
	btn.detail = detail_text
	btn.mono_font = mono_font
	return btn
