@tool
extends Button
## 统一基础按钮控件（与 ModeMenu 的手裁折角纸条、实心墨影、菱形铆点、悬停朱红竖线规范完全一致）

const Ink = preload("res://scripts/ui/editorial_ink.gd")

enum CutStyle {
	POINT_RIGHT, ## 右尖折角纸条（同 ModeMenu 在线联机/经典模式）
	POINT_LEFT,  ## 左尖折角纸条（同 ModeMenu 贪婪模式）
	TAB_BOTTOM,  ## 居中梯形底标 + 顶部菱形铆点（同 ModeMenu 返回主菜单 ESC）
	SLANT_RECT   ## 紧凑斜切动作钮（用于转交房主/移出成员等次级按钮）
}

@export var cut_style: CutStyle = CutStyle.POINT_RIGHT:
	set(v):
		cut_style = v
		queue_redraw()
@export var title_text: String = "":
	set(v):
		title_text = v
		accessibility_name = v
		queue_redraw()
@export var english_tag: String = "":
	set(v):
		english_tag = v
		queue_redraw()
@export var detail: String = "":
	set(v):
		detail = v
		queue_redraw()
@export var selected: bool = false:
	set(v):
		if selected != v:
			selected = v
			queue_redraw()
@export var destructive: bool = false:
	set(v):
		destructive = v
		queue_redraw()
@export var mono_font: Font

func _ready() -> void:
	flat = true
	text = ""
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = title_text
	var empty := StyleBoxEmpty.new()
	var states: Array[String] = ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]
	for st: String in states:
		add_theme_stylebox_override(st, empty)
	resized.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)

