extends CanvasLayer
## 通用战斗 HUD：布局与信息结构参考原型，所有战斗状态均从权威系统读取。

var controller: CombatController
var player_actor: CombatActor
var statistics: CombatStatisticsController
var _bound_target: CombatActor
var _boss_timeline: BossTimelineController
var _refresh_accumulator := 0.0
var _task_refresh_accumulator := 0.0
var _settings_open := false
var _waiting_action_id := ""

var _root: Control
var _target_name: Label
var _target_hp: ProgressBar
var _target_hp_text: Label
var _target_focus: Label
var _task_title: Label
var _task_meta: Label
var _task_objectives: VBoxContainer
var _task_timer: Label
var _mechanic_panel: PanelContainer
var _mechanic_name: Label
var _mechanic_bar: ProgressBar
var _enemy_list: VBoxContainer
var _player_name: Label
var _player_level: Label
var _avatar_panel: PanelContainer
var _avatar_label: Label
var _player_hp: ProgressBar
var _player_hp_text: Label
var _resource_panel: CombatHUDResourcePanel
var _status_list: HFlowContainer
var _action_list: HBoxContainer
var _gcd_label: Label
var _gcd_bar: ProgressBar
var _player_cast_panel: PanelContainer
var _player_cast_name: Label
var _player_cast_bar: ProgressBar
var _message_label: Label
var _stats_dps: Label
var _stats_totals: Label
var _stats_log: VBoxContainer
var _settings_overlay: ColorRect
var _settings_list: VBoxContainer
var _settings_hint: Label
var _action_slots: Dictionary = {}
var _enemy_rows: Dictionary = {}
var _status_rows: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_interface()


func bind_controller(value: CombatController) -> void:
	controller = value
	if not is_instance_valid(controller):
		return
	player_actor = controller.get_parent().get_node_or_null("CombatActor") as CombatActor
	statistics = controller.get_node_or_null("StatisticsController") as CombatStatisticsController
	controller.target_changed.connect(_on_target_changed)
	controller.focus_target_changed.connect(_on_focus_target_changed)
	controller.message_changed.connect(_on_message_changed)
	var targeting := controller.get_node_or_null("TargetController") as CombatTargetController
	if is_instance_valid(targeting):
		targeting.targets_changed.connect(_refresh_enemy_list)
	if is_instance_valid(statistics):
		statistics.statistics_changed.connect(_refresh_statistics)
	if is_instance_valid(player_actor):
		player_actor.health_changed.connect(_on_player_health_changed)
		player_actor.status_changed.connect(_refresh_statuses)
		player_actor.defeated.connect(_on_player_defeated)
		_refresh_player_identity()
		_on_player_health_changed(player_actor.current_hp, player_actor.max_hp)
		_resource_panel.setup(player_actor)
	_refresh_task()
	_on_target_changed(controller.get_current_target())
	_on_focus_target_changed(controller.get_focus_target())
	_on_message_changed(controller.last_message)
	_build_action_slots()
	_refresh_statuses()
	_refresh_statistics()


func _process(delta: float) -> void:
	if not is_instance_valid(controller):
		return
	_refresh_accumulator += delta
	_task_refresh_accumulator += delta
	_refresh_cast_bars()
	_refresh_action_timers()
	if _refresh_accumulator >= 0.15:
		_refresh_accumulator = 0.0
		_refresh_action_slots()
		_update_enemy_health_labels()
		_update_status_timers()
		_refresh_statistics_dps()
	if _task_refresh_accumulator >= 0.5:
		_task_refresh_accumulator = 0.0
		_refresh_task_timer()


func _input(event: InputEvent) -> void:
	if _settings_open:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE:
				if not _waiting_action_id.is_empty():
					_waiting_action_id = ""
					_settings_hint.text = "已取消按键录入。"
				else:
					_close_settings()
			elif not _waiting_action_id.is_empty():
				var action_id := _waiting_action_id
				_waiting_action_id = ""
				var rebound := controller.rebind_target_cycle(event.keycode) if action_id == "__target_cycle" else controller.rebind_action(action_id, event.keycode)
				if rebound:
					_settings_hint.text = "按键已保存；如有冲突，原按键已互换。"
				else:
					_settings_hint.text = "此按键由移动、目标或系统操作占用，请换一个。"
				_refresh_settings_list()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_open_settings()
		get_viewport().set_input_as_handled()


