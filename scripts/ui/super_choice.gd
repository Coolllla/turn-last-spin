extends Control
## 指针停稳后的超级卡结算面板：所有持有者同时选择 +1 / 不动 / -1。

signal choice_selected(choice: int)

@onready var landing: Label = %Landing
@onready var status_label: Label = %Status
@onready var plus_button: Button = %Plus
@onready var stay_button: Button = %Stay
@onready var minus_button: Button = %Minus

func _ready() -> void:
	hide_choice()

func hide_choice() -> void:
	visible = false

## entries: [{id:int, name:String, confirmed:bool}]
func present_choice(base_index: int, base_name: String, entries: Array, can_choose: bool, submitted: bool, chosen: int) -> void:
	visible = true
	landing.text = "指针停在  %02d  ·  %s" % [base_index + 1, base_name]
	var enabled: bool = can_choose and not submitted
	var lines: Array[String] = []
	for entry in entries:
		var who: String = str(entry.get("name", ""))
		lines.append("✓  %s  已选择" % who if bool(entry.get("confirmed", false)) else "…  %s  等待中" % who)
	var head := "选择 +1 或 −1 会消耗超级卡；选择不动或超时会保留。"
	if submitted:
		head = "你已选择 %s，倒计时结束后结算。" % _choice_text(chosen)
	elif not can_choose:
		head = "等待其他超级卡持有者选择…"
	status_label.text = head + ("\n\n" + "\n".join(lines) if not lines.is_empty() else "")
	plus_button.disabled = not enabled
	stay_button.disabled = not enabled
	minus_button.disabled = not enabled
	plus_button.text = "✓  +1 格" if submitted and chosen == 1 else "+1 格"
	stay_button.text = "✓  不动" if submitted and chosen == 0 else "不动"
	minus_button.text = "✓  −1 格" if submitted and chosen == -1 else "−1 格"

func _choice_text(choice: int) -> String:
	match choice:
		1:
			return "+1 格"
		-1:
			return "−1 格"
		_:
			return "不动"

func _submit(choice: int) -> void:
	plus_button.disabled = true
	stay_button.disabled = true
	minus_button.disabled = true
	choice_selected.emit(choice)

func _on_plus_pressed() -> void:
	_submit(1)

func _on_stay_pressed() -> void:
	_submit(0)

func _on_minus_pressed() -> void:
	_submit(-1)
