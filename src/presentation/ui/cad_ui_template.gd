class_name CADUITemplate
extends Control

const CADAlertLabelClass = preload("res://src/presentation/ui/cad_alert_label.gd")

## Reference composition for the reusable CAD/avionics UI kit.
## Instantiate the scene, then replace placeholder list rows and CADIconSlot nodes.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = CADUITheme.create_theme()
	_build_interface()


func _build_interface() -> void:
	var background := CADPanel.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.hatch = CADPanel.Hatch.NONE
	background.hatch_spacing = 17.0
	background.hatch_color = CADUITheme.GRID
	background.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.VOID, CADUITheme.GRID, 0))
	add_child(background)

	var safe_margin := MarginContainer.new()
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		safe_margin.add_theme_constant_override("margin_" + side, 12)
	add_child(safe_margin)
	var screen := VBoxContainer.new()
	screen.add_theme_constant_override("separation", 8)
	safe_margin.add_child(screen)
	_build_header(screen)
	_build_body(screen)
	_build_quick_slots(screen)


func _build_header(parent: VBoxContainer) -> void:
	var data := CADUIFactory.panel("XH-09 / DEEP SPACE COMMAND", "TACTICAL DISPLAY · VECTOR LINK · 16C MODE", CADUITheme.CYAN, CADPanel.Hatch.NONE, "SYS/00")
	var frame: CADPanel = data.panel
	frame.custom_minimum_size.y = 76
	parent.add_child(frame)
	var body: VBoxContainer = data.body
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	body.add_child(controls)
	var status := Label.new()
	status.text = "● ONLINE   318.100   REC 01   03:46:22"
	status.modulate = CADUITheme.GREEN
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(status)
	for caption in ["MAP [M]", "FLEET [F]", "LOADOUT [E]"]:
		var button := Button.new()
		button.text = caption
		button.custom_minimum_size = Vector2(105, 27)
		controls.add_child(button)
	controls.add_child(CADAlertLabelClass.new())
	var close := Button.new()
	close.text = "CLOSE [U]"
	close.custom_minimum_size = Vector2(105, 27)
	close.pressed.connect(hide)
	controls.add_child(close)


func _build_body(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	_build_roster(row)
	_build_tactical(row)
	_build_inspector(row)


func _build_roster(parent: HBoxContainer) -> void:
	var data := CADUIFactory.panel("01 / ASSET TREE", "SHIP → NPC → MODULE", CADUITheme.BLUE, CADPanel.Hatch.NONE, "L/01")
	var frame: CADPanel = data.panel
	frame.custom_minimum_size.x = 238
	parent.add_child(frame)
	var body: VBoxContainer = data.body
	for item in [["▾ CV-07 / 云槎", CADUITheme.BLUE], ["  ├ NPC / 林策", CADUITheme.GREEN], ["  ├ WPN / 轨道矛", CADUITheme.ORANGE], ["  └ SKL / 精密校准", CADUITheme.MAGENTA], ["▸ FF-12 / 海鹘", CADUITheme.BLUE], ["▸ DR-03 / 蜃影", CADUITheme.BLUE]]:
		var button := Button.new()
		button.text = item[0]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 34
		button.add_theme_color_override("font_color", item[1])
		body.add_child(button)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)
	body.add_child(CADUIFactory.section_label("LINK LEGEND", CADUITheme.MUTED))
	var legend := Label.new()
	legend.text = "─ DATA BUS\n┄ SENSOR LINK\n□ MODULE CELL\n⊕ PRESSURE LOCK"
	legend.modulate = CADUITheme.MUTED
	legend.add_theme_font_size_override("font_size", 9)
	body.add_child(legend)