func _build_interface() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_root)

	var target_panel := _make_panel(_root, Vector2(18, 18), Vector2(310, 88))
	var target_layout := VBoxContainer.new()
	target_panel.add_child(target_layout)
	_target_name = _make_label(target_layout, "未选择目标", 17)
	_target_hp = _make_bar(target_layout, 280, 13)
	_target_hp_text = _make_label(target_layout, "Tab 切换 · 点击敌人选择", 11)
	_target_focus = _make_label(target_layout, "焦点目标：无", 11)

	var task_panel := _make_panel(_root, Vector2(18, 116), Vector2(310, 148))
	var task_layout := VBoxContainer.new()
	task_panel.add_child(task_layout)
	_task_title = _make_label(task_layout, "当前任务", 15)
	_task_meta = _make_label(task_layout, "自由战斗", 11)
	_task_timer = _make_label(task_layout, "不限时", 12)
	_task_objectives = VBoxContainer.new()
	_task_objectives.add_theme_constant_override("separation", 4)
	task_layout.add_child(_task_objectives)

	_mechanic_panel = _make_panel(_root, Vector2(385, 18), Vector2(510, 58))
	var mechanic_layout := VBoxContainer.new()
	_mechanic_panel.add_child(mechanic_layout)
	_mechanic_name = _make_label(mechanic_layout, "", 14)
	_mechanic_bar = _make_bar(mechanic_layout, 480, 8)
	_mechanic_panel.visible = false

	var enemy_panel := PanelContainer.new()
	enemy_panel.anchor_left = 1.0
	enemy_panel.anchor_right = 1.0
	enemy_panel.offset_left = -292
	enemy_panel.offset_right = -18
	enemy_panel.offset_top = 54
	enemy_panel.offset_bottom = 270
	enemy_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(enemy_panel)
	var enemy_layout := VBoxContainer.new()
	enemy_panel.add_child(enemy_layout)
	_make_label(enemy_layout, "敌人（Tab / 点击切换）", 13)
	_enemy_list = VBoxContainer.new()
	_enemy_list.add_theme_constant_override("separation", 4)
	enemy_layout.add_child(_enemy_list)

	var player_panel := _make_anchored_panel(_root, Vector2(18, -194), Vector2(315, 180), Control.PRESET_BOTTOM_LEFT)
	var player_layout := HBoxContainer.new()
	player_layout.add_theme_constant_override("separation", 10)
	player_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	player_panel.add_child(player_layout)
	_avatar_panel = PanelContainer.new()
	_avatar_panel.custom_minimum_size = Vector2(64, 72)
	player_layout.add_child(_avatar_panel)
	_avatar_label = _make_label(_avatar_panel, "●", 26)
	_avatar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avatar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var player_details := VBoxContainer.new()
	player_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_details.custom_minimum_size.x = 215
	player_layout.add_child(player_details)
	var identity := HBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_details.add_child(identity)
	_player_name = _make_label(identity, "玩家", 14)
	_player_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_level = _make_label(identity, "Lv 1", 11)
	_player_level.custom_minimum_size.x = 36
	_player_hp = _make_bar(player_details, 205, 13)
	_player_hp_text = _make_label(player_details, "HP", 11)
	_resource_panel = CombatHUDResourcePanel.new()
	player_details.add_child(_resource_panel)

	var status_panel := _make_anchored_panel(_root, Vector2(340, -154), Vector2(620, 30), Control.PRESET_BOTTOM_LEFT)
	_status_list = HFlowContainer.new()
	_status_list.add_theme_constant_override("h_separation", 5)
	_status_list.add_theme_constant_override("v_separation", 4)
	status_panel.add_child(_status_list)

	var action_panel := _make_anchored_panel(_root, Vector2(340, -12), Vector2(620, 140), Control.PRESET_BOTTOM_LEFT)
	var action_layout := VBoxContainer.new()
	action_panel.add_child(action_layout)
	_gcd_label = _make_label(action_layout, "GCD 就绪", 11)
	_gcd_bar = _make_bar(action_layout, 580, 7)
	_action_list = HBoxContainer.new()
	_action_list.add_theme_constant_override("separation", 4)
	action_layout.add_child(_action_list)

	_player_cast_panel = _make_anchored_panel(_root, Vector2(340, -198), Vector2(620, 38), Control.PRESET_BOTTOM_LEFT)
	var cast_layout := VBoxContainer.new()
	_player_cast_panel.add_child(cast_layout)
	_player_cast_name = _make_label(cast_layout, "施法", 11)
	_player_cast_bar = _make_bar(cast_layout, 580, 7)
	_player_cast_panel.visible = false

	var stats_panel := PanelContainer.new()
	stats_panel.anchor_left = 1.0
	stats_panel.anchor_top = 1.0
	stats_panel.anchor_right = 1.0
	stats_panel.anchor_bottom = 1.0
	stats_panel.offset_left = -292
	stats_panel.offset_top = -162
	stats_panel.offset_right = -18
	stats_panel.offset_bottom = -12
	_root.add_child(stats_panel)
	var stats_layout := VBoxContainer.new()
	stats_panel.add_child(stats_layout)
	var stats_heading := HBoxContainer.new()
	stats_layout.add_child(stats_heading)
	_make_label(stats_heading, "战斗记录", 11)
	_stats_dps = _make_label(stats_heading, "DPS 0.0", 12)
	_stats_totals = _make_label(stats_layout, "总伤害 0 · 承受 0", 10)
	_stats_log = VBoxContainer.new()
	_stats_log.add_theme_constant_override("separation", 1)
	stats_layout.add_child(_stats_log)

	_message_label = Label.new()
	_message_label.anchor_left = 0.25
	_message_label.anchor_right = 0.75
	_message_label.anchor_top = 0.18
	_message_label.anchor_bottom = 0.18
	_message_label.offset_top = 0
	_message_label.offset_bottom = 30
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.add_theme_color_override("font_color", Color("#ffe0a0"))
	_root.add_child(_message_label)

	_build_settings_overlay()


