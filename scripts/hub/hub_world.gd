extends Node2D
## 据点设施：在共用方形地面上放置四个简单交互标记。

signal interaction_available(interaction_id: String, display_name: String)
signal interaction_unavailable(interaction_id: String)

const GROUND_SCENE: PackedScene = preload("res://scenes/maps/BasicGround.tscn")
const FACILITIES := [
	{"id": "smithy", "name": "铁匠铺", "position": Vector2(360, 360), "color": Color("#a8794d")},
	{"id": "task_board", "name": "任务板", "position": Vector2(1240, 360), "color": Color("#8b754b")},
	{"id": "shop", "name": "商店", "position": Vector2(360, 1240), "color": Color("#547f83")},
	{"id": "departure", "name": "任务出发点", "position": Vector2(1240, 1240), "color": Color("#665b91")}
]


func _ready() -> void:
	add_child(GROUND_SCENE.instantiate())
	for facility in FACILITIES:
		_create_facility(facility)


func _create_facility(facility: Dictionary) -> void:
	var facility_id := str(facility["id"])
	var display_name := str(facility["name"])
	var facility_position: Vector2 = facility["position"]
	var marker_color: Color = facility["color"]

	var marker := Polygon2D.new()
	marker.position = facility_position
	marker.color = marker_color
	marker.polygon = PackedVector2Array([
		Vector2(-64, -42), Vector2(64, -42),
		Vector2(64, 42), Vector2(-64, 42)
	])
	add_child(marker)

	var label := Label.new()
	label.text = display_name
	label.position = facility_position + Vector2(-110, -82)
	label.size = Vector2(220, 32)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	add_child(label)

	var area := Area2D.new()
	area.position = facility_position + Vector2(0, 92)
	area.collision_layer = 0
	area.collision_mask = 2
	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 82.0
	collision.shape = circle
	area.add_child(collision)
	area.body_entered.connect(_on_interaction_body_entered.bind(facility_id, display_name))
	area.body_exited.connect(_on_interaction_body_exited.bind(facility_id))
	add_child(area)


func _on_interaction_body_entered(body: Node2D, facility_id: String, display_name: String) -> void:
	if body is CharacterBody2D:
		interaction_available.emit(facility_id, display_name)


func _on_interaction_body_exited(body: Node2D, facility_id: String) -> void:
	if body is CharacterBody2D:
		interaction_unavailable.emit(facility_id)
