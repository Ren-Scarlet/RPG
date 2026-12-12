extends Node
## 运行时任务状态：统一保存当前接取的任务，供据点与副本读取。

var current_task: Dictionary = {}


func accept_task(task_data: Dictionary) -> void:
	current_task = task_data.duplicate(true)


func has_accepted_task() -> bool:
	return not current_task.is_empty()


func clear_task() -> void:
	current_task.clear()
