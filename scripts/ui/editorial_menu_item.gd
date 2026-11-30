@tool
extends Button
## 无框报刊钢笔菜单项：常态纯白纸排版，悬停/聚焦时呈现各自专属的手绘冷战漫画特效

const Ink = preload("res://scripts/ui/editorial_ink.gd")

enum HoverEffect {
	BRUSH_STRIKE,        ## 朱红钢笔刷痕扫过 + 指针方块
	HAND_CIRCLE,         ## 手绘蘸水笔椭圆实时圈选（机密批注感）
	RED_UNDERLINE_STAMP, ## 急促朱红双下划线 + 右侧微型橡皮章
	CROSSHATCH_RIBBON    ## 版画斜排线墨带扫过 + 右侧注记
}

@export var index_code: String = "01":
	set(v):
		index_code = v
		queue_redraw()
@export var title_text: String = "在线联机":
	set(v):
		title_text = v
		accessibility_name = v
		queue_redraw()
@export var english_tag: String = "ONLINE":
	set(v):
		english_tag = v
		queue_redraw()
@export var hover_note: String = "":
	set(v):
		hover_note = v
		queue_redraw()
@export var stamp_tag: String = "":
	set(v):
		stamp_tag = v
		queue_redraw()
@export var hover_effect: HoverEffect = HoverEffect.BRUSH_STRIKE:
	set(v):
		hover_effect = v
		queue_redraw()
@export var title_size: int = 24:
	set(v):
		title_size = v
		queue_redraw()
@export var ink_seed: int = 17:
	set(v):
		ink_seed = v
		queue_redraw()
@export var dark_surface: bool = false:
	set(v):
		dark_surface = v
		queue_redraw()
@export var mono_font: Font
@export var serif_font: Font
@export_range(0.0, 1.0, 0.05) var editor_preview_hover: float = 0.0:
	set(v):
		editor_preview_hover = v
		if Engine.is_editor_hint():
			_hover_t = v
			queue_redraw()

var _hover_t: float = 0.0
var _press_t: float = 0.0
var _boil_timer: float = 0.0
var _boil_frame: int = 0

func _ready() -> void:
	flat = true
	text = ""
	clip_contents = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = title_text

	# 彻底移除所有边框/底色/聚焦框，常态完全融入纸面
	var empty := StyleBoxEmpty.new()
	var states: Array[String] = ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]
	for st: String in states:
		add_theme_stylebox_override(st, empty)

	mouse_entered.connect(_wake)
	mouse_exited.connect(_wake)
	focus_entered.connect(_wake)
	focus_exited.connect(_wake)
	button_down.connect(_wake)
	button_up.connect(_wake)
	resized.connect(queue_redraw)
	if Engine.is_editor_hint():
		_hover_t = editor_preview_hover

func _wake() -> void:
	queue_redraw()

func _is_active() -> bool:
	if Engine.is_editor_hint():
		return editor_preview_hover > 0.01
	return not disabled and (is_hovered() or has_focus())

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var active: bool = _is_active()
	var target_h: float = 1.0 if active else 0.0
	var target_p: float = 1.0 if (button_pressed and not disabled) else 0.0
	var speed_h: float = 9.0 if active else 7.0
	var dirty: bool = false

	if not is_equal_approx(_hover_t, target_h):
		_hover_t = move_toward(_hover_t, target_h, delta * speed_h)
		dirty = true
	if not is_equal_approx(_press_t, target_p):
		_press_t = move_toward(_press_t, target_p, delta * 14.0)
		dirty = true

	if _hover_t > 0.05:
		_boil_timer += delta
		if _boil_timer >= 0.24:
			_boil_timer = 0.0
			_boil_frame = (_boil_frame + 1) % 3
			dirty = true
	elif _boil_timer > 0.0:
		_boil_timer = 0.0

	if dirty:
		queue_redraw()

