@tool
extends Control

signal dialed(action: StringName)

const Ink = preload("res://scripts/ui/editorial_ink.gd")
const HOLE_COUNT := 10
const FIRST_HOLE := -PI * 0.40
const ACTION_NAMES := {
	&"connect": "连接服务器",
	&"create": "创建新房间",
	&"join": "凭暗码入席",
	&"disconnect": "断开专服",
	&"ready": "准备或取消准备",
	&"start": "开始对局",
	&"settings": "房间设置",
}

@export var illustration: Texture2D
var active_pulse := false
var handoff_blend := 1.0:
	set(value):
		handoff_blend = value
		_sync_buttons()
		queue_redraw()

var _slash := 0.0:
	set(value):
		_slash = value
		queue_redraw()
var _rotation := 0.0:
	set(value):
		_rotation = value
		_layout_buttons()
		queue_redraw()
var _pulse_time := 0.0
var _actions: Array[StringName] = []
var _buttons: Array[Button] = []
var _dial_tween: Tween
var _slash_tween: Tween
var _dialing := false
var _active_slot := -1
var _preview_action: StringName = &""

func _ready() -> void:
	resized.connect(_refresh_layout)
	if Engine.is_editor_hint():
		return
	for i in range(3):
		var button := Button.new()
		button.name = "DialKey%d" % (i + 1)
		button.text = "%02d" % (i + 1)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Ink.CRIMSON if state in [&"hover", &"pressed"] else Ink.PAPER_CARD
			style.border_color = Ink.CRIMSON if state == &"focus" else Ink.INK
			style.set_border_width_all(3 if state == &"focus" else 2)
			style.set_corner_radius_all(48)
			style.draw_center = state != &"focus"
			button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color", Ink.INK)
		button.add_theme_color_override("font_focus_color", Ink.INK)
		button.add_theme_color_override("font_disabled_color", Ink.INK_SOFT)
		button.pressed.connect(_dial_slot.bind(i))
		add_child(button)
		_buttons.append(button)
	_refresh_layout()
	_sync_buttons()

func set_dial_actions(actions: Array[StringName]) -> void:
	if actions == _actions:
		return
	_actions = actions
	_sync_buttons()
	queue_redraw()

func dial(action: StringName) -> void:
	var slot := _actions.find(action)
	if slot >= 0:
		_dial_slot(slot)

func preview(action: StringName, active: bool) -> void:
	if active:
		_preview_action = action
	elif _preview_action == action:
		_preview_action = &""
	queue_redraw()

