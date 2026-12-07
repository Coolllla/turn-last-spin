@tool
extends Control

const Ink = preload("res://scripts/ui/editorial_ink.gd")
const RIM := 463.0
const STATION_RADIUS := 385.0
const TITLE_HUB := Vector2(0.75, 0.54)
const CENTER_HUB := Vector2(0.5, 0.54)
const CENTER_SCALE := 0.70
const REST_ANGLE := -2.04
const REST_LENGTH := 380.0
const FACE_PAPER := Color("ece6d7")
const TRANSITION_SPIN_TIME := 0.40

@export var table_illustration: Texture2D

var show_ink_field := true

var visible_bounds := Rect2():
	set(value):
		visible_bounds = value
		queue_redraw()

var layout_mix := 0.0:
	set(value):
		layout_mix = value
		queue_redraw()
var _sockets := PackedVector2Array()
var _hit_socket := Vector2.ZERO
var _motion: Tween
var _direction := 1.0
var _turning := false
var _idle_clock := 0.0
var _idle_sway := 0.0
var _rest_needle := Vector2(REST_ANGLE, REST_LENGTH)
var _sweep := 0.0:
	set(value):
		_sweep = value
		queue_redraw()
var _needle := Vector2(REST_ANGLE, REST_LENGTH):
	set(value):
		_needle = value
		queue_redraw()
var _trail := 0.0:
	set(value):
		_trail = value
		queue_redraw()
var _impact := 0.0:
	set(value):
		_impact = value
		queue_redraw()

func _ready() -> void:
	resized.connect(queue_redraw)

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _turning or not is_visible_in_tree():
		return
	_idle_clock += delta
	_idle_sway = sin(_idle_clock * 2.8) * 0.008 * smoothstep(0.0, 0.55, _idle_clock)
	queue_redraw()

func set_sockets(sockets: PackedVector2Array) -> void:
	_sockets = sockets
	queue_redraw()