func _build_settings_overlay() -> void:
	_settings_overlay = ColorRect.new()
	_settings_overlay.color = Color(0, 0, 0, 0.78)
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.visible = false
	_root.add_child(_settings_overlay)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-250, -250)
	panel.size = Vector2(500, 500)
	_settings_overlay.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)
	var title := _make_label(layout, "按键设置（选择技能，再按下新按键）", 17)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_settings_list = VBoxContainer.new()
	_settings_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_settings_list)
	_settings_hint = _make_label(layout, "已有按键会自动互换；WASD / 方向键与系统操作保留。", 11)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(footer)
	var reset_button := Button.new()
	reset_button.text = "恢复默认"
	reset_button.pressed.connect(_on_restore_keybindings)
	footer.add_child(reset_button)
	var close_button := Button.new()
	close_button.text = "关闭（Esc）"
	close_button.pressed.connect(_close_settings)
	footer.add_child(close_button)


func _make_panel(parent: Control, position: Vector2, size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = position
	panel.size = size
	parent.add_child(panel)
	return panel


func _make_anchored_panel(parent: Control, offset: Vector2, size: Vector2, preset: Control.LayoutPreset) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(preset)
	panel.position = offset
	panel.size = size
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
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.show_percentage = false
	parent.add_child(bar)
	return bar


func _build_action_slots() -> void:
	for child in _action_list.get_children():
		child.queue_free()
	_action_slots.clear()
	for action_id in controller.get_action_ids():
		var slot := VBoxContainer.new()
		slot.custom_minimum_size = Vector2(76, 92)
		slot.add_theme_constant_override("separation", 2)
		_action_list.add_child(slot)
		var button := Button.new()
		button.custom_minimum_size = Vector2(64, 64)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.flat = true
		button.text = ""
		button.pressed.connect(controller.use_action.bind(action_id))
		slot.add_child(button)
		var icon_view := TextureRect.new()
		icon_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon_view)
		var icon_fallback := Label.new()
		icon_fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_fallback.add_theme_font_size_override("font_size", 30)
		icon_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon_fallback)
		var action_name := _make_label(slot, controller.get_action_name(action_id), 9)
		action_name.custom_minimum_size = Vector2(76, 26)
		action_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		action_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var shade := ColorRect.new()
		shade.color = Color(0.02, 0.03, 0.05, 0.72)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.visible = false
		button.add_child(shade)
		var cooldown_label := Label.new()
		cooldown_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cooldown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cooldown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cooldown_label.add_theme_font_size_override("font_size", 18)
		cooldown_label.add_theme_color_override("font_color", Color.WHITE)
		cooldown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cooldown_label.visible = false
		button.add_child(cooldown_label)
		var hotkey_label := Label.new()
		hotkey_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hotkey_label.offset_left = 4
		hotkey_label.offset_top = 2
		hotkey_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		hotkey_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		hotkey_label.add_theme_font_size_override("font_size", 10)
		hotkey_label.add_theme_color_override("font_color", Color.WHITE)
		hotkey_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(hotkey_label)
		_action_slots[action_id] = {
			"button": button,
			"name": action_name,
			"icon": icon_view,
			"fallback": icon_fallback,
			"hotkey": hotkey_label,
			"icon_path": "",
			"shade": shade,
			"cooldown_label": cooldown_label
		}


