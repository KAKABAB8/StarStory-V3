extends Control

const HeightmapLoader = preload("res://src/tools/terrain_generator/heightmap_loader.gd")
const Analyzer = preload("res://src/tools/terrain_generator/terrain_analyzer.gd")
const Hydrology = preload("res://src/tools/terrain_generator/terrain_hydrology.gd")
const Ecology = preload("res://src/tools/terrain_generator/terrain_ecology.gd")
const TreeBSPBuilder = preload("res://src/tools/terrain_generator/tree_bsp_builder.gd")
const Classifier = preload("res://src/tools/terrain_generator/terrain_classifier.gd")
const BSPBuilder = preload("res://src/tools/terrain_generator/bsp_builder.gd")
const Renderer = preload("res://src/tools/terrain_generator/terrain_renderer.gd")
const Preview = preload("res://src/tools/terrain_generator/terrain_preview.gd")
const Preview3D = preload("res://src/tools/terrain_generator/terrain_3d_preview.gd")

var _source_image: Image
var _analysis: Dictionary = {}
var _terrain := PackedByteArray()
var _tree: Dictionary = {}
var _hydrology: Dictionary = {}
var _ecology: Dictionary = {}
var _tree_blocks: Array = []
var _height_render: Image
var _terrain_render: Image
var _tree_render: Image
var _abstract_render: Image
var _leaf_regions: Array = []
var _draw_regions: Array = []
var _last_rules: Dictionary = {}
var _last_bsp_settings: Dictionary = {}
var _preview: Control
var _preview_3d: SubViewportContainer
var _layer_select: OptionButton
var _view_mode_select: OptionButton
var _palette_select: OptionButton
var _status: Label
var _stats: Label
var _controls: Dictionary = {}
var _custom_colour_controls: Array = []
var _river_colour_controls: Array = []
var _tree_colour_controls: Array = []
var _legend_labels: Array = []
var _open_dialog: FileDialog
var _json_dialog: FileDialog
var _png_dialog: FileDialog
var _loading_preferences := false
const PREFERENCES_PATH := "user://terrain_generator_settings.cfg"


