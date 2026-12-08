extends Control
## 贪婪模式居中终局财富榜单浮层：
## 炭黑金库底 + 暗漆红斜带 + 枯笔鎏金双轨 + 冠军头魁展位 + 2~12 人自适应排位进度条

signal restart_requested
signal menu_requested

const Ink = preload("res://scripts/ui/editorial_ink.gd")
const Rules = preload("res://scripts/core/game_rules.gd")
const CutRibbonButton = preload("res://scripts/ui/cut_ribbon_button.gd")
const CJK_SANS = preload("res://ui/fonts/cjk_sans.tres")
const CJK_SERIF = preload("res://ui/fonts/cjk_serif.tres")

const CHARCOAL := Color("343331")
const CHARCOAL_DEEP := Color("22211f")
const CHARCOAL_CARD := Color("2c2a28")
const SLATE_MID := Color("7d7c79")
const SILVER := Color("e4e2dc")
const OXBLOOD := Color("8b1a10")
const OXBLOOD_DEEP := Color("5e100a")
const BLADE_WHITE := Color("fbfaf7")
const GOLD_BRIGHT := Color("f2cf58")
const GOLD_MID := Color("d6a22c")
const GOLD_DEEP := Color("8f6614")

var _mono_font: SystemFont
var _serif_font: SystemFont
var _ui_font: Font

var _entries: Array[Dictionary] = []
var _local_id: int = 0
var _goal: int = Rules.COIN_GOAL
var _can_restart: bool = false
var _restart_label: String = "再来一局"
var _restart_tag: String = "PLAY AGAIN"
var _show_menu: bool = false
var _wait_hint: String = ""

var _peek_mode: bool = false
var _shown: bool = false
var _open_progress: float = 0.0:
	set(v):
		_open_progress = v
		_layout_buttons()
		queue_redraw()
var _anim: Tween

var _primary_btn: Button
var _menu_btn: Button
var _peek_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 90
	visible = false

	_mono_font = SystemFont.new()
	_mono_font.font_names = PackedStringArray(["Courier New", "Cascadia Mono", "Consolas", "monospace"])
	_mono_font.font_weight = 700
	_mono_font.fallbacks = Array([CJK_SANS], TYPE_OBJECT, &"Font", null)

	_serif_font = SystemFont.new()
	_serif_font.font_names = PackedStringArray(["Georgia", "Bodoni MT", "Times New Roman", "serif"])
	_serif_font.font_weight = 700
	_serif_font.fallbacks = Array([CJK_SERIF], TYPE_OBJECT, &"Font", null)

	_ui_font = get_theme_default_font()

	_primary_btn = CutRibbonButton.new()
	_primary_btn.cut_style = CutRibbonButton.CutStyle.POINT_RIGHT
	_primary_btn.title_text = "再来一局"
	_primary_btn.english_tag = "PLAY AGAIN"
	_primary_btn.selected = true
	_primary_btn.mono_font = _mono_font
	_primary_btn.pressed.connect(func() -> void: restart_requested.emit())
	add_child(_primary_btn)

	_menu_btn = CutRibbonButton.new()
	_menu_btn.cut_style = CutRibbonButton.CutStyle.POINT_LEFT
	_menu_btn.title_text = "返回主菜单"
	_menu_btn.english_tag = "MAIN MENU"
	_menu_btn.mono_font = _mono_font
	_menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	add_child(_menu_btn)

	_peek_btn = CutRibbonButton.new()
	_peek_btn.cut_style = CutRibbonButton.CutStyle.SLANT_RECT
	_peek_btn.title_text = "查看牌桌"
	_peek_btn.english_tag = "PEEK"
	_peek_btn.mono_font = _mono_font
	_peek_btn.pressed.connect(_toggle_peek)
	add_child(_peek_btn)

	resized.connect(_layout_buttons)

