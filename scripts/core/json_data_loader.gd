extends RefCounted
## 统一读取顶层为数组的 JSON 数据文件。

static func load_array(file_path: String, data_name: String) -> Array:
	if not FileAccess.file_exists(file_path):
		push_error("%s 数据文件不存在：%s" % [data_name, file_path])
		return []
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("无法读取%s数据文件：%s" % [data_name, file_path])
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_ARRAY:
		push_error("%s数据格式错误：顶层内容必须是数组。" % data_name)
		return []
	return parsed

static func load_unique_array(file_path: String, data_name: String, id_key: String = "id") -> Array:
	var result: Array = []
	var seen: Dictionary = {}
	for entry in load_array(file_path, data_name):
		if not entry is Dictionary:
			push_warning("%s数据包含非对象条目，已忽略。" % data_name)
			continue
		var entry_id := str(entry.get(id_key, "")).strip_edges()
		if entry_id.is_empty():
			push_warning("%s数据存在缺少 %s 的条目，已忽略。" % [data_name, id_key])
			continue
		if seen.has(entry_id):
			push_warning("%s数据存在重复 ID，已忽略后续条目：%s" % [data_name, entry_id])
			continue
		seen[entry_id] = true
		result.append(entry)
	return result
