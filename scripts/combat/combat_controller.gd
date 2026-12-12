extends Node
class_name CombatController
## 唯一玩家战斗入口：目标、技能、GCD、队列、冷却、施法、自动攻击与职业资源规则。

signal target_changed(target: CombatActor)
signal focus_target_changed(target: CombatActor)
signal message_changed(message: String)

const ACTION_DATA_PATH := "res://data/combat/actions.json"
const JOB_DATA_PATH := "res://data/combat/jobs.json"
const JSON_DATA_LOADER = preload("res://scripts/core/json_data_loader.gd")
const QUEUE_WINDOW := 0.5
const CAST_MOVEMENT_TOLERANCE := 2.0
const AUTO_ATTACK_INTERVAL := 2.5

var current_target: CombatActor
var focus_target: CombatActor
var gcd_remaining := 0.0
var gcd_duration := 2.5
var animation_lock_remaining := 0.0
var queued_action_id := ""
var last_message := ""
var casting_action_id := ""
var cast_remaining := 0.0
var cast_duration := 0.0
var auto_attack_enabled := true

var _actions: Dictionary = {}
var _cooldowns: Dictionary = {}
var _cast_target: CombatActor
var _cast_start_position := Vector2.ZERO
var _auto_attack_remaining := 0.0
var _player_actor: CombatActor
var _job_passives: Array = []


func _ready() -> void:
	_player_actor = get_parent().get_node_or_null("CombatActor") as CombatActor
	if is_instance_valid(_player_actor):
		_player_actor.damaged.connect(_on_player_damaged)
	_load_job()
	_load_actions()


func _process(delta: float) -> void:
	gcd_remaining = maxf(0.0, gcd_remaining - delta)
	animation_lock_remaining = maxf(0.0, animation_lock_remaining - delta)
	for action_id in _cooldowns.keys():
		_cooldowns[action_id] = maxf(0.0, float(_cooldowns[action_id]) - delta)
	if is_casting():
		_update_cast(delta)
	_update_auto_attack(delta)
	if is_instance_valid(current_target) and not current_target.is_alive():
		_set_target(null)
	if is_instance_valid(focus_target) and not focus_target.is_alive():
		focus_target = null
		focus_target_changed.emit(null)
	if not is_casting() and not queued_action_id.is_empty() and gcd_remaining <= 0.0 and animation_lock_remaining <= 0.0:
		var action_id := queued_action_id
		queued_action_id = ""
		_begin_action(action_id)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB:
				_cycle_target()
			KEY_F:
				_set_focus_target()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				var hotkey := str(event.keycode - KEY_0)
				for action_id in _actions:
					if str(_actions[action_id].get("hotkey", "")) == hotkey:
						use_action(action_id)
						break
			KEY_T:
				auto_attack_enabled = not auto_attack_enabled
				_set_message("自动攻击：%s" % ("开启" if auto_attack_enabled else "关闭"))
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var player := get_parent() as Node2D
		if player != null:
			_select_target_at(player.get_global_mouse_position())


func _load_job() -> void:
	var selected: Dictionary = get_tree().root.get_meta("selected_character", {})
	var job_id := str(selected.get("job_id", "adventurer"))
	for job in JSON_DATA_LOADER.load_array(JOB_DATA_PATH, "职业"):
		if str(job.get("id", "")) == job_id and is_instance_valid(_player_actor):
			_job_passives = job.get("passives", [])
			_player_actor.configure_resource(
				str(job.get("resource_name", "职业资源")),
				float(job.get("resource_max", 100.0)),
				float(job.get("resource_initial", 50.0)),
				float(job.get("resource_regen", 0.0))
			)
			return


func _load_actions() -> void:
	for entry in JSON_DATA_LOADER.load_array(ACTION_DATA_PATH, "战斗技能"):
		if entry is Dictionary and entry.has("id") and entry.has("type"):
			_actions[str(entry["id"])] = entry


func get_action_ids() -> Array[String]:
	var result: Array[String] = []
	for action_id in _actions:
		result.append(str(action_id))
	return result


func get_action_data(action_id: String) -> Dictionary:
	return _actions.get(action_id, {})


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
	_auto_attack_remaining = 0.0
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
	if is_casting():
		_set_message("正在施法，当前无法使用其他技能。")
		return
	if not _actions.has(action_id):
		_set_message("技能数据不存在：" + action_id)
		return
	var action: Dictionary = _actions[action_id]
	if float(_cooldowns.get(action_id, 0.0)) > 0.0:
		_set_message("技能尚未冷却完成。")
		return
	if not _can_pay_cost(action):
		_set_message("职业资源不足。")
		return
	var action_type := str(action.get("type", ""))
	if action_type == "ability":
		if animation_lock_remaining > 0.0:
			_set_message("动作锁定中。")
			return
		_begin_action(action_id)
	elif action_type == "gcd":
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
		_begin_action(action_id)
	else:
		_set_message("不支持的技能类型：" + action_type)


func _begin_action(action_id: String) -> void:
	if not _actions.has(action_id):
		return
	var action: Dictionary = _actions[action_id]
	if not _can_pay_cost(action):
		_set_message("职业资源不足，技能未执行。")
		return
	if not _validate_target(action):
		return
	var cast_time := float(action.get("cast_time", 0.0))
	if cast_time > 0.0:
		_start_cast(action_id, action, cast_time)
	else:
		_execute_action(action_id)


func _validate_target(action: Dictionary) -> bool:
	if bool(action.get("requires_target", true)) and not _has_valid_target():
		_set_message("没有有效目标。")
		return false
	if bool(action.get("requires_target", true)) and not _is_target_in_range(current_target, action):
		_set_message("目标超出技能距离。")
		return false
	return true


