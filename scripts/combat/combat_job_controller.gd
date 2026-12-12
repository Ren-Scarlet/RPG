extends Node
class_name CombatJobController
## 职业配置唯一入口：加载任意数量资源、自动攻击参数与被动触发规则。

const JOB_DATA_PATH := "res://data/combat/jobs.json"
const JSON_DATA_LOADER = preload("res://scripts/core/json_data_loader.gd")

var _actor: CombatActor
var _passives: Array = []
var _auto_attack: Dictionary = {}


func setup(actor: CombatActor, job_id: String) -> void:
	_actor = actor
	for entry in JSON_DATA_LOADER.load_array(JOB_DATA_PATH, "职业"):
		if not entry is Dictionary or str(entry.get("id", "")) != job_id:
			continue
		var resources: Array = entry.get("resources", [])
		if resources.is_empty():
			var legacy_max := float(entry.get("resource_max", 0.0))
			if legacy_max > 0.0:
				resources.append({
					"id": "primary",
					"name": str(entry.get("resource_name", "职业资源")),
					"maximum": legacy_max,
					"initial": float(entry.get("resource_initial", 0.0)),
					"regeneration": float(entry.get("resource_regen", 0.0)),
					"display": {"type": "bar"}
				})
		_actor.configure_resources(resources)
		_passives = entry.get("passives", [])
		_auto_attack = entry.get("auto_attack", {}).duplicate(true)
		return
	push_warning("找不到职业配置：%s，保留角色默认资源。" % job_id)


func get_auto_attack_config() -> Dictionary:
	return _auto_attack.duplicate(true)


func trigger(trigger_id: String) -> void:
	if not is_instance_valid(_actor) or not _actor.is_alive():
		return
	for entry in _passives:
		if not entry is Dictionary or str(entry.get("trigger", "")) != trigger_id:
			continue
		var gains: Dictionary = entry.get("resource_gains", {})
		if gains.is_empty() and float(entry.get("resource_gain", 0.0)) != 0.0:
			gains = {"primary": float(entry.get("resource_gain", 0.0))}
		for resource_id in gains:
			var amount := float(gains[resource_id])
			_actor.set_resource(_actor.get_resource_value(str(resource_id)) + amount, str(resource_id))
		var effect: Dictionary = entry.get("status", {})
		if not effect.is_empty():
			var applied: Dictionary = effect.duplicate(true)
			applied["source"] = _actor
			_actor.apply_status(applied)
