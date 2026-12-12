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
	_passives.clear()
	_auto_attack.clear()
	var jobs_by_id: Dictionary = {}
	for entry in JSON_DATA_LOADER.load_array(JOB_DATA_PATH, "职业"):
		if not entry is Dictionary:
			continue
		var id := str(entry.get("id", "")).strip_edges()
		if id.is_empty():
			push_warning("忽略缺少 ID 的职业配置。")
			continue
		if jobs_by_id.has(id):
			push_warning("职业 ID 重复，忽略后续配置：%s" % id)
			continue
		jobs_by_id[id] = entry
	var selected: Dictionary = jobs_by_id.get(job_id, {})
	if selected.is_empty():
		push_warning("找不到职业配置：%s，保留角色默认资源。" % job_id)
		return
	var resources: Array = selected.get("resources", []).duplicate(true)
	if resources.is_empty():
		var legacy_max := float(selected.get("resource_max", 0.0))
		if legacy_max > 0.0:
			resources.append({
				"id": "primary",
				"name": str(selected.get("resource_name", "职业资源")),
				"maximum": legacy_max,
				"initial": float(selected.get("resource_initial", 0.0)),
				"regeneration": float(selected.get("resource_regen", 0.0)),
				"display": {"type": "bar"}
			})
	_actor.configure_resources(resources)
	_passives = selected.get("passives", []).duplicate(true)
	_auto_attack = selected.get("auto_attack", {}).duplicate(true)


func get_auto_attack_config() -> Dictionary:
	return _auto_attack.duplicate(true)


func get_resource_gains(trigger_id: String) -> Dictionary:
	var result: Dictionary = {}
	for entry in _passives:
		if not entry is Dictionary or str(entry.get("trigger", "")) != trigger_id:
			continue
		var gains: Dictionary = entry.get("resource_gains", {})
		if gains.is_empty() and float(entry.get("resource_gain", 0.0)) != 0.0:
			gains = {"primary": float(entry.get("resource_gain", 0.0))}
		for resource_id in gains:
			var id := str(resource_id)
			result[id] = float(result.get(id, 0.0)) + float(gains[resource_id])
	return result


func apply_trigger_effects(trigger_id: String) -> void:
	if not is_instance_valid(_actor) or not _actor.is_alive():
		return
	for entry in _passives:
		if not entry is Dictionary or str(entry.get("trigger", "")) != trigger_id:
			continue
		var effect: Dictionary = entry.get("status", {})
		if effect.is_empty():
			continue
		var applied: Dictionary = effect.duplicate(true)
		applied["source"] = _actor
		_actor.apply_status(applied)
