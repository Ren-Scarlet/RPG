extends Control
## 玩家据点：提供设施入口，并连接任务板与任务出发点。

const TASK_BOARD_SCENE_PATH := "res://scenes/hub/TaskBoard.tscn"

var departure_button: Button
var departure_status: Label


func _ready() -> void:
	_build_hub()
	_refresh_departure_point()


func _build_hub() -> void:
	var background := ColorRect.new()
	background.color = Color("#171c27")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 64
	page.offset_top = 48
	page.offset_right = -64
	page.offset_bottom = -48
	page.add_theme_constant_override("separation", 24)
	add_child(page)

	var heading := Label.new()
	heading.text = "玩家据点"
	heading.add_theme_font_size_override("font_size", 36)
	page.add_child(heading)

	var subtitle := Label.new()
	var character: Dictionary = get_tree().root.get_meta("selected_character", {})
	var character_name := str(character.get("name", "测试冒险者"))
	subtitle.text = "欢迎回来，%s。整备完成后即可出发。" % character_name
	subtitle.add_theme_color_override("font_color", Color("#aab2c5"))
	page.add_child(subtitle)

	var facility_grid := GridContainer.new()
	facility_grid.columns = 2
	facility_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	facility_grid.add_theme_constant_override("h_separation", 20)
	facility_grid.add_theme_constant_override("v_separation", 20)
	page.add_child(facility_grid)

	facility_grid.add_child(_create_facility_panel(
		"铁匠铺",
		"装备制作与强化功能将在后续阶段开放。",
		"暂未开放",
		Callable(),
		false
	))
	facility_grid.add_child(_create_facility_panel(
		"任务板",
		"按委托星级查看任务，选择并接取本次狩猎。",
		"查看委托",
		_on_task_board_pressed
	))
	facility_grid.add_child(_create_facility_panel(
		"商店",
		"购买与出售功能将在后续阶段开放。",
		"暂未开放",
		Callable(),
		false
	))

	var departure_panel := _create_facility_panel(
		"任务出发点",
		"从这里进入当前已接取任务对应的副本。",
		"前往副本",
		_on_departure_pressed
	)
	facility_grid.add_child(departure_panel)
	departure_button = departure_panel.get_node("Layout/ActionButton") as Button
	departure_status = departure_panel.get_node("Layout/Status") as Label


func _create_facility_panel(
	facility_name: String,
	description: String,
	button_text: String,
	action: Callable,
	enabled: bool = true
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(400, 190)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#252d3b")
	panel_style.border_color = Color("#46536a")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 24
	panel_style.content_margin_top = 18
	panel_style.content_margin_right = 24
	panel_style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", panel_style)

	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)

	var title := Label.new()
	title.text = facility_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	layout.add_child(title)

	var status := Label.new()
	status.name = "Status"
	status.text = description
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_color", Color("#aab2c5"))
	layout.add_child(status)

	var button := Button.new()
	button.name = "ActionButton"
	button.text = button_text
	button.custom_minimum_size = Vector2(0, 42)
	button.disabled = not enabled
	if enabled and action.is_valid():
		button.pressed.connect(action)
	layout.add_child(button)

	return panel


func _refresh_departure_point() -> void:
	if departure_button == null:
		return

	var has_task := RunState.has_accepted_task()
	departure_button.disabled = not has_task

	if has_task:
		var task_title := str(RunState.current_task.get("title", "已接取任务"))
		departure_button.text = "出发：%s" % task_title
		departure_status.text = "已接取委托，可以前往对应副本。"
	else:
		departure_button.text = "尚未接取任务"
		departure_status.text = "请先前往任务板接取委托。"


func _on_task_board_pressed() -> void:
	get_tree().change_scene_to_file(TASK_BOARD_SCENE_PATH)


func _on_departure_pressed() -> void:
	if not RunState.has_accepted_task():
		return

	var map_scene_path := str(RunState.current_task.get("map_scene", ""))
	if map_scene_path.is_empty() or not ResourceLoader.exists(map_scene_path):
		push_error("当前任务没有有效的副本场景：" + map_scene_path)
		return

	get_tree().change_scene_to_file(map_scene_path)
