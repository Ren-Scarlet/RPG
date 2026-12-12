extends Node2D
## 据点地图环境：负责地面、道路、建筑碰撞和设施交互区域。

signal interaction_available(interaction_id: String, display_name: String)
signal interaction_unavailable(interaction_id: String)

const MAP_SIZE := Vector2(1800.0, 1200.0)


func _ready() -> void:
	_build_ground()
	_build_paths()
	_build_boundaries()
	_build_facilities()


func _build_ground() -> void:
	var ground := Polygon2D.new()
	ground.color = Color("#344b3d")
	ground.polygon = PackedVector2Array([
		Vector2.ZERO,
		Vector2(MAP_SIZE.x, 0),
		MAP_SIZE,
		Vector2(0, MAP_SIZE.y)
	])
	add_child(ground)

	_add_rect_visual(Vector2(900, 600), Vector2(720, 430), Color("#59634f"), 0.0)
	_add_rect_visual(Vector2(900, 600), Vector2(650, 360), Color("#737260"), 0.0)
	_add_rect_visual(Vector2(900, 600), Vector2(500, 240), Color("#817c68"), 0.0)


func _build_paths() -> void:
	_add_rect_visual(Vector2(900, 260), Vector2(1800, 110), Color("#756e5d"), 0.0)
	_add_rect_visual(Vector2(900, 850), Vector2(1800, 100), Color("#756e5d"), 0.0)
	_add_rect_visual(Vector2(900, 555), Vector2(130, 590), Color("#756e5d"), 0.0)
	_add_rect_visual(Vector2(900, 555), Vector2(112, 570), Color("#817b68"), 0.0)


func _build_boundaries() -> void:
	_create_solid(Vector2(-30, MAP_SIZE.y / 2.0), Vector2(60, MAP_SIZE.y), Color("#26372d"))
	_create_solid(Vector2(MAP_SIZE.x + 30, MAP_SIZE.y / 2.0), Vector2(60, MAP_SIZE.y), Color("#26372d"))
	_create_solid(Vector2(MAP_SIZE.x / 2.0, -30), Vector2(MAP_SIZE.x, 60), Color("#26372d"))
	_create_solid(Vector2(MAP_SIZE.x / 2.0, MAP_SIZE.y + 30), Vector2(MAP_SIZE.x, 60), Color("#26372d"))


func _build_facilities() -> void:
	_create_facility(
		"task_board",
		"任务板",
		Vector2(470, 350),
		Vector2(300, 190),
		Color("#72543f"),
		Vector2(470, 485)
	)
	_create_facility(
		"departure",
		"任务出发点",
		Vector2(1330, 350),
		Vector2(300, 190),
		Color("#526b70"),
		Vector2(1330, 485)
	)


func _create_facility(
	interaction_id: String,
	display_name: String,
	facility_position: Vector2,
	facility_size: Vector2,
	facility_color: Color,
	interaction_position: Vector2
) -> void:
	var building := StaticBody2D.new()
	building.position = facility_position
	building.collision_layer = 1
	building.collision_mask = 0

	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = facility_size
	collision.shape = rectangle
	building.add_child(collision)

	var visual := Polygon2D.new()
	visual.color = facility_color
	visual.polygon = _rectangle_points(facility_size)
	building.add_child(visual)

	var roof := Polygon2D.new()
	roof.color = facility_color.lightened(0.18)
	roof.polygon = PackedVector2Array([
		Vector2(-facility_size.x * 0.58, -facility_size.y * 0.5),
		Vector2(0, -facility_size.y * 0.82),
		Vector2(facility_size.x * 0.58, -facility_size.y * 0.5)
	])
	building.add_child(roof)

	var sign := Label.new()
	sign.text = display_name
	sign.position = Vector2(-facility_size.x / 2.0, -18)
	sign.size = Vector2(facility_size.x, 36)
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sign.add_theme_font_size_override("font_size", 23)
	building.add_child(sign)
	add_child(building)

	_create_interaction_area(interaction_id, display_name, interaction_position)


func _create_interaction_area(
	interaction_id: String,
	display_name: String,
	area_position: Vector2
) -> void:
	var area := Area2D.new()
	area.position = area_position
	area.collision_layer = 0
	area.collision_mask = 2
	area.monitoring = true

	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 82.0
	collision.shape = circle
	area.add_child(collision)

	area.body_entered.connect(_on_interactable_body_entered.bind(interaction_id, display_name))
	area.body_exited.connect(_on_interactable_body_exited.bind(interaction_id))
	add_child(area)


func _on_interactable_body_entered(
	body: Node2D,
	interaction_id: String,
	display_name: String
) -> void:
	if body is CharacterBody2D:
		interaction_available.emit(interaction_id, display_name)


func _on_interactable_body_exited(body: Node2D, interaction_id: String) -> void:
	if body is CharacterBody2D:
		interaction_unavailable.emit(interaction_id)


func _add_rect_visual(
	rect_position: Vector2,
	rect_size: Vector2,
	rect_color: Color,
	rotation_degrees: float
) -> void:
	var visual := Polygon2D.new()
	visual.position = rect_position
	visual.rotation_degrees = rotation_degrees
	visual.color = rect_color
	visual.polygon = _rectangle_points(rect_size)
	add_child(visual)


func _create_solid(
	solid_position: Vector2,
	solid_size: Vector2,
	solid_color: Color
) -> void:
	var body := StaticBody2D.new()
	body.position = solid_position
	body.collision_layer = 1
	body.collision_mask = 0

	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = solid_size
	collision.shape = rectangle
	body.add_child(collision)

	var visual := Polygon2D.new()
	visual.color = solid_color
	visual.polygon = _rectangle_points(solid_size)
	body.add_child(visual)
	add_child(body)


func _rectangle_points(rect_size: Vector2) -> PackedVector2Array:
	var half := rect_size / 2.0
	return PackedVector2Array([
		Vector2(-half.x, -half.y),
		Vector2(half.x, -half.y),
		Vector2(half.x, half.y),
		Vector2(-half.x, half.y)
	])
