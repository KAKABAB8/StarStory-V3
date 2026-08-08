class_name PreparationScreen
extends Control

const BattleSessionScript = preload("res://src/battle/battle_session.gd")
const NPCCatalogClass = preload("res://src/model/npc_catalog.gd")
const WeaponCatalogClass = preload("res://src/model/weapon_catalog.gd")
const ShipCatalogClass = preload("res://src/model/ship_catalog.gd")
const SkillCatalogClass = preload("res://src/model/skill_catalog.gd")
const AIRegistryClass = preload("res://src/ai/ai_registry.gd")
const GraphEditScript = preload("res://src/presentation/ui/preparation_graph_edit.gd")
const LibraryEntryScript = preload("res://src/presentation/ui/preparation_library_entry.gd")
const SkillSlotScript = preload("res://src/presentation/ui/preparation_skill_slot.gd")
const WeaponSlotScript = preload("res://src/presentation/ui/preparation_weapon_slot.gd")
const BSPBattleMapBuilder = preload("res://src/battle_map/bsp_battle_map_builder.gd")

var session: BattleSession
# Compatibility aliases for the existing preparation smoke test and external tooling.
var roster: VBoxContainer
var configuration: VBoxContainer
var enemy_setup: VBoxContainer
var npc_panel: PanelContainer

var current_tab := "mission_preview"
var selected_ship_id := "lin_ce"
var selected_driver_id := "lin_ce"
var tab_buttons: Dictionary = {}
var content_root: Control
var floating_info: PanelContainer
var floating_dragging := false
var floating_drag_offset := Vector2.ZERO
var node_graph
var deployment_graph_nodes: Array = []
var deployment_graph_links: Array = []
var _heightmap_dialog: FileDialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = CADUITheme.create_theme()
	session = BattleSessionScript.new()
	session.apply_preparation_state_on_ready = false
	session.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(session)
	session.load_friendly_configuration()
	_build_shell()
	_heightmap_dialog = FileDialog.new()
	_heightmap_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_heightmap_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_heightmap_dialog.filters = PackedStringArray(["*.png ; Height map PNG", "*.raw ; Height map RAW"])
	_heightmap_dialog.file_selected.connect(_heightmap_selected)
	add_child(_heightmap_dialog)
	_select_tab("mission_preview")


func _build_shell() -> void:
	var background := Panel.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.VOID, CADUITheme.VOID, 0))
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 18)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	var title_row := HBoxContainer.new()
	root.add_child(title_row)
	var title := Label.new()
	title.text = "战役准备 / KESTREL GATE"
	title.modulate = CADUITheme.CYAN
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var status := Label.new()
	status.text = "配置会在出击时写入战役"
	status.modulate = CADUITheme.MUTED
	title_row.add_child(status)
	var tabs := HBoxContainer.new()
	tabs.custom_minimum_size = Vector2(0, 42)
	tabs.add_theme_constant_override("separation", 5)
	root.add_child(tabs)
	for spec in [["mission_preview", "任务预览"], ["deployment", "出击配置"], ["driver", "驾驶员详情"], ["mech", "机甲详情"], ["enemy", "敌人编辑器"]]:
		var tab := Button.new()
		tab.text = String(spec[1])
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func(): _select_tab(String(spec[0])))
		tabs.add_child(tab)
		tab_buttons[String(spec[0])] = tab
	var separator := HSeparator.new()
	root.add_child(separator)
	content_root = Control.new()
	content_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(content_root)
	_build_floating_info()
	# Compatibility handles are populated immediately; deployment replaces them with live columns.
	npc_panel = floating_info
	roster = VBoxContainer.new()
	configuration = VBoxContainer.new()
	enemy_setup = VBoxContainer.new()


func _select_tab(tab_id: String) -> void:
	current_tab = tab_id
	for id in tab_buttons:
		var tab: Button = tab_buttons[id]
		var selected: bool = String(id) == current_tab
		tab.add_theme_stylebox_override("normal", CADUITheme.panel_style(CADUITheme.CYAN if selected else CADUITheme.PANEL_2, CADUITheme.CYAN if selected else CADUITheme.GRID, 1, 0, 8))
		tab.add_theme_color_override("font_color", CADUITheme.VOID if selected else CADUITheme.WHITE)
	_refresh_content()


func refresh() -> void:
	_refresh_content()


func _refresh_content() -> void:
	if content_root == null or session == null:
		return
	if current_tab == "deployment" and node_graph != null and is_instance_valid(node_graph):
		deployment_graph_nodes = node_graph.snapshot_nodes()
		deployment_graph_links = node_graph.links.duplicate(true)
	# Node graph signals can be emitted while the old page is queued for deletion.
	# Never let those signals rebuild into a freed detail container.
	configuration = null
	for child in content_root.get_children():
		child.queue_free()
	match current_tab:
		"mission_preview": _build_mission_preview()
		"deployment": _build_deployment()
		"driver": _build_driver_detail()
		"mech": _build_mech_detail()
		"enemy": _build_enemy_editor()


