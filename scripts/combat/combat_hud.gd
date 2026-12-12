extends CanvasLayer
## 战斗 HUD：通过战斗事件更新目标信息，只读取控制器的冷却状态。

var controller: Node
var _bound_target: Node

var target_name_label: Label
var target_hp_label: Label
var target_hp_bar: ProgressBar
var focus_label: Label
var gcd_label: Label
var gcd_bar: ProgressBar
var weaponskill_label: Label
var ability_label: Label
var message_label: Label


func _ready() -> void:
	_build_interface()


func bind_controller(value: Node) -> void:
	controller = value
	controller.target_changed.connect(_on_target_changed)
	controller.focus_target_changed.connect(_on_focus_target_changed)
	controller.message_changed.connect(_on_message_changed)
	_on_target_changed(controller.current_target)
	_on_focus_target_changed(controller.focus_target)
	_on_message_changed(controller.last_message)


func _process(_delta: float) -> void:
	if not is_instance_valid(controller):
		return
	_update_cooldowns()


func _build_interface() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var target_panel := PanelContainer.new()
	target_panel.position = Vector2(420, 20)
	target_panel.size = Vector2(440, 82)
	root.add_child(target_panel)

	var target_layout := VBoxContainer.new()
	target_panel.add_child(target_layout)

	target_name_label = Label.new()
	target_name_label.text = "未选择目标"
	target_name_label.add_theme_font_size_override("font_size", 18)
	target_layout.add_child(target_name_label)

	target_hp_bar = ProgressBar.new()
	target_hp_bar.custom_minimum_size = Vector2(420, 16)
	target_hp_bar.show_percentage = false
	target_layout.add_child(target_hp_bar)

	target_hp_label = Label.new()
	target_hp_label.text = "—"
	target_layout.add_child(target_hp_label)

	focus_label = Label.new()
	focus_label.position = Vector2(880, 24)
	focus_label.size = Vector2(360, 28)
	focus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(focus_label)

	var action_panel := PanelContainer.new()
	action_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	action_panel.offset_left = -250
	action_panel.offset_top = -116
	action_panel.offset_right = 250
	action_panel.offset_bottom = -20
	root.add_child(action_panel)

	var action_layout := VBoxContainer.new()
	action_panel.add_child(action_layout)

	gcd_label = Label.new()
	gcd_label.text = "公共冷却：就绪"
	action_layout.add_child(gcd_label)

	gcd_bar = ProgressBar.new()
	gcd_bar.custom_minimum_size = Vector2(470, 12)
	gcd_bar.max_value = 2.5
	gcd_bar.show_percentage = false
	action_layout.add_child(gcd_bar)

	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 28)
	action_layout.add_child(slots)

	weaponskill_label = Label.new()
	weaponskill_label.custom_minimum_size = Vector2(210, 30)
	weaponskill_label.text = "1 训练战技"
	slots.add_child(weaponskill_label)

	ability_label = Label.new()
	ability_label.custom_minimum_size = Vector2(210, 30)
	ability_label.text = "2 训练能力技"
	slots.add_child(ability_label)

	message_label = Label.new()
	message_label.position = Vector2(20, 122)
	message_label.size = Vector2(360, 54)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(message_label)


func _on_target_changed(target: Node) -> void:
	if is_instance_valid(_bound_target) and _bound_target.health_changed.is_connected(_on_target_health_changed):
		_bound_target.health_changed.disconnect(_on_target_health_changed)

	_bound_target = target
	if is_instance_valid(_bound_target) and _bound_target.is_alive():
		_bound_target.health_changed.connect(_on_target_health_changed)
		target_name_label.text = str(_bound_target.get("display_name"))
		_on_target_health_changed(
			float(_bound_target.get("current_hp")),
			float(_bound_target.get("max_hp"))
		)
	else:
		target_name_label.text = "未选择目标"
		target_hp_bar.value = 0.0
		target_hp_label.text = "Tab 切换目标 · 鼠标点击目标"


func _on_target_health_changed(current_hp: float, maximum_hp: float) -> void:
	target_hp_bar.max_value = maximum_hp
	target_hp_bar.value = current_hp
	target_hp_label.text = "%d / %d" % [roundi(current_hp), roundi(maximum_hp)]


func _on_focus_target_changed(target: Node) -> void:
	if is_instance_valid(target) and target.is_alive():
		focus_label.text = "焦点目标：" + str(target.get("display_name"))
	else:
		focus_label.text = ""


func _on_message_changed(message: String) -> void:
	message_label.text = message


func _update_cooldowns() -> void:
	var gcd_remaining := float(controller.gcd_remaining)
	gcd_label.text = "公共冷却：%.1f 秒" % gcd_remaining if gcd_remaining > 0.0 else "公共冷却：就绪"
	gcd_bar.value = 2.5 - gcd_remaining

	var ability_cooldown := float(controller.get_action_cooldown("test_ability"))
	if ability_cooldown > 0.0:
		ability_label.text = "2 训练能力技　%.1f 秒" % ability_cooldown
	else:
		ability_label.text = "2 训练能力技　就绪"

	weaponskill_label.text = "1 训练战技　%s" % ("队列中" if not controller.queued_action_id.is_empty() else "就绪")
