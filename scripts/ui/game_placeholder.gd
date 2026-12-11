extends Control
## 当前阶段的游戏入口占位界面。后续实际游戏场景完成后替换此内容。

func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color("#151923")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	center.add_child(layout)

	var title := Label.new()
	title.text = "已进入游戏"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	layout.add_child(title)

	var selected_character: Dictionary = {}
	if get_tree().root.has_meta("selected_character"):
		var value = get_tree().root.get_meta("selected_character")
		if value is Dictionary:
			selected_character = value

	var character_label := Label.new()
	if selected_character.is_empty():
		character_label.text = "当前没有角色数据"
	else:
		character_label.text = "当前角色：" + str(selected_character.get("name", "未命名角色"))
	character_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(character_label)