func _refresh_action_slots() -> void:
	if not is_instance_valid(controller):
		return
	for action_id in controller.get_action_ids():
		var slot: Dictionary = _action_slots.get(action_id, {})
		if slot.is_empty():
			continue
		var data := controller.get_action_data(action_id)
		var button := slot["button"] as Button
		var icon_path := str(data.get("icon", ""))
		if icon_path != str(slot.get("icon_path", "")):
			var icon_view := slot["icon"] as TextureRect
			var icon_fallback := slot["fallback"] as Label
			var texture: Texture2D
			if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
				var atlas_texture := load(icon_path) as Texture2D
				var region: Array = data.get("icon_region", [])
				if is_instance_valid(atlas_texture) and region.size() == 4:
					var atlas_region := AtlasTexture.new()
					atlas_region.atlas = atlas_texture
					atlas_region.region = Rect2(float(region[0]), float(region[1]), float(region[2]), float(region[3]))
					texture = atlas_region
				else:
					texture = atlas_texture
			icon_view.texture = texture
			icon_view.visible = is_instance_valid(texture)
			icon_fallback.visible = not is_instance_valid(texture)
			icon_fallback.text = str(data.get("icon_fallback", "✦"))
			slot["icon_path"] = icon_path
		var hotkey_label := slot["hotkey"] as Label
		hotkey_label.text = controller.get_action_hotkey(action_id)
		var costs := controller.get_action_costs(action_id)
		var cost_text := ""
		for resource_id in costs:
			var resource := player_actor.get_resource_data(str(resource_id))
			cost_text += " %s:%s" % [str(resource.get("name", resource_id)), _format_number(float(costs[resource_id]))]
		var queue_text := " · 队列" if controller.queued_action_id == action_id else ""
		var combo_text := str(data.get("combo_hint", ""))
		var action_name := slot["name"] as Label
		action_name.text = controller.get_action_name(action_id) + cost_text + queue_text
		button.tooltip_text = str(data.get("description", "")) + (("\n" + combo_text) if not combo_text.is_empty() else "")
		button.disabled = not controller.get_action_ready(action_id)