func present_ranking(entries: Array[Dictionary], local_id: int, goal: int,
		can_restart: bool, restart_label: String, restart_tag: String,
		show_menu: bool, wait_hint: String) -> void:
	_entries = entries
	_local_id = local_id
	_goal = maxi(1, goal)
	_can_restart = can_restart
	_restart_label = restart_label
	_restart_tag = restart_tag
	_show_menu = show_menu
	_wait_hint = wait_hint

	_primary_btn.title_text = _restart_label
	_primary_btn.english_tag = _restart_tag

	if not _shown:
		_shown = true
		_peek_mode = false
		visible = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		_open_progress = 0.0
		_layout_buttons()
		if _anim != null and _anim.is_valid():
			_anim.kill()
		_anim = create_tween()
		_anim.tween_property(self, "_open_progress", 1.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_layout_buttons()
		queue_redraw()

func hide_ranking() -> void:
	if not _shown and not visible:
		return
	_shown = false
	_peek_mode = false
	_entries.clear()
	if _anim != null and _anim.is_valid():
		_anim.kill()
	_open_progress = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _toggle_peek() -> void:
	_peek_mode = not _peek_mode
	mouse_filter = Control.MOUSE_FILTER_IGNORE if _peek_mode else Control.MOUSE_FILTER_STOP
	_peek_btn.title_text = "展开终局榜单" if _peek_mode else "查看牌桌"
	_peek_btn.english_tag = "RANK" if _peek_mode else "PEEK"
	_peek_btn.selected = _peek_mode
	_layout_buttons()
	queue_redraw()

func _view_size() -> Vector2:
	return size if (size.x > 100.0 and size.y > 100.0) else get_viewport_rect().size

func _use_two_columns() -> bool:
	return _entries.size() > 6

func _card_rect() -> Rect2:
	var view: Vector2 = _view_size()
	var others_count: int = maxi(0, _entries.size() - 1)
	var rows: int = ceili(float(others_count) / 2.0) if _use_two_columns() else others_count
	var row_h: float = 40.0 if _use_two_columns() else 44.0
	var wanted_w: float = 760.0 if _use_two_columns() else 648.0
	var wanted_h: float = 282.0 + float(rows) * row_h + (24.0 if rows > 0 else 0.0)
	var w: float = clampf(view.x - 64.0, 440.0, wanted_w)
	var h: float = clampf(wanted_h, 336.0, minf(576.0, view.y - 68.0))
	var lift: float = (1.0 - _open_progress) * 28.0
	return Rect2((view - Vector2(w, h)) * 0.5 + Vector2(0.0, lift), Vector2(w, h))

func _layout_buttons() -> void:
	if not is_instance_valid(_primary_btn):
		return
	var view: Vector2 = _view_size()
	if not _shown:
		_primary_btn.visible = false
		_menu_btn.visible = false
		_peek_btn.visible = false
		return

	if _peek_mode:
		_primary_btn.visible = false
		_menu_btn.visible = false
		_peek_btn.visible = true
		_peek_btn.position = Vector2(view.x * 0.5 - 116.0, 96.0)
		_peek_btn.size = Vector2(232.0, 44.0)
		_peek_btn.modulate.a = 1.0
		return

	var card: Rect2 = _card_rect()
	var alpha: float = smoothstep(0.15, 0.88, _open_progress)

	# 右上角轻量「查看牌桌」按钮
	_peek_btn.visible = true
	_peek_btn.position = Vector2(card.end.x - 148.0, card.position.y + 14.0)
	_peek_btn.size = Vector2(130.0, 34.0)
	_peek_btn.modulate.a = alpha

	# 底部主/次操作按钮
	var btn_h: float = 58.0
	var btn_y: float = card.end.y - btn_h - 20.0
	if _can_restart and _show_menu:
		var gap: float = 20.0
		var bw: float = minf(250.0, (card.size.x - 72.0 - gap) * 0.5)
		var start_x: float = card.get_center().x - bw - gap * 0.5
		_primary_btn.visible = true
		_primary_btn.position = Vector2(start_x, btn_y)
		_primary_btn.size = Vector2(bw, btn_h)
		_primary_btn.modulate.a = alpha

		_menu_btn.visible = true
		_menu_btn.position = Vector2(start_x + bw + gap, btn_y)
		_menu_btn.size = Vector2(bw, btn_h)
		_menu_btn.modulate.a = alpha
	elif _can_restart:
		var bw: float = minf(284.0, card.size.x - 84.0)
		_primary_btn.visible = true
		_primary_btn.position = Vector2(card.get_center().x - bw * 0.5, btn_y)
		_primary_btn.size = Vector2(bw, btn_h)
		_primary_btn.modulate.a = alpha
		_menu_btn.visible = false
	elif _show_menu:
		var bw: float = minf(264.0, card.size.x - 84.0)
		_primary_btn.visible = false
		_menu_btn.visible = true
		_menu_btn.position = Vector2(card.get_center().x - bw * 0.5, btn_y)
		_menu_btn.size = Vector2(bw, btn_h)
		_menu_btn.modulate.a = alpha
	else:
		_primary_btn.visible = false
		_menu_btn.visible = false

func _draw() -> void:
	if not visible or _peek_mode or _open_progress <= 0.005:
		return
	if _ui_font == null:
		_ui_font = get_theme_default_font()
	if _ui_font == null:
		return

	var view: Vector2 = _view_size()
	var a: float = clampf(_open_progress, 0.0, 1.0)

	# 1. 深炭黑半透明幕布
	draw_rect(Rect2(Vector2.ZERO, view), Color(Ink.INK, 0.56 * a), true)

	# 2. 居中炭黑金库海报卡片 + 暗漆红/暗金硬偏置双影
	var card: Rect2 = _card_rect()
	draw_rect(Rect2(card.position + Vector2(11.0, 13.0), card.size), Color(OXBLOOD_DEEP, 0.92 * a), true)
	draw_rect(Rect2(card.position + Vector2(6.0, 7.0), card.size), Color(GOLD_DEEP, 0.55 * a), true)
	draw_rect(card, Color(CHARCOAL_DEEP, 0.98 * a), true)

	# 底部构成主义山脊剪影（低对比装饰）
	var mtn_h: float = 54.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(card.position.x + 2.0, card.end.y - 2.0),
		Vector2(card.position.x + 2.0, card.end.y - mtn_h * 0.72),
		Vector2(card.position.x + card.size.x * 0.22, card.end.y - mtn_h),
		Vector2(card.position.x + card.size.x * 0.48, card.end.y - mtn_h * 0.52),
		Vector2(card.position.x + card.size.x * 0.76, card.end.y - mtn_h * 0.92),
		Vector2(card.end.x - 2.0, card.end.y - mtn_h * 0.48),
		Vector2(card.end.x - 2.0, card.end.y - 2.0)
	]), Color(CHARCOAL, 0.55 * a))

	# 顶部暗漆红斜切版头带 + 枯笔鎏金双轨底线
	var header_band := PackedVector2Array([
		card.position + Vector2(3.0, 3.0),
		Vector2(card.end.x - 3.0, card.position.y + 3.0),
		Vector2(card.end.x - 3.0, card.position.y + 62.0),
		card.position + Vector2(3.0, 70.0)
	])
	draw_colored_polygon(header_band, Color(OXBLOOD, a))
	draw_line(card.position + Vector2(3.0, 73.0), Vector2(card.end.x - 3.0, card.position.y + 65.0),
		Color(GOLD_BRIGHT, 0.92 * a), 2.2, true)
	draw_line(card.position + Vector2(3.0, 77.5), Vector2(card.end.x - 3.0, card.position.y + 69.5),
		Color(GOLD_MID, 0.52 * a), 1.1, true)

	# 外框双线（鎏金外框 + 极细内框）
	draw_rect(card, Color(GOLD_MID, a), false, 2.4)
	draw_rect(card.grow(-5.0), Color(GOLD_MID, 0.28 * a), false, 1.0)

	# 版头文字
	draw_string(_mono_font, card.position + Vector2(24.0, 26.0),
		"GREED PROTOCOL  //  暗市金库终局榜单",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(GOLD_BRIGHT, a))
	draw_string(_ui_font, card.position + Vector2(24.0, 56.0),
		"最终财富排名",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(BLADE_WHITE, a))

	if _entries.is_empty():
		return

	# 3. 冠军（第 1 名）头魁专属展位
	var champ: Dictionary = _entries[0]
	var champ_rect := Rect2(Vector2(card.position.x + 24.0, card.position.y + 92.0), Vector2(card.size.x - 48.0, 82.0))
	_draw_champion_banner(champ_rect, champ, a)

	# 根据本地玩家最终排位盖一枚倾斜公章
	var local_rank: int = -1
	var local_bal: int = 0
	for i in range(_entries.size()):
		if int(_entries[i]["id"]) == _local_id:
			local_rank = i + 1
			local_bal = int(_entries[i]["balance"])
			break
	var stamp_txt := "头号赢家" if local_rank == 1 else ("体面退席" if local_bal >= _goal else "金库结算")
	var stamp_col := GOLD_BRIGHT if local_rank == 1 else (SILVER if local_bal >= _goal else Ink.CRIMSON)
	Ink.draw_rubber_stamp(self, Vector2(card.end.x - 208.0, card.position.y + 42.0),
		stamp_txt, _ui_font, 13, Color(stamp_col, 0.95 * a), -8.0, 709, Color(CHARCOAL_DEEP, 0.92 * a))

	# 4. 其余席位（第 2 名起，支持 2~12 人单/双列自适应）
	var list_top: float = champ_rect.end.y + 16.0
	var list_bottom: float = card.end.y - 94.0
	var list_h: float = maxf(40.0, list_bottom - list_top)
	var others_count: int = _entries.size() - 1
	if others_count > 0:
		var two_col: bool = _use_two_columns()
		var col_gap: float = 16.0
		var col_w: float = (card.size.x - 48.0 - (col_gap if two_col else 0.0)) / (2.0 if two_col else 1.0)
		var rows: int = ceili(float(others_count) / 2.0) if two_col else others_count
		var row_gap: float = 7.0
		var row_h: float = clampf((list_h - float(maxi(0, rows - 1)) * row_gap) / float(maxi(1, rows)), 30.0, 42.0)

		for oi in range(others_count):
			var rank_idx: int = oi + 1
			var entry: Dictionary = _entries[rank_idx]
			var col: int = 0
			var row: int = oi
			if two_col:
				col = 0 if oi < rows else 1
				row = oi if oi < rows else oi - rows
			var rx: float = card.position.x + 24.0 + float(col) * (col_w + col_gap)
			var ry: float = list_top + float(row) * (row_h + row_gap)
			_draw_standing_row(Rect2(Vector2(rx, ry), Vector2(col_w, row_h)), rank_idx + 1, entry, a)

	# 5. 非房主联机等待提示
	if not _can_restart and not _show_menu and not _wait_hint.is_empty():
		Ink.draw_centered_text(self, _mono_font, _wait_hint,
			Vector2(card.get_center().x, card.end.y - 44.0), 13, Color(GOLD_BRIGHT, 0.86 * a))