func _draw() -> void:
	if size.x < 40.0 or size.y < 24.0:
		return
	var body_font: Font = get_theme_default_font()
	if body_font == null:
		return
	var mono: Font = mono_font if mono_font != null else body_font
	var serif: Font = serif_font if serif_font != null else body_font

	var t: float = smoothstep(0.0, 1.0, _hover_t)
	var press_shift: Vector2 = Vector2(2.0, 2.0) * _press_t
	var slide_x: float = 15.0 * t
	var base_y: float = (size.y * 0.39 if not hover_note.is_empty() else size.y * 0.5) + press_shift.y
	var title_x: float = 34.0 + slide_x + press_shift.x

	var title_w: float = body_font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var en_size: int = 12
	var en_x: float = title_x + title_w + 14.0
	var en_w: float = mono.get_string_size(english_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, en_size).x if not english_tag.is_empty() else 0.0
	var content_end_x: float = en_x + en_w

	# 1. 绘制位于文字后方的专属悬停/聚焦手绘特效
	if t > 0.005:
		match hover_effect:
			HoverEffect.BRUSH_STRIKE:
				_draw_effect_brush_strike(t, title_x, base_y, content_end_x)
			HoverEffect.HAND_CIRCLE:
				_draw_effect_hand_circle(t, title_x, base_y, content_end_x)
			HoverEffect.RED_UNDERLINE_STAMP:
				_draw_effect_red_underline(t, title_x, base_y, content_end_x, body_font)
			HoverEffect.CROSSHATCH_RIBBON:
				_draw_effect_crosshatch_ribbon(t, title_x, base_y, content_end_x, mono)

	# 2. 左侧索引号（常态静谧打字机编号；激活时转为朱红菱形箭头）
	var primary_ink: Color = Ink.PAPER_CARD if dark_surface else Ink.INK
	var muted_ink: Color = Color("b6afa2") if dark_surface else Ink.INK_SOFT
	var left_anchor := Vector2(12.0 + press_shift.x, base_y)
	if t < 0.85 and not index_code.is_empty():
		var idx_alpha: float = (1.0 - smoothstep(0.15, 0.85, t)) * (0.42 if disabled else 0.72)
		Ink.draw_centered_text(self, mono, index_code, left_anchor, 12, Color(muted_ink, idx_alpha))
	if t > 0.05:
		var marker_t: float = smoothstep(0.05, 0.9, t)
		var diamond_pos := Vector2(12.0 + 7.0 * marker_t + press_shift.x, base_y)
		var marker_col: Color = Ink.CRIMSON if hover_effect != HoverEffect.HAND_CIRCLE else primary_ink
		var rx: float = 5.2 * marker_t
		var ry: float = 7.4 * marker_t
		Ink.draw_diamond(self, diamond_pos, rx, ry, marker_col, true)
		if hover_effect == HoverEffect.HAND_CIRCLE:
			# 圈选特效配一颗极小朱红内芯，呼应黑墨+朱红双色
			Ink.draw_diamond(self, diamond_pos, rx * 0.45, ry * 0.45, Ink.CRIMSON, true)

	# 3. 主标题文字（高反差纯墨印刷；暗底上自动反白为暖象牙）
	var text_col: Color = primary_ink
	if disabled:
		text_col = Color(muted_ink, 0.45)
	elif hover_effect == HoverEffect.BRUSH_STRIKE and _press_t > 0.2:
		text_col = Ink.PAPER_CARD
	elif hover_effect == HoverEffect.RED_UNDERLINE_STAMP:
		text_col = primary_ink.lerp(Ink.CRIMSON, t * 0.85)

	var baseline_offset: float = (body_font.get_ascent(title_size) - body_font.get_descent(title_size)) * 0.5
	draw_string(body_font, Vector2(title_x, base_y + baseline_offset), title_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, text_col)

	# 4. 英文副标（斜杠 + 打字机大写）
	if not english_tag.is_empty():
		var idle_slash: Color = Color(Ink.PAPER_CARD, 0.35) if dark_surface else Ink.RULE
		var slash_col: Color = Color(Ink.CRIMSON if t > 0.35 else idle_slash, 0.55 + 0.40 * t)
		var en_col: Color = muted_ink.lerp(primary_ink, t * 0.7)
		if hover_effect == HoverEffect.BRUSH_STRIKE and _press_t > 0.2:
			en_col = Ink.PAPER_CARD
		var en_base: float = base_y + (mono.get_ascent(en_size) - mono.get_descent(en_size)) * 0.5 + 1.0
		draw_string(serif, Vector2(title_x + title_w + 4.0, en_base), "/", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, slash_col)
		draw_string(mono, Vector2(en_x, en_base), english_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, en_size, en_col)

	# 5. 悬停浮现的克制小注（常态隐藏保持极简，悬停时在标题下方浮现）
	if t > 0.08 and not hover_note.is_empty():
		var note_alpha: float = smoothstep(0.18, 1.0, t) * 0.88
		var note_y: float = base_y + float(title_size) * 0.5 + 23.0 - (1.0 - t) * 4.0
		draw_string(body_font, Vector2(title_x + 1.0, note_y), hover_note,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(muted_ink, note_alpha))

