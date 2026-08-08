class_name SkillPanel
extends Control

const SkillCatalogClass = preload("res://src/model/skill_catalog.gd")

var session: Node
var window_panel: PanelContainer
var ship_list: VBoxContainer
var title_label: Label


func bind(bound_session: Node) -> void:
	session = bound_session
	refresh()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = CADUITheme.create_theme()
	z_index = 80
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_backdrop()
	_build_window()
	call_deferred("_layout_window")


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and window_panel != null:
		_layout_window()


func _build_backdrop() -> void:
	var backdrop := CADPanel.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.hatch = CADPanel.Hatch.NONE
	backdrop.hatch_spacing = 16.0
	backdrop.hatch_color = CADUITheme.GRID
	backdrop.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.VOID, CADUITheme.GRID, 0))
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)


func _build_window() -> void:
	window_panel = CADPanel.new()
	window_panel.hatch = CADPanel.Hatch.NONE
	window_panel.hatch_spacing = 28.0
	window_panel.hatch_color = CADUITheme.GRID
	window_panel.index_code = "SKL/04"
	window_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	window_panel.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL, CADUITheme.CYAN, 2))
	add_child(window_panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	window_panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title_group := VBoxContainer.new()
	title_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_group)
	title_label = Label.new()
	title_label.text = "K / NPC SKILL MATRIX"
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.modulate = CADUITheme.CYAN
	title_group.add_child(title_label)
	var subtitle := Label.new()
	subtitle.text = "舰队技能状态 · 装配情况 · 冷却监控"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.modulate = CADUITheme.MUTED
	title_group.add_child(subtitle)
	var close := Button.new()
	close.text = "关闭  [K / ESC]"
	close.custom_minimum_size = Vector2(138, 38)
	close.pressed.connect(hide)
	header.add_child(close)

	var divider := HSeparator.new()
	divider.modulate = CADUITheme.CYAN
	root.add_child(divider)
	var summary := Label.new()
	summary.text = "SKILL LINK STATUS // RDY 可释放   CD 冷却中   ON 生效中"
	summary.modulate = CADUITheme.GREEN
	summary.add_theme_font_size_override("font_size", 11)
	root.add_child(summary)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	ship_list = VBoxContainer.new()
	ship_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ship_list.add_theme_constant_override("separation", 10)
	scroll.add_child(ship_list)

	var footer := Label.new()
	footer.text = "提示：技能装配请前往 E / LOADOUT，在 NPC 详情中点击切换。"
	footer.modulate = CADUITheme.MUTED
	footer.add_theme_font_size_override("font_size", 10)
	root.add_child(footer)


func _layout_window() -> void:
	if window_panel == null:
		return
	var viewport_size := get_viewport_rect().size
	var target_size := Vector2(minf(820.0, viewport_size.x - 72.0), minf(650.0, viewport_size.y - 126.0))
	window_panel.size = target_size
	window_panel.position = (viewport_size - target_size) * 0.5 + Vector2(0, 28)


func refresh() -> void:
	if ship_list == null or session == null:
		return
	for child in ship_list.get_children():
		child.queue_free()
	for ship in session.ships:
		if ship.team == "friendly":
			_add_ship_card(ship)


func _add_ship_card(ship: Dictionary) -> void:
	var card := CADPanel.new()
	card.hatch = CADPanel.Hatch.NONE
	card.hatch_color = CADUITheme.GRID
	card.index_code = "NPC/%02d" % ship_list.get_child_count()
	card.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL_2, CADUITheme.CYAN, 1))
	ship_list.add_child(card)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	card.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	margin.add_child(content)
	var heading := HBoxContainer.new()
	content.add_child(heading)
	var name := Label.new()
	name.text = "%s  //  NPC %s" % [String(ship.name), String(ship.npc_name)]
	name.add_theme_font_size_override("font_size", 15)
	name.modulate = CADUITheme.BLUE
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(name)
	var energy := Label.new()
	energy.text = "ENERGY %03.0f%%" % (float(ship.energy) / maxf(1.0, float(ship.energy_max)) * 100.0)
	energy.modulate = CADUITheme.CYAN
	heading.add_child(energy)

	var skills := HBoxContainer.new()
	skills.add_theme_constant_override("separation", 8)
	content.add_child(skills)
	var identity := CADUIFactory.icon_slot("npc", String(ship.get("npc_id", "--")).left(6), false, Vector2(76, 58))
	skills.add_child(identity)
	var equipped: Array = ship.get("equipped_skills", [])
	for index in 3:
		var badge := CADPanel.new()
		badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var label := Label.new()
		label.custom_minimum_size = Vector2(0, 48)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if index >= equipped.size():
			label.text = "SLOT %d\n-- EMPTY --" % (index + 1)
			label.modulate = CADUITheme.MUTED
			badge.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.VOID, CADUITheme.GRID, 1))
		else:
			var skill_id := String(equipped[index])
			var spec: Dictionary = SkillCatalogClass.get_spec(skill_id)
			var state: Dictionary = ship.get("skill_states", {}).get(skill_id, {})
			var active: bool = float(state.get("active_remaining", 0.0)) > 0.0
			var cooldown: float = float(state.get("cooldown", 0.0))
			var status := "ON %.1fs" % float(state.get("active_remaining", 0.0)) if active else ("CD %.1fs" % cooldown if cooldown > 0.0 else "RDY")
			var color := CADUITheme.CYAN if active else (CADUITheme.MUTED if cooldown > 0.0 else CADUITheme.GREEN)
			label.text = "%s\n%s  ·  EN %.1f/s" % [String(spec.get("name", skill_id)), status, float(spec.get("energy_per_second", 0.0)) * float(session.ENERGY_COST_MULTIPLIER)]
			label.modulate = color
			badge.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL, color, 1))
		badge.add_child(label)
		skills.add_child(badge)


func _panel_style(background: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(4)
	return style


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		hide()
		get_viewport().set_input_as_handled()
