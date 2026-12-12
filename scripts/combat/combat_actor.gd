extends Node
class_name CombatActor
## 战斗单位唯一状态源：生命、任意数量的职业资源、状态效果与仇恨。

signal health_changed(current_hp: float, maximum_hp: float)
signal resources_changed
signal status_changed
signal enmity_changed
signal damaged(amount: float, source: CombatActor)
signal defeated(actor: CombatActor)

@export var display_name := "未命名目标"
@export var faction: StringName = &"enemy"
@export var max_hp := 1000.0
@export var target_radius := 40.0
@export var is_boss := false

var current_hp := 0.0
var statuses: Dictionary = {}
var enmity: Dictionary = {}
var _resources: Dictionary = {}
var _resource_order: Array[String] = []
var _entity: Node2D


func _ready() -> void:
	_entity = get_parent() as Node2D
	if _entity == null:
		push_error("CombatActor 必须作为 Node2D 战斗单位的子节点。")
		return
	max_hp = maxf(1.0, max_hp)
	current_hp = max_hp
	add_to_group("combat_actors")
	if is_boss:
		add_to_group("bosses")
	health_changed.emit(current_hp, max_hp)


func _process(delta: float) -> void:
	if not is_alive():
		return
	var resource_updated := false
	for resource_id in _resource_order:
		var resource: Dictionary = _resources[resource_id]
		var regeneration := float(resource.get("regeneration", 0.0))
		var current := float(resource.get("current", 0.0))
		var maximum := float(resource.get("maximum", 0.0))
		if regeneration > 0.0 and current < maximum:
			resource["current"] = minf(maximum, current + regeneration * delta)
			_resources[resource_id] = resource
			resource_updated = true
	if resource_updated:
		resources_changed.emit()
	var expired: Array[String] = []
	for status_id in statuses.keys():
		var status: Dictionary = statuses[status_id]
		status["remaining"] = maxf(0.0, float(status["remaining"]) - delta)
		var interval := float(status.get("interval", 0.0))
		if interval > 0.0:
			status["tick_remaining"] = float(status.get("tick_remaining", interval)) - delta
			while float(status["tick_remaining"]) <= 0.0 and float(status["remaining"]) > 0.0 and is_alive():
				status["tick_remaining"] = float(status["tick_remaining"]) + interval
				_apply_status_tick(status)
		if not is_alive():
			statuses.clear()
			status_changed.emit()
			return
		if float(status["remaining"]) <= 0.0:
			expired.append(str(status_id))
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


func configure_resources(definitions: Array) -> void:
	_resources.clear()
	_resource_order.clear()
	for definition in definitions:
		if not definition is Dictionary:
			continue
		var resource_id := str(definition.get("id", ""))
		if resource_id.is_empty() or _resources.has(resource_id):
			continue
		var maximum := maxf(0.0, float(definition.get("maximum", definition.get("max", 0.0))))
		var initial := clampf(float(definition.get("initial", 0.0)), 0.0, maximum)
		_resources[resource_id] = {
			"id": resource_id,
			"name": str(definition.get("name", resource_id)),
			"current": initial,
			"maximum": maximum,
			"regeneration": maxf(0.0, float(definition.get("regeneration", definition.get("regen", 0.0)))),
			"display": definition.get("display", {"type": "bar"}).duplicate(true),
			"icon": str(definition.get("icon", "")),
			"visible": bool(definition.get("visible", true)),
			"order": int(definition.get("order", _resource_order.size()))
		}
		_resource_order.append(resource_id)
	_resource_order.sort_custom(func(a: String, b: String) -> bool:
		return int(_resources[a].get("order", 0)) < int(_resources[b].get("order", 0))
	)
	resources_changed.emit()


func get_resource_ids() -> Array[String]:
	return _resource_order.duplicate()


func get_resource_data(resource_id: String) -> Dictionary:
	var data: Dictionary = _resources.get(resource_id, {})
	return data.duplicate(true)


func get_resources() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for resource_id in _resource_order:
		result.append(get_resource_data(resource_id))
	return result


func get_resource_value(resource_id: String = "primary") -> float:
	return float(_resources.get(resource_id, {}).get("current", 0.0))


func set_resource(value: float, resource_id: String = "primary") -> void:
	if not _resources.has(resource_id):
		return
	var resource: Dictionary = _resources[resource_id]
	var next_value := clampf(value, 0.0, float(resource.get("maximum", 0.0)))
	if is_equal_approx(float(resource.get("current", 0.0)), next_value):
		return
	resource["current"] = next_value
	_resources[resource_id] = resource
	resources_changed.emit()


func spend_resource(amount: float, resource_id: String = "primary") -> bool:
	if amount <= 0.0:
		return true
	if not is_alive() or not _resources.has(resource_id) or get_resource_value(resource_id) < amount:
		return false
	set_resource(get_resource_value(resource_id) - amount, resource_id)
	return true


func apply_resource_changes(changes: Dictionary) -> void:
	if not is_alive():
		return
	var changed := false
	for resource_id in changes:
		var id := str(resource_id)
		if not _resources.has(id):
			continue
		var resource: Dictionary = _resources[id]
		var current := float(resource.get("current", 0.0))
		var next_value := clampf(current + float(changes[resource_id]), 0.0, float(resource.get("maximum", 0.0)))
		if is_equal_approx(current, next_value):
			continue
		resource["current"] = next_value
		_resources[id] = resource
		changed = true
	if changed:
		resources_changed.emit()