func _ready() -> void:
	theme = _create_theme()
	_build_ui()
	_build_dialogs()
	_load_preferences()
	_wire_preference_saving()
	_source_image = HeightmapLoader.make_demo()
	_generate()


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var heading := HBoxContainer.new()
	root.add_child(heading)
	var title := Label.new()
	title.text = "TERRAIN // ADAPTIVE BSP MAP LAB"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var badge := Label.new()
	badge.text = "MVP  HEIGHT → CLASSIFY → BSP"
	badge.add_theme_color_override("font_color", Color("69d8c4"))
	heading.add_child(badge)

	var toolbar := HBoxContainer.new()
	root.add_child(toolbar)
	_add_button(toolbar, "导入 PNG / RAW", _show_open_dialog)
	_add_button(toolbar, "重新生成 / Regenerate", _generate)
	_add_button(toolbar, "重置参数 / Reset", _reset_preferences)
	toolbar.add_child(VSeparator.new())
	_layer_select = OptionButton.new()
	_layer_select.add_item("原始高度 / Original Height")
	_layer_select.add_item("地形分类 / Terrain Classification")
	_layer_select.add_item("BSP 色块与边框 / BSP Blocks + Borders")
	_layer_select.selected = 2
	_layer_select.custom_minimum_size.x = 145
	_layer_select.fit_to_longest_item = false
	_layer_select.item_selected.connect(_refresh_preview)
	toolbar.add_child(_layer_select)
	_view_mode_select = OptionButton.new()
	_view_mode_select.add_item("2D 地图 / 2D Map")
	_view_mode_select.add_item("3D 高度方块 / 3D Height Blocks")
	_view_mode_select.custom_minimum_size.x = 130
	_view_mode_select.fit_to_longest_item = false
	_view_mode_select.item_selected.connect(_view_mode_changed)
	toolbar.add_child(_view_mode_select)

	var body := HSplitContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.split_offset = -360
	root.add_child(body)
	var preview_panel := PanelContainer.new()
	preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(preview_panel)
	var preview_host := Control.new()
	preview_host.custom_minimum_size = Vector2(560, 520)
	preview_panel.add_child(preview_host)
	_preview = Preview.new()
	_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview_host.add_child(_preview)
	_preview_3d = Preview3D.new()
	_preview_3d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview_3d.visible = false
	preview_host.add_child(_preview_3d)

	var tabs := TabContainer.new()
	tabs.custom_minimum_size.x = 340
	body.add_child(tabs)
	var base_scroll := ScrollContainer.new()
	base_scroll.name = "基础参数 / Base"
	tabs.add_child(base_scroll)
	var base_settings := VBoxContainer.new()
	base_scroll.add_child(base_settings)
	var display_scroll := ScrollContainer.new()
	display_scroll.name = "显示与颜色 / Display"
	tabs.add_child(display_scroll)
	var display_settings := VBoxContainer.new()
	display_scroll.add_child(display_settings)
	var export_scroll := ScrollContainer.new()
	export_scroll.name = "导出 / Export"
	tabs.add_child(export_scroll)
	var export_settings := VBoxContainer.new()
	export_scroll.add_child(export_settings)
	var settings: VBoxContainer = base_settings
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_theme_constant_override("separation", 8)
	_add_section(settings, "输入 / INPUT")
	_add_spin(settings, "raw_width", "RAW 宽度 / Width", 16, 4096, 256, 1)
	_add_spin(settings, "raw_height", "RAW 高度 / Height", 16, 4096, 256, 1)
	_add_section(settings, "地形分类规则 / CLASSIFICATION")
	_add_spin(settings, "water_level", "水位 / Water level", 0.0, 1.0, 0.28, 0.01)
	_add_spin(settings, "shore_width", "浅滩宽度 / Shore width", 0.0, 0.25, 0.055, 0.005)
	_add_spin(settings, "sand_max_height", "沙地最大高度 / Sand max", 0.0, 1.0, 0.43, 0.01)
	_add_spin(settings, "rock_min_height", "岩石最小高度 / Rock min", 0.0, 1.0, 0.68, 0.01)
	_add_spin(settings, "rock_min_slope", "岩石最小坡度 / Rock slope", 0.0, 1.0, 0.46, 0.01)
	_add_spin(settings, "gravel_min_delta", "砂砾局部差 / Gravel delta", 0.0, 0.5, 0.10, 0.01)
	_add_spin(settings, "random_strength", "分类扰动 / Random perturbation", 0.0, 0.2, 0.025, 0.005)
	_add_spin(settings, "smooth_passes", "边界平滑 / Boundary smoothing", 0, 4, 1, 1)
	_add_spin(settings, "seed", "随机种子 / Random seed", 0, 999999999, 1847, 1)
	_add_section(settings, "水文模拟 / HYDROLOGY")
	var river_simulation := CheckBox.new()
	river_simulation.text = "启用流水模拟 / Enable River Simulation"
	river_simulation.button_pressed = true
	_controls.river_simulation = river_simulation
	settings.add_child(river_simulation)
	_add_slider(settings, "river_flow_threshold", "河流流量阈值 / Flow threshold", 0.20, 0.95, 0.68)
	_add_slider(settings, "flow_convergence", "水流汇聚速度 / Flow convergence", 0.30, 2.50, 1.0)
	_add_slider(settings, "lowland_river_suppression", "低海拔河源抑制 / Lowland source suppression", 0.0, 0.35, 0.14)
	_add_slider(settings, "erosion_depth", "3D 侵蚀高度 / 3D erosion depth", 0.0, 0.60, 0.24)
	_add_spin(settings, "river_max_width", "下游最大河宽（格） / Downstream max width", 1, 8, 3, 1)
	_add_spin(settings, "river_shore_radius", "河岸半径 / Shore radius", 0, 8, 2, 1)
	_add_spin(settings, "main_river_min_region", "主河最小区域 / Main river min", 1, 32, 3, 1)
	_add_slider(settings, "hydrology_subdivision_strength", "水文细分强度 / Hydro strength", 0.0, 2.0, 1.0)
	_add_section(settings, "树木生态 / TREE ECOLOGY")
	var vegetation := CheckBox.new()
	vegetation.text = "启用树木生成 / Enable Tree Generation"
	vegetation.button_pressed = true
	_controls.vegetation = vegetation
	settings.add_child(vegetation)
	var show_trees := CheckBox.new()
	show_trees.text = "显示树木覆盖层 / Show tree overlay"
	show_trees.button_pressed = true
	show_trees.toggled.connect(func(_enabled: bool) -> void: _refresh_preview())
	_controls.show_trees = show_trees
	settings.add_child(show_trees)
	_add_slider(settings, "tree_density_threshold", "树木密度阈值 / Tree density", 0.15, 0.9, 0.52)
	_add_spin(settings, "tree_max_height", "树木最大高度（3D单位） / Tree max height", 0.05, 1.0, 0.35, 0.01)
	_add_spin(settings, "tree_growth_passes", "树木生长轮次 / Growth passes", 0, 16, 5, 1)
	_add_spin(settings, "tree_extra_depth", "树木额外细分层数 / Tree extra subdivision", 0, 6, 2, 1)
	_add_spin(settings, "tree_bsp_min_size", "树木 BSP 最小块 / Tree BSP min", 2, 32, 6, 1)
	_add_section(settings, "BSP 自适应细分 / ADAPTIVE SUBDIVISION")
	_add_spin(settings, "max_depth", "最大深度 / Max depth", 1, 20, 18, 1)
	_add_spin(settings, "initial_cell_size", "强制初始格 / Initial cell", 2, 128, 12, 1)
	_add_spin(settings, "min_size", "最小区域 / Minimum region", 1, 64, 2, 1)
	_add_spin(settings, "threshold", "细分阈值 / Threshold", 0.01, 0.9, 0.08, 0.01)
	_add_spin(settings, "random_offset", "切割位置随机 / Split offset", 0.0, 0.4, 0.12, 0.01)
	_add_slider(settings, "vertical_split_ratio", "纵切偏好 / Vertical preference", 0.05, 0.95, 0.50)
	_add_slider(settings, "direction_randomness", "方向随机度 / Direction randomness", 0.0, 1.0, 0.55)
	_add_slider(settings, "minimum_aspect_ratio", "最小长宽比保护 / Min aspect", 0.08, 0.5, 0.22)
	var aspect := CheckBox.new()
	aspect.text = "保持区域长宽比 / Preserve aspect ratio"
	aspect.button_pressed = true
	_controls.preserve_aspect = aspect
	settings.add_child(aspect)
	var probability_stop := CheckBox.new()
	probability_stop.text = "递增概率阻止细分 / Progressive stop"
	probability_stop.tooltip_text = "After the forced initial grid, deeper branches get a higher chance to stop subdividing."
	_controls.probability_stop = probability_stop
	settings.add_child(probability_stop)
	_add_slider(settings, "stop_probability_multiplier", "阻止细分倍率 / Stop multiplier", 0.0, 2.0, 1.0)
	var random_subdivision := CheckBox.new()
	random_subdivision.text = "随机强制细分 / Random subdivision"
	random_subdivision.tooltip_text = "在误差已满足停止条件时，仍按概率继续细分以生成局部细节。"
	_controls.random_subdivision = random_subdivision
	settings.add_child(random_subdivision)
	_add_slider(settings, "random_subdivision_multiplier", "随机细分倍率 / Random multiplier", 0.0, 1.0, 0.18)
	var merge := CheckBox.new()
	merge.text = "合并同色矩形 / Merge same-colour"
	merge.button_pressed = true
	merge.toggled.connect(_apply_region_merging)
	_controls.merge_rectangles = merge
	settings.add_child(merge)
	settings = display_settings
	_add_section(settings, "颜色模式 / COLOUR MODE")
	_add_palette_controls(settings)
	_add_section(settings, "河流颜色 / RIVER COLOURS")
	_add_river_colour_controls(settings)
	_add_section(settings, "树木颜色 / TREE COLOURS")
	_add_tree_colour_controls(settings)
	var height_glitch := CheckBox.new()
	height_glitch.text = "红蓝高度位移滤镜 / Red-blue height displacement"
	height_glitch.toggled.connect(func(_enabled: bool) -> void: _refresh_preview())
	_controls.height_glitch = height_glitch
	settings.add_child(height_glitch)
	_add_slider(settings, "height_glitch_frequency", "故障批次频率（批/秒） / Glitch batches", 0.0, 30.0, 10.0, _height_glitch_changed)
	_add_spin(settings, "height_glitch_batch_size", "每批故障方块数 / Blocks per glitch batch", 1, 120, 10, 1)
	_add_slider(settings, "height_glitch_duration", "漂移时长（秒） / Drift duration", 0.10, 10.0, 0.65, _height_glitch_changed)
	_add_slider(settings, "height_glitch_duration_randomness", "时长随机性 / Duration randomness", 0.0, 1.0, 0.45, _height_glitch_changed)
	_add_slider(settings, "ripple_fade_distance", "涟漪衰减距离（格） / Ripple fade distance", 20.0, 600.0, 220.0, _height_glitch_changed)
	var click_ripple := CheckBox.new()
	click_ripple.text = "点击涟漪边缘特效 / Click ripple edge effect"
	click_ripple.toggled.connect(func(_enabled: bool) -> void: _refresh_preview())
	_controls.click_ripple = click_ripple
	settings.add_child(click_ripple)
	var glitch_3d := CheckBox.new()
	glitch_3d.text = "3D RGB 通道幽灵 / 3D RGB channel ghosts"
	glitch_3d.toggled.connect(func(_enabled: bool) -> void: _refresh_preview())
	_controls.glitch_3d = glitch_3d
	settings.add_child(glitch_3d)
	var ripple_3d := CheckBox.new()
	ripple_3d.text = "3D Ctrl+点击涟漪 / 3D Ctrl+click ripple"
	ripple_3d.toggled.connect(func(_enabled: bool) -> void: _refresh_preview())
	_controls.ripple_3d = ripple_3d
	settings.add_child(ripple_3d)
	_add_section(settings, "3D 模式 / 3D MODE")
	var lighting := CheckBox.new()
	lighting.text = "简单光影与阴影 / Simple lighting + shadows"
	lighting.tooltip_text = "开启定向光、立方体明暗与投射阴影；关闭时保持纯色无光照。"
	lighting.toggled.connect(_lighting_changed)
	_controls.simple_lighting = lighting
	settings.add_child(lighting)
	_add_slider(settings, "light_intensity", "光源亮度 / Light intensity", 0.0, 3.0, 1.25, _light_intensity_changed)
	_add_section(settings, "后续阶段 / NEXT STAGES")
	for text in ["启用河流模拟 / Enable River Simulation", "启用植被生长 / Enable Vegetation Growth", "启用边缘细化 / Enable Edge Refinement"]:
		var option := CheckBox.new()
		option.text = text
		option.disabled = true
		option.tooltip_text = "Reserved extension point; not part of the first runnable MVP."
		settings.add_child(option)
	_add_section(settings, "地形图例 / TERRAIN LEGEND")
	for kind in TerrainTypes.NAMES.size():
		var legend := Label.new()
		legend.text = "■  %s" % TerrainTypes.name_of(kind)
		_legend_labels.append(legend)
		settings.add_child(legend)
	_stats = Label.new()
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings.add_child(_stats)
	settings = export_settings
	_add_section(settings, "导出 / EXPORT")
	_add_button(settings, "导出 BSP JSON / Export BSP JSON", _show_json_dialog)
	_add_button(settings, "导出地图 PNG / Export map PNG", _show_png_dialog)

	_status = Label.new()
	_status.text = "Ready"
	_status.add_theme_color_override("font_color", Color("93a7a5"))
	root.add_child(_status)


