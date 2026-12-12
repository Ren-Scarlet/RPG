extends Node
class_name CombatTargetController
## 目标选择唯一实现：当前目标、焦点目标与敌对目标列表均由此模块维护。
signal target_changed(target: CombatActor)
signal focus_target_changed(target: CombatActor)
signal targets_changed
var current_target: CombatActor
var focus_target: CombatActor
var _tracked_hostiles: Dictionary = {}


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	get_tree().node_removed.connect(_on_node_removed)
	for node in get_tree().get_nodes_in_group("combat_actors"):
		_register_actor(node)


func _on_node_added(node: Node) -> void:
	if node is CombatActor:
		call_deferred("_register_actor", node)


func _on_node_removed(node: Node) -> void:
	if node is CombatActor and _tracked_hostiles.erase(node.get_instance_id()):
		targets_changed.emit()


func _register_actor(node: Node) -> void:
	if not node is CombatActor:
		return
	var actor := node as CombatActor
	var actor_id := actor.get_instance_id()
	if actor.faction != &"enemy" or _tracked_hostiles.has(actor_id):
		return
	_tracked_hostiles[actor_id] = weakref(actor)
	if not actor.defeated.is_connected(_on_hostile_defeated):
		actor.defeated.connect(_on_hostile_defeated)
	targets_changed.emit()


func _on_hostile_defeated(_actor: CombatActor) -> void:
	targets_changed.emit()
func get_hostile_targets() -> Array[CombatActor]:
	var targets: Array[CombatActor] = []
	for node in get_tree().get_nodes_in_group("combat_actors"):
		if node is CombatActor and node.faction == &"enemy" and node.is_alive():
			targets.append(node)
	targets.sort_custom(func(a: CombatActor, b: CombatActor) -> bool:
		return a.get_instance_id() < b.get_instance_id()
	)
	return targets

func cycle_target() -> void:
	var targets := get_hostile_targets()
	if targets.is_empty():
		set_target(null)
		return
	var index := targets.find(current_target)
	set_target(targets[(index + 1) % targets.size()])

func select_at(world_position: Vector2) -> void:
	var nearest: CombatActor
	var nearest_distance := INF
	for actor in get_hostile_targets():
		var distance := actor.get_world_position().distance_to(world_position)
		if distance <= actor.target_radius and distance < nearest_distance:
			nearest = actor
			nearest_distance = distance
	if is_instance_valid(nearest):
		set_target(nearest)

func set_target(target: CombatActor) -> void:
	if is_instance_valid(target) and not target.is_alive():
		target = null
	if current_target == target:
		return
	if is_instance_valid(current_target):
		current_target.set_selected(false)
	current_target = target
	if is_instance_valid(current_target):
		current_target.set_selected(true)
	target_changed.emit(current_target)

func set_focus_to_current() -> bool:
	if not is_instance_valid(current_target) or not current_target.is_alive():
		return false
	focus_target = current_target
	focus_target_changed.emit(focus_target)
	return true

func validate_targets() -> void:
	if current_target != null and (not is_instance_valid(current_target) or not current_target.is_alive()):
		set_target(null)
	if focus_target != null and (not is_instance_valid(focus_target) or not focus_target.is_alive()):
		focus_target = null
		focus_target_changed.emit(null)

func clear_targets() -> void:
	if current_target != null:
		set_target(null)
	if focus_target != null:
		focus_target = null
		focus_target_changed.emit(null)
