extends Control
## 游戏设置页（#7）：复用 RoomSettingsPage 的斜切报刊风格，含新手教程入口、昵称、显示模式与主音量。

signal tutorial_requested
signal nickname_changed(new_name: String)
signal back_requested

const SettingsBackdrop = preload("res://scripts/ui/settings_backdrop.gd")
const CutRibbonButton = preload("res://scripts/ui/cut_ribbon_button.gd")
const CutOptionStrip = preload("res://scripts/ui/cut_option_strip.gd")

var _tutorial_btn: Button
var _nickname_input: LineEdit
var _nickname_hint: Label
var _display_strip: Control
var _volume_strip: Control
var _music_strip: Control
var _sfx_strip: Control
var _back_btn: Button
var _anim: Tween

func setup(mono_font: Font, subtitle_font: Font, input_normal: StyleBox, input_focus: StyleBox) -> void:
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
	headline.text = "系统设置"
	headline.add_theme_color_override("font_color", Color(0.0862745, 0.0823529, 0.0784314, 1.0))
	headline.add_theme_font_size_override("font_size", 56)
	masthead.add_child(headline)

	var badge := Label.new()
	badge.text = "♦  GAME SETTINGS"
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

	# 左列：新手教程 & 玩家昵称
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.08
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 16)
	columns.add_child(left_col)

	left_col.add_child(_make_eyebrow("01  ♦  引导与档案  /  GUIDE & PROFILE", mono_font))

	_tutorial_btn = _make_cut_button(mono_font, 0, "新手教程", "TUTORIAL",
		"通过 4 回合引导对局熟悉出牌、轮盘结算与特殊道具。", 102.0)
	_tutorial_btn.selected = true
	_tutorial_btn.pressed.connect(func() -> void: tutorial_requested.emit())
	left_col.add_child(_tutorial_btn)

	var name_box := VBoxContainer.new()
	name_box.add_theme_constant_override("separation", 6)
	left_col.add_child(name_box)

	var name_caption := Label.new()
	name_caption.text = "PLAYER ALIAS  //  代表昵称（最多 20 字符，自动保存）"
	name_caption.add_theme_color_override("font_color", Color(0.713726, 0.686275, 0.635294, 1.0))
	if mono_font != null:
		name_caption.add_theme_font_override("font", mono_font)
	name_caption.add_theme_font_size_override("font_size", 11)
	name_box.add_child(name_caption)

	_nickname_input = LineEdit.new()
	_nickname_input.custom_minimum_size = Vector2(0, 44)
	_nickname_input.max_length = 20
	_nickname_input.placeholder_text = "输入你的昵称（可选）"
	_nickname_input.add_theme_color_override("font_color", Color(0.980392, 0.972549, 0.94902, 1.0))
	_nickname_input.add_theme_color_override("font_placeholder_color", Color(0.55, 0.52, 0.47, 1.0))
	_nickname_input.add_theme_color_override("caret_color", Color(0.768627, 0.141176, 0.215686, 1.0))
	_nickname_input.add_theme_font_size_override("font_size", 18)
	if input_normal != null:
		_nickname_input.add_theme_stylebox_override("normal", input_normal)
	if input_focus != null:
		_nickname_input.add_theme_stylebox_override("focus", input_focus)
	_nickname_input.focus_exited.connect(_commit_nickname)
	_nickname_input.text_submitted.connect(func(_val: String) -> void: _commit_nickname())
	name_box.add_child(_nickname_input)

	_nickname_hint = Label.new()
	_nickname_hint.text = "联机建房或入房时自动同步；留空则使用默认席位名。"
	_nickname_hint.add_theme_color_override("font_color", Color(0.658824, 0.627451, 0.580392, 1.0))
	_nickname_hint.add_theme_font_size_override("font_size", 12)
	name_box.add_child(_nickname_hint)

	# 右列：画面与音频
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 0.92
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.add_theme_constant_override("separation", 16)
	columns.add_child(right_col)

	right_col.add_child(_make_eyebrow("02  ♦  画面与音频  /  DISPLAY & AUDIO", mono_font))

	_display_strip = CutOptionStrip.new()
	_display_strip.custom_minimum_size = Vector2(0, 76)
	_display_strip.strip_mode = CutOptionStrip.StripMode.CYCLE_LIST
	_display_strip.title_text = "显示模式"
	_display_strip.english_tag = "DISPLAY"
	_display_strip.detail = "切换窗口模式或全屏模式"
	_display_strip.mono_font = mono_font
	_display_strip.item_selected.connect(_on_display_selected)
	right_col.add_child(_display_strip)

	_volume_strip = CutOptionStrip.new()
	_volume_strip.custom_minimum_size = Vector2(0, 68)
	_volume_strip.strip_mode = CutOptionStrip.StripMode.STEP_PIPS
	_volume_strip.title_text = "主音量"
	_volume_strip.english_tag = "MASTER"
	_volume_strip.detail = "调整全局音量档位（0 静音～5）"
	_volume_strip.min_value = 0
	_volume_strip.max_value = 5
	_volume_strip.mono_font = mono_font
	_volume_strip.value_changed.connect(_on_volume_changed)
	right_col.add_child(_volume_strip)

	_music_strip = CutOptionStrip.new()
	_music_strip.custom_minimum_size = Vector2(0, 68)
	_music_strip.strip_mode = CutOptionStrip.StripMode.STEP_PIPS
	_music_strip.title_text = "背景音乐"
	_music_strip.english_tag = "BGM"
	_music_strip.detail = "调整音乐与结算重音音量（0 静音～5）"
	_music_strip.min_value = 0
	_music_strip.max_value = 5
	_music_strip.mono_font = mono_font
	_music_strip.value_changed.connect(_on_music_changed)
	right_col.add_child(_music_strip)

	_sfx_strip = CutOptionStrip.new()
	_sfx_strip.custom_minimum_size = Vector2(0, 68)
	_sfx_strip.strip_mode = CutOptionStrip.StripMode.STEP_PIPS
	_sfx_strip.title_text = "牌桌音效"
	_sfx_strip.english_tag = "SFX"
	_sfx_strip.detail = "调整纸牌、轮盘与界面音效（0 静音～5）"
	_sfx_strip.min_value = 0
	_sfx_strip.max_value = 5
	_sfx_strip.mono_font = mono_font
	_sfx_strip.value_changed.connect(_on_sfx_changed)
	right_col.add_child(_sfx_strip)

	# 底部返回
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(footer)

	_back_btn = _make_cut_button(mono_font, 2, "返回主菜单", "ESC", "", 58.0, 268.0)
	_back_btn.pressed.connect(func() -> void:
		_commit_nickname()
		back_requested.emit())
	footer.add_child(_back_btn)

	sync_state("")

