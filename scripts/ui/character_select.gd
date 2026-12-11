extends Control
## 角色选择界面：从独立 JSON 数据读取角色，不在界面脚本中写死角色内容。

const CHARACTER_DATA_PATH := "res://data/characters/characters.json"
const GAME_SCENE: PackedScene = preload("res://scenes/game/Game.tscn")
const START_MENU_SCENE: PackedScene = preload("res://scenes/ui/StartMenu.tscn")

var characters: Array = []
var selected_character: Dictionary = {}

var character_list: VBoxContainer
var character_name_label: Label
var character_description_label: Label
var confirm_button: Button


func _ready() -> void:
	_load_characters()
	_build_interface()
	_refresh_selection()


func _load_characters() -> void:
	if not FileAccess.file_exists(CHARACTER_DATA_PATH):
		push_warning("角色数据文件不存在：" + CHARACTER_DATA_PATH)
		return

	var file := FileAccess.open(CHARACTER_DATA_PATH, FileAccess.READ)
	if file == null:
		push_warning("无法读取角色数据文件：" + CHARACTER_DATA_PATH)
		return

	var parsed_data = JSON.parse_string(file.get_as_text())
	if not parsed_data is Array:
		push_warning("角色数据格式错误：顶层内容必须是数组。")
		return

	for entry in parsed_data:
		if entry is Dictionary and entry.has("id") and entry.has("name"):
			characters.append(entry)


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#151923")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 18)
	page.add_theme_constant_override("margin_left", 48)
	page.add_theme_constant_override("margin_top", 32)
	page.add_theme_constant_override("margin_right", 48)
	page.add_theme_constant_override("margin_bottom", 32)
	add_child(page)

	var title := Label.new()
	title.text = "选择角色"
	title.add_theme_font_size_override("font_size", 34)
	page.add_child(title)

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 24)
	page.add_child(content)

	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(360, 0)
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(list_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_child(scroll)

	character_list = VBoxContainer.new()
	character_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	character_list.add_theme_constant_override("separation", 8)
	scroll.add_child(character_list)

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(detail_panel)

	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 16)
	detail_panel.add_child(details)

	character_name_label = Label.new()
	character_name_label.text = "尚未选择角色"
	character_name_label.add_theme_font_size_override("font_size", 28)
	details.add_child(character_name_label)

	character_description_label = Label.new()
	character_description_label.text = "请从左侧选择一个角色。"
	character_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(character_description_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(spacer)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 12)
	page.add_child(footer)

	var back_button := Button.new()
	back_button.text = "返回"
	back_button.custom_minimum_size = Vector2(120, 48)
	back_button.pressed.connect(_on_back_pressed)
	footer.add_child(back_button)

	confirm_button = Button.new()
	confirm_button.text = "确认选择"
	confirm_button.custom_minimum_size = Vector2(180, 48)
	confirm_button.disabled = true
	confirm_button.pressed.connect(_on_confirm_pressed)
	footer.add_child(confirm_button)

	_build_character_list()


func _build_character_list() -> void:
	for child in character_list.get_children():
		child.queue_free()

	if characters.is_empty():
		var empty_label := Label.new()
		empty_label.text = "目前还没有可选择的角色。\n角色将在游戏框架完成后添加。"
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		character_list.add_child(empty_label)
		return

	for character in characters:
		var character_button := Button.new()
		character_button.text = str(character.get("name", "未命名角色"))
		character_button.custom_minimum_size = Vector2(0, 52)
		character_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		character_button.pressed.connect(_on_character_pressed.bind(character))
		character_list.add_child(character_button)


func _on_character_pressed(character: Dictionary) -> void:
	selected_character = character
	_refresh_selection()


func _refresh_selection() -> void:
	if not is_node_ready():
		return

	var has_selection := not selected_character.is_empty()
	confirm_button.disabled = not has_selection

	if has_selection:
		character_name_label.text = str(selected_character.get("name", "未命名角色"))
		character_description_label.text = str(selected_character.get("description", "暂无介绍。"))
	else:
		character_name_label.text = "尚未选择角色"
		character_description_label.text = "请从左侧选择一个角色。"


func _on_back_pressed() -> void:
	get_tree().change_scene_to_packed(START_MENU_SCENE)


func _on_confirm_pressed() -> void:
	if selected_character.is_empty():
		return

	get_tree().root.set_meta("selected_character", selected_character)
	get_tree().change_scene_to_packed(GAME_SCENE)