func get_outgoing_damage_multiplier() -> float:
	var multiplier := 1.0
	for status in statuses.values():
		if str(status.get("stat", "")) == "outgoing_damage":
			var base := float(status.get("modifier", 1.0))
			var stacks := maxi(1, int(status.get("stacks", 1)))
			multiplier *= 1.0 + (base - 1.0) * stacks
	return maxf(0.0, multiplier)


func get_incoming_damage_multiplier() -> float:
	var multiplier := 1.0
	for status in statuses.values():
		if str(status.get("stat", "")) == "incoming_damage":
			var base := float(status.get("modifier", 1.0))
			var stacks := maxi(1, int(status.get("stacks", 1)))
			multiplier *= maxf(0.0, 1.0 + (base - 1.0) * stacks)
	return maxf(0.0, multiplier)


func take_damage(amount: float, source: CombatActor = null) -> void:
	if not is_alive() or amount <= 0.0:
		return
	var resolved_amount := amount * get_incoming_damage_multiplier()
	if is_instance_valid(source):
		resolved_amount *= source.get_outgoing_damage_multiplier()
	resolved_amount = maxf(0.0, resolved_amount)
	if resolved_amount <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - resolved_amount)
	if is_instance_valid(source):
		add_enmity(source, resolved_amount)
	health_changed.emit(current_hp, max_hp)
	damaged.emit(resolved_amount, source)
	if current_hp <= 0.0:
		statuses.clear()
		status_changed.emit()
		if is_instance_valid(_entity):
			_entity.modulate = Color(0.45, 0.45, 0.45, 1.0)
		defeated.emit(self)


func heal(amount: float) -> void:
	if not is_alive() or amount <= 0.0:
		return
	var previous := current_hp
	current_hp = minf(max_hp, current_hp + amount)
	if not is_equal_approx(previous, current_hp):
		health_changed.emit(current_hp, max_hp)


func apply_status(data: Dictionary) -> void:
	if not is_alive():
		return
	var status_id := str(data.get("id", ""))
	var duration := maxf(0.0, float(data.get("duration", 0.0)))
	if status_id.is_empty() or duration <= 0.0:
		return
	var existing: Dictionary = statuses.get(status_id, {})
	var policy := str(data.get("stack_policy", "refresh"))
	var stacks := 1
	if not existing.is_empty() and policy == "stack":
		stacks = mini(int(existing.get("stacks", 1)) + 1, maxi(1, int(data.get("max_stacks", 1))))
	elif not existing.is_empty() and policy == "strongest":
		var old_strength := absf(float(existing.get("potency", existing.get("modifier", 1.0))))
		var new_strength := absf(float(data.get("potency", data.get("modifier", 1.0))))
		if new_strength < old_strength:
			existing["remaining"] = duration
			statuses[status_id] = existing
			status_changed.emit()
			return
	var interval := maxf(0.0, float(data.get("interval", 0.0)))
	statuses[status_id] = {
		"id": status_id,
		"name": str(data.get("name", status_id)),
		"kind": str(data.get("kind", "buff")),
		"stat": str(data.get("stat", "")),
		"modifier": float(data.get("modifier", 1.0)),
		"remaining": duration,
		"duration": duration,
		"potency": float(data.get("potency", 0.0)),
		"interval": interval,
		"tick_remaining": interval,
		"stacks": stacks,
		"max_stacks": maxi(1, int(data.get("max_stacks", 1))),
		"source": data.get("source", null)
	}
	status_changed.emit()


func get_statuses() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for status in statuses.values():
		result.append(status.duplicate(true))
	return result


func remove_status(status_id: String) -> void:
	if statuses.erase(status_id):
		status_changed.emit()


func _apply_status_tick(status: Dictionary) -> void:
	var potency := maxf(0.0, float(status.get("potency", 0.0))) * maxi(1, int(status.get("stacks", 1)))
	var source := status.get("source") as CombatActor
	match str(status.get("kind", "")):
		"dot":
			take_damage(potency, source)
		"hot":
			heal(potency)


func add_enmity(source: CombatActor, amount: float) -> void:
	if not is_instance_valid(source) or amount <= 0.0:
		return
	var key := str(source.get_instance_id())
	var previous: Dictionary = enmity.get(key, {})
	enmity[key] = {"actor": weakref(source), "value": float(previous.get("value", 0.0)) + amount}
	enmity_changed.emit()


func get_enmity_list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in enmity.values():
		var reference: WeakRef = entry.get("actor")
		var actor: CombatActor = null
		if reference != null:
			actor = reference.get_ref() as CombatActor
		if is_instance_valid(actor) and actor.is_alive():
			result.append({"actor": actor, "value": float(entry["value"])})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["value"]) > float(b["value"])
	)
	return result


func get_status_summary() -> Array[String]:
	var result: Array[String] = []
	for status in statuses.values():
		var stacks := int(status.get("stacks", 1))
		var stack_text := " ×%d" % stacks if stacks > 1 else ""
		result.append("%s%s %.0f秒" % [str(status["name"]), stack_text, ceilf(float(status["remaining"]))])
	return result


func set_selected(selected: bool) -> void:
	if not is_instance_valid(_entity):
		return
	var ring := _entity.get_node_or_null("SelectionRing") as CanvasItem
	if ring != null:
		ring.visible = selected and is_alive()
