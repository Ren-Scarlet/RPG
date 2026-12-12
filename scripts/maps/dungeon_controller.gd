extends Node2D
## 测试副本流程：加载共用方形地面、生成障碍与玩家，并显示任务信息。

const PLAYER_SCENE: PackedScene = preload("res://scenes/characters/TestPlayer.tscn")
const GROUND_SCENE: PackedScene = preload("res://scenes/maps/BasicGround.tscn")
const MAP_SIZE := Vector2(1600.0, 1600.0)

var player: CharacterBody2D


func _ready() -> void:
	add_child(GROUND_SCENE.instantiate())
	_build_obstacles()
	_spawn_player()
	_build_hud()


func _build_obstacles() -> void:
	_create_obstacle(Vector2(520, 380), Vector2(190, 72))
	_create_obstacle(Vector2(1120, 330), Vector2(240, 86))
	_create_obstacle(Vector2(740, 1120), Vector2(110, 210))
	_create_obstacle(Vector2(1370, 980), Vector2(180, 110))


func _create_obstacle(obstacle_position: Vector2, obstacle_size: Vector2) -> void:
	var obstacle := StaticBody2D.new()
	obstacle.position = obstacle_position
	obstacle.collision_layer = 1
	obstacle.collision_mask = 0
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = obstacle_size
	collision.shape = rectangle
	obstacle.add_child(collision)
	var visual := Polygon2D.new()
	visual.color = Color("#465b49")
	visual.polygon = PackedVector2Array([
		Vector2(-obstacle_size.x / 2.0, -obstacle_size.y / 2.0),
		Vector2(obstacle_size.x / 2.0, -obstacle_size.y / 2.0),
		Vector2(obstacle_size.x / 2.0, obstacle_size.y / 2.0),
		Vector2(-obstacle_size.x / 2.0, obstacle_size.y / 2.0)
	])
	obstacle.add_child(visual)
	add_child(obstacle)


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate() as CharacterBody2D
	player.position = MAP_SIZE / 2.0
	add_child(player)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var interface := Control.new()
	interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(interface)
	var task_panel := PanelContainer.new()
	task_panel.position = Vector2(20, 20)
	task_panel.size = Vector2(360, 90)
	interface.add_child(task_panel)
	var task_label := Label.new()
	var task_title := str(RunState.current_task.get("title", "自由测试地图"))
	task_label.text = "当前任务：" + task_title + "\nWASD / 方向键移动"
	task_label.add_theme_font_size_override("font_size", 18)
	task_panel.add_child(task_label)
	var return_button := Button.new()
	return_button.text = "返回据点"
	return_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	return_button.offset_left = -160
	return_button.offset_top = 20
	return_button.offset_right = -20
	return_button.offset_bottom = 68
	return_button.pressed.connect(_on_return_pressed)
	interface.add_child(return_button)


func _on_return_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/hub/Hub.tscn")
