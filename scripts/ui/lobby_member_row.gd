@tool
extends Control
## 房间大厅的单个成员档案行（支持浅色纸面与联机暗底两种反色形态）

const Ink = preload("res://scripts/ui/editorial_ink.gd")

@export var dark_surface: bool = false

var member_id: int = 1
var member_name: String = "a"
var is_local: bool = false
var is_owner: bool = false
var is_ready: bool = false
var is_online: bool = true
var seat_number: int = 1

func _ready() -> void:
	custom_minimum_size = Vector2(0, 44 if dark_surface else 58)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(queue_redraw)

func setup(p_seat: int, data: Dictionary, local_id: int, owner_id: int, p_dark: bool = false) -> void:
	dark_surface = p_dark
	custom_minimum_size = Vector2(0, 44 if dark_surface else 58)
	seat_number = p_seat
	member_id = int(data.get("id", 0))
	member_name = str(data.get("name", "?"))
	is_local = member_id == local_id
	is_owner = member_id == owner_id and owner_id != 0
	is_ready = bool(data.get("ready", false))
	is_online = bool(data.get("online", true))
	queue_redraw()

func _draw() -> void:
	if size.x < 100.0 or size.y < 28.0:
		return
	var font: Font = get_theme_default_font()
	if dark_surface:
		_draw_dark(font)
	else:
		_draw_light(font)

func _draw_dark(font: Font) -> void:
	var alpha: float = 0.45 if not is_online else 1.0
	var primary := Color(Ink.PAPER_CARD, alpha)
	var muted := Color("a8a094", alpha)
	var accent := Color(Ink.CRIMSON, alpha)

	# 极简无框底行：本人略提一丝暖白底透，其余仅留底部极细纸纹横线
	if is_local:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.PAPER_CARD, 0.08), true)
		draw_rect(Rect2(Vector2.ZERO, Vector2(3.0, size.y)), accent, true)
	draw_line(Vector2(4.0, size.y - 1.0), Vector2(size.x - 4.0, size.y - 1.0),
		Color(Ink.PAPER_CARD, 0.14), 1.0, true)

	var cy: float = size.y * 0.5
	if font != null:
		Ink.draw_centered_text(self, font, "%02d" % seat_number, Vector2(18.0, cy), 11, muted)

	# 暗底上的高反差小头像（保留纯白衬衫/脸与黑西装，再加一圈暖白边便于在黑底跳出）
	var avatar_c := Vector2(48.0, cy)
	Ink.draw_bureaucrat_avatar(self, avatar_c, 14.0, member_id, is_owner, not is_online)
	draw_arc(avatar_c, 14.5, 0.0, TAU, 24, accent if is_owner else Color(Ink.PAPER_CARD, 0.55 * alpha), 1.3, true)

	if font != null:
		var text_x: float = 74.0
		var display_name: String = member_name + ("  (你)" if is_local else "")
		draw_string(font, Vector2(text_x, cy - 1.0), display_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 164.0, 14, primary)

		var sub_parts: Array[String] = []
		if is_owner:
			sub_parts.append("♦ 房主")
		else:
			sub_parts.append("代表")
		if not is_online:
			sub_parts.append("离线")
		draw_string(font, Vector2(text_x, cy + 14.0), " · ".join(sub_parts),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, accent if (is_owner and is_online) else muted)

		var stamp_c := Vector2(size.x - 46.0, cy)
		if not is_online:
			Ink.draw_rubber_stamp(self, stamp_c, "离 线", font, 10, Color(muted, 0.7), -4.0, member_id + 90)
		elif is_ready:
			Ink.draw_rubber_stamp(self, stamp_c, "已就绪", font, 11, Ink.CRIMSON, -5.0, member_id + 40, Color(Ink.CRIMSON, 0.16))
		else:
			Ink.draw_rubber_stamp(self, stamp_c, "未准备", font, 10, muted, 2.0, member_id + 70)

func _draw_light(font: Font) -> void:
	var rect := Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0))
	var bg := Ink.PAPER_TINT if not is_online else (Color("f7f2e5") if is_local else Ink.PAPER_CARD)
	var border := Color(Ink.INK, 0.35) if not is_online else Ink.INK
	Ink.draw_pen_rect(self, rect, bg, border, 1.6 if is_local else 1.25, member_id * 19 + 5, 0.75, 1.4, false)

	if font != null:
		Ink.draw_centered_text(self, font, "%02d" % seat_number, Vector2(22.0, size.y * 0.5), 13, Ink.INK_SOFT)

	Ink.draw_bureaucrat_avatar(self, Vector2(58.0, size.y * 0.5), 18.0, member_id, is_owner, not is_online)

	if font != null:
		var text_x: float = 90.0
		var name_color := Color(Ink.INK, 0.45) if not is_online else Ink.INK
		var display_name := member_name + ("  (你)" if is_local else "")
		var baseline_top := size.y * 0.5 - 1.0
		draw_string(font, Vector2(text_x, baseline_top), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, name_color)

		var tags: Array[String] = ["♦ 会议主持（房主）" if is_owner else "圆桌代表"]
		if not is_online:
			tags.append("连接中断 · 离线")
		var sub_color := Ink.CRIMSON if is_owner and is_online else Ink.INK_SOFT
		draw_string(font, Vector2(text_x, baseline_top + 18.0), "  ·  ".join(tags),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, sub_color)

		var stamp_center := Vector2(size.x - 66.0, size.y * 0.5)
		if not is_online:
			Ink.draw_rubber_stamp(self, stamp_center, "离 线", font, 12, Color(Ink.INK_SOFT, 0.65), -4.0, member_id + 90)
		elif is_ready:
			Ink.draw_rubber_stamp(self, stamp_center, "已就绪", font, 13, Ink.CRIMSON, -5.0, member_id + 40, Color(Ink.CRIMSON, 0.06))
		else:
			Ink.draw_rubber_stamp(self, stamp_center, "未准备", font, 12, Ink.INK_SOFT, 2.0, member_id + 70)
