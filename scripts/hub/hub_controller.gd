extends Control
## 据点场景：负责展示据点及四个功能入口的位置。
## 各入口的具体功能在后续阶段分别实现。

const FACILITY_NAMES := [
	"铁匠铺",
	"任务板",
	"商店",
	"任务出发点"
]


func _ready() -> void:
	_build_hub()


func _build_hub() -> void:
	var background := ColorRect.new()
	background.color = Color("#171c27")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 64
	page.offset_top = 48
	page.offset_right = -64
	page.offset_bottom = -48
	page.add_theme_constant_override("separation", 28)
	add_child(page)

	var heading := Label.new()
	heading.text = "玩家据点"
	heading.add_theme_font_size_override("font_size", 36)
	page.add_child(heading)

	var subtitle := Label.new()
	subtitle.text = "冒险者整备与任务出发的地方"
	subtitle.add_theme_color_override("font_color", Color("#aab2c5"))
	page.add_child(subtitle)

	var facility_grid := GridContainer.new()
	facility_grid.columns = 2
	facility_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	facility_grid.add_theme_constant_override("h_separation", 20)
	facility_grid.add_theme_constant_override("v_separation", 20)
	page.add_child(facility_grid)

	for facility_name in FACILITY_NAMES:
		facility_grid.add_child(_create_facility_panel(facility_name))


func _create_facility_panel(facility_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(400, 190)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#252d3b")
	panel_style.border_color = Color("#46536a")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 28
	panel_style.content_margin_top = 24
	panel_style.content_margin_right = 28
	panel_style.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", panel_style)

	var layout := VBoxContainer.new()
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)

	var title := Label.new()
	title.text = facility_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	layout.add_child(title)

	var status := Label.new()
	status.text = "功能将在后续阶段制作"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color("#aab2c5"))
	layout.add_child(status)

	return panel