func _refresh_action_timers() -> void:
	if not is_instance_valid(controller):
		return
	_gcd_label.text = "GCD %.1f秒" % controller.gcd_remaining if controller.gcd_remaining > 0.0 else "GCD 就绪"
	_gcd_bar.max_value = maxf(0.1, controller.gcd_duration)
	_gcd_bar.value = controller.gcd_duration - controller.gcd_remaining
	for action_id in controller.get_action_ids():
		var slot: Dictionary = _action_slots.get(action_id, {})
		if slot.is_empty():
			continue
		var data := controller.get_action_data(action_id)
		var is_gcd := str(data.get("type", "")) == "gcd"
		var remaining := controller.gcd_remaining if is_gcd else controller.get_action_cooldown(action_id)
		var maximum := controller.gcd_duration if is_gcd else controller.get_action_cooldown_duration(action_id)
		var shade := slot["shade"] as ColorRect
		var cooldown_label := slot["cooldown_label"] as Label
		var cooling := remaining > 0.01
		shade.visible = cooling
		cooldown_label.visible = cooling
		cooldown_label.text = "%.1f" % remaining if cooling else ""


func _refresh_cast_bars() -> void:
	_update_boss_cast()
	_update_player_cast()


func _on_target_changed(target: CombatActor) -> void:
	if is_instance_valid(_bound_target):
		if _bound_target.health_changed.is_connected(_on_target_health_changed):
			_bound_target.health_changed.disconnect(_on_target_health_changed)
	_bound_target = target
	_bind_boss_timeline()
	if is_instance_valid(_bound_target) and _bound_target.is_alive():
		_bound_target.health_changed.connect(_on_target_health_changed)
		_target_name.text = _bound_target.display_name
		_on_target_health_changed(_bound_target.current_hp, _bound_target.max_hp)
	else:
		_target_name.text = "未选择目标"
		_target_hp.value = 0
		_target_hp_text.text = "Tab 切换 · 点击敌人选择"
	_refresh_enemy_list()


func _on_target_health_changed(current: float, maximum: float) -> void:
	_target_hp.max_value = maximum
	_target_hp.value = current
	_target_hp_text.text = "HP %d / %d" % [roundi(current), roundi(maximum)]


func _refresh_player_identity() -> void:
	if not is_instance_valid(player_actor):
		return
	var selected: Dictionary = get_tree().root.get_meta("selected_character", {})
	_player_name.text = str(selected.get("name", player_actor.display_name))
	_player_level.text = "Lv %d" % int(selected.get("level", 1))
	var portrait_path := str(selected.get("portrait_path", selected.get("portrait", "")))
	if not portrait_path.is_empty() and ResourceLoader.exists(portrait_path):
		var portrait_texture := load(portrait_path) as Texture2D
		if is_instance_valid(portrait_texture):
			var portrait := TextureRect.new()
			portrait.texture = portrait_texture
			portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			_avatar_panel.remove_child(_avatar_label)
			_avatar_label.queue_free()
			_avatar_panel.add_child(portrait)


func _on_player_health_changed(current: float, maximum: float) -> void:
	_player_hp.max_value = maximum
	_player_hp.value = current
	_player_hp_text.text = "HP %d / %d" % [roundi(current), roundi(maximum)]


func _on_focus_target_changed(target: CombatActor) -> void:
	_target_focus.text = "焦点目标：" + target.display_name if is_instance_valid(target) and target.is_alive() else "焦点目标：无"


func _on_message_changed(message: String) -> void:
	_message_label.text = message


func _on_player_defeated(_actor: CombatActor) -> void:
	_player_name.text = "已阵亡 · " + player_actor.display_name
	_player_cast_panel.visible = false


func _refresh_enemy_list() -> void:
	if not is_instance_valid(controller):
		return
	var targets := controller.get_hostile_targets()
	var active_ids: Dictionary = {}
	for actor in targets:
		var actor_id := actor.get_instance_id()
		active_ids[actor_id] = true
		var row: Dictionary = _enemy_rows.get(actor_id, {})
		if row.is_empty():
			var button := Button.new()
			button.custom_minimum_size = Vector2(0, 32)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.pressed.connect(controller.select_target.bind(actor))
			_enemy_list.add_child(button)
			row = {"button": button, "actor": actor}
			_enemy_rows[actor_id] = row
		var button := row["button"] as Button
		var percent := roundi(actor.current_hp / maxf(1.0, actor.max_hp) * 100.0)
		var marker := "▶ " if actor == _bound_target else ""
		button.text = "%s%s  %d%%" % [marker, actor.display_name, percent]
	for actor_id in _enemy_rows.keys():
		if not active_ids.has(actor_id):
			var row: Dictionary = _enemy_rows[actor_id]
			var button := row.get("button") as Button
			if is_instance_valid(button):
				button.queue_free()
			_enemy_rows.erase(actor_id)
	if targets.is_empty() and _enemy_rows.is_empty():
		if _enemy_list.get_child_count() == 0:
			_make_label(_enemy_list, "当前没有存活敌人", 11)
	else:
		for child in _enemy_list.get_children():
			if child is Label and child.text == "当前没有存活敌人":
				child.queue_free()


