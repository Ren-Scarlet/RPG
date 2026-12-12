extends Node2D
class_name BossMechanicController
## 可复用场地机制库：支持多个独立预警同时存在，并统一结算/取消。
var _active_mechanics: Array[Dictionary] = []

func start_mechanic(data: Dictionary, boss: CombatActor) -> bool:
	if not is_instance_valid(boss) or not boss.is_alive():
		return false
	var shape := str(data.get("shape", "circle"))
	if not ["circle", "line", "cone"].has(shape):
		push_warning("未支持的 Boss 机制形状：%s" % shape)
		return false
	var target := _find_target(boss)
	if not is_instance_valid(target):
		return false
	var origin := boss.get_world_position()
	var target_position := target.get_world_position()
	var entry := {
		"data": data.duplicate(true),
		"boss": boss,
		"origin": origin,
		"target": target_position,
		"direction": (target_position - origin).normalized(),
		"remaining": maxf(0.0, float(data.get("cast_time", 2.0)))
	}
	if float(entry["remaining"]) <= 0.0:
		_resolve_mechanic(entry)
	else:
		_active_mechanics.append(entry)
		queue_redraw()
	return true

func _find_target(boss: CombatActor) -> CombatActor:
	var nearest: CombatActor
	var nearest_distance := INF
	for node in get_tree().get_nodes_in_group("combat_actors"):
		if not node is CombatActor or node.faction != &"player" or not node.is_alive():
			continue
		var distance := boss.get_world_position().distance_to(node.get_world_position())
		if distance < nearest_distance:
			nearest = node
			nearest_distance = distance
	return nearest

func _process(delta: float) -> void:
	for index in range(_active_mechanics.size() - 1, -1, -1):
		var entry: Dictionary = _active_mechanics[index]
		var boss := entry.get("boss") as CombatActor
		if not is_instance_valid(boss) or not boss.is_alive():
			_active_mechanics.remove_at(index)
			continue
		entry["remaining"] = maxf(0.0, float(entry["remaining"]) - delta)
		if float(entry["remaining"]) <= 0.0:
			_resolve_mechanic(entry)
			_active_mechanics.remove_at(index)
		else:
			_active_mechanics[index] = entry
	queue_redraw()

func _draw() -> void:
	for entry in _active_mechanics:
		var data: Dictionary = entry["data"]
		var origin: Vector2 = entry["origin"]
		var target: Vector2 = entry["target"]
		var direction: Vector2 = entry["direction"]
		var fill := Color(1.0, 0.18, 0.12, 0.32)
		var edge := Color(1.0, 0.45, 0.25, 0.95)
		match str(data.get("shape", "circle")):
			"circle":
				var radius := float(data.get("radius", 140.0))
				var center := to_local(target)
				draw_circle(center, radius, fill)
				draw_arc(center, radius, 0.0, TAU, 64, edge, 4.0)
			"line":
				var points := _line_polygon(origin, direction, float(data.get("length", 650.0)), float(data.get("width", 100.0)))
				draw_colored_polygon(points, fill)
				draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), edge, 4.0)
			"cone":
				var length := float(data.get("length", 420.0))
				var half_angle := deg_to_rad(float(data.get("angle", 70.0)) * 0.5)
				var points := PackedVector2Array([to_local(origin)])
				for point_index in range(33):
					var angle := lerpf(-half_angle, half_angle, float(point_index) / 32.0)
					var world_point := origin + Vector2.RIGHT.rotated(direction.angle() + angle) * length
					points.append(to_local(world_point))
				points.append(to_local(origin))
				draw_colored_polygon(points, fill)
				draw_polyline(points, edge, 4.0)

func _line_polygon(origin: Vector2, direction: Vector2, length: float, width: float) -> PackedVector2Array:
	var side := direction.orthogonal() * width * 0.5
	var end := origin + direction * length
	return PackedVector2Array([
		to_local(origin - side), to_local(origin + side),
		to_local(end + side), to_local(end - side)
	])

func _resolve_mechanic(entry: Dictionary) -> void:
	var boss := entry.get("boss") as CombatActor
	if not is_instance_valid(boss) or not boss.is_alive():
		return
	var data: Dictionary = entry["data"]
	var origin: Vector2 = entry["origin"]
	var target: Vector2 = entry["target"]
	var direction: Vector2 = entry["direction"]
	var damage := maxf(0.0, float(data.get("damage", 180.0)))
	for node in get_tree().get_nodes_in_group("combat_actors"):
		if not node is CombatActor or node.faction != &"player" or not node.is_alive():
			continue
		var position: Vector2 = node.get_world_position()
		var hit := false
		match str(data.get("shape", "circle")):
			"circle":
				hit = position.distance_to(target) <= float(data.get("radius", 140.0))
			"line":
				var end := origin + direction * float(data.get("length", 650.0))
				var closest := Geometry2D.get_closest_point_to_segment(position, origin, end)
				hit = position.distance_to(closest) <= float(data.get("width", 100.0)) * 0.5
			"cone":
				var offset := position - origin
				var half_angle := deg_to_rad(float(data.get("angle", 70.0)) * 0.5)
				hit = offset.length() <= float(data.get("length", 420.0)) and absf(direction.angle_to(offset)) <= half_angle
		if hit:
			node.take_damage(damage, boss)

func cancel_mechanic() -> void:
	_active_mechanics.clear()
	queue_redraw()

func get_active_mechanic_count() -> int:
	return _active_mechanics.size()