func _build_dialogs() -> void:
	_open_dialog = FileDialog.new()
	_open_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_open_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_open_dialog.filters = PackedStringArray(["*.png ; PNG height maps", "*.raw ; RAW height maps"])
	_open_dialog.file_selected.connect(_load_heightmap)
	add_child(_open_dialog)
	_json_dialog = FileDialog.new()
	_json_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_json_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_json_dialog.filters = PackedStringArray(["*.json ; BSP tree JSON"])
	_json_dialog.file_selected.connect(_export_json)
	add_child(_json_dialog)
	_png_dialog = FileDialog.new()
	_png_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_png_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_png_dialog.filters = PackedStringArray(["*.png ; Terrain map PNG"])
	_png_dialog.file_selected.connect(_export_png)
	add_child(_png_dialog)


func _wire_preference_saving() -> void:
	for control in _controls.values():
		if control is Range:
			control.value_changed.connect(func(_value_changed: float) -> void: _save_preferences())
		elif control is BaseButton:
			control.toggled.connect(func(_pressed: bool) -> void: _save_preferences())
		elif control is OptionButton:
			control.item_selected.connect(func(_selected: int) -> void: _save_preferences())
	_palette_select.item_selected.connect(func(_selected: int) -> void: _save_preferences())
	_view_mode_select.item_selected.connect(func(_selected: int) -> void: _save_preferences())
	_layer_select.item_selected.connect(func(_selected: int) -> void: _save_preferences())
	for picker in _custom_colour_controls:
		picker.color_changed.connect(func(_colour: Color) -> void: _save_preferences())
	for picker in _river_colour_controls:
		picker.color_changed.connect(func(_colour: Color) -> void: _save_preferences())
	for picker in _tree_colour_controls:
		picker.color_changed.connect(func(_colour: Color) -> void: _save_preferences())