func _draw_effect_brush_strike(t: float, x0: float, cy: float, x1: float) -> void:
	# 不规则朱红油墨/红铅笔快扫笔触 + 干涩蘸水笔出头底线
	var sweep: float = smoothstep(0.0, 0.88, t)
	var left: float = x0 - 8.0
	var right: float = lerpf(left + 14.0, maxf(x1 + 18.0, size.x * 0.74), sweep)
	var top_y: float = cy + 2.0
	var bot_y: float = cy + 13.0
	var boil: float = float(_boil_frame - 1) * 0.55

	var idle_brush_alpha: float = 0.36 if dark_surface else 0.16
	var fill_col: Color = Color(Ink.CRIMSON, 0.92) if _press_t > 0.2 else Color(Ink.CRIMSON, idle_brush_alpha * t)
	var slash_top: float = cy - 16.0 if _press_t > 0.2 else top_y
	var slash_bot: float = cy + 15.0 if _press_t > 0.2 else bot_y

	var poly := PackedVector2Array([
		Vector2(left, slash_top + 1.5 + boil),
		Vector2(lerpf(left, right, 0.45), slash_top - 1.0),
		Vector2(right + 5.0, slash_top + 0.8 - boil),
		Vector2(right - 2.0, slash_bot + 1.2 + boil),
		Vector2(lerpf(left, right, 0.55), slash_bot - 0.8),
		Vector2(left - 3.0, slash_bot + 0.5)
	])
	draw_colored_polygon(poly, fill_col)

	# 凌厉的朱红钢笔底线（带手绘微微抖动与起落笔出头）
	Ink.draw_pen_line(self, Vector2(left - 2.0, cy + 14.5), Vector2(right + 2.0, cy + 13.8),
		Color(Ink.CRIMSON, 0.95 * t), 2.1, ink_seed + _boil_frame * 3, 0.95, 4.0)

	# 右端微小的冷战报务双斜杠标
	if t > 0.55:
		var tick_a: float = smoothstep(0.55, 1.0, t)
		var rx: float = right + 10.0
		draw_line(Vector2(rx, cy + 6.0), Vector2(rx + 5.0, cy - 6.0), Color(Ink.CRIMSON, tick_a), 1.7, true)
		draw_line(Vector2(rx + 6.0, cy + 6.0), Vector2(rx + 11.0, cy - 6.0), Color(Ink.CRIMSON, tick_a * 0.65), 1.4, true)

func _draw_effect_hand_circle(t: float, x0: float, cy: float, x1: float) -> void:
	# 模拟冷战官僚拿蘸水笔在机密议程上随手一笔圈出的椭圆（实时逐段画完！）
	var pad_x: float = 16.0
	var pad_y: float = 16.5
	var cx: float = (x0 + x1) * 0.5
	var rx: float = maxf((x1 - x0) * 0.5 + pad_x, 96.0)
	var ry: float = pad_y + 1.5

	var total_steps: int = 44
	var draw_steps: int = maxi(2, int(round(float(total_steps) * t)))
	var pts := PackedVector2Array()
	pts.resize(draw_steps + 1)

	# 从左上偏右起笔，顺时针绕一圈并多出 0.14 圈自然收笔交叠
	var start_ang: float = -PI * 0.72
	var total_arc: float = TAU * 1.13
	for i in range(draw_steps + 1):
		var frac: float = float(i) / float(total_steps)
		var ang: float = start_ang + total_arc * frac
		# 略微歪斜的手绘感 + 收笔轻轻外飘
		var spiral: float = 1.0 + (frac - 0.5) * 0.08
		var jitter_x: float = sin(ang * 3.0 + float(ink_seed)) * 2.2
		var jitter_y: float = cos(ang * 2.0 + float(ink_seed + _boil_frame)) * 1.4
		var px: float = cx + cos(ang) * rx * spiral + jitter_x
		var py: float = cy + sin(ang) * ry * spiral + jitter_y
		pts[i] = Vector2(px, py)

	var stroke_base: Color = Ink.PAPER_CARD if dark_surface else Ink.INK
	# 极淡纸面暖灰/象牙轻扫，衬托圈选焦点但绝不是方框
	if t > 0.35:
		var wash_pts := PackedVector2Array()
		for i in range(28):
			var a: float = TAU * float(i) / 28.0
			wash_pts.append(Vector2(cx + cos(a) * (rx - 3.0), cy + sin(a) * (ry - 3.0)))
		var wash_a: float = 0.08 if dark_surface else 0.045
		draw_colored_polygon(wash_pts, Color(stroke_base, wash_a * smoothstep(0.35, 1.0, t)))

	draw_polyline(pts, Color(stroke_base, 0.92 * minf(1.0, t * 1.3)), 2.0, true)

	# 第二道极淡的复笔残影（钢笔墨水拖尾）
	if draw_steps > 10:
		var ghost := PackedVector2Array()
		var g_count: int = mini(draw_steps, 20)
		ghost.resize(g_count)
		for i in range(g_count):
			ghost[i] = pts[i] + Vector2(1.4, 1.6)
		draw_polyline(ghost, Color(stroke_base, 0.25 * t), 1.0, true)

