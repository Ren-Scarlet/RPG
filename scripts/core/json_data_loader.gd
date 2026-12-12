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