func _save_preferences() -> void:
	if _loading_preferences:
		return
	var values := {}
	for key in _controls:
		var control = _controls[key]
		if control is Range:
			values[key] = control.value
		elif control is BaseButton:
			values[key] = control.button_pressed
		elif control is OptionButton:
			values[key] = control.selected
	values.palette = _palette_select.selected
	values.layer = _layer_select.selected
	values.view_mode = _view_mode_select.selected
	var colours: Array = []
	for picker in _custom_colour_controls:
		colours.append(picker.color)
	values.custom_colours = colours
	var river_colours: Array = []
	for picker in _river_colour_controls:
		river_colours.append(picker.color)
	values.river_colours = river_colours
	var tree_colours: Array = []
	for picker in _tree_colour_controls:
		tree_colours.append(picker.color)
	values.tree_colours = tree_colours
	var config := ConfigFile.new()
	config.set_value("generator", "values", values)
	config.save(PREFERENCES_PATH)


func _load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(PREFERENCES_PATH) != OK:
		return
	var values: Dictionary = config.get_value("generator", "values", {})
	_loading_preferences = true
	for key in _controls:
		if not values.has(key):
			continue
		var control = _controls[key]
		if control is Range:
			control.value = values[key]
		elif control is BaseButton:
			control.button_pressed = values[key]
		elif control is OptionButton:
			control.selected = int(values[key])
	_palette_select.selected = int(values.get("palette", _palette_select.selected))
	_layer_select.selected = int(values.get("layer", _layer_select.selected))
	_view_mode_select.selected = int(values.get("view_mode", _view_mode_select.selected))
	var colours: Array = values.get("custom_colours", [])
	for index in mini(colours.size(), _custom_colour_controls.size()):
		_custom_colour_controls[index].color = colours[index]
	var river_colours: Array = values.get("river_colours", [])
	for index in mini(river_colours.size(), _river_colour_controls.size()):
		_river_colour_controls[index].color = river_colours[index]
	var tree_colours: Array = values.get("tree_colours", [])
	for index in mini(tree_colours.size(), _tree_colour_controls.size()):
		_tree_colour_controls[index].color = tree_colours[index]
	_loading_preferences = false
	_set_custom_colour_controls(_palette_id() == "custom")


