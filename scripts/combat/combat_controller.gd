extends Node
class_name CombatController
## 玩家战斗控制器：目标选择、GCD、技能队列、能力技冷却与动作锁。

signal target_changed(target: CombatActor)
signal focus_target_changed(target: CombatActor)
signal message_changed(message: String)

const ACTION_DATA_PATH := "res://data/combat/actions.json"
const JSON_DATA_LOADER = preload("res://scripts/core/json_data_loader.gd")
const QUEUE_WINDOW := 0.5

var current_target: CombatActor
var focus_target: CombatActor
var gcd_remaining: float = 0.0
var animation_lock_remaining: float = 0.0
var queued_action_id: String = ""
var last_message: String = ""

var _actions: Dictionary = {}
var _cooldowns: Dictionary = {}


func _ready() -> void:
	_load_actions()


func _process(delta: float) -> void:
	gcd_remaining = maxf(0.0, gcd_remaining - delta)
	animation_lock_remaining = maxf(0.0, animation_lock_remaining - delta)

	for action_id in _cooldowns.keys():
		_cooldowns[action_id] = maxf(0.0, float(_cooldowns[action_id]) - delta)

	if is_instance_valid(current_target) and not current_target.is_alive():
		_set_target(null)

	if is_instance_valid(focus_target) and not focus_target.is_alive():
		focus_target = null
		focus_target_changed.emit(null)

	if not queued_action_id.is_empty() and gcd_remaining <= 0.0 and animation_lock_remaining <= 0.0:
		var action_id := queued_action_id
		queued_action_id = ""
		_execute_action(action_id)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB:
				_cycle_target()
				_mark_input_handled()
			KEY_F:
				_set_focus_target()
				_mark_input_handled()
			KEY_1:
				use_action("basic_weaponskill")
				_mark_input_handled()
			KEY_2:
				use_action("test_ability")
				_mark_input_handled()

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var player := get_parent() as Node2D
		if player != null:
			_select_target_at(player.get_global_mouse_position())


func _mark_input_handled() -> void:
	if not is_inside_tree():
		return

	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()


func _load_actions() -> void:
	for entry in JSON_DATA_LOADER.load_array(ACTION_DATA_PATH, "战斗技能"):
		if entry is Dictionary and entry.has("id") and entry.has("type"):
			_actions[str(entry["id"])] = entry


func _get_hostile_targets() -> Array[CombatActor]:
	var targets: Array[CombatActor] = []
	for actor in get_tree().get_nodes_in_group("combat_actors"):
		if actor is CombatActor and actor.faction == &"enemy" and actor.is_alive():
			targets.append(actor)

	targets.sort_custom(func(a: CombatActor, b: CombatActor) -> bool:
		return a.get_instance_id() < b.get_instance_id()
	)
	return targets


func _cycle_target() -> void:
	var targets := _get_hostile_targets()
	if targets.is_empty():
		_set_target(null)
		_set_message("附近没有可选中的敌对目标。")
		return

	var index := targets.find(current_target)
	_set_target(targets[(index + 1) % targets.size()])


func _select_target_at(world_position: Vector2) -> void:
	var nearest: CombatActor
	var nearest_distance := INF

	for actor in _get_hostile_targets():
		var distance := actor.get_world_position().distance_to(world_position)
		if distance <= actor.target_radius and distance < nearest_distance:
			nearest = actor
			nearest_distance = distance

	if nearest != null:
		_set_target(nearest)


func _set_target(target: CombatActor) -> void:
	if current_target == target:
		return

	if is_instance_valid(current_target):
		current_target.set_selected(false)

	current_target = target

	if is_instance_valid(current_target):
		current_target.set_selected(true)

	target_changed.emit(current_target)


func _set_focus_target() -> void:
	if not _has_valid_target():
		_set_message("先选择一个目标，再设置焦点目标。")
		return

	focus_target = current_target
	focus_target_changed.emit(focus_target)
	_set_message("已设置焦点目标：" + focus_target.display_name)


func use_action(action_id: String) -> void:
	if not _actions.has(action_id):
		_set_message("技能数据不存在：" + action_id)
		return

	var action: Dictionary = _actions[action_id]
	var action_type := str(action.get("type", ""))

	if action_type == "ability":
		if float(_cooldowns.get(action_id, 0.0)) > 0.0:
			_set_message("能力技尚未冷却完成。")
			return
		if animation_lock_remaining > 0.0:
			_set_message("动作锁定中。")
			return
		_execute_action(action_id)
		return

	if action_type == "gcd":
		if gcd_remaining > QUEUE_WINDOW:
			_set_message("公共冷却中，尚未进入技能队列窗口。")
			return
		if not queued_action_id.is_empty():
			_set_message("已有技能等待执行。")
			return
		if gcd_remaining > 0.0 or animation_lock_remaining > 0.0:
			queued_action_id = action_id
			_set_message("已加入技能队列。")
			return
		_execute_action(action_id)
		return

	_set_message("不支持的技能类型：" + action_type)


func _execute_action(action_id: String) -> void:
	if not _actions.has(action_id):
		return
	if not _has_valid_target():
		_set_message("没有有效目标。")
		return

	var action: Dictionary = _actions[action_id]
	var player := get_parent() as Node2D
	var target_position := current_target.get_world_position()
	var action_range := float(action.get("range", 0.0))

	if player == null or player.global_position.distance_to(target_position) > action_range:
		_set_message("目标超出技能距离。")
		return

	var damage := float(action.get("potency", 0.0))
	current_target.take_damage(damage)

	if str(action.get("type", "")) == "gcd":
		gcd_remaining = float(action.get("recast", 2.5))
	else:
		_cooldowns[action_id] = float(action.get("cooldown", 0.0))

	animation_lock_remaining = float(action.get("animation_lock", 0.6))
	_set_message("%s：威力 %d" % [str(action.get("name", action_id)), roundi(damage)])


func _has_valid_target() -> bool:
	return is_instance_valid(current_target) and current_target.is_alive()


func get_action_cooldown(action_id: String) -> float:
	return float(_cooldowns.get(action_id, 0.0))


func _set_message(message: String) -> void:
	last_message = message
	message_changed.emit(message)
