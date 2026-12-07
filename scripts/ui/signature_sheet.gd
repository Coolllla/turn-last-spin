@tool
extends Control

const Ink = preload("res://scripts/ui/editorial_ink.gd")
const FOLD := 18.0

@onready var _signature: LineEdit = $NicknameInput

func _ready() -> void:
	resized.connect(queue_redraw)
	_signature.item_rect_changed.connect(queue_redraw)
	_signature.focus_entered.connect(queue_redraw)
	_signature.focus_exited.connect(queue_redraw)

func _draw() -> void:
	var corner := Vector2(size.x - FOLD, 0)
	var fold_end := Vector2(size.x, FOLD)
	var edge := PackedVector2Array([
		Vector2.ZERO, corner, fold_end, size, Vector2(0, size.y),
	])
	var shadow := Transform2D(0, Vector2(5, 6)) * edge
	draw_colored_polygon(shadow, Ink.INK)
	draw_colored_polygon(edge, Ink.PAPER_CARD)
	var fold := PackedVector2Array([corner, corner + Vector2(0, FOLD), fold_end])
	draw_colored_polygon(fold, Ink.PAPER_TINT)
	draw_polyline(fold, Ink.RULE, 1.2, true)
	edge.append(Vector2.ZERO)
	draw_polyline(edge, Ink.INK, 1.6, true)

	draw_line(Vector2(17, 48), Vector2(size.x - 18, 48), Ink.RULE, 1.0, true)
	draw_line(Vector2(38, 48), Vector2(38, size.y - 14), Color(Ink.CRIMSON, 0.32), 1.0, true)
	Ink.draw_pen_line(self, Vector2(19, 89), Vector2(29, 99), Ink.CRIMSON, 1.5, 4, 0.34, 0.4)
	Ink.draw_pen_line(self, Vector2(29, 88), Vector2(19, 100), Ink.CRIMSON, 1.5, 9, 0.34, 0.4)
	var field := _signature.get_rect()
	var focused := _signature.has_focus()
	draw_line(Vector2(field.position.x, field.end.y), field.end,
		Ink.CRIMSON if focused else Ink.RULE, 1.9 if focused else 1.2, true)