func _reset_preferences() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PREFERENCES_PATH))
	get_tree().reload_current_scene()


func _generate() -> void:
	if _source_image == null or _source_image.is_empty():
		return
	_status.text = "Analyzing height, slope, curvature and local relief…"
	_analysis = Analyzer.analyze(_source_image)
	var rules := Classifier.default_rules()
	for key in rules:
		rules[key] = _value(key)
	_last_rules = rules.duplicate(true)
	_hydrology = Hydrology.simulate(_analysis, {
		"enabled": _controls.river_simulation.button_pressed,
		"flow_threshold": _value("river_flow_threshold"),
		"flow_convergence": _value("flow_convergence"),
		"lowland_source_suppression": _value("lowland_river_suppression"),
		"max_width": int(_value("river_max_width")),
		"shore_radius": int(_value("river_shore_radius")),
		"water_level": rules.water_level,
	})
	_terrain = Classifier.classify(_analysis, rules, _hydrology)
	_ecology = Ecology.generate(_analysis, _terrain, _hydrology, {"enabled": _controls.vegetation.button_pressed, "seed": int(_value("seed")), "density_threshold": _value("tree_density_threshold"), "max_tree_height": _value("tree_max_height"), "growth_passes": int(_value("tree_growth_passes"))})
	var bsp_settings := {
		"max_depth": int(_value("max_depth")),
		"initial_cell_size": int(_value("initial_cell_size")),
		"min_size": int(_value("min_size")),
		"threshold": _value("threshold"),
		"random_offset": _value("random_offset"),
		"preserve_aspect": _controls.preserve_aspect.button_pressed,
		"vertical_split_ratio": _value("vertical_split_ratio"),
		"direction_randomness": _value("direction_randomness"),
		"minimum_aspect_ratio": _value("minimum_aspect_ratio"),
		"enable_probability_stop": _controls.probability_stop.button_pressed,
		"stop_probability_multiplier": _value("stop_probability_multiplier"),
		"enable_random_subdivision": _controls.random_subdivision.button_pressed,
		"random_subdivision_multiplier": _value("random_subdivision_multiplier"),
		"hydrology": _hydrology,
		"water_level": rules.water_level,
		"hydrology_subdivision_strength": _value("hydrology_subdivision_strength"),
		"main_river_min_region": int(_value("main_river_min_region")),
		"seed": int(_value("seed")),
	}
	_last_bsp_settings = bsp_settings.duplicate(true)
	_last_bsp_settings.erase("hydrology")
	_last_bsp_settings.hydrology_enabled = bool(_hydrology.get("enabled", false))
	_tree = BSPBuilder.new().build(_analysis, _terrain, bsp_settings)
	_height_render = Renderer.height_image(_analysis)
	_terrain_render = Renderer.terrain_image(_analysis, _terrain, _palette_id(), _custom_colours(), _hydrology, _river_colours())
	_leaf_regions = Renderer.leaf_regions(_tree)
	_apply_region_merging(_controls.merge_rectangles.button_pressed)
	_refresh_preview()
	_update_stats()
	_status.text = "Generated %dx%d analysis field and adaptive BSP tree." % [_analysis.width, _analysis.height]


