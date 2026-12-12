extends Node
class_name BossTimelineController
## Boss 内部时间轴：按阶段调度事件；玩家 HUD 只读取当前读条，不展示未来时间轴。

signal cast_changed(active: bool, action_name: String, remaining: float, duration: float)
signal phase_changed(phase_name: String)

const JSON_DATA_LOADER = preload("res://scripts/core/json_data_loader.gd")
@export_file("*.json") var timeline_path := "res://data/combat/training_boss_timeline.json"

var is_casting := false
var cast_name := ""
var cast_remaining := 0.0
var cast_duration := 0.0
var current_phase_name := ""
var _boss: CombatActor
var _mechanic: BossMechanicController
var _phases: Array = []
var _phase_index := -1
var _phase_elapsed := 0.0
var _event_index := 0
var _combat_started := false


func _ready() -> void:
	add_to_group("boss_timeline")
	_boss = get_parent().get_node_or_null("CombatActor") as CombatActor
	_mechanic = get_parent().get_node_or_null("MechanicController") as BossMechanicController
	_phases = JSON_DATA_LOADER.load_array(timeline_path, "Boss时间轴")
	if is_instance_valid(_boss):
		_boss.damaged.connect(_on_boss_damaged)
		_boss.defeated.connect(_on_boss_defeated)


func _process(delta: float) -> void:
	if not _combat_started or not is_instance_valid(_boss) or not _boss.is_alive():
		return
	_update_phase()
	if is_casting:
		cast_remaining = maxf(0.0, cast_remaining - delta)
		if cast_remaining <= 0.0:
			is_casting = false
			cast_changed.emit(false, cast_name, 0.0, cast_duration)
	_phase_elapsed += delta
	if is_casting or _phase_index < 0:
		return
	var events: Array = _phases[_phase_index].get("events", [])
	if _event_index >= events.size():
		return
	var event: Dictionary = events[_event_index]
	if _phase_elapsed >= float(event.get("time", 0.0)):
		_event_index += 1
		_begin_event(event)


func _on_boss_defeated(_actor: CombatActor) -> void:
	_combat_started = false
	is_casting = false
	cast_changed.emit(false, cast_name, 0.0, cast_duration)
	if is_instance_valid(_mechanic):
		_mechanic.cancel_mechanic()


func _on_boss_damaged(_amount: float, source: CombatActor) -> void:
	if source != null and source.faction == &"player" and not _combat_started:
		_combat_started = true
		_update_phase(true)


func _update_phase(force: bool = false) -> void:
	var next_index := 0
	for index in range(_phases.size()):
		var threshold := float(_phases[index].get("hp_threshold", 1.0))
		if _boss.current_hp / _boss.max_hp <= threshold:
			next_index = index
	if force or next_index != _phase_index:
		_phase_index = next_index
		_phase_elapsed = 0.0
		_event_index = 0
		current_phase_name = str(_phases[_phase_index].get("name", "阶段 %d" % (_phase_index + 1)))
		phase_changed.emit(current_phase_name)


func _begin_event(event: Dictionary) -> void:
	cast_name = str(event.get("name", "Boss技能"))
	cast_duration = maxf(0.0, float(event.get("cast_time", 0.0)))
	cast_remaining = cast_duration
	is_casting = cast_duration > 0.0
	cast_changed.emit(is_casting, cast_name, cast_remaining, cast_duration)
	var mechanic: Dictionary = event.get("mechanic", {})
	if not mechanic.is_empty() and is_instance_valid(_mechanic):
		mechanic["cast_time"] = cast_duration
		_mechanic.start_mechanic(mechanic, _boss)
