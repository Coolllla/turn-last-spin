@tool
extends Control
## 统一基础选项条控件（手裁折角纸条规范）：支持「生命/档位菱形点步进」与「成员/列表循环切换」两种交互模式

signal value_changed(new_value: int)
signal item_selected(item_id: int)

const Ink = preload("res://scripts/ui/editorial_ink.gd")

enum StripMode {
	STEP_PIPS, ## 整数区间 + 可点选的扑克菱形刻度（如初始生命 1..5）
	CYCLE_LIST ## 列表项左右循环切换（如目标代表选择）
}

@export var strip_mode: StripMode = StripMode.STEP_PIPS:
	set(v):
		strip_mode = v
		queue_redraw()
@export var title_text: String = "初始生命":
	set(v):
		title_text = v
		queue_redraw()
@export var english_tag: String = "INITIAL LIVES":
	set(v):
		english_tag = v
		queue_redraw()
@export var detail: String = "":
	set(v):
		detail = v
		queue_redraw()
@export var min_value: int = 1
@export var max_value: int = 5
@export var value: int = 1:
	set(v):
		var clamped: int = clampi(v, min_value, max_value)
		if value != clamped:
			value = clamped
			queue_redraw()
@export var editable: bool = true:
	set(v):
		if editable != v:
			editable = v
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if editable else Control.CURSOR_ARROW
			queue_redraw()
@export var empty_text: String = "暂无可选成员"
@export var mono_font: Font

var _items: Array[Dictionary] = []
var _selected_index: int = -1
var _hovered: bool = false
var _hover_zone: String = "" # "prev" / "next" / "pip_X" / ""

