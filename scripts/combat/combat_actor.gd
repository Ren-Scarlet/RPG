extends Node
class_name CombatActor
## 战斗单位唯一状态源：生命、职业资源、状态效果与仇恨均由单位自身持有。

signal health_changed(current_hp: float, maximum_hp: float)
signal resource_changed(current: float, maximum: float, resource_name: String)
signal status_changed
signal enmity_changed
signal damaged(amount: float, source: CombatActor)
signal defeated(actor: CombatActor)

@export var display_name := "未命名目标"
@export var faction: StringName = &"enemy"
@export var max_hp := 1000.0
@export var target_radius := 40.0
@export var is_boss := false
@export var resource_name := "职业资源"
@export var max_resource := 100.0
@export var initial_resource := 0.0
@export var resource_regen_per_second := 0.0

var current_hp := 0.0
var current_resource := 0.0
var statuses: Dictionary = {}
var enmity: Dictionary = {}
var _entity: Node2D


func _ready() -> void:
	_entity = get_parent() as Node2D
	if _entity == null:
		push_error("CombatActor 必须作为 Node2D 战斗单位的子节点。")
		return
	current_hp = max_hp
	current_resource = clampf(initial_resource, 0.0, max_resource)
	add_to_group("combat_actors")
	if is_boss:
		add_to_group("bosses")
	health_changed.emit(current_hp, max_hp)
	resource_changed.emit(current_resource, max_resource, resource_name)


func _process(delta: float) -> void:
	if resource_regen_per_second > 0.0 and current_resource < max_resource:
		set_resource(current_resource + resource_regen_per_second * delta)
	var expired: Array[String] = []
	for status_id in statuses.keys():
		var status: Dictionary = statuses[status_id]
		status["remaining"] = maxf(0.0, float(status["remaining"]) - delta)
		status["tick_remaining"] = float(status.get("tick_remaining", 0.0)) - delta
		var interval := float(status.get("interval", 0.0))
		while interval > 0.0 and float(status["tick_remaining"]) <= 0.0 and float(status["remaining"]) > 0.0:
			status["tick_remaining"] = float(status["tick_remaining"]) + interval
			_apply_status_tick(status)
		if float(status["remaining"]) <= 0.0:
			expired.append(status_id)
		else:
			statuses[status_id] = status
	for status_id in expired:
		statuses.erase(status_id)
	if not expired.is_empty():
		status_changed.emit()


func get_world_position() -> Vector2:
	return _entity.global_position if is_instance_valid(_entity) else Vector2.ZERO


func is_alive() -> bool:
	return is_instance_valid(_entity) and current_hp > 0.0


func get_outgoing_damage_multiplier() -> float:
	var multiplier := 1.0
	for status in statuses.values():
		if str(status.get("stat", "")) == "outgoing_damage":
			multiplier *= float(status.get("modifier", 1.0))
	return multiplier


func get_incoming_damage_multiplier() -> float:
	var multiplier := 1.0
	for status in statuses.values():
		if str(status.get("stat", "")) == "incoming_damage":
			multiplier *= float(status.get("modifier", 1.0))
	return multiplier


func take_damage(amount: float, source: CombatActor = null) -> void:
	if not is_alive() or amount <= 0.0:
		return
	var resolved_amount := amount * get_incoming_damage_multiplier()
	if is_instance_valid(source):
		resolved_amount *= source.get_outgoing_damage_multiplier()
	current_hp = maxf(0.0, current_hp - resolved_amount)
	if is_instance_valid(source):
		add_enmity(source, resolved_amount)
	health_changed.emit(current_hp, max_hp)
	damaged.emit(resolved_amount, source)
	if current_hp <= 0.0:
		_entity.modulate = Color(0.45, 0.45, 0.45, 1.0)
		defeated.emit(self)


func heal(amount: float) -> void:
	if not is_alive() or amount <= 0.0:
		return
	current_hp = minf(max_hp, current_hp + amount)
	health_changed.emit(current_hp, max_hp)


func configure_resource(name: String, maximum: float, initial: float, regeneration: float) -> void:
	resource_name = name
	max_resource = maxf(0.0, maximum)
	resource_regen_per_second = maxf(0.0, regeneration)
	set_resource(initial)


func set_resource(value: float) -> void:
	current_resource = clampf(value, 0.0, max_resource)
	resource_changed.emit(current_resource, max_resource, resource_name)


func spend_resource(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if current_resource < amount:
		return false
	set_resource(current_resource - amount)
	return true


func apply_status(data: Dictionary) -> void:
	var status_id := str(data.get("id", ""))
	if status_id.is_empty():
		return
	var duration := maxf(0.0, float(data.get("duration", 0.0)))
	if duration <= 0.0:
		return
	statuses[status_id] = {
		"name": str(data.get("name", status_id)),
		"kind": str(data.get("kind", "buff")),
		"stat": str(data.get("stat", "")),
		"modifier": float(data.get("modifier", 1.0)),
		"remaining": duration,
		"duration": duration,
		"potency": float(data.get("potency", 0.0)),
		"interval": maxf(0.0, float(data.get("interval", 0.0))),
		"tick_remaining": maxf(0.0, float(data.get("interval", 0.0))),
		"source": data.get("source", null)
	}
	status_changed.emit()


func _apply_status_tick(status: Dictionary) -> void:
	var potency := float(status.get("potency", 0.0))
	match str(status.get("kind", "")):
		"dot":
			take_damage(potency, status.get("source") as CombatActor)
		"hot":
			heal(potency)


func add_enmity(source: CombatActor, amount: float) -> void:
	if not is_instance_valid(source) or amount <= 0.0:
		return
	var key := str(source.get_instance_id())
	enmity[key] = {
		"actor": weakref(source),
		"value": float(enmity.get(key, {}).get("value", 0.0)) + amount
	}
	enmity_changed.emit()


func get_enmity_list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in enmity.values():
		var reference: WeakRef = entry.get("actor")
		var actor = reference.get_ref() if reference != null else null
		if is_instance_valid(actor) and actor.is_alive():
			result.append({"actor": actor, "value": float(entry["value"])})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["value"]) > float(b["value"])
	)
	return result


func get_status_summary() -> Array[String]:
	var result: Array[String] = []
	for status in statuses.values():
		result.append("%s %.0f秒" % [str(status["name"]), ceilf(float(status["remaining"]))])
	return result


func set_selected(selected: bool) -> void:
	if not is_instance_valid(_entity):
		return
	var ring := _entity.get_node_or_null("SelectionRing") as CanvasItem
	if ring != null:
		ring.visible = selected and is_alive()
