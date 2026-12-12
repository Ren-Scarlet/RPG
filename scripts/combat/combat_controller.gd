extends Node
class_name CombatController
## 玩家战斗唯一入口：目标、技能、冷却、读条与按键绑定均由此协调。

signal target_changed(target: CombatActor)
signal focus_target_changed(target: CombatActor)
signal message_changed(message: String)

const ACTION_DATA_PATH := "res://data/combat/actions.json"
const KEYBINDINGS_PATH := "user://combat_keybindings.cfg"
const JSON_DATA_LOADER = preload("res://scripts/core/json_data_loader.gd")
const QUEUE_WINDOW := 0.5
const CAST_MOVEMENT_TOLERANCE := 2.0
const RESERVED_KEYS := [KEY_ESCAPE, KEY_F, KEY_T, KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]

var gcd_remaining := 0.0
var gcd_duration := 2.5
var animation_lock_remaining := 0.0
var queued_action_id := ""
var last_message := ""
var casting_action_id := ""
var cast_remaining := 0.0
var cast_duration := 0.0

var _actions: Dictionary = {}
var _action_order: Array[String] = []
var _cooldowns: Dictionary = {}
var _keybindings: Dictionary = {}
var _target_cycle_keycode := KEY_TAB
var _cast_target: CombatActor
var _cast_start_position := Vector2.ZERO
var _player_actor: CombatActor
var _targeting: CombatTargetController
var _job: CombatJobController
var _auto_attack: CombatAutoAttackController
var _combat_active := true


func _ready() -> void:
	_player_actor = get_parent().get_node_or_null("CombatActor") as CombatActor
	_targeting = get_node_or_null("TargetController") as CombatTargetController
	_job = get_node_or_null("JobController") as CombatJobController
	_auto_attack = get_node_or_null("AutoAttackController") as CombatAutoAttackController
	if not is_instance_valid(_player_actor) or not is_instance_valid(_targeting) or not is_instance_valid(_job) or not is_instance_valid(_auto_attack):
		push_error("CombatController 缺少 CombatActor 或职责模块。")
		_combat_active = false
		return
	_targeting.target_changed.connect(_on_target_changed)
	_targeting.focus_target_changed.connect(func(target: CombatActor) -> void:
		focus_target_changed.emit(target)
	)
	_job.setup(_player_actor, _get_selected_job_id())
	_auto_attack.setup(_player_actor, _job.get_auto_attack_config())
	_player_actor.damaged.connect(_on_player_damaged)
	_player_actor.defeated.connect(_on_player_defeated)
	_load_actions()
	_load_keybindings()


func _get_selected_job_id() -> String:
	var selected: Dictionary = get_tree().root.get_meta("selected_character", {})
	return str(selected.get("job_id", "adventurer"))


func _load_actions() -> void:
	_actions.clear()
	_action_order.clear()
	for entry in JSON_DATA_LOADER.load_unique_array(ACTION_DATA_PATH, "战斗技能"):
		var action_id := str(entry.get("id", ""))
		var action_type := str(entry.get("type", ""))
		if not ["gcd", "ability"].has(action_type):
			push_warning("忽略不支持的技能类型：%s (%s)" % [action_id, action_type])
			continue
		_actions[action_id] = entry.duplicate(true)
		_action_order.append(action_id)


func _load_keybindings() -> void:
	var config := ConfigFile.new()
	config.load(KEYBINDINGS_PATH)
	for action_id in _action_order:
		var default_key := _parse_keycode(str(_actions[action_id].get("hotkey", "")))
		_keybindings[action_id] = int(config.get_value("actions", action_id, default_key))
	_target_cycle_keycode = int(config.get_value("system", "target_cycle", KEY_TAB))


func _parse_keycode(value: String) -> int:
	var key := value.strip_edges()
	if key.is_empty():
		return 0
	match key.to_lower():
		"space", " ":
			return KEY_SPACE
		"tab":
			return KEY_TAB
		"escape":
			return KEY_ESCAPE
		_:
			return key.to_upper().unicode_at(0)