func _draw() -> void:
	if size.x < 36.0 or size.y < 26.0:
		return
	var font: Font = get_theme_default_font()
	if font == null:
		return
	var mono: Font = mono_font if mono_font != null else font

	var hot: bool = not Engine.is_editor_hint() and not disabled and (is_hovered() or has_focus())
	var active: bool = selected or (button_pressed and not disabled)
	var points: PackedVector2Array = _cut_shape()

	# 1. 实心偏置硬投影（与 ModeMenu 一致 +4, +6）
	var shadow_off: Vector2 = Vector2(2.0, 3.0) if (button_pressed and not disabled) else Vector2(4.0, 6.0)
	var shadow := PackedVector2Array()
	shadow.resize(points.size())
	for i in range(points.size()):
		shadow[i] = points[i] + shadow_off
	var shadow_col: Color = Color(Ink.INK, 0.25) if disabled else (Ink.CRIMSON_DARK if (active or (destructive and hot)) else Ink.INK)
	draw_colored_polygon(shadow, shadow_col)

	# 2. 纸面底色与粗墨描边
	var fill: Color
	if disabled and not selected:
		fill = Color(Ink.PAPER_TINT, 0.88)
	elif active:
		fill = Color(Ink.CRIMSON, 0.72) if disabled else Ink.CRIMSON
	elif destructive and hot:
		fill = Ink.CRIMSON
	elif hot:
		fill = Color("ffffff")
	else:
		fill = Ink.PAPER_CARD

	var border_col: Color
	if disabled and not selected:
		border_col = Color(Ink.INK, 0.35)
	elif active or hot:
		border_col = Ink.CRIMSON_DARK
	else:
		border_col = Ink.INK

	draw_colored_polygon(points, fill)
	var loop: PackedVector2Array = points.duplicate()
	loop.append(points[0])
	draw_polyline(loop, border_col, 2.3, true)

	# 3. 前景文字配色
	var inverted: bool = active or (destructive and hot)
	var fg: Color = Ink.PAPER_CARD if inverted else (Color(Ink.INK_SOFT, 0.65) if disabled else Ink.INK)
	var accent: Color = Ink.PAPER_CARD if inverted else (Color(Ink.INK_SOFT, 0.55) if disabled else Ink.CRIMSON)
	var quiet: Color = Color(Ink.PAPER_CARD, 0.88) if inverted else Ink.INK_SOFT

	var compact: bool = detail.is_empty()
	var title_size: int = 21 if (cut_style == CutStyle.SLANT_RECT) else (22 if compact else 28)

	if cut_style == CutStyle.TAB_BOTTOM:
		# 底部返回标：标题与 ESC 居中排版，上方菱形铆点
		var title_w: float = font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
		var en_w: float = mono.get_string_size(english_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if not english_tag.is_empty() else 0.0
		var gap: float = 12.0 if en_w > 0.0 else 0.0
		var start_x: float = (size.x - (title_w + gap + en_w)) * 0.5
		var base_y: float = size.y * 0.5 + 11.0
		draw_string(font, Vector2(start_x, base_y), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, fg)
		if en_w > 0.0:
			draw_string(mono, Vector2(start_x + title_w + gap, base_y - 2.0), english_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, accent)
		if hot:
			draw_line(Vector2(start_x - 14.0, base_y - 17.0), Vector2(start_x - 16.0, base_y + 3.0), accent, 2.8, true)
	elif cut_style == CutStyle.SLANT_RECT:
		# 紧凑动作钮：居中标题 + 英文副标
		var title_w: float = font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
		var en_w: float = mono.get_string_size(english_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x if not english_tag.is_empty() else 0.0
		var gap: float = 10.0 if en_w > 0.0 else 0.0
		var start_x: float = (size.x - (title_w + gap + en_w)) * 0.5
		var base_y: float = size.y * 0.5 + 7.0
		draw_string(font, Vector2(start_x, base_y), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, fg)
		if en_w > 0.0:
			draw_string(mono, Vector2(start_x + title_w + gap, base_y - 1.0), english_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, accent)
		if hot:
			draw_line(Vector2(start_x - 12.0, base_y - 15.0), Vector2(start_x - 14.0, base_y + 3.0), accent, 2.6, true)
	else:
		# 左/右尖头折角大卡片（同 ModeMenu 经典/贪婪卡片）
		var start_x: float = 38.0 if cut_style == CutStyle.POINT_LEFT else 30.0
		var title_y: float = (size.y * 0.5 + 8.0) if compact else 42.0
		var title_w: float = font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
		draw_string(font, Vector2(start_x, title_y), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, fg)
		if not english_tag.is_empty():
			draw_string(mono, Vector2(start_x + title_w + 14.0, title_y - 2.0), english_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, accent)
		if not compact:
			var line_w: float = maxf(80.0, size.x - start_x - 42.0)
			var para := TextParagraph.new()
			para.width = line_w
			para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			para.add_string(detail, font, 13)
			para.draw(get_canvas_item(), Vector2(start_x + 1.0, 52.0), quiet)
		if hot or selected:
			draw_line(Vector2(start_x - 14.0, title_y - 19.0), Vector2(start_x - 17.0, title_y + 4.0), accent, 3.0, true)

	# 4. 标志性嵌套菱形铆点
	var sock: Vector2 = _socket_pos()
	var outer_d: Color = Ink.PAPER_CARD if inverted else (Ink.CRIMSON if hot else (Color(Ink.INK, 0.45) if disabled else Ink.INK))
	var inner_d: Color = Ink.CRIMSON_DARK if inverted else Ink.PAPER_CARD
	Ink.draw_diamond(self, sock, 7.5, 7.5, outer_d)
	Ink.draw_diamond(self, sock, 2.8, 2.8, inner_d)

func _socket_pos() -> Vector2:
	match cut_style:
		CutStyle.POINT_LEFT:
			return Vector2(14.0, size.y * 0.5)
		CutStyle.TAB_BOTTOM:
			return Vector2(size.x * 0.5, 13.0)
		CutStyle.SLANT_RECT:
			return Vector2(size.x - 15.0, size.y * 0.5)
		_:
			return Vector2(size.x - 14.0, size.y * 0.5)

func _cut_shape() -> PackedVector2Array:
	var w: float = size.x
	var h: float = size.y
	match cut_style:
		CutStyle.TAB_BOTTOM:
			return PackedVector2Array([
				Vector2(10.0, 12.0), Vector2(w * 0.5, 0.0), Vector2(w - 10.0, 12.0),
				Vector2(w, h - 2.0), Vector2(0.0, h)
			])
		CutStyle.POINT_LEFT:
			return PackedVector2Array([
				Vector2(0.0, h * 0.5), Vector2(22.0, 2.0), Vector2(w, 0.0),
				Vector2(w - 8.0, h - 1.0), Vector2(21.0, h)
			])
		CutStyle.SLANT_RECT:
			return PackedVector2Array([
				Vector2(10.0, 2.0), Vector2(w - 4.0, 0.0), Vector2(w, h - 3.0),
				Vector2(w - 10.0, h), Vector2(0.0, h - 1.0)
			])
		_:
			return PackedVector2Array([
				Vector2(12.0, 3.0), Vector2(w - 20.0, 0.0), Vector2(w, h * 0.5),
				Vector2(w - 24.0, h - 3.0), Vector2(0.0, h)
			])