func _build_mission_preview() -> void:
	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 12)
	content_root.add_child(page)
	var brief := _panel(page, CADUITheme.YELLOW)
	brief.custom_minimum_size = Vector2(0, 190)
	var box := VBoxContainer.new()
	brief.add_child(box)
	_add(box, "任务简报", CADUITheme.YELLOW, 17)
	_add(box, "拦截正向 KESTREL GATE 逼近的敌方战斗群。保持旗舰完整，消灭当前配置的所有敌舰。\n战术提示：指令提供会随时间衰减的偏好值；路径点只引导行动方向，只有任务行动会直接执行路径点。", CADUITheme.WHITE, 13)
	var launch := Button.new()
	launch.text = "确认配置并出击"
	launch.custom_minimum_size = Vector2(210, 38)
	launch.pressed.connect(_launch)
	box.add_child(launch)
	var import_heightmap := Button.new()
	import_heightmap.text = "导入高度图（5米/像素） / Import Height Map"
	import_heightmap.pressed.connect(func() -> void: _heightmap_dialog.popup_centered_ratio(0.72))
	box.add_child(import_heightmap)
	var preparation_state := get_node_or_null("/root/BattlePreparationState")
	_add(box, "战场地图：%s · 灰度 BSP · 5m / pixel" % ("已导入" if preparation_state != null and not String(preparation_state.heightmap_path).is_empty() else "演示高度图"), CADUITheme.MUTED, 11)
	var map_data := BSPBattleMapBuilder.build(String(preparation_state.heightmap_path) if preparation_state != null else "")
	var map_preview := TextureRect.new()
	map_preview.texture = ImageTexture.create_from_image(map_data.preview_image)
	map_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map_preview.custom_minimum_size = Vector2(220, 220)
	box.add_child(map_preview)
	var forces := HBoxContainer.new()
	forces.size_flags_vertical = Control.SIZE_EXPAND_FILL
	forces.add_theme_constant_override("separation", 12)
	page.add_child(forces)
	var friendly := _panel(forces, CADUITheme.BLUE)
	friendly.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var friendly_box := VBoxContainer.new()
	friendly.add_child(friendly_box)
	_add(friendly_box, "友军概况", CADUITheme.BLUE, 16)
	for ship in _deployed_friendly_ships():
		_add(friendly_box, "%s  /  %s\n驾驶员 %s · HP %d · EN %d" % [String(ship.name), String(ship.ship_class).to_upper(), String(ship.npc_name), int(ship.hull_max), int(ship.energy_max)], CADUITheme.WHITE, 12)
	var hostile := _panel(forces, CADUITheme.RED)
	hostile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hostile_box := VBoxContainer.new()
	hostile.add_child(hostile_box)
	_add(hostile_box, "敌方概况", CADUITheme.RED, 16)
	_add(hostile_box, "巡洋机甲 %d\n战列机甲 %d\nAI / %s" % [int(session.enemy_configuration.cruiser), int(session.enemy_configuration.battleship), String(session.enemy_ai_profile).to_upper()], CADUITheme.WHITE, 13)
	_add(hostile_box, "敌人的舰种、数量与 AI 可在“敌人编辑器”调整。", CADUITheme.MUTED, 12)


func _heightmap_selected(path: String) -> void:
	var preparation_state := get_node_or_null("/root/BattlePreparationState")
	if preparation_state != null:
		preparation_state.heightmap_path = path
	_select_tab("mission_preview")


func _build_deployment() -> void:
	_build_deployment_roster()
	return
	# Legacy node graph layout is intentionally retained below for migration
	# compatibility, but is no longer instantiated by the preparation page.
	# The roster above is the single source of deployment state.
	
	
func _build_deployment_roster() -> void:
	var columns := HBoxContainer.new()
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	columns.add_theme_constant_override("separation", 12)
	content_root.add_child(columns)
	var list_panel := _panel(columns, CADUITheme.BLUE)
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_stretch_ratio = 1.0
	var list_box := VBoxContainer.new()
	list_panel.add_child(list_box)
	_add(list_box, "驾驶员出击列表", CADUITheme.BLUE, 18)
	_add(list_box, "机甲与驾驶员已固定绑定；点击开关决定是否出击。", CADUITheme.MUTED, 11)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_box.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)
	var detail_panel := _panel(columns, CADUITheme.GREEN)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 3.0
	configuration = VBoxContainer.new()
	detail_panel.add_child(configuration)
	var detail_ship := session._get_ship(selected_ship_id)
	if detail_ship.is_empty():
		detail_ship = _friendly_ships()[0] if not _friendly_ships().is_empty() else {}
	if not detail_ship.is_empty():
		selected_ship_id = String(detail_ship.id)
	for ship in _friendly_ships():
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL_2, CADUITheme.BLUE if String(ship.id) == selected_ship_id else CADUITheme.GRID, 1, 0, 6))
		var row_box := HBoxContainer.new()
		row.add_child(row_box)
		var label := Button.new()
		label.text = "%s\n驾驶员：%s" % [String(ship.name), String(ship.npc_name)]
		label.alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.pressed.connect(func(): selected_ship_id = String(ship.id); _refresh_content())
		row_box.add_child(label)
		var toggle := CheckButton.new()
		toggle.text = "出击"
		toggle.button_pressed = _is_ship_deployed(String(ship.id))
		toggle.toggled.connect(func(enabled): _set_deployment_enabled(String(ship.id), enabled))
		row_box.add_child(toggle)
		rows.add_child(row)
	_build_deployment_detail(configuration, detail_ship)


