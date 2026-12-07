extends Control
## 启动 Logo 淡入动画遮罩：纯白无缝衔接系统启动画面，淡入展示 Logo 后柔和过渡至主菜单

signal finished

const SPLASH_TEX: Texture2D = preload("res://assets/ui/splash_logo.png")

var _bg: ColorRect
var _logo: TextureRect
var _tween: Tween
var _closing: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100

	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color.WHITE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_logo = TextureRect.new()
	_logo.texture = SPLASH_TEX
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.modulate.a = 0.0
	add_child(_logo)

	resized.connect(_layout_logo)
	_layout_logo()
	_play_intro()

func _layout_logo() -> void:
	if _logo == null:
		return
	var max_w := size.x * 0.68
	var max_h := size.y * 0.56
	var aspect := 3356.0 / 1336.0
	if SPLASH_TEX != null and SPLASH_TEX.get_height() > 0:
		aspect = float(SPLASH_TEX.get_width()) / float(SPLASH_TEX.get_height())
	var w := minf(max_w, max_h * aspect)
	var h := w / aspect
	_logo.size = Vector2(w, h)
	_logo.position = (size - _logo.size) * 0.5
	_logo.pivot_offset = _logo.size * 0.5

func _play_intro() -> void:
	_logo.scale = Vector2(0.96, 0.96)
	_logo.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_interval(0.25)
	_tween.tween_property(_logo, "modulate:a", 1.0, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_logo, "scale", Vector2.ONE, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(1.35)
	_tween.tween_property(_logo, "modulate:a", 0.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_begin_fade_out.bind(0.55))

func _begin_fade_out(duration: float) -> void:
	if _closing:
		return
	_closing = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void:
		finished.emit()
		queue_free())

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_begin_fade_out(0.22)
		accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_begin_fade_out(0.22)
			get_viewport().set_input_as_handled()
