extends CanvasLayer
## FF14 式战斗 HUD：只读取 CombatActor、CombatController 与 Boss 时间轴的权威状态。

var controller: CombatController
var player_actor: CombatActor
var _bound_target: CombatActor
var _boss_timeline: BossTimelineController
var _refresh_accumulator := 0.0

var player_name: Label
var player_hp: ProgressBar
var player_hp_text: Label
var resource_name_label: Label
var resource_bar: ProgressBar
var resource_text: Label
var target_name: Label
var target_hp: ProgressBar
var target_hp_text: Label
var focus_target_label: Label
var auto_attack_label: Label
var boss_cast_panel: PanelContainer
var boss_cast_name: Label
var boss_cast_bar: ProgressBar
var boss_phase_label: Label
var player_cast_panel: PanelContainer
var player_cast_name: Label
var player_cast_bar: ProgressBar
var status_label: Label
var party_label: Label
var target_list_label: Label
var enmity_label: Label
var gcd_label: Label
var gcd_bar: ProgressBar
var action_slots: VBoxContainer
var message_label: Label


func _ready() -> void:
	_build_interface()


func bind_controller(value: CombatController) -> void:
	controller = value
	player_actor = controller.get_parent().get_node_or_null("CombatActor") as CombatActor
	controller.target_changed.connect(_on_target_changed)
	controller.focus_target_changed.connect(_on_focus_target_changed)
	controller.message_changed.connect(_on_message_changed)
	if is_instance_valid(player_actor):
		player_actor.health_changed.connect(_on_player_health_changed)
		player_actor.resource_changed.connect(_on_player_resource_changed)
		player_actor.status_changed.connect(_refresh_status)
		player_actor.defeated.connect(_on_player_defeated)
		player_name.text = player_actor.display_name
		_on_player_health_changed(player_actor.current_hp, player_actor.max_hp)
		_on_player_resource_changed(player_actor.current_resource, player_actor.max_resource, player_actor.resource_name)
	_on_target_changed(controller.get_current_target())
	_on_focus_target_changed(controller.get_focus_target())
	_on_message_changed(controller.last_message)
	_build_action_slots()


func _process(delta: float) -> void:
	if not is_instance_valid(controller):
		return
	_refresh_accumulator += delta
	if _refresh_accumulator >= 0.15:
		_refresh_accumulator = 0.0
		_update_cooldowns()
		auto_attack_label.text = "自动攻击：" + ("开启" if controller.is_auto_attack_enabled() else "关闭") + "（T切换）"
		_refresh_status()
		_refresh_party()
		_refresh_target_list()
		_refresh_enmity()
	_update_boss_cast()
	_update_player_cast()