func _build_deployment_detail(parent: VBoxContainer, ship: Dictionary) -> void:
	_clear(parent)
	_add(parent, "出击编组 / " + String(ship.name), CADUITheme.GREEN, 20)
	_add(parent, "驾驶员：%s    状态：%s" % [String(ship.npc_name), "出击" if _is_ship_deployed(String(ship.id)) else "待命"], CADUITheme.WHITE, 13)
	_add(parent, "机甲基础数值", CADUITheme.CYAN, 15)
	for spec in [["生命", "hull_max", 2000.0], ["速度", "top_speed", 600.0], ["能量", "energy_max", 500.0]]:
		_add_value_bar(parent, String(spec[0]), float(ship.get(String(spec[1]), 0.0)), float(spec[2]), CADUITheme.BLUE)
	_add(parent, "驾驶员基础数值", CADUITheme.CYAN, 15)
	var profile := NPCCatalogClass.get_profile(String(ship.get("npc_id", "")))
	var attrs: Dictionary = profile.get("attributes", {})
	for spec in [["火力", "firepower"], ["防御", "defense"], ["指挥", "command"], ["分析", "analysis"]]:
		_add_value_bar(parent, String(spec[0]), float(attrs.get(String(spec[1]), 0)), 100.0, CADUITheme.GREEN)
	_add(parent, "武器", CADUITheme.YELLOW, 15)
	_add(parent, _weapon_names(ship.get("equipped_weapons", [])), CADUITheme.WHITE, 12)
	_add(parent, "技能", CADUITheme.MAGENTA, 15)
	_add(parent, " · ".join(_skill_names_array(ship.get("equipped_skills", []))), CADUITheme.WHITE, 12)


func _add_value_bar(parent: VBoxContainer, title: String, value: float, maximum: float, color: Color) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(82, 30)
	row.add_child(label)
	var number := Label.new()
	number.text = str(int(value))
	number.custom_minimum_size = Vector2(58, 30)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(number)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = maximum
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 26)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_theme_stylebox_override("background", CADUITheme.panel_style(CADUITheme.PANEL_2, CADUITheme.GRID, 1, 0, 5))
	bar.add_theme_stylebox_override("fill", CADUITheme.panel_style(color, color, 1, 0, 5))
	row.add_child(bar)
	parent.add_child(row)


func _is_ship_deployed(ship_id: String) -> bool:
	for pair in session.deployment_pairs:
		if String(pair.get("ship_id", "")) == ship_id:
			return true
	return false


func _set_deployment_enabled(ship_id: String, enabled: bool) -> void:
	var pairs: Array = []
	for pair in session.deployment_pairs:
		if String(pair.get("ship_id", "")) != ship_id:
			pairs.append(pair.duplicate(true))
	if enabled:
		var ship := session._get_ship(ship_id)
		if not ship.is_empty():
			pairs.append({"ship_id": ship_id, "npc_id": String(ship.get("npc_id", ""))})
	session.set_deployment_pairs(pairs)
	session.save_friendly_configuration()
	if configuration != null and is_instance_valid(configuration):
		var selected := session._get_ship(selected_ship_id)
		if not selected.is_empty():
			_build_deployment_detail(configuration, selected)
	var columns := HBoxContainer.new()
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	columns.add_theme_constant_override("separation", 10)
	content_root.add_child(columns)
	var mech_library := _library_panel(columns, "机甲库", "mech")
	mech_library.size_flags_stretch_ratio = 1.0
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_stretch_ratio = 2.0
	center.add_theme_constant_override("separation", 8)
	columns.add_child(center)
	var graph_panel := _panel(center, CADUITheme.CYAN)
	graph_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var graph_box := VBoxContainer.new()
	graph_panel.add_child(graph_box)
	var graph_header := HBoxContainer.new()
	graph_box.add_child(graph_header)
	var graph_title := Label.new()
	graph_title.text = "编队节点图 / 拖入机甲与驾驶员创建节点"
	graph_title.modulate = CADUITheme.CYAN
	graph_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	graph_header.add_child(graph_title)
	var unlink := Button.new()
	unlink.text = "断开选中连线"
	unlink.pressed.connect(func(): node_graph.disconnect_selected_node())
	graph_header.add_child(unlink)
	var remove_node := Button.new()
	remove_node.text = "删除选中节点"
	remove_node.pressed.connect(func(): node_graph.delete_selected_node())
	graph_header.add_child(remove_node)
	var manual_link := Button.new()
	manual_link.text = "从已选节点连线"
	manual_link.tooltip_text = "先选中源节点，再点击这里，最后点击目标节点。右键连线可删除。"
	manual_link.hide()
	graph_header.add_child(manual_link)
	node_graph = GraphEditScript.new()
	node_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	node_graph.connect("library_node_selected", _on_graph_node_selected)
	node_graph.connect("graph_changed", _on_graph_changed)
	graph_box.add_child(node_graph)
	if deployment_graph_nodes.is_empty():
		var entry_index := 0
		for ship in _friendly_ships():
			node_graph.add_library_node("mech", String(ship.id), Vector2(65, 45 + entry_index * 135))
			node_graph.set_node_display_name("mech", String(ship.id), String(ship.name))
			entry_index += 1
		entry_index = 0
		for ship in _friendly_ships():
			node_graph.add_library_node("driver", String(ship.npc_id), Vector2(410, 45 + entry_index * 135))
			node_graph.set_node_display_name("driver", String(ship.npc_id), String(ship.npc_name))
			entry_index += 1
		var initial_pairs: Array = session.deployment_pairs.duplicate(true)
		if initial_pairs.is_empty():
			for ship in _friendly_ships():
				initial_pairs.append({"ship_id": String(ship.id), "npc_id": String(ship.npc_id)})
			session.set_deployment_pairs(initial_pairs)
		for pair in initial_pairs:
			node_graph.link_library_nodes("mech", String(pair.ship_id), "driver", String(pair.npc_id))
	else:
		node_graph.load_snapshot(deployment_graph_nodes, deployment_graph_links)
	for ship in _friendly_ships():
		node_graph.set_node_display_name("mech", String(ship.id), String(ship.name))
		node_graph.set_node_display_name("driver", String(ship.npc_id), String(ship.npc_name))
	var detail := _panel(center, CADUITheme.GREEN)
	detail.custom_minimum_size = Vector2(0, 180)
	configuration = VBoxContainer.new()
	detail.add_child(configuration)
	_build_graph_detail()
	var driver_library := _library_panel(columns, "驾驶员", "driver")
	driver_library.size_flags_stretch_ratio = 1.0
	# Old public aliases remain valid on the reworked layout.
	roster = mech_library.get_meta("entries") as VBoxContainer
	enemy_setup = driver_library.get_meta("entries") as VBoxContainer