func _save_keybindings() -> void:
	var config := ConfigFile.new()
	for action_id in _keybindings:
		config.set_value("actions", action_id, int(_keybindings[action_id]))
	config.set_value("system", "target_cycle", _target_cycle_keycode)
	var error := config.save(KEYBINDINGS_PATH)
	if error != OK:
		push_warning("战斗按键设置保存失败：%s" % error)


func _process(delta: float) -> void:
	if not _combat_active or not _player_actor.is_alive():
		return
	gcd_remaining = maxf(0.0, gcd_remaining - delta)
	animation_lock_remaining = maxf(0.0, animation_lock_remaining - delta)
	for action_id in _cooldowns.keys():
		_cooldowns[action_id] = maxf(0.0, float(_cooldowns[action_id]) - delta)
	_targeting.validate_targets()
	if is_casting():
		_update_cast(delta)
	if _auto_attack.update(delta, get_current_target(), is_casting()):
		_apply_passive_trigger("auto_attack_hit")
	if not is_casting() and not queued_action_id.is_empty() and gcd_remaining <= 0.0 and animation_lock_remaining <= 0.0:
		var action_id := queued_action_id
		queued_action_id = ""
		_begin_action(action_id)


func _unhandled_input(event: InputEvent) -> void:
	if not _combat_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == _target_cycle_keycode:
			_targeting.cycle_target()
		else:
			match event.keycode:
				KEY_F:
					if _targeting.set_focus_to_current():
						_set_message("已设置焦点目标：" + _targeting.focus_target.display_name)
					else:
						_set_message("先选择一个目标，再设置焦点目标。")
				KEY_T:
					var enabled := _auto_attack.toggle()
					_set_message("自动攻击：" + ("开启" if enabled else "关闭"))
				_:
					for action_id in _action_order:
						if int(_keybindings.get(action_id, 0)) == event.keycode:
							use_action(action_id)
							break
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var player := get_parent() as Node2D
		if is_instance_valid(player):
			_targeting.select_at(player.get_global_mouse_position())


func use_action(action_id: String) -> void:
	if not _combat_active or not _player_actor.is_alive():
		_set_message("玩家已阵亡，无法执行技能。")
		return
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
	match str(action.get("type", "")):
		"ability":
			if animation_lock_remaining > 0.0:
				_set_message("动作锁定中。")
				return
			_begin_action(action_id)
		"gcd":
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
		_:
			_set_message("不支持的技能类型：" + str(action.get("type", "")))


func _begin_action(action_id: String) -> void:
	if not _combat_active or not _player_actor.is_alive() or not _actions.has(action_id):
		return
	var action: Dictionary = _actions[action_id]
	if float(_cooldowns.get(action_id, 0.0)) > 0.0 or not _can_pay_cost(action):
		_set_message("技能条件已变化，未执行。")
		return
	if not _validate_target(action, get_current_target()):
		return
	var cast_time := maxf(0.0, float(action.get("cast_time", 0.0)))
	if cast_time > 0.0:
		_start_cast(action_id, action, cast_time)
	else:
		_execute_action(action_id)


func _validate_target(action: Dictionary, target: CombatActor) -> bool:
	if not bool(action.get("requires_target", true)):
		return true
	if not is_instance_valid(target) or not target.is_alive():
		_set_message("没有有效目标。")
		return false
	if not _is_target_in_range(target, action):
		_set_message("目标超出技能距离。")
		return false
	return true


func _get_action_costs(action: Dictionary) -> Dictionary:
	var costs: Dictionary = action.get("resource_costs", {}).duplicate(true)
	if costs.is_empty():
		var amount := float(action.get("resource_cost", 0.0))
		if amount > 0.0:
			costs[str(action.get("resource_id", "primary"))] = amount
	return costs


func _can_pay_cost(action: Dictionary) -> bool:
	if not is_instance_valid(_player_actor) or not _player_actor.is_alive():
		return false
	var costs := _get_action_costs(action)
	for resource_id in costs:
		if _player_actor.get_resource_value(str(resource_id)) < float(costs[resource_id]):
			return false
	return true


func _start_cast(action_id: String, action: Dictionary, cast_time: float) -> void:
	casting_action_id = action_id
	_cast_target = get_current_target()
	var player := get_parent() as Node2D
	_cast_start_position = player.global_position
	cast_duration = cast_time
	cast_remaining = cast_time
	_apply_recast(action_id, action)
	_set_message("开始施法：" + str(action.get("name", action_id)))