func sync_state(current_nickname: String) -> void:
	if _nickname_input != null and _nickname_input.text != current_nickname:
		_nickname_input.text = current_nickname
	if _display_strip != null:
		var win := get_window()
		var is_full := win != null and win.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
		if _display_strip.get_item_count() == 0:
			_display_strip.add_item("窗口模式", 0)
			_display_strip.add_item("全屏模式", 1)
		_display_strip.select_by_id(1 if is_full else 0)
	var audio := get_node_or_null("/root/AudioManager")
	if _volume_strip != null:
		var m_level: int = audio.get_master_level() if audio != null else 5
		_volume_strip.set_value_no_signal(m_level)
	if _music_strip != null:
		var bgm_level: int = audio.get_music_level() if audio != null else 4
		_music_strip.set_value_no_signal(bgm_level)
	if _sfx_strip != null:
		var sfx_level: int = audio.get_sfx_level() if audio != null else 5
		_sfx_strip.set_value_no_signal(sfx_level)

func show_nickname_error(message: String) -> void:
	if _nickname_hint != null:
		_nickname_hint.text = message

func play_enter() -> void:
	if is_instance_valid(_anim):
		_anim.kill()
	_anim = create_tween().set_parallel(true)
	var items: Array[Control] = [_tutorial_btn, _display_strip, _volume_strip, _music_strip, _sfx_strip, _back_btn]
	for idx in range(items.size()):
		var item := items[idx]
		if item == null:
			continue
		item.modulate.a = 0.0
		_anim.tween_property(item, "modulate:a", 1.0, 0.22).set_delay(float(idx) * 0.04)
	if is_instance_valid(_tutorial_btn):
		_tutorial_btn.grab_focus()

func _commit_nickname() -> void:
	if _nickname_input != null:
		nickname_changed.emit(_nickname_input.text)

func _on_display_selected(item_id: int) -> void:
	var win := get_window()
	if win == null:
		return
	if item_id == 1:
		win.mode = Window.MODE_FULLSCREEN
	else:
		win.mode = Window.MODE_WINDOWED

func _on_volume_changed(level: int) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.set_master_level(level)
		audio.play_sfx(&"ui_click")
	else:
		var linear := clampf(float(level) / 5.0, 0.0, 1.0)
		AudioServer.set_bus_mute(0, level <= 0)
		if level > 0:
			AudioServer.set_bus_volume_db(0, linear_to_db(linear))

func _on_music_changed(level: int) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.set_music_level(level)
		audio.play_sfx(&"ui_click")

func _on_sfx_changed(level: int) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.set_sfx_level(level)
		audio.play_sfx(&"card_select")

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