func _refresh_preview(_selected := 0) -> void:
	if _analysis.is_empty():
		return
	match _layer_select.selected:
		0: _preview.set_preview(_height_render, {}, false)
		1: _preview.set_preview(_terrain_render, {}, false)
		_: _preview.set_preview(_display_map_image(), _tree, true, _draw_regions)
	if _view_mode_select.selected == 1:
		_preview_3d.set_lighting(_controls.simple_lighting.button_pressed)
		_preview_3d.set_light_intensity(_value("light_intensity"))
		_preview_3d.set_effect_options(_controls.glitch_3d.button_pressed, _controls.ripple_3d.button_pressed, _value("height_glitch_frequency"), int(_value("height_glitch_batch_size")), _value("height_glitch_duration"), _value("height_glitch_duration_randomness"), _value("ripple_fade_distance"))
		_preview_3d.set_map(Vector2i(_analysis.width, _analysis.height), _draw_regions, _palette_id(), _custom_colours(), _colour_offset_mode(), _value("offset_strength"), _tree_blocks if _controls.show_trees.button_pressed else [], _river_colours(), _value("erosion_depth"), _tree_colours(), _resolved_region_colours())
	else:
		_preview.set_height_displacement(_controls.height_glitch.button_pressed, _value("height_glitch_frequency"), _draw_regions, int(_value("height_glitch_batch_size")), _value("height_glitch_duration"), _value("height_glitch_duration_randomness"))
		_preview.set_click_ripple(_controls.click_ripple.button_pressed, _leaf_regions, _value("ripple_fade_distance"))


func _display_map_image() -> Image:
	return Renderer.overlay_trees(_abstract_render, _tree_blocks, _tree_colours()) if _controls.show_trees.button_pressed else _abstract_render


func _apply_region_merging(enabled: bool) -> void:
	if _leaf_regions.is_empty():
		return
	_draw_regions = Renderer.merge_same_terrain_rectangles(_leaf_regions) if enabled else _leaf_regions.duplicate(true)
	_abstract_render = Renderer.abstract_image(Vector2i(_analysis.width, _analysis.height), _draw_regions, _palette_id(), _custom_colours(), _colour_offset_mode(), _value("offset_strength"), _river_colours(), int(_value("boundary_blend_width")), _analysis)
	_tree_blocks = TreeBSPBuilder.new().build(_analysis, _ecology, {"extra_depth": int(_value("tree_extra_depth")), "min_size": int(_value("tree_bsp_min_size")), "threshold": 0.16, "density_threshold": _value("tree_density_threshold"), "max_height": _value("tree_max_height")}, _draw_regions)
	_tree_render = Renderer.tree_image(Vector2i(_analysis.width, _analysis.height), _tree_blocks, _tree_colours())
	_refresh_legend()
	_refresh_preview()


func _view_mode_changed(selected: int) -> void:
	_preview.visible = selected == 0
	_preview_3d.visible = selected == 1
	_refresh_preview()