func _update_enemy_health_labels() -> void:
	for actor_id in _enemy_rows:
		var row: Dictionary = _enemy_rows[actor_id]
		var actor := row.get("actor") as CombatActor
		var button := row.get("button") as Button
		if not is_instance_valid(actor) or not is_instance_valid(button):
			continue
		var percent := roundi(actor.current_hp / maxf(1.0, actor.max_hp) * 100.0)
		var marker := "▶ " if actor == _bound_target else ""
		button.text = "%s%s  %d%%" % [marker, actor.display_name, percent]


func _refresh_statuses() -> void:
	if not is_instance_valid(player_actor):
		return
	var statuses := player_actor.get_statuses()
	var active_ids: Dictionary = {}
	for status in statuses:
		var status_id := str(status.get("id", status.get("name", "status")))
		active_ids[status_id] = true
		if not _status_rows.has(status_id):
			var label := Label.new()
			label.add_theme_font_size_override("font_size", 10)
			var kind := str(status.get("kind", "buff"))
			var color := Color("#ff806f") if kind in ["debuff", "dot"] else Color("#73bfff")
			label.add_theme_color_override("font_color", color)
			_status_list.add_child(label)
			_status_rows[status_id] = label
	for status_id in _status_rows.keys():
		if not active_ids.has(status_id):
			var label := _status_rows[status_id] as Label
			if is_instance_valid(label):
				label.queue_free()
			_status_rows.erase(status_id)
	if statuses.is_empty():
		if not _status_rows.has("__empty"):
			_status_rows["__empty"] = _make_label(_status_list, "无状态效果", 10)
	else:
		if _status_rows.has("__empty"):
			var empty_label := _status_rows["__empty"] as Label
			if is_instance_valid(empty_label):
				empty_label.queue_free()
			_status_rows.erase("__empty")
	_update_status_timers()


func _update_status_timers() -> void:
	if not is_instance_valid(player_actor):
		return
	for status in player_actor.get_statuses():
		var status_id := str(status.get("id", status.get("name", "status")))
		var label := _status_rows.get(status_id) as Label
		if not is_instance_valid(label):
			continue
		var stacks := int(status.get("stacks", 1))
		var stack_text := " ×%d" % stacks if stacks > 1 else ""
		label.text = "%s%s %.0fs" % [str(status.get("name", "状态")), stack_text, float(status.get("remaining", 0.0))]


func _refresh_task() -> void:
	var task: Dictionary = RunState.current_task
	if task.is_empty():
		_task_title.text = "自由战斗"
		_task_meta.text = "未接取任务"
		_task_timer.text = "不限时"
		for child in _task_objectives.get_children():
			child.queue_free()
		_make_label(_task_objectives, "· 无任务目标", 11)
		return
	_task_title.text = "任务  " + str(task.get("title", "未命名任务"))
	_task_meta.text = "☆%d · %s" % [int(task.get("rank", 1)), str(task.get("category", "委托"))]
	_task_timer.text = RunState.get_task_time_text()
	for child in _task_objectives.get_children():
		child.queue_free()
	var objectives: Array = task.get("objectives", [])
	if objectives.is_empty() and not str(task.get("objective", "")).is_empty():
		objectives.append({"text": str(task.get("objective", ""))})
	if objectives.is_empty():
		_make_label(_task_objectives, "· 暂无目标说明", 11)
		return
	for objective in objectives:
		var objective_text := str(objective.get("text", objective.get("name", ""))) if objective is Dictionary else str(objective)
		var completed := bool(objective.get("completed", false)) if objective is Dictionary else false
		var marker := "✓ " if completed else "· "
		var label := _make_label(_task_objectives, marker + objective_text, 11)
		if completed:
			label.add_theme_color_override("font_color", Color("#9fe3b0"))