func _can_pay_cost(action: Dictionary) -> bool:
	return is_instance_valid(_player_actor) and _player_actor.current_resource >= float(action.get("resource_cost", 0.0))


func _start_cast(action_id: String, action: Dictionary, cast_time: float) -> void:
	casting_action_id = action_id
	_cast_target = current_target
	var player := get_parent() as Node2D
	_cast_start_position = player.global_position
	cast_duration = cast_time
	cast_remaining = cast_time
	_apply_recast(action_id, action)
	_set_message("开始施法：" + str(action.get("name", action_id)))


func _update_cast(delta: float) -> void:
	if bool(_actions[casting_action_id].get("requires_target", true)):
		if not is_instance_valid(_cast_target) or not _cast_target.is_alive():
			_cancel_cast("目标失效，施法中断。")
			return
	var player := get_parent() as Node2D
	if not is_instance_valid(player) or player.global_position.distance_to(_cast_start_position) > CAST_MOVEMENT_TOLERANCE:
		_cancel_cast("移动打断施法。")
		return
	cast_remaining = maxf(0.0, cast_remaining - delta)
	if cast_remaining <= 0.0:
		var action_id := casting_action_id
		var target := _cast_target
		_clear_cast()
		_execute_action(action_id, target, false)


func _cancel_cast(reason: String) -> void:
	_clear_cast()
	_set_message(reason)


func _clear_cast() -> void:
	casting_action_id = ""
	_cast_target = null
	cast_remaining = 0.0
	cast_duration = 0.0


func _execute_action(action_id: String, target_override: CombatActor = null, apply_recast: bool = true) -> void:
	if not _actions.has(action_id):
		return
	var action: Dictionary = _actions[action_id]
	var target := current_target if target_override == null else target_override
	if bool(action.get("requires_target", true)):
		if not is_instance_valid(target) or not target.is_alive():
			_set_message("没有有效目标。")
			return
		if not _is_target_in_range(target, action):
			_set_message("目标超出技能距离。")
			return
	if not _player_actor.spend_resource(float(action.get("resource_cost", 0.0))):
		_set_message("职业资源不足。")
		return
	var damage := float(action.get("potency", 0.0))
	if is_instance_valid(target) and damage > 0.0:
		target.take_damage(damage, _player_actor)
		_trigger_job_passives("gcd_hit" if str(action.get("type", "")) == "gcd" else "ability_hit")
	var healing := float(action.get("healing", 0.0))
	if healing > 0.0:
		_player_actor.heal(healing)
	for effect in action.get("effects", []):
		if effect is Dictionary:
			var effect_target := _player_actor if str(effect.get("target", "enemy")) == "self" else target
			if is_instance_valid(effect_target):
				var applied: Dictionary = effect.duplicate(true)
				applied["source"] = _player_actor
				effect_target.apply_status(applied)
	_player_actor.set_resource(_player_actor.current_resource + float(action.get("resource_gain", 0.0)))
	if apply_recast:
		_apply_recast(action_id, action)
	animation_lock_remaining = float(action.get("animation_lock", 0.6))
	_set_message("%s：伤害 %d" % [str(action.get("name", action_id)), roundi(damage)])


func _apply_recast(action_id: String, action: Dictionary) -> void:
	if str(action.get("type", "")) == "gcd":
		gcd_duration = float(action.get("recast", 2.5))
		gcd_remaining = gcd_duration
	else:
		_cooldowns[action_id] = float(action.get("cooldown", 0.0))


func _update_auto_attack(delta: float) -> void:
	if not auto_attack_enabled or not _has_valid_target() or is_casting():
		return
	_auto_attack_remaining = maxf(0.0, _auto_attack_remaining - delta)
	var attack_range := 90.0
	if get_parent().global_position.distance_to(current_target.get_world_position()) > attack_range:
		return
	if _auto_attack_remaining > 0.0:
		return
	var damage := 35.0
	current_target.take_damage(damage, _player_actor)
	_trigger_job_passives("auto_attack_hit")
	_auto_attack_remaining = AUTO_ATTACK_INTERVAL


func _on_player_damaged(_amount: float, _source: CombatActor) -> void:
	_trigger_job_passives("damage_taken")


func _trigger_job_passives(trigger: String) -> void:
	for passive in _job_passives:
		if not passive is Dictionary or str(passive.get("trigger", "")) != trigger:
			continue
		_player_actor.set_resource(_player_actor.current_resource + float(passive.get("resource_gain", 0.0)))
		var effect: Dictionary = passive.get("status", {})
		if not effect.is_empty():
			var applied: Dictionary = effect.duplicate(true)
			applied["source"] = _player_actor
			_player_actor.apply_status(applied)


func _is_target_in_range(target: CombatActor, action: Dictionary) -> bool:
	if not is_instance_valid(target) or not target.is_alive():
		return false
	var player := get_parent() as Node2D
	return is_instance_valid(player) and player.global_position.distance_to(target.get_world_position()) <= float(action.get("range", 0.0))


func _has_valid_target() -> bool:
	return is_instance_valid(current_target) and current_target.is_alive()


func is_casting() -> bool:
	return not casting_action_id.is_empty()


func get_cast_action_name() -> String:
	return str(_actions.get(casting_action_id, {}).get("name", casting_action_id))


func get_action_cooldown(action_id: String) -> float:
	return float(_cooldowns.get(action_id, 0.0))


func get_action_name(action_id: String) -> String:
	return str(_actions.get(action_id, {}).get("name", action_id))


func get_action_hotkey(action_id: String) -> String:
	return str(_actions.get(action_id, {}).get("hotkey", ""))


func _set_message(message: String) -> void:
	last_message = message
	message_changed.emit(message)