func _add_palette_controls(parent: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "色卡 / Palette"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_palette_select = OptionButton.new()
	var ids := ["natural", "cyber", "frame_glitch", "mono", "custom"]
	for index in TerrainTypes.palette_names().size():
		_palette_select.add_item(TerrainTypes.palette_names()[index])
		_palette_select.set_item_metadata(index, ids[index])
	_palette_select.selected = 1
	_palette_select.item_selected.connect(_palette_changed)
	row.add_child(_palette_select)
	parent.add_child(row)
	for kind in TerrainTypes.NAMES.size():
		var custom_row := HBoxContainer.new()
		var custom_label := Label.new()
		custom_label.text = "%s 颜色 / Colour" % TerrainTypes.name_of(kind)
		custom_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_row.add_child(custom_label)
		var picker := ColorPickerButton.new()
		picker.color = TerrainTypes.color_of(kind)
		picker.custom_minimum_size.x = 112
		picker.color_changed.connect(_custom_colour_changed)
		_custom_colour_controls.append(picker)
		custom_row.add_child(picker)
		parent.add_child(custom_row)
	_set_custom_colour_controls(false)
	var offset_row := HBoxContainer.new()
	var offset_label := Label.new()
	offset_label.text = "颜色偏移 / Colour offset"
	offset_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	offset_row.add_child(offset_label)
	var offset_menu := OptionButton.new()
	var offset_names := ["无偏移 / None", "高大更深 / Higher + larger deeper", "小块更饱和 / Smaller more saturated", "区域边界渐变 / Region boundary blend"]
	var offset_ids := ["none", "deep", "inverse_size", "region_boundary"]
	for index in offset_names.size():
		offset_menu.add_item(offset_names[index])
		offset_menu.set_item_metadata(index, offset_ids[index])
	offset_menu.selected = 1
	offset_menu.item_selected.connect(_colour_offset_mode_changed)
	_controls.colour_offset_mode = offset_menu
	offset_row.add_child(offset_menu)
	parent.add_child(offset_row)
	_add_slider(parent, "offset_strength", "全范围偏移强度 / Full-range strength", 0.0, 2.5, 1.0, _offset_strength_changed)
	_add_slider(parent, "boundary_blend_width", "边界渐变宽度 / Boundary blend width", 0.0, 16.0, 3.0, _boundary_blend_changed)


func _add_river_colour_controls(parent: Control) -> void:
	var defaults := [Color("0d4d8f"), Color("6fd8dc")]
	for index in defaults.size():
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = "河流内层色 / Inner river" if index == 0 else "河岸外层色 / Outer shore"
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var picker := ColorPickerButton.new()
		picker.color = defaults[index]
		picker.custom_minimum_size.x = 112
		picker.color_changed.connect(func(_colour: Color) -> void: _refresh_colours())
		_river_colour_controls.append(picker)
		row.add_child(picker)
		parent.add_child(row)


func _add_tree_colour_controls(parent: Control) -> void:
	var defaults := [Color("245f3d"), Color("9ae681")]
	for index in defaults.size():
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = "树木深色 / Tree dark" if index == 0 else "树木亮色 / Tree light"
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var picker := ColorPickerButton.new()
		picker.color = defaults[index]
		picker.custom_minimum_size.x = 112
		picker.color_changed.connect(func(_colour: Color) -> void: _refresh_preview())
		_tree_colour_controls.append(picker)
		row.add_child(picker)
		parent.add_child(row)


func _palette_changed(_selected: int) -> void:
	_set_custom_colour_controls(_palette_id() == "custom")
	_refresh_colours()


func _custom_colour_changed(_colour: Color) -> void:
	if _palette_id() == "custom":
		_refresh_colours()


func _colour_offset_mode_changed(_selected: int) -> void:
	_refresh_colours()


func _offset_strength_changed(_value_changed: float) -> void:
	if _colour_offset_mode() != "none":
		_refresh_colours()


func _boundary_blend_changed(_value_changed: float) -> void:
	if _colour_offset_mode() == "region_boundary":
		_refresh_colours()


func _lighting_changed(enabled: bool) -> void:
	_preview_3d.set_lighting(enabled)


func _light_intensity_changed(value_changed: float) -> void:
	_preview_3d.set_light_intensity(value_changed)


func _height_glitch_changed(_value_changed: float) -> void:
	if not _analysis.is_empty():
		_refresh_preview()


func _set_custom_colour_controls(enabled: bool) -> void:
	for picker in _custom_colour_controls:
		picker.disabled = not enabled


func _refresh_colours() -> void:
	if _analysis.is_empty():
		return
	_terrain_render = Renderer.terrain_image(_analysis, _terrain, _palette_id(), _custom_colours(), _hydrology, _river_colours())
	_abstract_render = Renderer.abstract_image(Vector2i(_analysis.width, _analysis.height), _draw_regions, _palette_id(), _custom_colours(), _colour_offset_mode(), _value("offset_strength"), _river_colours(), int(_value("boundary_blend_width")), _analysis)
	_refresh_legend()
	_refresh_preview()


func _tree_colours() -> Array:
	var colours: Array = []
	for picker in _tree_colour_controls:
		colours.append(picker.color)
	return colours


func _resolved_region_colours() -> Array:
	var colours: Array = []
	if _abstract_render == null:
		return colours
	for region in _draw_regions:
		var values: Array = region.rect
		var sample_x := clampi(int(values[0]) + int(values[2]) / 2, 0, _abstract_render.get_width() - 1)
		var sample_y := clampi(int(values[1]) + int(values[3]) / 2, 0, _abstract_render.get_height() - 1)
		colours.append(_abstract_render.get_pixel(sample_x, sample_y))
	return colours


func _refresh_legend() -> void:
	for kind in _legend_labels.size():
		_legend_labels[kind].add_theme_color_override("font_color", TerrainTypes.color_of(kind, _palette_id(), _custom_colours()).lightened(0.12))


func _palette_id() -> String:
	return str(_palette_select.get_item_metadata(_palette_select.selected))


func _custom_colours() -> Array:
	var colours: Array = []
	for picker in _custom_colour_controls:
		colours.append(picker.color)
	return colours


func _river_colours() -> Array:
	var colours: Array = []
	for picker in _river_colour_controls:
		colours.append(picker.color)
	return colours


func _colour_offset_mode() -> String:
	return str(_controls.colour_offset_mode.get_item_metadata(_controls.colour_offset_mode.selected))


func _update_stats() -> void:
	var counts := PackedInt32Array([0, 0, 0, 0, 0])
	for kind in _terrain:
		counts[kind] += 1
	var lines := PackedStringArray(["\nMap: %d × %d" % [_analysis.width, _analysis.height], "BSP leaves: %d" % Renderer.count_leaves(_tree), "Drawn rectangles: %d" % _draw_regions.size(), "2D: wheel zoom / drag pan", "3D: WASD fly / Q-E altitude / drag look / wheel FOV"])
	for kind in counts.size():
		lines.append("%s: %.1f%%" % [TerrainTypes.name_of(kind), 100.0 * counts[kind] / maxf(1.0, _terrain.size())])
	_stats.text = "\n".join(lines)


func _load_heightmap(path: String) -> void:
	var raw_size := Vector2i(int(_value("raw_width")), int(_value("raw_height")))
	var result := HeightmapLoader.load_file(path, raw_size)
	if not result.error.is_empty():
		_status.text = "Import failed: %s" % result.error
		return
	_source_image = result.image
	_generate()
	_status.text = "Loaded %s (analysis is capped at 512 px per axis)." % path.get_file()


func _export_json(path: String) -> void:
	if path.get_extension().is_empty():
		path += ".json"
	var payload := {
		"format": "terrain-bsp-v1",
		"source_size": [_analysis.width, _analysis.height],
		"random_seed": int(_value("seed")),
		"classification_rules": _last_rules,
		"bsp_settings": _last_bsp_settings,
		"root": _tree,
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_status.text = "Could not write JSON: %s" % error_string(FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(payload, "  "))
	_status.text = "Exported BSP tree: %s" % path


func _export_png(path: String) -> void:
	if path.get_extension().is_empty():
		path += ".png"
	var error := _abstract_render.save_png(path)
	_status.text = "Exported terrain PNG: %s" % path if error == OK else "PNG export failed: %s" % error_string(error)


func _show_open_dialog() -> void: _open_dialog.popup_centered_ratio(0.72)
func _show_json_dialog() -> void: _json_dialog.popup_centered_ratio(0.72)
func _show_png_dialog() -> void: _png_dialog.popup_centered_ratio(0.72)


func _value(key: String) -> float:
	return _controls[key].value


func _add_button(parent: Control, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)


func _add_section(parent: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color("69d8c4"))
	label.add_theme_font_size_override("font_size", 13)
	parent.add_child(label)
	parent.add_child(HSeparator.new())


func _add_spin(parent: Control, key: String, label_text: String, minimum: float, maximum: float, initial: float, step: float) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	spin.value = initial
	spin.custom_minimum_size.x = 112
	_controls[key] = spin
	row.add_child(spin)
	parent.add_child(row)


func _add_slider(parent: Control, key: String, label_text: String, minimum: float, maximum: float, initial: float, callback := Callable()) -> void:
	var label := Label.new()
	label.text = "%s: %.2f" % [label_text, initial]
	parent.add_child(label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.01
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls[key] = slider
	slider.value_changed.connect(func(value: float) -> void:
		label.text = "%s: %.2f" % [label_text, value]
		if callback.is_valid():
			callback.call(value)
	)
	parent.add_child(slider)


func _create_theme() -> Theme:
	var result := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Cascadia Mono", "Noto Sans Mono", "Consolas"])
	result.default_font = font
	result.default_font_size = 12
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("1a1a1a")
	panel.border_color = Color("344846")
	panel.set_border_width_all(1)
	panel.set_content_margin_all(8)
	result.set_stylebox("panel", "PanelContainer", panel)
	result.set_color("font_color", "Label", Color("d6e1de"))
	result.set_color("font_color", "Button", Color("d6e1de"))
	result.set_color("font_hover_color", "Button", Color("69d8c4"))
	return result