func _refresh_task_timer() -> void:
	_task_timer.text = RunState.get_task_time_text() if not RunState.current_task.is_empty() else "不限时"


func _bind_boss_timeline() -> void:
	_boss_timeline = null
	if not is_instance_valid(_bound_target):
		return
	var boss_node := _bound_target.get_parent()
	if is_instance_valid(boss_node):
		_boss_timeline = boss_node.get_node_or_null("TimelineController") as BossTimelineController


func _update_boss_cast() -> void:
	if not is_instance_valid(_boss_timeline) or not _boss_timeline.is_casting:
		_mechanic_panel.visible = false
		return
	_mechanic_panel.visible = true
	_mechanic_name.text = _boss_timeline.cast_name
	_mechanic_bar.max_value = maxf(0.1, _boss_timeline.cast_duration)
	_mechanic_bar.value = _boss_timeline.cast_duration - _boss_timeline.cast_remaining


func _update_player_cast() -> void:
	_player_cast_panel.visible = controller.is_casting()
	if not controller.is_casting():
		return
	_player_cast_name.text = "%s  %.1f秒" % [controller.get_cast_action_name(), controller.cast_remaining]
	_player_cast_bar.max_value = maxf(0.1, controller.cast_duration)
	_player_cast_bar.value = controller.cast_duration - controller.cast_remaining


func _refresh_statistics() -> void:
	if not is_instance_valid(statistics):
		return
	_stats_totals.text = "总伤害 %.0f · 承受 %.0f" % [statistics.total_damage, statistics.total_taken]
	for child in _stats_log.get_children():
		child.queue_free()
	for entry in statistics.get_recent_log(6):
		var line := _make_label(_stats_log, str(entry.get("text", "")), 9)
		line.add_theme_color_override("font_color", Color.from_string(str(entry.get("color", "#aab2c0")), Color("#aab2c0")))
	_refresh_statistics_dps()


func _refresh_statistics_dps() -> void:
	if is_instance_valid(statistics) and is_instance_valid(_stats_dps):
		_stats_dps.text = "DPS %.1f" % statistics.get_dps()


func _open_settings() -> void:
	if not is_instance_valid(controller):
		return
	_settings_open = true
	_waiting_action_id = ""
	_refresh_settings_list()
	_settings_hint.text = "选择技能，再按下新按键；冲突时自动互换。"
	_settings_overlay.visible = true
	get_tree().paused = true


func _close_settings() -> void:
	_settings_open = false
	_waiting_action_id = ""
	_settings_overlay.visible = false
	get_tree().paused = false


func _refresh_settings_list() -> void:
	for child in _settings_list.get_children():
		child.queue_free()
	for action_id in controller.get_action_ids():
		var button := Button.new()
		button.text = "%s    %s" % [controller.get_action_hotkey(action_id), controller.get_action_name(action_id)]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 38)
		button.pressed.connect(_select_action_for_rebind.bind(action_id))
		_settings_list.add_child(button)
	var target_button := Button.new()
	target_button.text = "%s    切换目标" % controller.get_target_cycle_hotkey()
	target_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	target_button.custom_minimum_size = Vector2(0, 38)
	target_button.pressed.connect(_select_action_for_rebind.bind("__target_cycle"))
	_settings_list.add_child(target_button)


func _select_action_for_rebind(action_id: String) -> void:
	_waiting_action_id = action_id
	var binding_name := "切换目标" if action_id == "__target_cycle" else controller.get_action_name(action_id)
	_settings_hint.text = "请按下「%s」的新按键（Esc 取消）。" % binding_name


func _on_restore_keybindings() -> void:
	controller.restore_default_keybindings()
	_waiting_action_id = ""
	_settings_hint.text = "已恢复默认按键。"
	_refresh_settings_list()


func _format_number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value