func _build_interface() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var player_panel := _make_panel(root, Vector2(20, 125), Vector2(330, 132))
	var player_layout := VBoxContainer.new()
	player_panel.add_child(player_layout)
	player_name = _make_label(player_layout, "冒险者", 18)
	player_hp = _make_bar(player_layout, 300, 18)
	player_hp_text = _make_label(player_layout, "生命值", 13)
	resource_name_label = _make_label(player_layout, "职业资源", 13)
	resource_bar = _make_bar(player_layout, 300, 14)
	resource_text = _make_label(player_layout, "", 12)
	auto_attack_label = _make_label(player_layout, "自动攻击：开启（T切换）", 11)

	var target_panel := _make_panel(root, Vector2(430, 20), Vector2(420, 92))
	var target_layout := VBoxContainer.new()
	target_panel.add_child(target_layout)
	target_name = _make_label(target_layout, "未选择目标", 18)
	target_hp = _make_bar(target_layout, 390, 18)
	target_hp_text = _make_label(target_layout, "Tab 切换 · 鼠标点击选取", 13)
	focus_target_label = _make_label(target_layout, "焦点目标：无", 12)

	boss_cast_panel = _make_panel(root, Vector2(430, 122), Vector2(420, 76))
	var cast_layout := VBoxContainer.new()
	boss_cast_panel.add_child(cast_layout)
	boss_cast_name = _make_label(cast_layout, "Boss 当前读条", 15)
	boss_cast_bar = _make_bar(cast_layout, 390, 16)
	boss_phase_label = _make_label(cast_layout, "", 12)
	boss_cast_panel.visible = false

	player_cast_panel = _make_panel(root, Vector2(430, 465), Vector2(420, 70))
	var player_cast_layout := VBoxContainer.new()
	player_cast_panel.add_child(player_cast_layout)
	player_cast_name = _make_label(player_cast_layout, "玩家施法", 14)
	player_cast_bar = _make_bar(player_cast_layout, 390, 14)
	player_cast_panel.visible = false

	var status_panel := _make_panel(root, Vector2(20, 275), Vector2(330, 92))
	var status_layout := VBoxContainer.new()
	status_panel.add_child(status_layout)
	_make_label(status_layout, "状态效果", 15)
	status_label = _make_label(status_layout, "无", 12)

	var party_panel := _make_panel(root, Vector2(20, 380), Vector2(330, 72))
	var party_layout := VBoxContainer.new()
	party_panel.add_child(party_layout)
	_make_label(party_layout, "队伍", 15)
	party_label = _make_label(party_layout, "单人测试：冒险者", 12)

	var target_list_panel := _make_panel(root, Vector2(950, 20), Vector2(310, 150))
	var target_list_layout := VBoxContainer.new()
	target_list_panel.add_child(target_list_layout)
	_make_label(target_list_layout, "敌对目标", 15)
	target_list_label = _make_label(target_list_layout, "无", 12)

	var enmity_panel := _make_panel(root, Vector2(950, 185), Vector2(310, 130))
	var enmity_layout := VBoxContainer.new()
	enmity_panel.add_child(enmity_layout)
	_make_label(enmity_layout, "仇恨列表", 15)
	enmity_label = _make_label(enmity_layout, "尚无仇恨", 12)

	var action_panel := _make_panel(root, Vector2(350, 555), Vector2(580, 145))
	var action_layout := VBoxContainer.new()
	action_panel.add_child(action_layout)
	gcd_label = _make_label(action_layout, "公共冷却：就绪", 13)
	gcd_bar = _make_bar(action_layout, 550, 12)
	action_slots = VBoxContainer.new()
	action_slots.add_theme_constant_override("separation", 2)
	action_layout.add_child(action_slots)

	message_label = Label.new()
	message_label.position = Vector2(390, 215)
	message_label.size = Vector2(500, 42)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_color_override("font_color", Color("#ffe0a0"))
	root.add_child(message_label)