func _library_panel(parent: HBoxContainer, title: String, kind: String) -> PanelContainer:
	var panel := _panel(parent, CADUITheme.BLUE if kind == "mech" else CADUITheme.GREEN)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var layout := VBoxContainer.new()
	panel.add_child(layout)
	var header := Label.new()
	header.text = title
	header.custom_minimum_size = Vector2(0, 34)
	header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.modulate = CADUITheme.BLUE if kind == "mech" else CADUITheme.GREEN
	header.add_theme_font_size_override("font_size", 15)
	layout.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var entries := VBoxContainer.new()
	entries.name = "Entries"
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entries.add_theme_constant_override("separation", 5)
	scroll.add_child(entries)
	panel.set_meta("entries", entries)
	if kind == "mech":
		for ship in _friendly_ships():
			var entry := _library_entry("%s\n%s · HP %d" % [String(ship.name), String(ship.ship_class).to_upper(), int(ship.hull_max)], kind, String(ship.id))
			entry.pressed.connect(func(): selected_ship_id = String(ship.id); _show_info("mech", String(ship.id)); _refresh_content())
			entries.add_child(entry)
	else:
		for ship in _friendly_ships():
			var entry := _library_entry("%s\n%s" % [String(ship.npc_name), String(ship.get("npc_id", "")).to_upper()], kind, String(ship.npc_id))
			entry.pressed.connect(func(): selected_driver_id = String(ship.npc_id); _show_info("driver", String(ship.npc_id)); _refresh_content())
			entries.add_child(entry)
	return panel


func _library_entry(text_value: String, kind: String, data_id: String) -> Button:
	var entry: Button = LibraryEntryScript.new()
	entry.text = text_value
	entry.tooltip_text = "Click for information. Drag into the node graph to add it."
	entry.custom_minimum_size = Vector2(0, 58)
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.payload = {"kind": kind, "data_id": data_id}
	return entry


func _build_graph_detail() -> void:
	if configuration == null or not is_instance_valid(configuration):
		return
	_clear(configuration)
	var node: Dictionary = node_graph.selected_node() if node_graph != null else {}
	if node.is_empty():
		_add(configuration, "节点详情", CADUITheme.GREEN, 14)
		_add(configuration, "选择节点后显示机甲装备，或驾驶员性格、数据与技能。", CADUITheme.MUTED, 12)
		return
	var kind := String(node.kind)
	var data_id := String(node.data_id)
	if kind == "mech":
		selected_ship_id = data_id
		var ship := session._get_ship(data_id)
		_add(configuration, "机甲节点 / " + String(ship.name), CADUITheme.BLUE, 14)
		_add(configuration, "HP %d · 速度 %d · 能量 %d · 驾驶员 %s" % [int(ship.hull_max), int(ship.top_speed), int(ship.energy_max), String(ship.npc_name)], CADUITheme.WHITE, 12)
		var save := OptionButton.new()
		save.add_item("配置存档：标准")
		save.add_item("配置存档：突击")
		save.add_item("配置存档：支援")
		save.item_selected.connect(func(index): _apply_mech_preset(data_id, index))
		configuration.add_child(save)
		_add(configuration, "装备 / " + " · ".join(PackedStringArray(ship.get("equipped_weapons", []))), CADUITheme.YELLOW, 11)
	else:
		selected_driver_id = data_id
		var profile := NPCCatalogClass.get_profile(data_id)
		profile.learned_skills = _skill_names_array(profile.get("learned_skills", []))
		_add(configuration, "驾驶员节点 / " + String(profile.get("name", data_id)), CADUITheme.GREEN, 14)
		var plan: Array = _ship_for_driver(data_id).get("tactical_plan", [])
		for index in 2:
			var choice := OptionButton.new()
			for action in _tactical_actions(): choice.add_item(_tactical_action_name(action))
			choice.select(maxi(0, _tactical_actions().find(String(plan[index]) if index < plan.size() else "assault")))
			choice.item_selected.connect(func(value): _set_driver_plan(data_id, index, _tactical_actions()[value]))
			configuration.add_child(choice)
		var attrs: Dictionary = profile.get("attributes", {})
		_add(configuration, "火力 %d · 防御 %d · 指挥 %d · 分析 %d\n技能：%s" % [int(attrs.get("firepower", 0)), int(attrs.get("defense", 0)), int(attrs.get("command", 0)), int(attrs.get("analysis", 0)), " · ".join(PackedStringArray(profile.get("learned_skills", [])))], CADUITheme.WHITE, 11)


