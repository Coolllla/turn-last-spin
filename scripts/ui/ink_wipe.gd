extends CanvasLayer
## 与 ModeMenu 同源的斜向墨带转场（黑墨 + 朱红 + 象牙白高光切幕），用于联机菜单/设置页/返回主菜单切镜

const Ink = preload("res://scripts/ui/editorial_ink.gd")

var _wipe: Control
var _tween: Tween
var _busy: bool = false
var _axis: Vector2 = Vector2(-0.885, 0.465)
var _progress: float = 0.0:
	set(value):
		_progress = value
		if is_instance_valid(_wipe):
			_wipe.queue_redraw()

func _ready() -> void:
	layer = 12
	_wipe = Control.new()
	_wipe.name = "WipeCanvas"
	_wipe.visible = false
	_wipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wipe.mouse_filter = Control.MOUSE_FILTER_STOP
	_wipe.draw.connect(_draw_wipe)
	add_child(_wipe)
	set_process_input(false)

func is_busy() -> bool:
	return _busy

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()

func play_cut(on_midpoint: Callable, direction: Vector2 = Vector2(-0.885, 0.465),
		cover_time: float = 0.15, reveal_time: float = 0.22) -> void:
	if _busy:
		return
	_busy = true
	_axis = direction.normalized() if direction.length_squared() > 0.001 else Vector2.LEFT
	_progress = 0.0
	_wipe.show()
	set_process_input(true)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_progress", 1.0, cover_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void:
		if on_midpoint.is_valid():
			on_midpoint.call())
	_tween.tween_interval(0.022)
	_tween.tween_property(self, "_progress", 2.0, reveal_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.finished.connect(_finish)

func play_cover_only(on_covered: Callable, direction: Vector2 = Vector2(0.885, -0.465),
		cover_time: float = 0.15) -> void:
	if _busy:
		return
	_busy = true
	_axis = direction.normalized() if direction.length_squared() > 0.001 else Vector2.RIGHT
	_progress = 0.0
	_wipe.show()
	set_process_input(true)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_progress", 1.0, cover_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void:
		if on_covered.is_valid():
			on_covered.call())

func play_reveal(direction: Vector2 = Vector2(-0.885, 0.465), reveal_time: float = 0.24) -> void:
	if _busy:
		return
	_busy = true
	_axis = direction.normalized() if direction.length_squared() > 0.001 else Vector2.LEFT
	_progress = 1.0
	_wipe.show()
	set_process_input(true)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(0.015)
	_tween.tween_property(self, "_progress", 2.0, reveal_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.finished.connect(_finish)

func _finish() -> void:
	_busy = false
	_progress = 0.0
	if is_instance_valid(_wipe):
		_wipe.hide()
	set_process_input(false)

func _draw_wipe() -> void:
	if _progress <= 0.0 or _progress >= 2.0:
		return
	var axis: Vector2 = _axis.abs()
	var span: float = _wipe.size.dot(axis)
	var across: float = _wipe.size.dot(Vector2(axis.y, axis.x))
	var lean: float = clampf(across * 0.24, 72.0, 260.0)
	var travel: float = span + lean + 168.0
	var edge: float = travel * (_progress - 0.5)
	var back: float = edge - travel
	_wipe.draw_set_transform(_wipe.size * 0.5, _axis.angle())
	_draw_ink_band(back, edge, across, lean, Ink.INK)
	_draw_ink_band(edge - 12.0, edge + 48.0, across, lean, Ink.CRIMSON)
	_draw_ink_band(edge + 52.0, edge + 66.0, across, lean, Ink.PAPER_CARD)
	_draw_ink_band(back + 11.0, back + 34.0, across, lean, Ink.CRIMSON)
	_draw_ink_band(back + 39.0, back + 45.0, across, lean, Ink.PAPER_CARD)
	_wipe.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_ink_band(left: float, right: float, cross_span: float, lean: float, color: Color) -> void:
	var height: float = cross_span + 8.0
	var top: float = -height * 0.5
	_wipe.draw_colored_polygon(PackedVector2Array([
		Vector2(left + lean * 0.5, top),
		Vector2(right + lean * 0.5, top),
		Vector2(right + lean * 0.2 - 4.0, top + height * 0.3),
		Vector2(right - lean * 0.18 + 3.0, top + height * 0.68),
		Vector2(right - lean * 0.5, top + height),
		Vector2(left - lean * 0.5, top + height),
		Vector2(left - lean * 0.18 + 3.0, top + height * 0.68),
		Vector2(left + lean * 0.2 - 4.0, top + height * 0.3),
	]), color)
