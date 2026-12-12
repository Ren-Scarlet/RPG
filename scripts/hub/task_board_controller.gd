extends Control
## 任务板：按星级筛选任务，任务内容由 JSON 数据驱动。

const TASK_DATA_PATH := "res://data/tasks/tasks.json"
const HUB_SCENE_PATH := "res://scenes/hub/Hub.tscn"

var tasks: Array[Dictionary] = []
var selected_rank: int = 1
var selected_task: Dictionary = {}

var task_list: VBoxContainer
var task_title_label: Label
var task_category_label: Label
var task_description_label: Label
var task_objective_label: Label
var task_status_label: Label
var accept_button: Button


func _ready() -> void:
	_load_tasks()
	_build_interface()
	_refresh_task_list()
	_refresh_task_details()


func _load_tasks() -> void:
	if not FileAccess.file_exists(TASK_DATA_PATH):
		push_error("任务数据文件不存在：" + TASK_DATA_PATH)
		return

	var file := FileAccess.open(TASK_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("无法读取任务数据文件：" + TASK_DATA_PATH)
		return

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_ARRAY:
		push_error("任务数据格式错误：顶层必须是数组。")
		return

	for entry in parsed:
		if entry is Dictionary and entry.has("id") and entry.has("rank") and entry.has("map_scene"):
			tasks.append(entry)


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#151923")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 48
	page.offset_top = 32
	page.offset_right = -48
	page.offset_bottom = -32
	page.add_theme_constant_override("separation", 18)
	add_child(page)

	var heading := Label.new()
	heading.text = "任务委托"
	heading.add_theme_font_size_override("font_size", 34)
	page.add_child(heading)

	var rank_row := HBoxContainer.new()
	rank_row.add_theme_constant_override("separation", 8)
	page.add_child(rank_row)

	for rank in range(1, 8):
		var rank_button := Button.new()
		rank_button.text = "☆%d" % rank
		rank_button.custom_minimum_size = Vector2(90, 44)
		rank_button.pressed.connect(_on_rank_selected.bind(rank))
		rank_row.add_child(rank_button)

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 20)
	page.add_child(content)

	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(390, 0)
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(list_panel)

	var list_layout := VBoxContainer.new()
	list_layout.add_theme_constant_override("separation", 10)
	list_panel.add_child(list_layout)

	var list_heading := Label.new()
	list_heading.text = "委托列表"
	list_heading.add_theme_font_size_override("font_size", 22)
	list_layout.add_child(list_heading)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_layout.add_child(scroll)

	task_list = VBoxContainer.new()
	task_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_list.add_theme_constant_override("separation", 8)
	scroll.add_child(task_list)

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(detail_panel)

	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 14)
	detail_panel.add_child(details)

	task_title_label = Label.new()
	task_title_label.text = "选择一项委托"
	task_title_label.add_theme_font_size_override("font_size", 28)
	details.add_child(task_title_label)

	task_category_label = Label.new()
	details.add_child(task_category_label)

	task_description_label = Label.new()
	task_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(task_description_label)

	task_objective_label = Label.new()
	task_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(task_objective_label)

	task_status_label = Label.new()
	task_status_label.add_theme_color_override("font_color", Color("#e8c879"))
	details.add_child(task_status_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(spacer)

	accept_button = Button.new()
	accept_button.text = "接取任务"
	accept_button.custom_minimum_size = Vector2(0, 52)
	accept_button.disabled = true
	accept_button.pressed.connect(_on_accept_pressed)
	details.add_child(accept_button)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(footer)

	var back_button := Button.new()
	back_button.text = "返回据点"
	back_button.custom_minimum_size = Vector2(150, 46)
	back_button.pressed.connect(_on_back_pressed)
	footer.add_child(back_button)


func _on_rank_selected(rank: int) -> void:
	selected_rank = rank
	selected_task.clear()
	_refresh_task_list()
	_refresh_task_details()


func _refresh_task_list() -> void:
	for child in task_list.get_children():
		child.queue_free()

	var rank_tasks: Array[Dictionary] = []
	for task in tasks:
		if int(task.get("rank", 0)) == selected_rank:
			rank_tasks.append(task)

	if rank_tasks.is_empty():
		var empty_label := Label.new()
		empty_label.text = "☆%d 星目前没有开放的委托。" % selected_rank
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		task_list.add_child(empty_label)
		return

	for task in rank_tasks:
		var task_button := Button.new()
		task_button.text = str(task.get("title", "未命名任务"))
		task_button.custom_minimum_size = Vector2(0, 52)
		task_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		task_button.pressed.connect(_on_task_selected.bind(task))
		task_list.add_child(task_button)


func _on_task_selected(task: Dictionary) -> void:
	selected_task = task
	_refresh_task_details()


func _refresh_task_details() -> void:
	if selected_task.is_empty():
		task_title_label.text = "选择一项委托"
		task_category_label.text = "星级：☆%d" % selected_rank
		task_description_label.text = "从左侧委托列表选择任务，查看详情。"
		task_objective_label.text = ""
		task_status_label.text = ""
		accept_button.disabled = true
		accept_button.text = "接取任务"
		return

	task_title_label.text = str(selected_task.get("title", "未命名任务"))
	task_category_label.text = "☆%d 星 · %s" % [
		int(selected_task.get("rank", 1)),
		str(selected_task.get("category", "普通委托"))
	]
	task_description_label.text = str(selected_task.get("description", "暂无任务说明。"))
	task_objective_label.text = "目标：" + str(selected_task.get("objective", "暂无目标说明。"))

	var already_accepted := RunState.has_accepted_task() and str(RunState.current_task.get("id", "")) == str(selected_task.get("id", ""))
	if already_accepted:
		task_status_label.text = "当前已接取此任务"
		accept_button.text = "已接取"
		accept_button.disabled = true
	else:
		task_status_label.text = "推荐等级：%d" % int(selected_task.get("recommended_level", 1))
		accept_button.text = "接取任务"
		accept_button.disabled = false


func _on_accept_pressed() -> void:
	if selected_task.is_empty():
		return

	RunState.accept_task(selected_task)
	_refresh_task_details()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(HUB_SCENE_PATH)