func _build_driver_detail() -> void:
	var columns := HBoxContainer.new()
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	columns.add_theme_constant_override("separation", 10)
	content_root.add_child(columns)
	var roster_panel := _panel(columns, CADUITheme.GREEN)
	roster_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_panel.size_flags_stretch_ratio = 1.0
	var roster_box := VBoxContainer.new()
	roster_panel.add_child(roster_box)
	_add(roster_box, "NPC 列表", CADUITheme.GREEN, 15)
	var roster_scroll := ScrollContainer.new()
	roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_box.add_child(roster_scroll)
	var roster_entries := VBoxContainer.new()
	roster_entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_scroll.add_child(roster_entries)
	for npc_id in NPCCatalogClass.ids():
		var npc: Dictionary = NPCCatalogClass.get_profile(npc_id)
		var select := Button.new()
		select.text = "%s\n%s" % [String(npc.get("name", npc_id)), String(npc.get("callsign", "--"))]
		select.alignment = HORIZONTAL_ALIGNMENT_LEFT
		select.custom_minimum_size = Vector2(0, 52)
		select.disabled = String(npc_id) == selected_driver_id
		select.pressed.connect(func(): selected_driver_id = String(npc_id); _refresh_content())
		roster_entries.add_child(select)
	var detail := _panel(columns, CADUITheme.GREEN)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_stretch_ratio = 2.0
	var box := VBoxContainer.new()
	detail.add_child(box)
	var ship: Dictionary = _ship_for_driver(selected_driver_id)
	var profile: Dictionary = NPCCatalogClass.get_profile(selected_driver_id)
	_add(box, "驾驶员详情 / " + String(profile.get("name", selected_driver_id)), CADUITheme.GREEN, 17)
	_add(box, "%s · %s\n%s" % [String(profile.get("callsign", "--")), String(profile.get("rank", "--")), String(profile.get("summary", ""))], CADUITheme.WHITE, 12)
	var assign := Button.new()
	assign.text = "替换当前机甲驾驶员 → " + String(session._get_ship(selected_ship_id).get("name", selected_ship_id))
	assign.tooltip_text = "将当前选择的 NPC 与这台机甲现有驾驶员交换。"
	assign.pressed.connect(func(): session._swap_npc_assignment(selected_ship_id, selected_driver_id); session.save_friendly_configuration(); _refresh_content())
	box.add_child(assign)
	var attrs: Dictionary = profile.get("attributes", {})
	_add(box, "三维与基础数值", CADUITheme.CYAN, 13)
	for attribute in ["firepower", "defense", "command", "analysis"]:
		var row := HBoxContainer.new()
		var label := Label.new(); label.text = _attribute_name(attribute); label.custom_minimum_size = Vector2(70, 24); row.add_child(label)
		var value := HSlider.new(); value.min_value = 0; value.max_value = 100; value.step = 1; value.value = int(attrs.get(attribute, 0)); value.custom_minimum_size = Vector2(0, 24); value.size_flags_horizontal = Control.SIZE_EXPAND_FILL; value.add_theme_stylebox_override("slider", CADUITheme.panel_style(CADUITheme.GREEN, CADUITheme.GREEN, 1, 0, 5)); value.value_changed.connect(func(next): _set_driver_attribute_for_npc(selected_driver_id, attribute, int(next))); row.add_child(value)
		var number := Label.new(); number.text = str(int(value.value)); number.custom_minimum_size = Vector2(40, 24); row.add_child(number)
		box.add_child(row)
	_add(box, "战术动作偏好", CADUITheme.CYAN, 13)
	var plan: Array = ship.get("tactical_plan", []) if not ship.is_empty() else profile.get("tactical_plan", [])
	for index in 2:
		var choice := OptionButton.new()
		for action in _tactical_actions(): choice.add_item(_tactical_action_name(action))
		choice.select(maxi(0, _tactical_actions().find(String(plan[index]) if index < plan.size() else "assault")))
		choice.item_selected.connect(func(value): _set_driver_plan(selected_driver_id, index, _tactical_actions()[value]))
		box.add_child(choice)
	_add(box, "技能配置 / 六个槽位（拖入技能；右键移除）", CADUITheme.YELLOW, 13)
	var slots := GridContainer.new()
	slots.columns = 3
	box.add_child(slots)
	for index in 6:
		var slot: Button = SkillSlotScript.new()
		var equipped: Array = ship.get("equipped_skills", []) if not ship.is_empty() else []
		slot.text = String(equipped[index]) if index < equipped.size() else "空技能槽"
		var equipped_skill_id := String(equipped[index]) if index < equipped.size() else ""
		slot.text = String(SkillCatalogClass.get_spec(equipped_skill_id).get("name", "空技能槽"))
		slot.custom_minimum_size = Vector2(140, 42)
		slot.tooltip_text = "Drop a skill here; right-click removes this slot."
		slot.disabled = ship.is_empty()
		slot.skill_dropped.connect(func(skill_id): _set_skill_slot(String(ship.get("id", "")), index, skill_id))
		slot.removal_requested.connect(func(): _remove_skill_slot(String(ship.get("id", "")), index))
		slots.add_child(slot)
	var skills := _panel(columns, CADUITheme.MAGENTA)
	skills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skills.size_flags_stretch_ratio = 1.0
	var skills_box := VBoxContainer.new()
	skills.add_child(skills_box)
	_add(skills_box, "技能列表", CADUITheme.MAGENTA, 15)
	for skill_id in SkillCatalogClass.ids():
		var spec: Dictionary = SkillCatalogClass.get_spec(skill_id)
		var skill := _library_entry("%s\n%s" % [String(spec.get("name", skill_id)), String(spec.get("description", ""))], "skill", skill_id)
		skill.tooltip_text = "Drag into a skill slot."
		skill.disabled = ship.is_empty()
		skill.pressed.connect(func(): _equip_skill(String(ship.get("id", "")), skill_id))
		skills_box.add_child(skill)


