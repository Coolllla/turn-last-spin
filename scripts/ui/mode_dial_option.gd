@tool
extends Button

const Ink = preload("res://scripts/ui/editorial_ink.gd")

enum Dock { RIGHT, LEFT, TOP }

@export var dock := Dock.RIGHT
@export var title_text := "":
	set(value):
		title_text = value
		accessibility_name = value
		queue_redraw()
@export var english_tag := ""
@export var detail := ""
@export var mono_font: Font

var docked := false:
	set(value):
		docked = value
		queue_redraw()
var latched := false:
	set(value):
		latched = value
		queue_redraw()

func _ready() -> void:
	var empty := StyleBoxEmpty.new()
	for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
		add_theme_stylebox_override(state, empty)
	resized.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func socket_position(bounds: Vector2 = Vector2.ZERO) -> Vector2:
	if bounds == Vector2.ZERO:
		bounds = size
	match dock:
		Dock.LEFT:
			return Vector2(12.0, bounds.y * 0.5)
		Dock.TOP:
			return Vector2(bounds.x * 0.5, 12.0)
	return Vector2(bounds.x - 12.0, bounds.y * 0.5)

func _draw() -> void:
	if size.x < 32.0 or size.y < 24.0:
		return
	var hot := not Engine.is_editor_hint() and (is_hovered() or has_focus())
	var points := _cut_shape()
	var shadow := PackedVector2Array()
	for point in points:
		shadow.append(point + Vector2(4.0, 6.0))
	draw_colored_polygon(shadow, Ink.CRIMSON_DARK if latched else Ink.INK)
	var paper := Color("ffffff") if hot else Ink.PAPER_CARD
	draw_colored_polygon(points, Ink.CRIMSON if latched else paper)
	points.append(points[0])
	draw_polyline(points, Ink.CRIMSON_DARK if hot else Ink.INK, 2.3, true)

	var font := get_theme_default_font()
	var mono := mono_font if mono_font != null else font
	var foreground := Ink.PAPER_CARD if latched else Ink.INK
	var accent := Ink.PAPER_CARD if latched else Ink.CRIMSON
	var quiet := Ink.PAPER_CARD if latched else Ink.INK_SOFT
	var compact := detail.is_empty()
	var title_size := 23 if compact else 35
	var start := 43.0 if dock == Dock.LEFT else 35.0
	var title_y := size.y * 0.5 + 8.0 if compact else 54.0
	if dock == Dock.TOP:
		title_y += 6.0
	var title_w := font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	draw_string(font, Vector2(start, title_y), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, foreground)
	draw_string(mono, Vector2(start + title_w + 18.0, title_y - 3.0), english_tag, HORIZONTAL_ALIGNMENT_LEFT,
		-1, 13, accent)
	if not compact:
		var line_width := size.x - start - 46.0
		if font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= line_width:
			draw_string(font, Vector2(start + 1.0, 83.0), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, quiet)
		else:
			var note := TextParagraph.new()
			note.width = line_width
			note.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			note.add_string(detail, font, 16)
			note.draw(get_canvas_item(), Vector2(start + 1.0, 64.0), quiet)
	if hot:
		draw_line(Vector2(start - 17.0, title_y - 20.0), Vector2(start - 20.0, title_y + 5.0), accent, 3.0, true)

	var socket := socket_position()
	var border := Ink.PAPER_CARD if latched else (Ink.CRIMSON if docked else Ink.INK)
	Ink.draw_diamond(self, socket, 8.0, 8.0, border)
	Ink.draw_diamond(self, socket, 3.0, 3.0, Ink.CRIMSON_DARK if latched else Ink.PAPER_CARD)

func _cut_shape() -> PackedVector2Array:
	var w := size.x
	var h := size.y
	if dock == Dock.TOP:
		return PackedVector2Array([
			Vector2(9.0, 13.0), Vector2(w * 0.5, 0.0), Vector2(w - 9.0, 13.0),
			Vector2(w, h - 3.0), Vector2(0.0, h),
		])
	if dock == Dock.LEFT:
		return PackedVector2Array([
			Vector2(0.0, h * 0.5), Vector2(26.0, 2.0), Vector2(w, 0.0),
			Vector2(w - 9.0, h - 1.0), Vector2(25.0, h),
		])
	return PackedVector2Array([
		Vector2(16, 4), Vector2(w - 22, 0), Vector2(w, h * 0.5),
		Vector2(w - 32, h - 6), Vector2(0, h),
	])