func _update_cast(delta: float) -> void:
	if not _actions.has(casting_action_id):
		_cancel_cast("施法数据失效，施法中断。")
		return
	var action: Dictionary = _actions[casting_action_id]
	var requires_target := bool(action.get("requires_target", true))
	if requires_target and (not is_instance_valid(_cast_target) or not _cast_target.is_alive()):
		_cancel_cast("目标失效，施法中断。")
		return
	if requires_target and not _is_target_in_range(_cast_target, action):
		_cancel_cast("目标离开技能范围，施法中断。")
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
	if not _combat_active or not is_instance_valid(_player_actor) or not _player_actor.is_alive() or not _actions.has(action_id):
		return
	var action: Dictionary = _actions[action_id]
	var target := get_current_target() if target_override == null else target_override
	if not _validate_target(action, target) or not _can_pay_cost(action):
		return
	var costs := _get_action_costs(action)
	var resource_changes: Dictionary = {}
	for resource_id in costs:
		var id := str(resource_id)
		resource_changes[id] = -float(costs[resource_id])
	var damage := maxf(0.0, float(action.get("potency", 0.0)))
	if is_instance_valid(target) and damage > 0.0:
		target.take_damage(damage, _player_actor)
	var healing := maxf(0.0, float(action.get("healing", 0.0)))
	if healing > 0.0:
		_player_actor.heal(healing)
	for effect in action.get("effects", []):
		if not effect is Dictionary:
			continue
		var effect_target := _player_actor if str(effect.get("target", "enemy")) == "self" else target
		if is_instance_valid(effect_target) and effect_target.is_alive():
			var applied: Dictionary = effect.duplicate(true)
			applied["source"] = _player_actor
			effect_target.apply_status(applied)
	var gains: Dictionary = action.get("resource_gains", {}).duplicate(true)
	if gains.is_empty() and float(action.get("resource_gain", 0.0)) != 0.0:
		gains = {str(action.get("resource_id", "primary")): float(action.get("resource_gain", 0.0))}
	if is_instance_valid(target) and damage > 0.0:
		var trigger_id := "gcd_hit" if str(action.get("type", "")) == "gcd" else "ability_hit"
		var passive_gains := _job.get_resource_gains(trigger_id)
		for resource_id in passive_gains:
			var id := str(resource_id)
			gains[id] = float(gains.get(id, 0.0)) + float(passive_gains[resource_id])
		_job.apply_trigger_effects(trigger_id)
	for resource_id in gains:
		var id := str(resource_id)
		resource_changes[id] = float(resource_changes.get(id, 0.0)) + float(gains[resource_id])
	_player_actor.apply_resource_changes(resource_changes)
	if apply_recast:
		_apply_recast(action_id, action)
	animation_lock_remaining = maxf(0.0, float(action.get("animation_lock", 0.6)))
	_set_message("%s：伤害 %d" % [str(action.get("name", action_id)), roundi(damage)])


func _apply_recast(action_id: String, action: Dictionary) -> void:
	if str(action.get("type", "")) == "gcd":
		gcd_duration = maxf(0.1, float(action.get("recast", 2.5)))
		gcd_remaining = gcd_duration
	else:
		_cooldowns[action_id] = maxf(0.0, float(action.get("cooldown", 0.0)))


func _on_player_damaged(_amount: float, _source: CombatActor) -> void:
	_apply_passive_trigger("damage_taken")


func _apply_passive_trigger(trigger_id: String) -> void:
	if not is_instance_valid(_job) or not is_instance_valid(_player_actor):
		return
	_player_actor.apply_resource_changes(_job.get_resource_gains(trigger_id))
	_job.apply_trigger_effects(trigger_id)


func _on_player_defeated(_actor: CombatActor) -> void:
	_combat_active = false
	queued_action_id = ""
	_clear_cast()
	_auto_attack.enabled = false
	_targeting.clear_targets()
	gcd_remaining = 0.0
	animation_lock_remaining = 0.0
	_set_message("玩家已阵亡，战斗操作已停止。")