func _draw_champion_banner(rect: Rect2, champ: Dictionary, a: float) -> void:
	var is_local: bool = int(champ["id"]) == _local_id
	var bal: int = int(champ["balance"])
	var name_str: String = str(champ["name"])
	if is_local:
		name_str += "（你）"

	# 暗漆红底 + 纯白斜刃（直接致敬 Loading Logo！）
	draw_rect(Rect2(rect.position + Vector2(3.0, 4.0), rect.size), Color(Ink.INK, 0.45 * a), true)
	draw_rect(rect, Color(OXBLOOD, 0.92 * a), true)
	var slash := PackedVector2Array([
		Vector2(rect.position.x + rect.size.x * 0.52, rect.position.y),
		Vector2(rect.position.x + rect.size.x * 0.62, rect.position.y),
		Vector2(rect.position.x + rect.size.x * 0.48, rect.end.y),
		Vector2(rect.position.x + rect.size.x * 0.39, rect.end.y)
	])
	draw_colored_polygon(slash, Color(BLADE_WHITE, 0.10 * a))
	draw_rect(rect, Color(GOLD_BRIGHT, a), false, 2.2)

	# 左侧第 1 名鎏金菱徽
	var badge_c := Vector2(rect.position.x + 42.0, rect.get_center().y)
	Ink.draw_diamond(self, badge_c, 22.0, 26.0, Color(CHARCOAL_DEEP, a), true)
	Ink.draw_diamond(self, badge_c, 22.0, 26.0, Color(GOLD_BRIGHT, a), false, 2.0)
	Ink.draw_centered_text(self, _serif_font, "01", badge_c, 19, Color(GOLD_BRIGHT, a))

	# 冠军姓名与头衔
	draw_string(_mono_font, Vector2(rect.position.x + 78.0, rect.position.y + 28.0),
		"♦  TOP EARNER  ·  金库头魁",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(GOLD_BRIGHT, a))
	draw_string(_ui_font, Vector2(rect.position.x + 78.0, rect.position.y + 58.0),
		name_str,
		HORIZONTAL_ALIGNMENT_LEFT, rect.size.x * 0.48, 24, Color(BLADE_WHITE, a))

	# 右侧大号筹码金额与达标状态
	var bal_txt := "%dr" % bal
	var bw: float = _mono_font.get_string_size(bal_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	draw_string(_mono_font, Vector2(rect.end.x - bw - 22.0, rect.position.y + 49.0),
		bal_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(GOLD_BRIGHT, a))
	var tag_txt := "已达 %dr 目标" % _goal if bal >= _goal else "最高筹码胜出"
	var tw: float = _ui_font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(_ui_font, Vector2(rect.end.x - tw - 22.0, rect.end.y - 12.0),
		tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(BLADE_WHITE, 0.85 * a))

func _draw_standing_row(rect: Rect2, rank: int, entry: Dictionary, a: float) -> void:
	var is_local: bool = int(entry["id"]) == _local_id
	var bal: int = int(entry["balance"])
	var reached: bool = bal >= _goal
	var name_str: String = str(entry["name"])
	if is_local:
		name_str += "（你）"

	var bg := Color("3b3325", 0.95 * a) if is_local else Color(CHARCOAL_CARD, 0.92 * a)
	var border := Color(GOLD_BRIGHT, a) if is_local else Color(GOLD_MID, 0.34 * a)
	draw_rect(rect, bg, true)
	draw_rect(rect, border, false, 1.8 if is_local else 1.1)

	# 左侧排位竖条
	var bar_col := GOLD_BRIGHT if is_local else (SILVER if rank == 2 else (GOLD_MID if rank == 3 else SLATE_MID))
	draw_rect(Rect2(rect.position, Vector2(4.0, rect.size.y)), Color(bar_col, a), true)

	# 排位编号
	var cy: float = rect.get_center().y
	Ink.draw_centered_text(self, _mono_font, "%02d" % rank,
		Vector2(rect.position.x + 24.0, cy), 14, Color(bar_col, a))

	# 名字
	var name_x: float = rect.position.x + 46.0
	var max_name_w: float = rect.size.x * 0.36
	draw_string(_ui_font, Vector2(name_x, cy + 5.0), name_str,
		HORIZONTAL_ALIGNMENT_LEFT, max_name_w, 14, Color(GOLD_BRIGHT if is_local else BLADE_WHITE, a))

	# 右侧筹码数
	var bal_str := "%dr" % bal
	var bal_w: float = _mono_font.get_string_size(bal_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var bal_x: float = rect.end.x - bal_w - 14.0
	draw_string(_mono_font, Vector2(bal_x, cy + 5.0), bal_str,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(GOLD_BRIGHT if (reached or is_local) else SILVER, a))

	# 中间鎏金达标进度条（直观呈现离 1000r 目标的距离）
	var bar_left: float = name_x + max_name_w + 10.0
	var bar_right: float = bal_x - 14.0
	if bar_right - bar_left >= 44.0:
		var bar_rect := Rect2(Vector2(bar_left, cy - 3.5), Vector2(bar_right - bar_left, 7.0))
		draw_rect(bar_rect, Color(Ink.INK, 0.55 * a), true)
		var pct: float = clampf(float(bal) / float(_goal), 0.0, 1.0)
		if pct > 0.0:
			var fill_col := GOLD_BRIGHT if reached else (GOLD_MID if pct >= 0.6 else SLATE_MID)
			draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * pct, bar_rect.size.y)),
				Color(fill_col, a), true)
		draw_rect(bar_rect, Color(GOLD_MID, 0.35 * a), false, 1.0)
