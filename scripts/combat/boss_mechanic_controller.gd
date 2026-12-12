extends Node2D
class_name BossMechanicController
## 可复用的单次场地机制执行器：圆形、直线、扇形预警与判定。

var _active := false
var _remaining := 0.0
var _mechanic: Dictionary = {}
var _boss: CombatActor
var _origin := Vector2.ZERO
var _target_position := Vector2.ZERO
var _direction := Vector2.RIGHT


func start_mechanic(data: Dictionary, boss: CombatActor) -> void:
	_mechanic = data.duplicate(true)
	_boss = boss
	var players := get_tree().get_nodes_in_group("combat_actors")
	var target_actor: CombatActor
	for actor in players:
		if actor is CombatActor and actor.faction == &"player" and actor.is_alive():
			target_actor = actor
			break
	if not is_instance_valid(target_actor):
		return
	_origin = boss.get_world_position()
	_target_position = target_actor.get_world_position()
	_direction = (_target_position - _origin).normalized()
	var shape := str(_mechanic.get("shape", "circle"))
	global_position = _target_position if shape == "circle" else _origin
	_remaining = maxf(0.1, float(_mechanic.get("cast_time", 2.0)))
	_active = true
	queue_redraw()


func _process(delta: float) -> void:
	if not _active:
		return
	_remaining = maxf(0.0, _remaining - delta)
	queue_redraw()
	if _remaining <= 0.0:
		_resolve()
		_active = false
		queue_redraw()


func _draw() -> void:
	if not _active:
		return
	var color := Color(1.0, 0.18, 0.12, 0.32)
	var edge := Color(1.0, 0.45, 0.25, 0.95)
	match str(_mechanic.get("shape", "circle")):
		"circle":
			var radius := float(_mechanic.get("radius", 140.0))
			draw_circle(Vector2.ZERO, radius, color)
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, edge, 4.0)
		"line":
			var length := float(_mechanic.get("length", 650.0))
			var width := float(_mechanic.get("width", 100.0))
			var points := _line_polygon(length, width)
			draw_colored_polygon(points, color)
			draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), edge, 4.0)
		"cone":
			var length := float(_mechanic.get("length", 420.0))
			var half_angle := deg_to_rad(float(_mechanic.get("angle", 70.0)) * 0.5)
			var points := PackedVector2Array([Vector2.ZERO])
			for index in range(33):
				var angle := lerpf(-half_angle, half_angle, float(index) / 32.0)
				points.append(Vector2.RIGHT.rotated(_direction.angle() + angle) * length)
			points.append(Vector2.ZERO)
			draw_colored_polygon(points, color)
			draw_polyline(points, edge, 4.0)


func _line_polygon(length: float, width: float) -> PackedVector2Array:
	var direction := _direction
	var side := direction.orthogonal() * width * 0.5
	var end := direction * length
	return PackedVector2Array([-side, side, end + side, end - side])


func _resolve() -> void:
	var damage := float(_mechanic.get("damage", 180.0))
	for actor in get_tree().get_nodes_in_group("combat_actors"):
		if not actor is CombatActor or actor.faction != &"player" or not actor.is_alive():
			continue
		var position: Vector2 = actor.get_world_position()
		var hit := false
		match str(_mechanic.get("shape", "circle")):
			"circle":
				hit = position.distance_to(_target_position) <= float(_mechanic.get("radius", 140.0))
			"line":
				var closest := Geometry2D.get_closest_point_to_segment(position, _origin, _origin + _direction * float(_mechanic.get("length", 650.0)))
				hit = position.distance_to(closest) <= float(_mechanic.get("width", 100.0)) * 0.5
			"cone":
				var offset := position - _origin
				var half_angle := deg_to_rad(float(_mechanic.get("angle", 70.0)) * 0.5)
				hit = offset.length() <= float(_mechanic.get("length", 420.0)) and absf(_direction.angle_to(offset)) <= half_angle
		if hit:
			actor.take_damage(damage, _boss)

func cancel_mechanic() -> void:
	_active = false
	_remaining = 0.0
	queue_redraw()
