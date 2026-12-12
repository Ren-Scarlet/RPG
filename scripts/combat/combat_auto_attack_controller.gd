extends Node
class_name CombatAutoAttackController
## 自动攻击独立循环：只负责攻击条件、间隔与伤害，不管理技能/GCD。
var enabled := true
var _player: CombatActor
var _interval := 2.5
var _damage := 35.0
var _range := 90.0
var _remaining := 0.0

func setup(player: CombatActor, config: Dictionary) -> void:
	_player = player
	_interval = maxf(0.1, float(config.get("interval", 2.5)))
	_damage = maxf(0.0, float(config.get("damage", 35.0)))
	_range = maxf(0.0, float(config.get("range", 90.0)))

func update(delta: float, target: CombatActor, is_casting: bool) -> bool:
	if not enabled or not is_instance_valid(_player) or not _player.is_alive():
		return false
	if is_casting or not is_instance_valid(target) or not target.is_alive():
		return false
	_remaining = maxf(0.0, _remaining - delta)
	if _player.get_world_position().distance_to(target.get_world_position()) > _range:
		return false
	if _remaining > 0.0:
		return false
	if _damage > 0.0:
		target.take_damage(_damage, _player)
	_remaining = _interval
	return _damage > 0.0

func reset_cycle() -> void:
	_remaining = 0.0

func toggle() -> bool:
	enabled = not enabled
	return enabled