func _dial_slot(slot: int) -> void:
	if _dialing or handoff_blend < 1.0 or not is_visible_in_tree() or slot >= _actions.size():
		return
	var action := _actions[slot]
	if action == &"":
		return
	_dialing = true
	_active_slot = slot
	_sync_buttons()
	var stop := deg_to_rad(78.0) - _hole_angle(slot)
	_dial_tween = create_tween()
	_dial_tween.tween_property(self, "_rotation", stop, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_dial_tween.tween_callback(func() -> void:
		if is_visible_in_tree() and action in _actions:
			dialed.emit(action))
	_dial_tween.tween_property(self, "_rotation", 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_dial_tween.finished.connect(func() -> void:
		_dialing = false
		_active_slot = -1
		_sync_buttons()
		queue_redraw())

func _sync_buttons() -> void:
	for i in range(_buttons.size()):
		var action := _actions[i] if i < _actions.size() else &""
		var button := _buttons[i]
		button.visible = action != &"" and handoff_blend > 0.99
		button.disabled = _dialing or handoff_blend < 1.0
		button.accessibility_name = ACTION_NAMES.get(action, "")
		button.tooltip_text = button.accessibility_name
		button.modulate = Color(1.0, 0.69, 0.72) if _active_slot == i else Color.WHITE

func _refresh_layout() -> void:
	_layout_buttons()
	queue_redraw()

func _layout_buttons() -> void:
	var radius := dial_radius()
	for i in range(_buttons.size()):
		var button := _buttons[i]
		button.size = Vector2.ONE * (radius * 0.28)
		button.position = dial_center() + Vector2.from_angle(_hole_angle(i) + _rotation) * radius * 0.72 - button.size * 0.5
		button.add_theme_font_size_override("font_size", maxi(10, roundi(radius * 0.12)))

func _hole_angle(slot: int) -> float:
	return FIRST_HOLE + TAU * float(slot) / HOLE_COUNT

func dial_radius() -> float:
	return minf(size.x * 0.10, size.y * 0.177)

func dial_center() -> Vector2:
	var radius := dial_radius()
	return size - Vector2(radius + size.x * 0.028, radius + size.y * 0.038)

func play_enter() -> void:
	play_slash()

func play_slash() -> void:
	if _slash_tween != null:
		_slash_tween.kill()
	_slash_tween = create_tween()
	_slash_tween.tween_property(self, "_slash", 1.0, 0.34).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree():
		return
	if active_pulse:
		_pulse_time = fposmod(_pulse_time + delta * 1.6, 1.0)
		queue_redraw()
	elif _pulse_time != 0.0:
		_pulse_time = 0.0
		queue_redraw()

func _draw() -> void:
	if illustration == null or size.x < 60.0 or size.y < 60.0:
		return
	var tex_size: Vector2 = illustration.get_size()
	if tex_size.x <= 1.0 or tex_size.y <= 1.0:
		return

	# 按宽度等比缩放并贴紧屏幕底边（更宽的屏幕则贴高覆盖），确保人物与电话紧贴下边缘且右侧黑斜块无缝铺满右下角
	var scale_factor: float = maxf(size.x / tex_size.x, size.y / tex_size.y) if (size.x / size.y > tex_size.x / tex_size.y) else (size.x / tex_size.x)
	var draw_size: Vector2 = tex_size * scale_factor
	var draw_pos := Vector2(0.0, size.y - draw_size.y)
	var dst := Rect2(draw_pos, draw_size)
	draw_texture_rect(illustration, dst, false)

	# 进场/切阶段时，沿右侧黑块的 -27.7° 斜边快速扫过一道朱红 + 象牙白报刊切线
	if _slash > 0.0 and _slash < 1.0:
		_draw_edge_slash(draw_pos, draw_size, _slash)

	# 正在连接/重连时，在复古立式电话话筒口向外扩散朱红电报波纹
	if active_pulse:
		var mic := draw_pos + Vector2(draw_size.x * 0.462, draw_size.y * 0.568)
		for i in range(3):
			var phase: float = fmod(_pulse_time + float(i) * 0.333, 1.0)
			var radius: float = lerpf(10.0, 56.0, phase)
			var alpha: float = (1.0 - phase) * 0.85
			draw_arc(mic, radius, deg_to_rad(-155.0), deg_to_rad(-65.0), 18, Color(Ink.CRIMSON, alpha), 2.0, true)
			draw_arc(mic, radius * 0.72, deg_to_rad(-25.0), deg_to_rad(55.0), 14, Color(Ink.PAPER_CARD, alpha * 0.65), 1.6, true)
	draw_rotary(self, dial_center(), dial_radius(), handoff_blend)

func draw_rotary(canvas: CanvasItem, center: Vector2, radius: float, opacity: float = 1.0) -> void:
	if opacity <= 0.0:
		return
	var fill := Color(Ink.PAPER_CARD, opacity)
	var black := Color(Ink.INK, opacity)
	var red := Color(Ink.CRIMSON, opacity)
	canvas.draw_circle(center + Vector2(5.0, 7.0), radius + 2.0, Color(Ink.CRIMSON_DARK, opacity), true, -1.0, true)
	canvas.draw_arc(center, radius * 1.01, -2.83, 0.22, 64, red, 2.0, true)
	canvas.draw_circle(center, radius, black, true, -1.0, true)
	canvas.draw_circle(center, radius * 0.94, fill, true, -1.0, true)
	canvas.draw_circle(center, radius * 0.89, Color("e2d8c6", opacity), true, -1.0, true)
	canvas.draw_arc(center, radius * 0.89, 0.0, TAU, 72, black, 1.4, true)
	for i in range(48):
		var ray := Vector2.from_angle(TAU * float(i) / 48.0)
		canvas.draw_line(center + ray * radius * 0.90, center + ray * radius * 0.927, black,
			1.4 if i % 4 == 0 else 0.8, true)
	for i in range(HOLE_COUNT):
		var hole := center + Vector2.from_angle(_hole_angle(i) + _rotation) * radius * 0.72
		canvas.draw_circle(hole, radius * 0.139, black, true, -1.0, true)
		canvas.draw_arc(hole, radius * 0.109, 0.05, PI, 15, Color(Ink.PAPER_CARD, opacity * 0.35), 1.4, true)
		if i == _active_slot or (not _dialing and _preview_action != &"" and i == _actions.find(_preview_action)):
			canvas.draw_circle(hole, radius * 0.168, red, false, 2.5, true)
	canvas.draw_circle(center, radius * 0.44, black, true, -1.0, true)
	canvas.draw_circle(center, radius * 0.415, fill, true, -1.0, true)
	var font := get_theme_default_font()
	var caption := "接线中" if active_pulse else "专线拨号"
	Ink.draw_centered_text(canvas, font, caption, center + Vector2(0, radius * 0.025), maxi(12, roundi(radius * 0.135)), black)
	Ink.draw_diamond(canvas, center - Vector2(0, radius * 0.20), radius * 0.038, radius * 0.055, red)
	if active_pulse:
		canvas.draw_arc(center, radius * (1.0 + _pulse_time * 0.23), -1.38, 0.75, 34,
			Color(Ink.CRIMSON, (1.0 - _pulse_time) * opacity), 2.5, true)

func _draw_edge_slash(origin: Vector2, extent: Vector2, t: float) -> void:
	# 黑块斜边端点：(0.48w, 0.54h) -> (1.02w, 0.105h)
	var p_start: Vector2 = origin + Vector2(extent.x * 0.47, extent.y * 0.545)
	var p_end: Vector2 = origin + Vector2(extent.x * 1.03, extent.y * 0.095)
	var head_t: float = smoothstep(0.0, 0.72, t)
	var tail_t: float = smoothstep(0.24, 1.0, t)
	if head_t <= tail_t:
		return
	var a: Vector2 = p_start.lerp(p_end, tail_t)
	var b: Vector2 = p_start.lerp(p_end, head_t)
	var dir: Vector2 = (p_end - p_start).normalized()
	var nrm: Vector2 = dir.orthogonal()
	var fade: float = sin(t * PI)
	if a.distance_squared_to(b) < 1.0 or fade < 0.05:
		return

	# 凌厉的朱红斜带
	var w_head: float = 11.0 * fade
	var w_tail: float = 2.0 * fade
	var band := PackedVector2Array([
		a - nrm * w_tail,
		b - nrm * w_head,
		b + nrm * (w_head * 0.35),
		a + nrm * (w_tail * 0.35)
	])
	draw_colored_polygon(band, Color(Ink.CRIMSON, 0.92 * fade))
	# 紧贴朱红带上缘的细象牙白高光线
	draw_line(a - nrm * (w_tail + 4.0), b - nrm * (w_head + 5.0), Color(Ink.PAPER_CARD, 0.82 * fade), 2.0, true)