func _build_mech_detail() -> void:
	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 10)
	content_root.add_child(page)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 10)
	page.add_child(split)
	var mech_list := _panel(split, CADUITheme.BLUE)
	mech_list.custom_minimum_size = Vector2(220, 0)
	var mech_list_box := VBoxContainer.new()
	mech_list.add_child(mech_list_box)
	_add(mech_list_box, "机甲选择", CADUITheme.BLUE, 15)
	for candidate in _friendly_ships():
		var select := Button.new()
		select.text = "%s\n%s" % [String(candidate.name), String(candidate.ship_class)]
		select.alignment = HORIZONTAL_ALIGNMENT_LEFT
		select.pressed.connect(func(): selected_ship_id = String(candidate.id); _refresh_content())
		mech_list_box.add_child(select)
	var detail_column := VBoxContainer.new()
	detail_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(detail_column)
	page = detail_column
	var picker := OptionButton.new()
	for candidate in _friendly_ships():
		picker.add_item(String(candidate.name))
		if String(candidate.id) == selected_ship_id:
			picker.select(picker.item_count - 1)
	picker.item_selected.connect(func(index): selected_ship_id = String(_friendly_ships()[index].id); _refresh_content())
	page.add_child(picker)
	var ship := session._get_ship(selected_ship_id)
	if ship.is_empty():
		_add(page, "No mech selected.", CADUITheme.MUTED, 14)
		return
	var identity := _panel(page, CADUITheme.BLUE)
	var identity_box := VBoxContainer.new()
	identity.add_child(identity_box)
	_add(identity_box, "机甲详情 / " + String(ship.name), CADUITheme.BLUE, 17)
	_add(identity_box, "当前 / 最近驾驶员：%s\n舰级：%s" % [String(ship.npc_name), String(ship.ship_class).to_upper()], CADUITheme.WHITE, 12)
	for stat in [["生命", "hull_max"], ["速度", "top_speed"], ["能量", "energy_max"]]:
		var row := HBoxContainer.new()
		var label := Label.new(); label.text = String(stat[0]); label.custom_minimum_size = Vector2(60, 25); row.add_child(label)
		var bar := HSlider.new(); bar.min_value = 1; bar.max_value = 2000 if String(stat[1]) != "top_speed" else 600; bar.step = 1; bar.value = float(ship.get(String(stat[1]), 0)); bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.value_changed.connect(func(next): _set_mech_stat(String(ship.id), String(stat[1]), int(next))); row.add_child(bar)
		var number := Label.new(); number.text = str(int(bar.value)); number.custom_minimum_size = Vector2(52, 24); row.add_child(number)
		page.add_child(row)
	var equipment := _panel(page, CADUITheme.YELLOW)
	equipment.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var equipment_box := VBoxContainer.new()
	equipment.add_child(equipment_box)
	_add(equipment_box, "装备选择 / 四个栏位", CADUITheme.YELLOW, 15)
	var weapons: Array = ship.get("equipped_weapons", [])
	for index in 4:
		var weapon_id := String(weapons[index]) if index < weapons.size() else ""
		var spec: Dictionary = WeaponCatalogClass.get_spec(weapon_id)
		var weapon: Button = WeaponSlotScript.new()
		weapon.text = "栏位 %d  %s\n伤害 %s · 射程 %s · 点击切换武器" % [index + 1, String(spec.get("name", "空")), str(spec.get("damage", "--")), str(spec.get("range", "--"))]
		weapon.alignment = HORIZONTAL_ALIGNMENT_LEFT
		weapon.custom_minimum_size = Vector2(0, 52)
		weapon.weapon_dropped.connect(func(weapon_id): session._set_equipped_weapon(String(ship.id), index, weapon_id); session.save_friendly_configuration(); _refresh_content())
		equipment_box.add_child(weapon)
	var arsenal := _panel(split, CADUITheme.ORANGE)
	arsenal.custom_minimum_size = Vector2(250, 0)
	var arsenal_layout := VBoxContainer.new()
	arsenal.add_child(arsenal_layout)
	var arsenal_scroll := ScrollContainer.new()
	arsenal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arsenal_layout.add_child(arsenal_scroll)
	var arsenal_box := VBoxContainer.new()
	arsenal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arsenal_scroll.add_child(arsenal_box)
	_add(arsenal_box, "武器库 / 拖到上方槽位安装", CADUITheme.ORANGE, 14)
	for weapon_id in WeaponCatalogClass.ids():
		var weapon_spec: Dictionary = WeaponCatalogClass.get_spec(weapon_id)
		var entry := _library_entry("%s\n%s" % [String(weapon_spec.name), String(weapon_spec.description)], "weapon", weapon_id)
		arsenal_box.add_child(entry)


func _build_enemy_editor() -> void:
	var panel := _panel(content_root, CADUITheme.RED)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	panel.add_child(box)
	enemy_setup = box
	_add(box, "敌人编辑器", CADUITheme.RED, 18)
	_add(box, "敌方数量、AI 与舰船类型会在出击时保存。", CADUITheme.WHITE, 12)
	for entry in [["巡洋机甲", "cruiser", 0, 12], ["战列机甲", "battleship", 0, 6], ["无人机出生点", "drone_nest", 0, 4]]:
		var row := HBoxContainer.new()
		var label := Label.new(); label.text = String(entry[0]); label.custom_minimum_size = Vector2(110, 28); row.add_child(label)
		var amount := SpinBox.new(); amount.min_value = int(entry[2]); amount.max_value = int(entry[3]); amount.step = 1; amount.value = int(session.enemy_configuration.get(String(entry[1]), 0)); amount.value_changed.connect(func(value): _set_enemy_count(String(entry[1]), int(value))); row.add_child(amount)
		box.add_child(row)
	_add(box, "敌方 AI", CADUITheme.MAGENTA, 13)
	var ai_choice := OptionButton.new()
	for profile in AIRegistryClass.enemy_profiles(): ai_choice.add_item(profile)
	ai_choice.select(maxi(0, AIRegistryClass.enemy_profiles().find(String(session.enemy_ai_profile))))
	ai_choice.item_selected.connect(func(index): session.commands.set_enemy_ai_profile(String(AIRegistryClass.enemy_profiles()[index])); session.save_friendly_configuration())
	box.add_child(ai_choice)


