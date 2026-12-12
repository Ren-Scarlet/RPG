extends Node2D
## 据点流程：生成玩家、显示互动提示并分发设施交互。

const PLAYER_SCENE: PackedScene = preload("res://scenes/characters/TestPlayer.tscn")
const TASK_BOARD_SCENE_PATH := "res://scenes/hub/TaskBoard.tscn"

@onready var world: Node2D = $World

var current_interaction_id := ""
var current_interaction_name := ""
var interaction_hint: Label
var status_label: Label
var player: CharacterBody2D


func _ready() -> void:
	world.interaction_available.connect(_on_interaction_available)
	world.interaction_unavailable.connect(_on_interaction_unavailable)
	_spawn_player()
	_build_hud()
	_update_hint()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		_interact()


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate() as CharacterBody2D
	player.position = RunState.get_hub_player_position() if RunState.has_saved_hub_player_position else Vector2(800, 800)
	add_child(player)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var header := PanelContainer.new()
	header.position = Vector2(20, 20)
	header.custom_minimum_size = Vector2(390, 76)
	layer.add_child(header)
	var header_layout := VBoxContainer.new()
	header.add_child(header_layout)
	var title := Label.new()
	title.text = "玩家据点"
	title.add_theme_font_size_override("font_size", 24)
	header_layout.add_child(title)
	var controls := Label.new()
	controls.text = "WASD / 方向键移动 · 靠近设施后按 E 互动"
	controls.add_theme_font_size_override("font_size", 13)
	header_layout.add_child(controls)

	var hint_panel := PanelContainer.new()
	hint_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint_panel.offset_left = -230
	hint_panel.offset_top = -82
	hint_panel.offset_right = 230
	hint_panel.offset_bottom = -24
	layer.add_child(hint_panel)
	var hint_layout := VBoxContainer.new()
	hint_panel.add_child(hint_layout)
	interaction_hint = Label.new()
	interaction_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interaction_hint.text = "在据点中自由移动"
	hint_layout.add_child(interaction_hint)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_color_override("font_color", Color("#e8c982"))
	hint_layout.add_child(status_label)


func _on_interaction_available(interaction_id: String, display_name: String) -> void:
	current_interaction_id = interaction_id
	current_interaction_name = display_name
	status_label.text = ""
	_update_hint()


func _on_interaction_unavailable(interaction_id: String) -> void:
	if current_interaction_id != interaction_id:
		return
	current_interaction_id = ""
	current_interaction_name = ""
	status_label.text = ""
	_update_hint()


func _update_hint() -> void:
	if interaction_hint == null:
		return
	if current_interaction_id.is_empty():
		interaction_hint.text = "在据点中自由移动"
	else:
		interaction_hint.text = "按 E 互动：%s" % current_interaction_name


func _interact() -> void:
	match current_interaction_id:
		"smithy":
			status_label.text = "铁匠铺暂未开放。"
		"task_board":
			_save_player_position()
			get_tree().change_scene_to_file(TASK_BOARD_SCENE_PATH)
		"shop":
			status_label.text = "商店暂未开放。"
		"departure":
			_depart_for_task()


func _depart_for_task() -> void:
	if not RunState.has_accepted_task():
		status_label.text = "请先在任务板接取委托。"
		return
	var map_scene_path := str(RunState.current_task.get("map_scene", ""))
	if map_scene_path.is_empty() or not ResourceLoader.exists(map_scene_path):
		status_label.text = "当前委托没有有效的副本场景。"
		push_error("当前任务没有有效的副本场景：" + map_scene_path)
		return
	_save_player_position()
	get_tree().change_scene_to_file(map_scene_path)


func _save_player_position() -> void:
	if is_instance_valid(player):
		RunState.save_hub_player_position(player.global_position)