func _draw_effect_red_underline(t: float, x0: float, cy: float, x1: float, font: Font) -> void:
	# 朱红钢笔急促双下划线 + 右侧微型倾斜橡皮章
	var sweep: float = smoothstep(0.0, 0.9, t)
	var left: float = x0 - 4.0
	var right: float = lerpf(left + 12.0, x1 + 14.0, sweep)
	Ink.draw_pen_line(self, Vector2(left, cy + 13.5), Vector2(right, cy + 12.8),
		Color(Ink.CRIMSON, 0.95 * t), 2.2, ink_seed + _boil_frame, 0.8, 3.0)
	var right2: float = lerpf(left + 6.0, x1 + 4.0, smoothstep(0.15, 1.0, t))
	Ink.draw_pen_line(self, Vector2(left + 4.0, cy + 17.5), Vector2(right2, cy + 17.2),
		Color(Ink.CRIMSON, 0.58 * t), 1.2, ink_seed + 11, 0.7, 2.0)

	if not stamp_tag.is_empty() and t > 0.35:
		var sa: float = smoothstep(0.35, 1.0, t)
		var stamp_center := Vector2(maxf(x1 + 54.0, size.x - 54.0), cy - 1.0)
		Ink.draw_rubber_stamp(self, stamp_center, stamp_tag, font, 11,
			Color(Ink.CRIMSON, sa), -6.0, ink_seed + 30, Color(Ink.CRIMSON, 0.06 * sa))

func _draw_effect_crosshatch_ribbon(t: float, x0: float, cy: float, x1: float, mono: Font) -> void:
	# 版画斜排线墨带从左至右扫过文字下半部 + 顶部/底部断续钢笔引线
	var sweep: float = smoothstep(0.0, 0.92, t)
	var left: float = x0 - 6.0
	var full_w: float = maxf(x1 - left + 22.0, 180.0)
	var cur_w: float = full_w * sweep
	var ribbon := Rect2(Vector2(left, cy + 1.0), Vector2(cur_w, 13.0))

	var spacing: float = 6.0
	var total: float = ribbon.size.x + ribbon.size.y
	var d: float = 2.0
	var base_col: Color = Ink.PAPER_CARD if dark_surface else Ink.INK
	var hatch_col := Color(base_col, (0.24 if dark_surface else 0.19) * t)
	while d < total:
		var hx1: float = ribbon.position.x + maxf(0.0, d - ribbon.size.y)
		var hy1: float = ribbon.position.y + minf(ribbon.size.y, d)
		var hx2: float = ribbon.position.x + minf(ribbon.size.x, d)
		var hy2: float = ribbon.position.y + maxf(0.0, d - ribbon.size.x)
		draw_line(Vector2(hx1, hy1), Vector2(hx2, hy2), hatch_col, 1.25, true)
		d += spacing

	Ink.draw_pen_line(self, Vector2(left, cy + 15.0), Vector2(left + cur_w, cy + 14.5),
		Color(base_col, 0.88 * t), 1.7, ink_seed + _boil_frame, 0.7, 2.5)

	if not stamp_tag.is_empty() and t > 0.4:
		var sa: float = smoothstep(0.4, 1.0, t)
		var tag_pos := Vector2(left + full_w + 10.0, cy + 4.0)
		draw_string(mono, tag_pos, stamp_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Ink.CRIMSON, sa))
