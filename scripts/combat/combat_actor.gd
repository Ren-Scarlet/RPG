extends Node
class_name CombatActor
## 战斗单位组件：统一提供目标信息、生命值和受击入口。

signal health_changed(current_hp: float, maximum_hp: float)
signal defeated(actor: CombatActor)

@export var display_name: String = "未命名目标"
@export var faction: StringName = &"enemy"
@export var max_hp: float = 1000.0
@export var target_radius: float = 40.0

var current_hp: float = 0.0
var _entity: Node2D


func _ready() -> void:
	_entity = get_parent() as Node2D
	if _entity == null:
		push_error("CombatActor 必须作为 Node2D 战斗单位的子节点。")
		return

	current_hp = max_hp
	add_to_group("combat_actors")
	health_changed.emit(current_hp, max_hp)


func get_world_position() -> Vector2:
	if _entity == null:
		return Vector2.ZERO
	return _entity.global_position


func is_alive() -> bool:
	return _entity != null and current_hp > 0.0


func take_damage(amount: float) -> void:
	if not is_alive() or amount <= 0.0:
		return

	current_hp = maxf(0.0, current_hp - amount)
	health_changed.emit(current_hp, max_hp)

	if current_hp <= 0.0:
		_entity.modulate = Color(0.45, 0.45, 0.45, 1.0)
		defeated.emit(self)


func set_selected(selected: bool) -> void:
	if _entity == null:
		return
	var ring := _entity.get_node_or_null("SelectionRing") as CanvasItem
	if ring != null:
		ring.visible = selected and is_alive()
