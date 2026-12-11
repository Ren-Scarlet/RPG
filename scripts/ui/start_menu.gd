extends Control
## 开始菜单：只负责显示入口并切换到角色选择界面。

const CHARACTER_SELECT_SCENE: PackedScene = preload("res://scenes/ui/CharacterSelect.tscn")


func _ready() -> void:
	_build_interface()


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#151923")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var layout := VBoxContainer.new()
	layout.custom_minimum_size = Vector2(420, 0)
	layout.add_theme_constant_override("separation", 24)
	center.add_child(layout)

	var title := Label.new()
	title.text = "幻想狩猎 RPG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	layout.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "冒险，即将开始"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color("#aab2c5"))
	layout.add_child(subtitle)

	var start_button := Button.new()
	start_button.text = "开始游戏"
	start_button.custom_minimum_size = Vector2(0, 56)
	start_button.add_theme_font_size_override("font_size", 22)
	start_button.pressed.connect(_on_start_pressed)
	layout.add_child(start_button)


func _on_start_pressed() -> void:
	get_tree().change_scene_to_packed(CHARACTER_SELECT_SCENE)
