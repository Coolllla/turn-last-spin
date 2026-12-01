@tool
extends Control
## 房间议程设置页的 ModeMenu 同源斜向墨带与朱红版画背景

const Ink = preload("res://scripts/ui/editorial_ink.gd")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	if size.x < 120.0 or size.y < 120.0:
		return
	var w: float = size.x
	var h: float = size.y

	# 1. 右上角克制的黑红几何切角（呼应 ModeMenu 右上角构图）
	draw_colored_polygon(PackedVector2Array([
		Vector2(w * 0.78, 0.0), Vector2(w, 0.0), Vector2(w, h * 0.24), Vector2(w * 0.86, 0.0)
	]), Ink.INK)
	draw_colored_polygon(PackedVector2Array([
		Vector2(w * 0.84, 0.0), Vector2(w, 0.0), Vector2(w, h * 0.17)
	]), Ink.CRIMSON)

	# 2. 贯穿页面中部的宽大斜向黑墨带（直接对齐 ModeMenu 的 _draw_ink_field 视觉语汇）
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, h * 0.34),
		Vector2(w, h * 0.25),
		Vector2(w, h * 0.69),
		Vector2(0.0, h * 0.77)
	]), Ink.INK)

	# 3. 紧贴黑带下沿的凌厉朱红切带
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, h * 0.780),
		Vector2(w, h * 0.700),
		Vector2(w, h * 0.718),
		Vector2(0.0, h * 0.798)
	]), Ink.CRIMSON)

	# 4. 黑带下沿内侧的报刊斜向白色短排线（复刻 ModeMenu 底部经典质感）
	var tick_count: int = clampi(int(w / 24.0), 16, 48)
	for i in range(tick_count):
		var frac: float = float(i) / float(tick_count)
		var x: float = 24.0 + frac * (w * 0.48)
		var y: float = lerpf(h * 0.752, h * 0.712, frac)
		draw_line(Vector2(x, y), Vector2(x + 20.0, y - 19.0), Color(Ink.PAPER_CARD, 0.22), 1.6, true)

	# 5. 底部返回标两侧的细墨装饰线
	var mid_x: float = w * 0.5
	var foot_y: float = h - 42.0
	draw_line(Vector2(64.0, foot_y), Vector2(mid_x - 160.0, foot_y), Color(Ink.INK, 0.22), 1.2, true)
	draw_line(Vector2(mid_x + 160.0, foot_y), Vector2(w - 64.0, foot_y), Color(Ink.INK, 0.22), 1.2, true)