func _build_tactical(parent: HBoxContainer) -> void:
	var data := CADUIFactory.panel("02 / TACTICAL TOPOLOGY", "ORTHO LINK / RELATIVE RANGE 03", CADUITheme.GREEN, CADPanel.Hatch.NONE, "C/02")
	var frame: CADPanel = data.panel
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	var body: VBoxContainer = data.body
	var tabs := HBoxContainer.new()
	for caption in ["FORMATION", "THREAT", "ENERGY", "COMMS"]:
		var button := Button.new()
		button.text = caption
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(button)
	body.add_child(tabs)
	var schematic := CADSchematic.new()
	schematic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(schematic)
	var footer := HBoxContainer.new()
	footer.add_child(_metric("RNG", "12.8 km", CADUITheme.CYAN))
	footer.add_child(_metric("VECTOR", "031°", CADUITheme.GREEN))
	footer.add_child(_metric("THREAT", "04", CADUITheme.RED))
	footer.add_child(_metric("SYNC", "98%", CADUITheme.YELLOW))
	body.add_child(footer)


func _build_inspector(parent: HBoxContainer) -> void:
	var data := CADUIFactory.panel("03 / OBJECT INSPECT", "CV-07 · LINK SELECTED", CADUITheme.YELLOW, CADPanel.Hatch.NONE, "R/03")
	var frame: CADPanel = data.panel
	frame.custom_minimum_size.x = 300
	parent.add_child(frame)
	var body: VBoxContainer = data.body
	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation", 7)
	for pair in [["ship", "CV-07"], ["npc", "NPC-01"]]:
		var slot := CADUIFactory.icon_slot(pair[0], pair[1], false, Vector2(0, 86))
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		identity.add_child(slot)
	body.add_child(identity)
	body.add_child(CADUIFactory.section_label("STRUCTURE", CADUITheme.BLUE))
	_add_bar(body, "HULL", 82, CADUITheme.BLUE)
	_add_bar(body, "ENERGY", 64, CADUITheme.CYAN)
	_add_bar(body, "COHESION", 91, CADUITheme.GREEN)
	body.add_child(CADUIFactory.section_label("MODULE BAYS", CADUITheme.ORANGE))
	var module_grid := GridContainer.new()
	module_grid.columns = 2
	module_grid.add_theme_constant_override("h_separation", 6)
	module_grid.add_theme_constant_override("v_separation", 6)
	body.add_child(module_grid)
	for i in 4:
		var slot := CADUIFactory.icon_slot("weapon", "W-%02d" % (i + 1), i > 1, Vector2(0, 72))
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		module_grid.add_child(slot)


func _build_quick_slots(parent: VBoxContainer) -> void:
	var data := CADUIFactory.panel("04 / QUICK ACCESS BUS", "ICON PLACEHOLDERS · TEXTURE/SILHOUETTE READY", CADUITheme.MAGENTA, CADPanel.Hatch.NONE, "BUS/04")
	var frame: CADPanel = data.panel
	frame.custom_minimum_size.y = 132
	parent.add_child(frame)
	var body: VBoxContainer = data.body
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 7)
	body.add_child(slots)
	for pair in [["weapon", "WPN-A"], ["weapon", "WPN-B"], ["npc", "CREW"], ["ship", "HULL"], ["skill", "SKL-1"], ["skill", "SKL-2"], ["skill", "EMPTY"]]:
		var slot := CADUIFactory.icon_slot(pair[0], pair[1], pair[1] == "EMPTY", Vector2(0, 68))
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slots.add_child(slot)


func _metric(title: String, value: String, accent: Color) -> Control:
	var block := VBoxContainer.new()
	block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate = CADUITheme.MUTED
	label.add_theme_font_size_override("font_size", 8)
	block.add_child(label)
	var reading := Label.new()
	reading.text = value
	reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reading.modulate = accent
	reading.add_theme_font_size_override("font_size", 14)
	block.add_child(reading)
	return block


func _add_bar(parent: VBoxContainer, caption: String, value: float, accent: Color) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = "%s %03d" % [caption, int(value)]
	label.custom_minimum_size.x = 92
	label.modulate = accent
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.value = value
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size.y = 11
	bar.modulate = accent
	row.add_child(bar)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		hide()
		get_viewport().set_input_as_handled()
