@tool
extends Control
## 联机菜单满幅插画背景（online_shaped.png）：贴底铺满、连线时话筒泛出朱红电波，切阶段时沿黑块斜边闪过朱红墨痕

const Ink = preload("res://scripts/ui/editorial_ink.gd")
const DEFAULT_ART_PATH := "res://assets/ui/online_shaped.png"

@export var illustration: Texture2D
@export var active_pulse: bool = false:
	set(v):
		active_pulse = v
		queue_redraw()

var slide_offset: Vector2 = Vector2.ZERO:
	set(v):
		slide_offset = v
		queue_redraw()
var slash_progress: float = 0.0:
	set(v):
		slash_progress = v
		queue_redraw()

var _pulse_time: float = 0.0
var _enter_tween: Tween
var _slash_tween: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_illustration()
	resized.connect(queue_redraw)

func _ensure_illustration() -> void:
	if illustration != null:
		return
	if ResourceLoader.exists(DEFAULT_ART_PATH):
		illustration = load(DEFAULT_ART_PATH)
	if illustration == null:
		var abs_path := ProjectSettings.globalize_path(DEFAULT_ART_PATH)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				illustration = ImageTexture.create_from_image(img)

func play_enter() -> void:
	if _enter_tween != null and _enter_tween.is_valid():
		_enter_tween.kill()
	slide_offset = Vector2(-18.0, 22.0)
	_enter_tween = create_tween()
	_enter_tween.tween_property(self, "slide_offset", Vector2.ZERO, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	play_slash()

func play_slash() -> void:
	if _slash_tween != null and _slash_tween.is_valid():
		_slash_tween.kill()
	slash_progress = 0.001
	_slash_tween = create_tween()
	_slash_tween.tween_property(self, "slash_progress", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slash_tween.tween_callback(func() -> void: slash_progress = 0.0)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if active_pulse:
		_pulse_time += delta * 1.6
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
	var draw_pos := Vector2(0.0, size.y - draw_size.y) + slide_offset
	var dst := Rect2(draw_pos, draw_size)
	draw_texture_rect(illustration, dst, false)

	# 进场/切阶段时，沿右侧黑块的 -27.7° 斜边快速扫过一道朱红 + 象牙白报刊切线
	if slash_progress > 0.0 and slash_progress < 1.0:
		_draw_edge_slash(draw_pos, draw_size, slash_progress)

	# 正在连接/重连时，在复古立式电话话筒口向外扩散朱红电报波纹
	if active_pulse:
		var mic := draw_pos + Vector2(draw_size.x * 0.462, draw_size.y * 0.568)
		for i in range(3):
			var phase: float = fmod(_pulse_time + float(i) * 0.333, 1.0)
			var radius: float = lerpf(10.0, 56.0, phase)
			var alpha: float = (1.0 - phase) * 0.85
			draw_arc(mic, radius, deg_to_rad(-155.0), deg_to_rad(-65.0), 18, Color(Ink.CRIMSON, alpha), 2.0, true)
			draw_arc(mic, radius * 0.72, deg_to_rad(-25.0), deg_to_rad(55.0), 14, Color(Ink.PAPER_CARD, alpha * 0.65), 1.6, true)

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
