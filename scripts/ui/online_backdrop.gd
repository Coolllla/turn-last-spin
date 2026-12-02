@tool
extends Control
## 联机菜单满幅插画背景（online_shaped.png）：贴底铺满、保持人物与右侧黑斜块比例，连线时从电话话筒泛出朱红电波

const Ink = preload("res://scripts/ui/editorial_ink.gd")
const DEFAULT_ART_PATH := "res://assets/ui/online_shaped.png"

@export var illustration: Texture2D
@export var active_pulse: bool = false:
	set(v):
		active_pulse = v
		queue_redraw()

var _pulse_time: float = 0.0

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
	var draw_pos := Vector2(0.0, size.y - draw_size.y)
	var dst := Rect2(draw_pos, draw_size)
	draw_texture_rect(illustration, dst, false)

	# 正在连接/重连时，在复古立式电话话筒口向外扩散朱红电报波纹
	if active_pulse:
		var mic := draw_pos + Vector2(draw_size.x * 0.462, draw_size.y * 0.568)
		for i in range(3):
			var phase: float = fmod(_pulse_time + float(i) * 0.333, 1.0)
			var radius: float = lerpf(10.0, 56.0, phase)
			var alpha: float = (1.0 - phase) * 0.85
			draw_arc(mic, radius, deg_to_rad(-155.0), deg_to_rad(-65.0), 18, Color(Ink.CRIMSON, alpha), 2.0, true)
			draw_arc(mic, radius * 0.72, deg_to_rad(-25.0), deg_to_rad(55.0), 14, Color(Ink.PAPER_CARD, alpha * 0.65), 1.6, true)