func _on_graph_node_selected(kind: String, data_id: String) -> void:
	if kind == "mech": selected_ship_id = data_id
	else: selected_driver_id = data_id
	_build_graph_detail()


func _on_graph_changed() -> void:
	if node_graph == null: return
	var pairs: Array = []
	for link in node_graph.links:
		var first: Dictionary = node_graph._node_by_uid(String(link.from))
		var second: Dictionary = node_graph._node_by_uid(String(link.to))
		var mech: Dictionary = first if String(first.get("kind", "")) == "mech" else second
		var driver: Dictionary = first if String(first.get("kind", "")) == "driver" else second
		if not mech.is_empty() and not driver.is_empty():
			pairs.append({"ship_id": String(mech.data_id), "npc_id": String(driver.data_id)})
	session.apply_npc_pairing(pairs)
	session.save_friendly_configuration()
	_build_graph_detail()


func _apply_mech_preset(ship_id: String, preset_index: int) -> void:
	var presets := [["pulse_laser", "beam_array"], ["scatter_cannon", "rail_lance"], ["beam_array", "pulse_laser"]]
	for slot in presets[preset_index].size(): session._set_equipped_weapon(ship_id, slot, presets[preset_index][slot])
	session.save_friendly_configuration()
	_build_graph_detail()


func _set_driver_plan(driver_id: String, index: int, action: String) -> void:
	var ship := _ship_for_driver(driver_id)
	if ship.is_empty(): return
	var plan: Array = ship.get("tactical_plan", []).duplicate()
	while plan.size() < 2: plan.append("assault")
	plan[index] = action
	ship.tactical_plan = plan
	_commit_ship(ship)
	_build_graph_detail()


func _set_driver_attribute(ship_id: String, attribute: String, value: int) -> void:
	var ship := session._get_ship(ship_id)
	var personality: Dictionary = ship.get("personality", {}).duplicate(true)
	# The runtime personality is normalized; retain player-facing data alongside it.
	var custom: Dictionary = personality.get("editor_attributes", {})
	custom[attribute] = value
	personality.editor_attributes = custom
	ship.personality = personality
	_commit_ship(ship)


func _set_driver_attribute_for_npc(npc_id: String, attribute: String, value: int) -> void:
	var assigned_ship := _ship_for_driver(npc_id)
	if not assigned_ship.is_empty():
		_set_driver_attribute(String(assigned_ship.id), attribute, value)


func _set_mech_stat(ship_id: String, key: String, value: int) -> void:
	var ship := session._get_ship(ship_id)
	ship[key] = value
	if key == "hull_max": ship.hull = minf(float(ship.get("hull", value)), float(value))
	if key == "energy_max": ship.energy = minf(float(ship.get("energy", value)), float(value))
	_commit_ship(ship)


func _set_skill_slot(ship_id: String, index: int, skill_id: String) -> void:
	var ship := session._get_ship(ship_id)
	var equipped: Array = ship.get("equipped_skills", []).duplicate()
	if skill_id in equipped:
		equipped.erase(skill_id)
	if index < equipped.size():
		equipped[index] = skill_id
	elif equipped.size() < 6:
		equipped.append(skill_id)
	ship.equipped_skills = equipped
	_commit_ship(ship)
	_refresh_content()


func _remove_skill_slot(ship_id: String, index: int) -> void:
	var ship := session._get_ship(ship_id)
	var equipped: Array = ship.get("equipped_skills", []).duplicate()
	if index < equipped.size():
		equipped.remove_at(index)
		ship.equipped_skills = equipped
		_commit_ship(ship)
	_refresh_content()


func _equip_skill(ship_id: String, skill_id: String) -> void:
	var ship := session._get_ship(ship_id)
	var equipped: Array = ship.get("equipped_skills", [])
	if skill_id in equipped: return
	if equipped.size() < 6:
		equipped.append(skill_id)
		ship.equipped_skills = equipped
		_commit_ship(ship)
	_refresh_content()


func _cycle_weapon_for_ship(ship_id: String, slot: int) -> void:
	var ship := session._get_ship(ship_id)
	var equipped: Array = ship.get("equipped_weapons", [])
	var current := String(equipped[slot]) if slot < equipped.size() else ""
	var ids: Array = WeaponCatalogClass.ids()
	session._set_equipped_weapon(ship_id, slot, ids[(ids.find(current) + 1) % ids.size()])
	session.save_friendly_configuration()
	_refresh_content()


func _set_enemy_count(kind: String, amount: int) -> void:
	var ca := int(session.enemy_configuration.cruiser)
	var bb := int(session.enemy_configuration.battleship)
	var nests := int(session.enemy_configuration.get("drone_nest", 0))
	if kind == "cruiser": ca = amount
	elif kind == "battleship": bb = amount
	else: nests = amount
	session.commands.configure_enemy_fleet(ca, bb, nests)
	session.save_friendly_configuration()