func _make_panel(parent: Control, panel_position: Vector2, panel_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = panel_position
	panel.size = panel_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel


func _make_label(parent: Node, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _make_bar(parent: Node, width: float, height: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, height)
	bar.show_percentage = false
	parent.add_child(bar)
	return bar


func _build_action_slots() -> void:
	for child in action_slots.get_children():
		child.queue_free()
	for action_id in controller.get_action_ids():
		var label := _make_label(action_slots, "", 12)
		label.name = "Action_" + action_id
		label.text = "%s  %s" % [controller.get_action_hotkey(action_id), controller.get_action_name(action_id)]


func _on_target_changed(target: CombatActor) -> void:
	if is_instance_valid(_bound_target):
		if _bound_target.health_changed.is_connected(_on_target_health_changed):
			_bound_target.health_changed.disconnect(_on_target_health_changed)
	_bound_target = target
	_bind_boss_timeline()
	if is_instance_valid(_bound_target) and _bound_target.is_alive():
		_bound_target.health_changed.connect(_on_target_health_changed)
		target_name.text = _bound_target.display_name
		_on_target_health_changed(_bound_target.current_hp, _bound_target.max_hp)
	else:
		target_name.text = "未选择目标"
		target_hp.value = 0
		target_hp_text.text = "Tab 切换 · 鼠标点击选取"


func _on_target_health_changed(current: float, maximum: float) -> void:
	target_hp.max_value = maximum
	target_hp.value = current
	target_hp_text.text = "%d / %d" % [roundi(current), roundi(maximum)]


func _on_player_health_changed(current: float, maximum: float) -> void:
	player_hp.max_value = maximum
	player_hp.value = current
	player_hp_text.text = "HP  %d / %d" % [roundi(current), roundi(maximum)]


func _on_player_resource_changed(current: float, maximum: float, name: String) -> void:
	resource_name_label.text = name
	resource_bar.max_value = maxf(1.0, maximum)
	resource_bar.value = current
	resource_text.text = "%d / %d" % [roundi(current), roundi(maximum)]


func _on_focus_target_changed(target: CombatActor) -> void:
	focus_target_label.text = "焦点目标：" + target.display_name if is_instance_valid(target) and target.is_alive() else "焦点目标：无"


func _on_message_changed(message: String) -> void:
	message_label.text = message


func _on_player_defeated(_actor: CombatActor) -> void:
	player_name.text = "已阵亡 · " + player_actor.display_name
	player_cast_panel.visible = false


func _update_cooldowns() -> void:
	gcd_label.text = "公共冷却：%.1f 秒" % controller.gcd_remaining if controller.gcd_remaining > 0.0 else "公共冷却：就绪"
	gcd_bar.max_value = maxf(0.1, controller.gcd_duration)
	gcd_bar.value = controller.gcd_duration - controller.gcd_remaining
	for action_id in controller.get_action_ids():
		var slot := action_slots.get_node_or_null("Action_" + action_id) as Label
		if slot == null:
			continue
		var cooldown := controller.get_action_cooldown(action_id)
		var queued := controller.queued_action_id == action_id
		var suffix := " · 队列中" if queued else (" · %.1fs" % cooldown if cooldown > 0.0 else " · 就绪")
		slot.text = "%s  %s%s" % [controller.get_action_hotkey(action_id), controller.get_action_name(action_id), suffix]


func _bind_boss_timeline() -> void:
	_boss_timeline = null
	if not is_instance_valid(_bound_target):
		return
	var boss_node := _bound_target.get_parent()
	if is_instance_valid(boss_node):
		_boss_timeline = boss_node.get_node_or_null("TimelineController") as BossTimelineController


func _update_boss_cast() -> void:
	if not is_instance_valid(_boss_timeline):
		boss_cast_panel.visible = false
		return
	boss_cast_panel.visible = true
	if _boss_timeline.is_casting:
		boss_cast_name.text = "%s  %.1f秒" % [_boss_timeline.cast_name, _boss_timeline.cast_remaining]
		boss_cast_bar.max_value = maxf(0.1, _boss_timeline.cast_duration)
		boss_cast_bar.value = _boss_timeline.cast_duration - _boss_timeline.cast_remaining
	else:
		boss_cast_name.text = "Boss 当前无读条"
		boss_cast_bar.max_value = 1.0
		boss_cast_bar.value = 0.0
	boss_phase_label.text = _boss_timeline.current_phase_name


func _update_player_cast() -> void:
	player_cast_panel.visible = controller.is_casting()
	if not controller.is_casting():
		return
	player_cast_name.text = "%s  %.1f秒" % [controller.get_cast_action_name(), controller.cast_remaining]
	player_cast_bar.max_value = maxf(0.1, controller.cast_duration)
	player_cast_bar.value = controller.cast_duration - controller.cast_remaining


func _refresh_status() -> void:
	if not is_instance_valid(player_actor):
		return
	var lines := player_actor.get_status_summary()
	if is_instance_valid(_bound_target):
		for line in _bound_target.get_status_summary():
			lines.append("目标：" + line)
	status_label.text = "\n".join(lines) if not lines.is_empty() else "无"


func _refresh_party() -> void:
	if is_instance_valid(player_actor):
		party_label.text = "单人测试：%s  HP %d/%d" % [player_actor.display_name, roundi(player_actor.current_hp), roundi(player_actor.max_hp)]


func _refresh_target_list() -> void:
	var lines: Array[String] = []
	for actor in controller.get_hostile_targets():
		var marker := "▶ " if actor == _bound_target else "　"
		var hp_percent := roundi(actor.current_hp / maxf(1.0, actor.max_hp) * 100.0)
		lines.append("%s%s  %d%%" % [marker, actor.display_name, hp_percent])
	target_list_label.text = "\n".join(lines) if not lines.is_empty() else "无敌对目标"


func _refresh_enmity() -> void:
	if not is_instance_valid(_bound_target):
		enmity_label.text = "尚无仇恨"
		return
	var lines: Array[String] = []
	for entry in _bound_target.get_enmity_list():
		var actor: CombatActor = entry["actor"]
		var marker := "★ " if actor == player_actor else "　"
		lines.append("%s%s  %.0f" % [marker, actor.display_name, float(entry["value"])])
	enmity_label.text = "\n".join(lines) if not lines.is_empty() else "尚无仇恨"
