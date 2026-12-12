extends VBoxContainer
class_name CombatHUDResourcePanel
## 根据 CombatActor 的资源定义生成 UI；不包含任何职业名称或职业资源分支。

var _actor: CombatActor
var _resource_ids: Array[String] = []
var _layout_signature := ""
var _rows: Dictionary = {}


func setup(actor: CombatActor) -> void:
	_actor = actor
	if is_instance_valid(_actor):
		_actor.resources_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if not is_instance_valid(_actor):
		return
	var ids := _actor.get_resource_ids()
	var signature := ""
	for definition in _actor.get_resources():
		signature += "%s|%s|%s|%s|" % [str(definition.get("id", "")), str(definition.get("name", "")), str(definition.get("icon", "")), str(definition.get("display", {}))]
	if ids != _resource_ids or signature != _layout_signature:
		_rebuild(ids)
		_layout_signature = signature
	for resource_id in _resource_ids:
		var data := _actor.get_resource_data(resource_id)
		var row: Dictionary = _rows.get(resource_id, {})
		if row.is_empty():
			continue
		var current := float(data.get("current", 0.0))
		var maximum := maxf(1.0, float(data.get("maximum", 0.0)))
		var display: Dictionary = data.get("display", {})
		var value_label := row.get("value") as Label
		if is_instance_valid(value_label):
			value_label.text = "%s / %s" % [_format_value(current), _format_value(float(data.get("maximum", 0.0)))]
		var bar := row.get("bar") as ProgressBar
		if is_instance_valid(bar):
			bar.max_value = maximum
			bar.value = current
		var pips: Array = row.get("pips", [])
		if not pips.is_empty():
			for index in range(pips.size()):
				var pip := pips[index] as ColorRect
				pip.color = _resource_color(display) if index < int(round(current)) else Color("#303844")


func _rebuild(ids: Array[String]) -> void:
	for child in get_children():
		child.queue_free()
	_rows.clear()
	_resource_ids = ids.duplicate()
	for resource_id in _resource_ids:
		var data := _actor.get_resource_data(resource_id)
		if not bool(data.get("visible", true)):
			continue
		var display: Dictionary = data.get("display", {})
		var kind := str(display.get("type", "bar"))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		add_child(row)
		var title := Label.new()
		var icon_text := str(data.get("icon", ""))
		title.text = (icon_text + " " if not icon_text.is_empty() else "") + str(data.get("name", resource_id))
		title.custom_minimum_size.x = 68
		row.add_child(title)
		var controls: Dictionary = {"title": title}
		match kind:
			"pips":
				var pip_row := HBoxContainer.new()
				pip_row.add_theme_constant_override("separation", 3)
				row.add_child(pip_row)
				var pip_list: Array[ColorRect] = []
				var count := clampi(int(display.get("count", data.get("maximum", 0))), 1, 20)
				for _index in range(count):
					var pip := ColorRect.new()
					pip.custom_minimum_size = Vector2(10, 10)
					pip.color = Color("#303844")
					pip_row.add_child(pip)
					pip_list.append(pip)
				controls["pips"] = pip_list
			"counter":
				var counter := Label.new()
				row.add_child(counter)
				controls["value"] = counter
			_:
				var bar := ProgressBar.new()
				bar.custom_minimum_size = Vector2(82, 15)
				bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				bar.show_percentage = false
				var fill := StyleBoxFlat.new()
				fill.bg_color = _resource_color(display)
				bar.add_theme_stylebox_override("fill", fill)
				row.add_child(bar)
				controls["bar"] = bar
				if bool(display.get("show_value", true)):
					var value := Label.new()
					value.custom_minimum_size.x = 52
					row.add_child(value)
					controls["value"] = value
		_rows[resource_id] = controls


func _resource_color(display: Dictionary) -> Color:
	return Color.from_string(str(display.get("color", "#d6a34a")), Color("#d6a34a"))


func _format_value(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value
