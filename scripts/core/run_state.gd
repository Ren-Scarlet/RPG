extends Node
## 运行时任务状态唯一来源，包含本次副本的任务计时。

var current_task: Dictionary = {}\nvar hub_player_position := Vector2(800.0, 800.0)\nvar has_saved_hub_player_position := false
var task_elapsed_seconds := 0.0
var _task_timer_running := false


func _process(delta: float) -> void:
	if _task_timer_running:
		task_elapsed_seconds += delta


func save_hub_player_position(position: Vector2) -> void:\n\thub_player_position = position\n\thas_saved_hub_player_position = true\n\n\nfunc get_hub_player_position() -> Vector2:\n\treturn hub_player_position\n\n\nfunc accept_task(task_data: Dictionary) -> void:
	current_task = task_data.duplicate(true)
	task_elapsed_seconds = 0.0
	_task_timer_running = false


func start_task_timer() -> void:
	if not current_task.is_empty():
		task_elapsed_seconds = 0.0
		_task_timer_running = true


func stop_task_timer() -> void:
	_task_timer_running = false


func has_accepted_task() -> bool:
	return not current_task.is_empty()


func has_task_time_limit() -> bool:
	return float(current_task.get("time_limit_seconds", 0.0)) > 0.0


func get_task_time_remaining() -> float:
	if not has_task_time_limit():
		return -1.0
	return maxf(0.0, float(current_task.get("time_limit_seconds", 0.0)) - task_elapsed_seconds)


func get_task_time_text() -> String:
	if not has_task_time_limit():
		return "不限时"
	var remaining := int(ceil(get_task_time_remaining()))
	return "剩余 %02d:%02d" % [floori(float(remaining) / 60.0), remaining % 60]


func clear_task() -> void:
	current_task.clear()
	task_elapsed_seconds = 0.0
	_task_timer_running = false
