extends Node2D
## 测试副本：生成可碰撞的边界与障碍，并放入测试玩家。

const PLAYER_SCENE: PackedScene = preload("res://scenes/characters/TestPlayer.tscn")
const MAP_SIZE := Vector2(1800.0, 1200.0)

var player: CharacterBody2D


func _ready() -> void:
	_build_environment()
	_spawn_player()
	_build_hud()


func _build_environment() -> void:
	var floor_visual := Polygon2D.new()
	floor_visual.color = Color("#263b35")
	floor_visual.polygon = PackedVector2Array([
		Vector2.ZERO,
		Vector2(MAP_SIZE.x, 0),
		MAP_SIZE,
		Vector2(0, MAP_SIZE.y)
	])
	add_child(floor_visual)

	_create_grid_lines()
	_create_wall(Vector2(-24, MAP_SIZE.y / 2.0), Vector2(48, MAP_SIZE.y), Color("#526b5a"))
	_create_wall(Vector2(MAP_SIZE.x + 24, MAP_SIZE.y / 2.0), Vector2(48, MAP_SIZE.y), Color("#526b5a"))
	_create_wall(Vector2(MAP_SIZE.x / 2.0, -24), Vector2(MAP_SIZE.x, 48), Color("#526b5a"))
	_create_wall(Vector2(MAP_SIZE.x / 2.0, MAP_SIZE.y + 24), Vector2(MAP_SIZE.x, 48), Color("#526b5a"))

	_create_wall(Vector2(520, 380), Vector2(190, 72), Color("#465b49"))
	_create_wall(Vector2(1120, 330), Vector2(240, 86), Color("#465b49"))
	_create_wall(Vector2(740, 850), Vector2(110, 210), Color("#465b49"))
	_create_wall(Vector2(1370, 780), Vector2(180, 110), Color("#465b49"))


func _create_grid_lines() -> void:
	for x in range(0, int(MAP_SIZE.x) + 1, 100):
		var line := Polygon2D.new()
		line.color = Color(0.75, 0.88, 0.78, 0.045)
		line.polygon = PackedVector2Array([
			Vector2(x, 0), Vector2(x + 1, 0),
			Vector2(x + 1, MAP_SIZE.y), Vector2(x, MAP_SIZE.y)
		])
		add_child(line)

	for y in range(0, int(MAP_SIZE.y) + 1, 100):
		var line := Polygon2D.new()
		line.color = Color(0.75, 0.88, 0.78, 0.045)
		line.polygon = PackedVector2Array([
			Vector2(0, y), Vector2(MAP_SIZE.x, y),
			Vector2(MAP_SIZE.x, y + 1), Vector2(0, y + 1)
		])
		add_child(line)


func _create_wall(wall_position: Vector2, wall_size: Vector2, wall_color: Color) -> void:
	var wall := StaticBody2D.new()
	wall.position = wall_position
	wall.collision_layer = 1
	wall.collision_mask = 0

	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = wall_size
	collision.shape = rectangle
	wall.add_child(collision)

	var visual := Polygon2D.new()
	visual.color = wall_color
	visual.polygon = PackedVector2Array([
		Vector2(-wall_size.x / 2.0, -wall_size.y / 2.0),
		Vector2(wall_size.x / 2.0, -wall_size.y / 2.0),
		Vector2(wall_size.x / 2.0, wall_size.y / 2.0),
		Vector2(-wall_size.x / 2.0, wall_size.y / 2.0)
	])
	wall.add_child(visual)
	add_child(wall)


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
	task_panel.custom_minimum_size = Vector2(360, 90)
	interface.add_child(task_panel)

	var task_label := Label.new()
	var task_title := str(RunState.current_task.get("title", "自由测试地图"))
	task_label.text = "当前任务：" + task_title + "\nWASD / 方向键移动"
	task_label.add_theme_font_size_override("font_size", 18)
	task_panel.add_child(task_label)

	var return_button := Button.new()
	return_button.text = "返回据点"
	return_button.position = Vector2(0, 0)
	return_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	return_button.offset_left = -160
	return_button.offset_top = 20
	return_button.offset_right = -20
	return_button.offset_bottom = 68
	return_button.pressed.connect(_on_return_pressed)
	interface.add_child(return_button)


func _on_return_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/hub/Hub.tscn")
