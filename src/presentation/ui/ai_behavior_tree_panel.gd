class_name AIBehaviorTreePanel
extends Control

## A live, read-only behavior tree window. It renders snapshots produced by
## NPCBehaviorTreeSystem, so it mirrors actual decisions without owning rules.

var session: BattleSession
var selected_ship_id := ""
var roster_body: VBoxContainer
var tree_body: VBoxContainer
var title_label: Label
var timestamp_label: Label
var refresh_clock := 0.0


func bind(bound_session: BattleSession) -> void:
	session = bound_session
	refresh()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 120
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	theme = CADUITheme.create_theme()
	_build()


func _process(delta: float) -> void:
	if not visible:
		return
	refresh_clock -= delta
	if refresh_clock <= 0.0:
		refresh_clock = 0.12
		refresh()


func _build() -> void:
	var backdrop := CADPanel.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.hatch = CADPanel.Hatch.NONE
	backdrop.hatch_spacing = 24.0
	backdrop.hatch_color = CADUITheme.GRID
	backdrop.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.VOID, CADUITheme.GRID, 0))
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	var panel := CADPanel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-590, -360)
	panel.size = Vector2(1180, 720)
	panel.hatch = CADPanel.Hatch.NONE
	panel.hatch_color = CADUITheme.GRID
	panel.index_code = "AI/BT"
	panel.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL, CADUITheme.MAGENTA, 2))
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	var header := HBoxContainer.new()
	root.add_child(header)
	title_label = Label.new()
	title_label.text = "AI BEHAVIOR TREE / LIVE DEBUG"
	title_label.modulate = CADUITheme.MAGENTA
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	timestamp_label = Label.new()
	timestamp_label.modulate = CADUITheme.MUTED
	timestamp_label.add_theme_font_size_override("font_size", 11)
	header.add_child(timestamp_label)
	var close := Button.new()
	close.text = "CLOSE [B]"
	close.custom_minimum_size = Vector2(130, 36)
	close.pressed.connect(hide)
	header.add_child(close)
	var note := Label.new()
	note.text = "The tree is a live view of the current AI gates and auction. Highlighted nodes are the branch currently being executed."
	note.modulate = CADUITheme.INK
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(note)
	root.add_child(HSeparator.new())
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 12)
	root.add_child(columns)
	var roster_panel := CADPanel.new()
	roster_panel.custom_minimum_size = Vector2(235, 0)
	roster_panel.hatch = CADPanel.Hatch.NONE
	roster_panel.hatch_color = CADUITheme.GRID
	roster_panel.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL_2, CADUITheme.CYAN, 1))
	columns.add_child(roster_panel)
	roster_body = VBoxContainer.new()
	roster_body.add_theme_constant_override("separation", 7)
	roster_panel.add_child(roster_body)
	var roster_title := Label.new()
	roster_title.text = "NPC ROSTER"
	roster_title.modulate = CADUITheme.CYAN
	roster_body.add_child(roster_title)
	var tree_panel := CADPanel.new()
	tree_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_panel.hatch = CADPanel.Hatch.NONE
	tree_panel.hatch_color = CADUITheme.GRID
	tree_panel.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL_2, CADUITheme.MAGENTA, 1))
	columns.add_child(tree_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree_panel.add_child(scroll)
	tree_body = VBoxContainer.new()
	tree_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_body.add_theme_constant_override("separation", 4)
	scroll.add_child(tree_body)


func refresh() -> void:
	if session == null or roster_body == null:
		return
	var first_friendly := ""
	for ship in session.ships:
		if ship.alive and ship.team == "friendly":
			first_friendly = String(ship.id) if first_friendly.is_empty() else first_friendly
	if selected_ship_id.is_empty() or session._get_ship(selected_ship_id).is_empty():
		selected_ship_id = first_friendly
	_refresh_roster()
	_refresh_tree()


func _refresh_roster() -> void:
	for child in roster_body.get_children().slice(1):
		child.queue_free()
	for ship in session.ships:
		if not ship.alive or ship.team != "friendly":
			continue
		var button := Button.new()
		button.custom_minimum_size = Vector2(220, 56)
		var profile := String(ship.get("ai_profile", "npc_tactical"))
		button.text = "%s\n%s  /  %s" % [String(ship.name), profile.to_upper(), String(ship.get("tactical_action", ship.get("intent", "--"))).to_upper()]
		button.modulate = CADUITheme.MAGENTA if String(ship.id) == selected_ship_id else CADUITheme.WHITE
		button.pressed.connect(func(): selected_ship_id = String(ship.id); refresh())
		roster_body.add_child(button)


func _refresh_tree() -> void:
	for child in tree_body.get_children():
		child.queue_free()
	if selected_ship_id.is_empty():
		return
	var snapshot: Dictionary = session.behavior_tree_system.get_snapshot(selected_ship_id)
	if snapshot.is_empty():
		var pending := Label.new()
		pending.text = "Waiting for the first AI evaluation…"
		pending.modulate = CADUITheme.MUTED
		tree_body.add_child(pending)
		return
	title_label.text = "AI BEHAVIOR TREE / " + String(snapshot.get("ship_name", selected_ship_id))
	timestamp_label.text = "SIM %.2fs  //  %s" % [float(snapshot.get("updated_at", 0.0)), String(snapshot.get("profile", "AI"))]
	for node_value in snapshot.get("nodes", []):
		var node: Dictionary = node_value
		_add_node(node)


func _add_node(node: Dictionary) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	row.position.x = float(int(node.get("depth", 0)) * 28)
	tree_body.add_child(row)
	var state: String = String(node.get("state", "idle"))
	var color: Color = CADUITheme.MUTED
	if state == "active":
		color = CADUITheme.CYAN
	elif state == "selected":
		color = CADUITheme.GREEN
	var label := Label.new()
	label.text = ("▶ " if state == "selected" else "├ ") + String(node.get("title", ""))
	label.modulate = color
	label.add_theme_font_size_override("font_size", 14 if int(node.get("depth", 0)) == 0 else 12)
	label.position.x = float(int(node.get("depth", 0)) * 28)
	row.add_child(label)
	var detail := String(node.get("detail", ""))
	if not detail.is_empty():
		var detail_label := Label.new()
		detail_label.text = detail
		detail_label.modulate = CADUITheme.MUTED
		detail_label.add_theme_font_size_override("font_size", 10)
		detail_label.position.x = float(int(node.get("depth", 0)) * 28 + 18)
		row.add_child(detail_label)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_B:
		hide()
		get_viewport().set_input_as_handled()
