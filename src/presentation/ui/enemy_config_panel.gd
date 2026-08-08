class_name EnemyConfigPanel
extends Control

@export var start_visible := false
var session: Node
var window_panel: CADPanel
var cruiser_count := 2
var battleship_count := 1
var drone_nest_count := 0
var cruiser_value: Label
var battleship_value: Label
var drone_nest_value: Label
var summary: Label


func bind(bound_session: Node) -> void:
	session = bound_session
	var config: Dictionary = session.get("enemy_configuration") if session != null else {}
	cruiser_count = int(config.get("cruiser", 2))
	battleship_count = int(config.get("battleship", 1))
	drone_nest_count = int(config.get("drone_nest", 0))
	_refresh_values()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 110
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = start_visible
	theme = CADUITheme.create_theme()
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
	backdrop.hatch_spacing = 24.0
	backdrop.hatch_color = CADUITheme.GRID
	backdrop.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.VOID, CADUITheme.GRID, 0))
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)


func _build_window() -> void:
	window_panel = CADPanel.new()
	window_panel.hatch = CADPanel.Hatch.NONE
	window_panel.hatch_color = CADUITheme.GRID
	window_panel.index_code = "ENY/05"
	window_panel.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL, CADUITheme.RED, 2))
	add_child(window_panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	window_panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "M / 敌方编成终端"
	title.add_theme_font_size_override("font_size", 22)
	title.modulate = CADUITheme.RED
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "关闭 [M / ESC]"
	close.custom_minimum_size = Vector2(150, 38)
	close.pressed.connect(hide)
	header.add_child(close)

	var note := Label.new()
	note.text = "选择敌方巡洋舰与战列舰数量。应用后立即重建敌方舰队。"
	note.modulate = CADUITheme.INK
	root.add_child(note)
	root.add_child(HSeparator.new())
	var classes := HBoxContainer.new()
	classes.add_theme_constant_override("separation", 12)
	classes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(classes)
	drone_nest_value = _build_counter(classes, "drone_nest", "DN / DRONE NEST", "High hull · waves of 3-6 low-threat drones", CADUITheme.MAGENTA)
	cruiser_value = _build_counter(classes, "cruiser", "CA / 巡洋舰", "标准数值 · 2 武器槽", CADUITheme.BLUE)
	battleship_value = _build_counter(classes, "battleship", "BB / 战列舰", "生命×1.8 · 速度×0.62 · 能量×2 · 回复×1.5 · 4槽", CADUITheme.ORANGE)

	summary = Label.new()
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_font_size_override("font_size", 14)
	summary.modulate = CADUITheme.YELLOW
	root.add_child(summary)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 8)
	root.add_child(actions)
	for preset in [["轻型 3CA", 3, 0], ["标准 2CA+1BB", 2, 1], ["重型 2CA+2BB", 2, 2]]:
		var preset_cruisers := int(preset[1])
		var preset_battleships := int(preset[2])
		var button := Button.new()
		button.text = preset[0]
		button.pressed.connect(func(): cruiser_count = preset_cruisers; battleship_count = preset_battleships; _refresh_values())
		actions.add_child(button)
	var apply := Button.new()
	apply.text = "应用编成"
	apply.custom_minimum_size = Vector2(140, 40)
	apply.add_theme_color_override("font_color", CADUITheme.RED)
	apply.pressed.connect(_apply)
	actions.add_child(apply)
	_refresh_values()


func _build_counter(parent: HBoxContainer, kind: String, title_text: String, description: String, accent: Color) -> Label:
	var data := CADUIFactory.panel(title_text, description, accent, CADPanel.Hatch.NONE, kind.to_upper())
	var frame: CADPanel = data.panel
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	var body: VBoxContainer = data.body
	body.add_child(CADUIFactory.icon_slot("ship", "CA" if kind == "cruiser" else ("BB" if kind == "battleship" else "DN"), false, Vector2(0, 130)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var minus := Button.new()
	minus.text = "−"
	minus.custom_minimum_size = Vector2(52, 42)
	minus.pressed.connect(func(): _change_count(kind, -1))
	row.add_child(minus)
	var value := Label.new()
	value.custom_minimum_size = Vector2(72, 42)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.add_theme_font_size_override("font_size", 24)
	value.modulate = accent
	row.add_child(value)
	var plus := Button.new()
	plus.text = "+"
	plus.custom_minimum_size = Vector2(52, 42)
	plus.pressed.connect(func(): _change_count(kind, 1))
	row.add_child(plus)
	return value


func _change_count(kind: String, amount: int) -> void:
	if kind == "cruiser":
		cruiser_count = clampi(cruiser_count + amount, 0, 12)
	elif kind == "battleship":
		battleship_count = clampi(battleship_count + amount, 0, 6)
	else:
		drone_nest_count = clampi(drone_nest_count + amount, 0, 4)
	if cruiser_count + battleship_count + drone_nest_count == 0:
		cruiser_count = 1
	_refresh_values()


func _refresh_values() -> void:
	if cruiser_value != null:
		cruiser_value.text = "%02d" % cruiser_count
	if battleship_value != null:
		battleship_value.text = "%02d" % battleship_count
	if drone_nest_value != null:
		drone_nest_value.text = "%02d" % drone_nest_count
	if summary != null:
		summary.text = "TOTAL %02d  //  CA %02d  //  BB %02d  //  DN %02d" % [cruiser_count + battleship_count + drone_nest_count, cruiser_count, battleship_count, drone_nest_count]


func _apply() -> void:
	if session != null:
		session.commands.configure_enemy_fleet(cruiser_count, battleship_count, drone_nest_count)
	hide()


func _layout_window() -> void:
	var viewport_size := get_viewport_rect().size
	var target_size := Vector2(minf(900.0, viewport_size.x - 72.0), minf(570.0, viewport_size.y - 130.0))
	window_panel.size = target_size
	window_panel.position = (viewport_size - target_size) * 0.5 + Vector2(0, 24)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		hide()
		get_viewport().set_input_as_handled()