func strike(socket: Vector2) -> Tween:
	_turning = true
	_needle.x += _idle_sway
	_idle_sway = 0.0
	_hit_socket = socket
	var offset := socket - hub_position()
	var target := Vector2(_needle.x + angle_difference(_needle.x, offset.angle()), (offset.length() - 5.0) / face_scale())
	var travel := target.x - _needle.x
	_direction = -1.0 if travel < 0.0 else 1.0
	var turn_time := lerpf(0.20, 0.31, clampf(absf(travel) / 1.5, 0.0, 1.0))

	_start_motion()
	_trail = 0.0
	_impact = 0.0
	_motion.tween_property(self, "_needle", target, turn_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_motion.parallel().tween_property(self, "_sweep", 1.0, turn_time * 0.76).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.parallel().tween_property(self, "_trail", minf(1.0, absf(travel) * 2.8), turn_time * 0.45).set_delay(turn_time * 0.22)
	_motion.tween_property(self, "_impact", 1.0, 0.038)
	_motion.parallel().tween_property(self, "_trail", 0.09, 0.075)
	return _motion

func spin_for_transition(refresh_overlay: Callable) -> Tween:
	_turning = true
	_needle.x += _idle_sway
	_idle_sway = 0.0
	var start := _needle.x
	var travel := TAU * _direction
	_hit_socket = Vector2.ZERO
	_start_motion()
	_motion.tween_method(func(progress: float) -> void:
		_needle.x = start + travel * progress
		_trail = 0.92 * sin(PI * progress)
		_impact = 1.0 - progress
		_sweep = 1.0 - 0.72 * progress
		refresh_overlay.call(), 0.0, 1.0, TRANSITION_SPIN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	return _motion

func pointer_angle() -> float:
	return _needle.x + _idle_sway

func set_rest_socket(socket: Vector2) -> void:
	var offset := socket - hub_position()
	_rest_needle = Vector2(offset.angle(), (offset.length() - 5.0) / face_scale())
	return_home()

func settle_impact() -> void:
	_start_motion()
	_motion.tween_property(self, "_impact", 0.0, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.parallel().tween_property(self, "_trail", 0.0, 0.15)
	_motion.parallel().tween_property(self, "_sweep", 0.0, 0.39).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func return_home() -> void:
	_hit_socket = Vector2.ZERO
	if not is_visible_in_tree():
		if _motion != null:
			_motion.kill()
		_impact = 0.0
		_trail = 0.0
		_sweep = 0.0
		_finish_return()
		return

	var nearest_rest := _needle.x + angle_difference(_needle.x, _rest_needle.x)
	settle_impact()
	_motion.parallel().tween_property(self, "_needle", Vector2(nearest_rest, _rest_needle.y), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion.parallel().tween_callback(_finish_return).set_delay(0.24)

func _finish_return() -> void:
	_needle = _rest_needle
	resume_idle()

func resume_idle() -> void:
	_idle_clock = 0.0
	_turning = false

func _start_motion() -> void:
	if _motion != null:
		_motion.kill()
	_motion = create_tween()

func hub_position() -> Vector2:
	return size * TITLE_HUB.lerp(CENTER_HUB, layout_mix)

func face_scale() -> float:
	return lerpf(1.0, CENTER_SCALE, layout_mix)

func face_pose() -> Transform2D:
	return Transform2D(0.0, Vector2.ONE * face_scale(), 0.0, hub_position())

func _draw() -> void:
	if show_ink_field:
		_draw_ink_field()
	draw_face(self, face_pose())

func draw_face(canvas: CanvasItem, pose: Transform2D, angle: float = INF) -> void:
	_draw_rim(canvas, pose)
	canvas.draw_set_transform_matrix(pose)
	_draw_hit(canvas)
	_draw_needle(canvas, pointer_angle() if is_inf(angle) else angle)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_ink_field() -> void:
	var push := 96.0 * _sweep
	var bounds := visible_bounds if visible_bounds.has_area() else Rect2(Vector2.ZERO, size)
	if not bounds.has_area() or size.y <= 0.0:
		return
	var left := bounds.position.x
	var right := bounds.end.x
	var top := bounds.position.y
	var bottom := bounds.end.y
	var top_ratio := top / size.y
	var bottom_ratio := bottom / size.y
	var red_diagonal := (820.0 - 318.0) / (1280.0 - 636.0)
	var red_left_top := lerpf(848.0, 544.0, top_ratio) - push
	var red_left_bottom := lerpf(848.0, 544.0, bottom_ratio) - push
	var red_right_top := clampf(1280.0 - (top - 318.0) / red_diagonal, red_left_top + 4.0, right)
	var red_right_bottom := clampf(1280.0 - (bottom - 318.0) / red_diagonal, red_left_bottom + 4.0, right)
	var red_corner_y := 318.0 - (right - 1280.0) * red_diagonal
	draw_colored_polygon(PackedVector2Array([
		Vector2(lerpf(729.0, 494.0, top_ratio) - push, top), Vector2(right, top),
		Vector2(right, bottom), Vector2(lerpf(729.0, 494.0, bottom_ratio) - push, bottom),
	]), Color(Ink.INK, 1.0 - layout_mix))
	var red_band := PackedVector2Array([Vector2(red_left_top, top), Vector2(red_right_top, top)])
	if red_corner_y > top and red_corner_y < bottom:
		red_band.append(Vector2(right, red_corner_y))
	red_band.append(Vector2(red_right_bottom, bottom))
	red_band.append(Vector2(red_left_bottom, bottom))
	draw_colored_polygon(red_band, Color(Ink.CRIMSON, 1.0 - layout_mix))
	draw_colored_polygon(PackedVector2Array([
		Vector2(left, lerpf(325.0, 334.0, layout_mix) - push * 0.55),
		Vector2(750, 211 + push).lerp(Vector2(right, 422 - push * 0.35), layout_mix),
		Vector2(705, 608 + push).lerp(Vector2(right, 620 - push * 0.35), layout_mix),
		Vector2(left, lerpf(668.0, 530.0, layout_mix) - push * 0.45),
	]), Ink.INK)
	draw_colored_polygon(PackedVector2Array([
		Vector2(left, lerpf(674.0, 536.0, layout_mix) - push * 0.45),
		Vector2(723, 609 + push).lerp(Vector2(right, 626 - push * 0.35), layout_mix),
		Vector2(693, 631 + push).lerp(Vector2(right, 645 - push * 0.35), layout_mix),
		Vector2(left, lerpf(687.0, 549.0, layout_mix) - push * 0.45),
	]), Ink.CRIMSON)
	for i in range(25):
		var start := Vector2(18.0 + i * 20.0, lerpf(653.0 - i * 1.72, 516.0 + i * 1.38, layout_mix) - push * 0.42)
		draw_line(start, start + Vector2(24.0, -23.0), Color(Ink.PAPER_CARD, 0.24), 1.6, true)
	if _sweep > 0.01:
		var drag := Vector2(192.0, -105.0 * _direction) * _sweep
		draw_colored_polygon(PackedVector2Array([
			Vector2(-80, 523) + drag, Vector2(567, 388) + drag,
			Vector2(347, 462) + drag, Vector2(-80, 561) + drag,
		]), Color(Ink.CRIMSON, _sweep))
		draw_line(Vector2(0, 565) + drag, Vector2(453, 451) + drag, Color(Ink.PAPER_CARD, 0.64 * _sweep), 2.0, true)

func _draw_rim(canvas: CanvasItem, pose: Transform2D) -> void:
	var punch := 1.0 + 0.017 * _impact
	var rim_pose := pose * Transform2D(0.0, Vector2(punch, 1.0 / punch), 0.0, Vector2.ZERO)
	canvas.draw_set_transform_matrix(rim_pose)
	canvas.draw_circle(Vector2(13, 15), RIM + 13, Ink.CRIMSON_DARK, true, -1.0, true)
	canvas.draw_circle(Vector2.ZERO, RIM + 9, Ink.INK, true, -1.0, true)
	canvas.draw_circle(Vector2.ZERO, RIM - 5, FACE_PAPER, true, -1.0, true)
	canvas.draw_arc(Vector2.ZERO, 421.0, 0.0, TAU, 144, Ink.RULE, 1.6, true)
	canvas.draw_arc(Vector2.ZERO, STATION_RADIUS, 0.0, TAU, 144, Ink.RULE, 39.0, true)
	canvas.draw_arc(Vector2.ZERO, STATION_RADIUS, 0.0, TAU, 144, Ink.PAPER_TINT, 34.0, true)
	for i in range(56):
		var a := TAU * float(i) / 56.0 + _direction * 0.28 * _sweep
		var ray := Vector2.from_angle(a)
		var inner := RIM - (30.0 if i % 7 == 0 else 21.0)
		canvas.draw_line(ray * inner, ray * (RIM - 9.0), Ink.INK, 1.5, true)
	_draw_table(canvas)
	if _sweep > 0.01:
		_draw_sweep(canvas)
	var hub := hub_position()
	for socket in _sockets:
		var angle := (socket - hub).angle()
		var active := socket == _hit_socket
		var ink := Ink.CRIMSON if active else Ink.INK
		canvas.draw_arc(Vector2.ZERO, STATION_RADIUS, angle - 0.117, angle + 0.117, 18, ink, 38.0, true)
		canvas.draw_arc(Vector2.ZERO, STATION_RADIUS - 26.0, angle - 0.115, angle + 0.115, 18, ink, 2.4, true)

func _draw_table(canvas: CanvasItem) -> void:
	canvas.draw_circle(Vector2.ZERO, 210.0, Ink.PAPER_CARD, true, -1.0, true)
	if table_illustration != null:
		var extent := Vector2(616.0, 616.0)
		canvas.draw_texture_rect(table_illustration, Rect2(-extent * 0.5, extent), false)

func _draw_sweep(canvas: CanvasItem) -> void:
	var end := _needle.x
	var start := end - _direction * (0.22 + 0.80 * _sweep)
	canvas.draw_arc(Vector2.ZERO, STATION_RADIUS - 45.0, start, end, 45, Color(Ink.CRIMSON, 0.76 * _sweep), 39.0, true)
	canvas.draw_arc(Vector2.ZERO, STATION_RADIUS + 32.0, start, end, 45, Color(Ink.CRIMSON_DARK, 0.77 * _sweep), 9.0, true)
	canvas.draw_arc(Vector2.ZERO, 206.0 + _impact * 30.0, start, end, 45, Color(Ink.CRIMSON, 0.62 * _sweep), 3.0, true)

func _draw_hit(canvas: CanvasItem) -> void:
	if _impact <= 0.0 or _hit_socket == Vector2.ZERO:
		return
	var hit := (_hit_socket - hub_position()) / face_scale()
	var axis := hit.normalized()
	var side_axis := axis.orthogonal()
	var reach := 16.0 + (1.0 - _impact) * 14.0
	for side: float in [-1.0, 1.0]:
		var start := hit + side_axis * 13.0 * side
		var end := start + side_axis * reach * side - axis * 13.0
		canvas.draw_colored_polygon(PackedVector2Array([start, end, start + axis * 5.0]), Color(Ink.CRIMSON, _impact))
		canvas.draw_line(start - axis * 3.0, end - axis * 6.0, Color(Ink.PAPER_CARD, _impact), 1.8, true)

func _draw_needle(canvas: CanvasItem, angle: float) -> void:
	var length := _needle.y
	var direction := Vector2.from_angle(angle)
	var across := direction.orthogonal()
	if _trail > 0.12:
		for i in range(3):
			var behind := _direction * float(i + 1) * 0.21
			var radius := length * (0.94 - float(i) * 0.095)
			var end := angle - behind
			var start := end - _direction * (0.59 - float(i) * 0.08) * _trail
			canvas.draw_arc(Vector2.ZERO, radius, start, end, 20, Color(Ink.CRIMSON, _trail * (0.72 - i * 0.14)), 5.5 - i * 1.25, true)

	var tip := direction * length
	var shoulder := direction * (length * 0.44)
	var tail := -direction * 82.0
	var shoulder_edge := shoulder - across * 20.0
	var needle := PackedVector2Array([tail, shoulder_edge, tip, shoulder + across * 20.0])
	var shadow := Vector2(7, 11)
	canvas.draw_colored_polygon(PackedVector2Array([tail + shadow, shoulder_edge + shadow,
		tip + shadow, shoulder + across * 20.0 + shadow]), Color(Ink.INK, 0.40))
	canvas.draw_colored_polygon(needle, Ink.CRIMSON)
	canvas.draw_colored_polygon(PackedVector2Array([tail, shoulder + across * 20.0, tip]), Ink.CRIMSON_DARK)
	needle.append(tail)
	canvas.draw_polyline(needle, Ink.INK, 2.3, true)
	canvas.draw_line(direction * 29.0 - across * 4.0, shoulder - across * 9.0, Color(Ink.PAPER_CARD, 0.66), 2.0, true)
	canvas.draw_circle(Vector2.ZERO, 28.0, Ink.INK, true, -1.0, true)
	canvas.draw_circle(Vector2.ZERO, 20.0, Ink.PAPER_CARD, true, -1.0, true)
	Ink.draw_diamond(canvas, Vector2.ZERO, 8.0, 10.0, Ink.CRIMSON)