func _on_target_changed(target: CombatActor) -> void:
	_auto_attack.reset_cycle()
	target_changed.emit(target)


func _is_target_in_range(target: CombatActor, action: Dictionary) -> bool:
	if not is_instance_valid(target) or not target.is_alive():
		return false
	var player := get_parent() as Node2D
	return is_instance_valid(player) and player.global_position.distance_to(target.get_world_position()) <= maxf(0.0, float(action.get("range", 0.0)))


func get_current_target() -> CombatActor:
	return _targeting.current_target


func get_focus_target() -> CombatActor:
	return _targeting.focus_target


func get_hostile_targets() -> Array[CombatActor]:
	return _targeting.get_hostile_targets()


func select_target(target: CombatActor) -> void:
	_targeting.set_target(target)


func is_auto_attack_enabled() -> bool:
	return _auto_attack.enabled


func get_action_ids() -> Array[String]:
	return _action_order.duplicate()


func get_action_data(action_id: String) -> Dictionary:
	var action: Dictionary = _actions.get(action_id, {})
	return action.duplicate(true)


func is_casting() -> bool:
	return not casting_action_id.is_empty()


func get_cast_action_name() -> String:
	return str(_actions.get(casting_action_id, {}).get("name", casting_action_id))


func get_action_cooldown(action_id: String) -> float:
	return float(_cooldowns.get(action_id, 0.0))


func get_action_name(action_id: String) -> String:
	return str(_actions.get(action_id, {}).get("name", action_id))


func get_action_hotkey(action_id: String) -> String:
	return OS.get_keycode_string(int(_keybindings.get(action_id, 0)))


func get_action_keycode(action_id: String) -> int:
	return int(_keybindings.get(action_id, 0))


func rebind_action(action_id: String, keycode: int) -> bool:
	if not _actions.has(action_id) or keycode <= 0 or RESERVED_KEYS.has(keycode):
		return false
	var previous_key := int(_keybindings.get(action_id, 0))
	var conflicting_id := ""
	for other_id in _action_order:
		if other_id != action_id and int(_keybindings.get(other_id, 0)) == keycode:
			conflicting_id = other_id
			break
	_keybindings[action_id] = keycode
	if keycode == _target_cycle_keycode:
		_target_cycle_keycode = previous_key
	if not conflicting_id.is_empty():
		_keybindings[conflicting_id] = previous_key
	_save_keybindings()
	return true


func rebind_target_cycle(keycode: int) -> bool:
	if keycode <= 0 or RESERVED_KEYS.has(keycode):
		return false
	var previous_key := _target_cycle_keycode
	for action_id in _action_order:
		if int(_keybindings.get(action_id, 0)) == keycode:
			_keybindings[action_id] = previous_key
			break
	_target_cycle_keycode = keycode
	_save_keybindings()
	return true


func get_target_cycle_hotkey() -> String:
	return OS.get_keycode_string(_target_cycle_keycode)


func restore_default_keybindings() -> void:
	_keybindings.clear()
	for action_id in _action_order:
		_keybindings[action_id] = _parse_keycode(str(_actions[action_id].get("hotkey", "")))
	_target_cycle_keycode = KEY_TAB
	_save_keybindings()


func get_action_cooldown_duration(action_id: String) -> float:
	var action: Dictionary = _actions.get(action_id, {})
	return maxf(0.1, float(action.get("cooldown", action.get("recast", 1.0))))


func get_action_costs(action_id: String) -> Dictionary:
	return _get_action_costs(_actions.get(action_id, {}))


func get_action_ready(action_id: String) -> bool:
	if not _actions.has(action_id) or not _combat_active or not _player_actor.is_alive():
		return false
	var action: Dictionary = _actions[action_id]
	if float(_cooldowns.get(action_id, 0.0)) > 0.0 or not _can_pay_cost(action):
		return false
	if str(action.get("type", "")) == "gcd" and gcd_remaining > QUEUE_WINDOW:
		return false
	if str(action.get("type", "")) == "ability" and animation_lock_remaining > 0.0:
		return false
	return not is_casting()


func _set_message(message: String) -> void:
	last_message = message
	message_changed.emit(message)
