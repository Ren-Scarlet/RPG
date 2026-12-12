extends Node
class_name CombatStatisticsController
## 战斗会话统计唯一来源：监听 CombatActor 伤害/死亡事件，HUD 只读。

signal statistics_changed

var total_damage := 0.0
var total_taken := 0.0
var _player: CombatActor
var _elapsed := 0.0
var _tracked: Dictionary = {}
var _damage_events: Array[Dictionary] = []
var _log: Array[Dictionary] = []


func _ready() -> void:
	_player = get_parent().get_parent().get_node_or_null("CombatActor") as CombatActor
	if not is_instance_valid(_player):
		push_error("CombatStatisticsController 找不到玩家 CombatActor。")
		return
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().get_nodes_in_group("combat_actors"):
		_track_actor(node)


func _on_node_added(node: Node) -> void:
	if node is CombatActor:
		call_deferred("_track_actor", node)


func _process(delta: float) -> void:
	_elapsed += delta
	for index in range(_damage_events.size() - 1, -1, -1):
		if _elapsed - float(_damage_events[index].get("time", 0.0)) > 10.0:
			_damage_events.remove_at(index)


func _track_actor(node: Node) -> void:
	if not node is CombatActor:
		return
	var actor := node as CombatActor
	var id := actor.get_instance_id()
	if _tracked.has(id):
		return
	_tracked[id] = weakref(actor)
	actor.damaged.connect(_on_actor_damaged.bind(actor))
	actor.defeated.connect(_on_actor_defeated)


func _on_actor_damaged(amount: float, source: CombatActor, victim: CombatActor) -> void:
	if not is_instance_valid(_player):
		return
	if source == _player and victim != _player:
		total_damage += amount
		_damage_events.append({"time": _elapsed, "amount": amount})
		_add_log("造成伤害 → %s  %.0f" % [victim.display_name, amount], "#d9d4c7")
	if victim == _player:
		total_taken += amount
		_add_log("受到伤害  %.0f" % amount, "#ff8a78")
	statistics_changed.emit()


func _on_actor_defeated(actor: CombatActor) -> void:
	_add_log("击败 " + actor.display_name, "#9fe3b0")
	statistics_changed.emit()


func _add_log(message: String, color: String) -> void:
	_log.append({"text": message, "color": color})
	while _log.size() > 40:
		_log.pop_front()


func get_dps() -> float:
	var damage := 0.0
	for entry in _damage_events:
		damage += float(entry.get("amount", 0.0))
	return damage / minf(10.0, maxf(1.0, _elapsed))


func get_recent_log(limit: int = 7) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var start := maxi(0, _log.size() - limit)
	for index in range(start, _log.size()):
		result.append(_log[index].duplicate(true))
	return result