func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if editable else Control.CURSOR_ARROW
	resized.connect(queue_redraw)
	mouse_entered.connect(func() -> void:
		_hovered = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_hovered = false
		_hover_zone = ""
		queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func set_value_no_signal(v: int) -> void:
	value = clampi(v, min_value, max_value)
	queue_redraw()

func clear_items() -> void:
	_items.clear()
	_selected_index = -1
	queue_redraw()

func add_item(label: String, id: int) -> void:
	_items.append({"label": label, "id": id})
	if _selected_index < 0:
		_selected_index = 0
	queue_redraw()

func get_item_count() -> int:
	return _items.size()

func get_selected_id() -> int:
	if _selected_index >= 0 and _selected_index < _items.size():
		return int(_items[_selected_index]["id"])
	return -1

func select_by_id(id: int) -> void:
	for i in range(_items.size()):
		if int(_items[i]["id"]) == id:
			_selected_index = i
			queue_redraw()
			return
	if not _items.is_empty() and _selected_index < 0:
		_selected_index = 0
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not editable:
		return
	if event is InputEventMouseMotion:
		var z: String = _hit_zone(event.position)
		if z != _hover_zone:
			_hover_zone = z
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		grab_focus()
		var z: String = _hit_zone(event.position)
		if z == "prev":
			_step(-1)
		elif z == "next":
			_step(1)
		elif z.begins_with("pip_"):
			var target: int = int(z.get_slice("_", 1))
			if target != value:
				value = target
				value_changed.emit(value)
		elif strip_mode == StripMode.CYCLE_LIST and _items.size() > 1:
			_step(1)
		accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_LEFT:
			_step(-1)
			accept_event()
		elif event.keycode == KEY_RIGHT or event.keycode == KEY_SPACE:
			_step(1)
			accept_event()

func _step(delta: int) -> void:
	if strip_mode == StripMode.STEP_PIPS:
		var next_v: int = clampi(value + delta, min_value, max_value)
		if next_v != value:
			value = next_v
			value_changed.emit(value)
	else:
		if _items.is_empty():
			return
		var next_idx: int = posmod(_selected_index + delta, _items.size())
		if next_idx != _selected_index:
			_selected_index = next_idx
			queue_redraw()
			item_selected.emit(get_selected_id())

func _prev_rect() -> Rect2:
	var right_area_x: float = size.x - 210.0
	return Rect2(Vector2(right_area_x, size.y * 0.5 - 19.0), Vector2(34.0, 38.0))

func _next_rect() -> Rect2:
	return Rect2(Vector2(size.x - 56.0, size.y * 0.5 - 19.0), Vector2(34.0, 38.0))

func _pip_center(val: int) -> Vector2:
	var count: int = maxi(1, max_value - min_value + 1)
	var span_left: float = _prev_rect().end.x + 14.0
	var span_right: float = _next_rect().position.x - 14.0
	var idx: int = val - min_value
	var t: float = 0.5 if count == 1 else float(idx) / float(count - 1)
	return Vector2(lerpf(span_left, span_right, t), size.y * 0.5)

func _hit_zone(pos: Vector2) -> String:
	if _prev_rect().grow(3.0).has_point(pos):
		return "prev"
	if _next_rect().grow(3.0).has_point(pos):
		return "next"
	if strip_mode == StripMode.STEP_PIPS:
		for v in range(min_value, max_value + 1):
			if pos.distance_to(_pip_center(v)) <= 13.0:
				return "pip_%d" % v
	return ""

func _draw() -> void:
	if size.x < 180.0 or size.y < 48.0:
		return
	var font: Font = get_theme_default_font()
	if font == null:
		return
	var mono: Font = mono_font if mono_font != null else font

	var hot: bool = not Engine.is_editor_hint() and editable and (_hovered or has_focus())
	var w: float = size.x
	var h: float = size.y
	var points := PackedVector2Array([
		Vector2(10.0, 3.0), Vector2(w - 16.0, 0.0), Vector2(w, h * 0.5),
		Vector2(w - 18.0, h - 2.0), Vector2(0.0, h)
	])

	# 1. 硬墨投影 + 手裁纸条
	var shadow := PackedVector2Array()
	shadow.resize(points.size())
	for i in range(points.size()):
		shadow[i] = points[i] + Vector2(4.0, 6.0)
	draw_colored_polygon(shadow, Ink.INK if editable else Color(Ink.INK, 0.3))
	draw_colored_polygon(points, Color("ffffff") if hot else (Ink.PAPER_CARD if editable else Color(Ink.PAPER_TINT, 0.92)))
	var loop: PackedVector2Array = points.duplicate()
	loop.append(points[0])
	draw_polyline(loop, Ink.CRIMSON_DARK if hot else (Ink.INK if editable else Color(Ink.INK, 0.45)), 2.3, true)

	# 2. 左侧标题与说明
	var start_x: float = 28.0
	var compact: bool = detail.is_empty()
	var title_y: float = (h * 0.5 + 7.0) if compact else 35.0
	var title_w: float = font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	draw_string(font, Vector2(start_x, title_y), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Ink.INK)
	if not english_tag.is_empty():
		draw_string(mono, Vector2(start_x + title_w + 12.0, title_y - 1.0), english_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Ink.CRIMSON)
	if not compact:
		draw_string(font, Vector2(start_x + 1.0, 56.0), detail, HORIZONTAL_ALIGNMENT_LEFT, w - 256.0, 12, Ink.INK_SOFT)
	if hot:
		draw_line(Vector2(start_x - 13.0, title_y - 16.0), Vector2(start_x - 16.0, title_y + 4.0), Ink.CRIMSON, 2.8, true)

	# 3. 右侧控件区
	var prev_r: Rect2 = _prev_rect()
	var next_r: Rect2 = _next_rect()
	var can_prev: bool = editable and ((value > min_value) if strip_mode == StripMode.STEP_PIPS else (_items.size() > 1))
	var can_next: bool = editable and ((value < max_value) if strip_mode == StripMode.STEP_PIPS else (_items.size() > 1))

	if editable:
		_draw_arrow_box(prev_r, "‹", can_prev, _hover_zone == "prev", mono)
		_draw_arrow_box(next_r, "›", can_next, _hover_zone == "next", mono)

	if strip_mode == StripMode.STEP_PIPS:
		for v in range(min_value, max_value + 1):
			var pc: Vector2 = _pip_center(v)
			var filled: bool = v <= value
			var pip_hot: bool = editable and _hover_zone == ("pip_%d" % v)
			var rx: float = 7.0 if pip_hot else 6.0
			var ry: float = 9.5 if pip_hot else 8.2
			if filled:
				Ink.draw_diamond(self, pc, rx, ry, Ink.CRIMSON if editable else Color(Ink.CRIMSON, 0.6), true)
				Ink.draw_diamond(self, pc, rx, ry, Ink.INK, false, 1.3)
			else:
				Ink.draw_diamond(self, pc, rx, ry, Ink.INK if pip_hot else Color(Ink.INK, 0.35), false, 1.5)
	else:
		var mid_x: float = (prev_r.end.x + next_r.position.x) * 0.5
		var label_str: String = empty_text
		if _selected_index >= 0 and _selected_index < _items.size():
			label_str = str(_items[_selected_index]["label"])
		Ink.draw_centered_text(self, font, label_str, Vector2(mid_x, h * 0.5 - 2.0), 17,
			Ink.INK if not _items.is_empty() else Ink.INK_SOFT)
		if _items.size() > 1:
			Ink.draw_centered_text(self, mono, "%d / %d" % [_selected_index + 1, _items.size()],
				Vector2(mid_x, h * 0.5 + 15.0), 10, Ink.CRIMSON)

	# 4. 右尖嵌套菱形铆点
	var sock := Vector2(w - 13.0, h * 0.5)
	Ink.draw_diamond(self, sock, 6.5, 6.5, Ink.CRIMSON if hot else Ink.INK)
	Ink.draw_diamond(self, sock, 2.4, 2.4, Ink.PAPER_CARD)

func _draw_arrow_box(rect: Rect2, glyph: String, enabled: bool, is_hot: bool, mono: Font) -> void:
	var bg: Color = Ink.CRIMSON if (enabled and is_hot) else (Ink.INK if enabled else Color(Ink.PAPER_TINT, 0.8))
	var fg: Color = Ink.PAPER_CARD if enabled else Color(Ink.INK_SOFT, 0.45)
	var slant: float = 3.0
	var poly := PackedVector2Array([
		Vector2(rect.position.x + slant, rect.position.y),
		Vector2(rect.end.x, rect.position.y),
		Vector2(rect.end.x - slant, rect.end.y),
		Vector2(rect.position.x, rect.end.y)
	])
	draw_colored_polygon(poly, bg)
	Ink.draw_centered_text(self, mono, glyph, rect.get_center() + Vector2(0.0, -1.0), 22, fg)