func _commit_ship(ship: Dictionary) -> void:
	var index := session._ship_index(String(ship.get("id", "")))
	if index < 0:
		return
	session._rebuild_combat_curve(ship)
	session.ships[index] = ship
	session.save_friendly_configuration()


func _build_floating_info() -> void:
	floating_info = PanelContainer.new()
	floating_info.position = Vector2(150, 120)
	floating_info.size = Vector2(330, 250)
	floating_info.z_index = 40
	floating_info.mouse_filter = Control.MOUSE_FILTER_STOP
	floating_info.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL_2, CADUITheme.CYAN, 2, 0, 10))
	floating_info.gui_input.connect(_handle_floating_input)
	floating_info.hide()
	add_child(floating_info)


func _show_info(kind: String, data_id: String) -> void:
	for child in floating_info.get_children(): child.queue_free()
	var box := VBoxContainer.new()
	floating_info.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var title := Label.new()
	title.text = "机甲信息" if kind == "mech" else "驾驶员信息"
	title.modulate = CADUITheme.CYAN if kind == "mech" else CADUITheme.GREEN
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	header.add_child(title)
	var close := Button.new()
	close.text = "×"
	close.custom_minimum_size = Vector2(30, 28)
	close.pressed.connect(func(): floating_info.hide())
	header.add_child(close)
	if kind == "mech":
		var ship := session._get_ship(data_id)
		_add(box, "%s\n%s\nHP %d · 速度 %d · 能量 %d\n武器：%s" % [String(ship.name), String(ship.ship_class).to_upper(), int(ship.hull_max), int(ship.top_speed), int(ship.energy_max), " · ".join(PackedStringArray(ship.get("equipped_weapons", [])))], CADUITheme.WHITE, 12)
	else:
		var profile := NPCCatalogClass.get_profile(data_id)
		var attrs: Dictionary = profile.get("attributes", {})
		_add(box, "%s · %s\n%s\n火力 %d / 防御 %d / 指挥 %d / 分析 %d" % [String(profile.get("callsign", "--")), String(profile.get("rank", "--")), String(profile.get("summary", "")), int(attrs.get("firepower", 0)), int(attrs.get("defense", 0)), int(attrs.get("command", 0)), int(attrs.get("analysis", 0))], CADUITheme.WHITE, 12)
	floating_info.reset_size()
	floating_info.size = Vector2(330, clampf(floating_info.get_combined_minimum_size().y + 18, 170, 440))
	floating_info.show()
	floating_info.move_to_front()


func _handle_floating_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and (event.position.x < 9 or event.position.x > floating_info.size.x - 9 or event.position.y < 9 or event.position.y > floating_info.size.y - 9):
			floating_dragging = true
			floating_drag_offset = event.global_position - floating_info.global_position
		elif not event.pressed:
			floating_dragging = false
	if event is InputEventMouseMotion and floating_dragging:
		floating_info.global_position = event.global_position - floating_drag_offset


func _friendly_ships() -> Array:
	var result: Array = []
	for ship in session.ships:
		if String(ship.team) == "friendly": result.append(ship)
	return result


func _deployed_friendly_ships() -> Array:
	var deployed: Array = []
	var deployed_ids: Dictionary = {}
	for pair in session.deployment_pairs:
		deployed_ids[String(pair.get("ship_id", ""))] = true
	for ship in _friendly_ships():
		if deployed_ids.has(String(ship.id)):
			deployed.append(ship)
	return deployed


func _ship_for_driver(driver_id: String) -> Dictionary:
	for ship in _friendly_ships():
		if String(ship.get("npc_id", "")) == driver_id: return ship
	return {}


func _tactical_actions() -> Array[String]:
	return ["assault", "charge", "skirmish", "sniper", "retreat", "evade", "interweave", "hold_ground", "fire_support", "cover", "assist", "wingman", "stealth"]


func _tactical_action_name(action: String) -> String:
	return {
		"assault": "攻坚", "charge": "冲锋", "skirmish": "游击", "sniper": "狙击",
		"retreat": "撤退", "evade": "闪避", "interweave": "穿插", "hold_ground": "坚守",
		"fire_support": "火力支援", "cover": "援护", "assist": "辅助", "wingman": "僚机", "stealth": "潜行"
	}.get(action, action)


func _skill_names_array(skill_ids: Array) -> Array[String]:
	var names: Array[String] = []
	for skill_id in skill_ids:
		names.append(String(SkillCatalogClass.get_spec(String(skill_id)).get("name", "空技能")))
	return names


func _weapon_names(weapon_ids: Array) -> String:
	var names: Array[String] = []
	for weapon_id in weapon_ids:
		var spec: Dictionary = WeaponCatalogClass.get_spec(String(weapon_id))
		names.append(String(spec.get("name", "空武器槽")))
	return " · ".join(names)


func _attribute_name(attribute: String) -> String:
	return {"firepower": "火力", "defense": "防御", "command": "指挥", "analysis": "分析"}.get(attribute, attribute)


func _panel(parent: Node, border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL, border, 1, 0, 10))
	parent.add_child(panel)
	return panel


func _add(parent: VBoxContainer, text_value: String, color: Color, font_size: int) -> void:
	var label := Label.new()
	label.text = text_value
	label.modulate = color
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)


func _clear(parent: Node) -> void:
	for child in parent.get_children(): child.queue_free()


func _launch() -> void:
	session.save_friendly_configuration()
	var preparation_state := get_node_or_null("/root/BattlePreparationState")
	if preparation_state != null: preparation_state.capture(session)
	get_tree().change_scene_to_file("res://scenes/battle/battle_demo.tscn")
