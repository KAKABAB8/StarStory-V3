class_name BattleHUD
extends Control

const COMMAND_ACTION_ORDER := ["attack", "assist", "support", "retreat", "mission"]
const COMMAND_ACTIONS := {
	"attack": {"label": "攻击 / ATTACK", "description": "以打击敌人为目的，由 AI 决定具体进攻方式。", "cost": 1.0, "variants": [
		{"id": "assault", "label": "攻坚", "description": "保持最佳火力优势距离。"},
		{"id": "charge", "label": "冲锋", "description": "高速拉近距离并积极使用技能。"},
		{"id": "skirmish", "label": "游击", "description": "保持远射程并减少队形约束。"},
		{"id": "sniper", "label": "狙击", "description": "靠近友军，在最远有效距离射击。"}
	]},
	"assist": {"label": "协助 / ASSIST", "description": "配合队友的动作与技能。", "cost": 0.75, "variants": [
		{"id": "auxiliary", "label": "辅助", "description": "显著提高技能使用倾向并保持密集。"},
		{"id": "wingman", "label": "僚机", "description": "跟随队友的动作、路径和目标。"}
	]},
	"support": {"label": "支援 / SUPPORT", "description": "前往受压友军附近提供战场支援。", "cost": 0.75, "variants": [
		{"id": "fire_support", "label": "火力", "description": "攻击威胁友军的敌人并保持火力距离。"},
		{"id": "cover", "label": "援护", "description": "高速接近受到攻击的友军。"}
	]},
	"retreat": {"label": "撤退 / RETREAT", "description": "降低敌方威胁并优先保存生命。", "cost": 0.5, "variants": [
		{"id": "withdraw", "label": "撤退", "description": "退出敌人攻击范围。"},
		{"id": "evade", "label": "闪避", "description": "以最高速度横向规避。"},
		{"id": "breakaway", "label": "穿插", "description": "不强制极速，从侧向脱离。"},
		{"id": "hold_ground", "label": "坚守", "description": "靠近友军并维持火力与防御。"}
	]},
	"mission": {"label": "任务 / MISSION", "description": "执行路径点与特殊任务。", "cost": 0.75, "variants": [
		{"id": "mission", "label": "路径", "description": "直接执行当前路径点。"},
		{"id": "stealth", "label": "潜行", "description": "执行路径并保持武器静默。"}
	]}
}

## Control-based telemetry overlay.  It deliberately mirrors the legacy
## terminal hierarchy while leaving simulation data in BattleSession.

signal reset_requested
signal enemy_mode_requested
signal preparation_requested
signal tactical_layer_requested
signal time_scale_requested(index: int)
signal skill_panel_requested
signal loadout_panel_requested
signal template_panel_requested
signal behavior_tree_requested

var session: Node
var left_body: VBoxContainer
var right_body: VBoxContainer
var right_scroll: ScrollContainer
var mode_button: Button
var layer_button: Button
var refresh_clock := 0.0
var command_menu: PanelContainer
var command_body: HBoxContainer
var command_action_body: VBoxContainer
var command_variant_body: VBoxContainer
var command_menu_ship_id := ""
var command_hover_action := "attack"
var command_label: Label
var command_bar: ProgressBar

func bind(bound_session: Node) -> void:
	session = bound_session
	refresh()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = CADUITheme.create_theme()
	_build_top_bar()
	left_body = _make_panel(Vector2(10, 102), Vector2(215, 420), "EVENT LOG", "COMBAT TELEMETRY")
	right_body = _make_panel(Vector2(-364, 102), Vector2(354, 650), "舰队战斗状态", "压力指标 / 技能链路", true, true)
	_build_command_menu()

func _process(delta: float) -> void:
	refresh_clock -= delta
	if refresh_clock <= 0.0:
		refresh_clock = 0.2
		refresh()

func _build_top_bar() -> void:
	var header := CADPanel.new()
	header.position = Vector2.ZERO
	header.size = Vector2(1440, 84)
	header.hatch = CADPanel.Hatch.NONE
	header.hatch_spacing = 18.0
	header.hatch_color = CADUITheme.GRID
	header.index_code = "NAV/00"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var header_style := CADUITheme.panel_style(CADUITheme.VOID, CADUITheme.INK, 0)
	header_style.border_width_bottom = 1
	header.add_theme_stylebox_override("panel", header_style)
	add_child(header)
	var title := Label.new()
	title.text = "XH-OPS // FLEET CMD"
	title.position = Vector2(22, 12)
	title.add_theme_font_size_override("font_size", 19)
	title.modulate = CADUITheme.WHITE
	add_child(title)
	var system := Label.new()
	system.text = "SYS ONLINE // LINK TACTICAL-07"
	system.position = Vector2(22, 39)
	system.add_theme_font_size_override("font_size", 11)
	system.modulate = CADUITheme.GREEN
	add_child(system)
	var controls := Label.new()
	controls.text = "LMB SELECT/BOX  ·  RMB SHIP: COMMAND  ·  RMB GROUND: TARGET  ·  MMB PAN"
	controls.position = Vector2(22, 58)
	controls.add_theme_font_size_override("font_size", 9)
	controls.modulate = CADUITheme.MUTED
	add_child(controls)
	command_label = Label.new()
	command_label.position = Vector2(1218, 13)
	command_label.add_theme_font_size_override("font_size", 14)
	command_label.modulate = CADUITheme.YELLOW
	add_child(command_label)
	command_bar = ProgressBar.new()
	command_bar.position = Vector2(1218, 37)
	command_bar.size = Vector2(170, 8)
	command_bar.max_value = 100.0
	command_bar.show_percentage = false
	command_bar.modulate = CADUITheme.YELLOW
	add_child(command_bar)
	var top := HBoxContainer.new()
	top.position = Vector2(248, 16)
	top.add_theme_constant_override("separation", 7)
	add_child(top)
	layer_button = Button.new()
	layer_button.custom_minimum_size = Vector2(132, 36)
	layer_button.pressed.connect(func(): tactical_layer_requested.emit())
	top.add_child(layer_button)
	mode_button = Button.new()
	mode_button.name = "PreparationButton"
	mode_button.text = "BACK TO CAMPAIGN [M]"
	mode_button.tooltip_text = "Return to campaign preparation and edit both fleets or AI profiles."
	mode_button.custom_minimum_size = Vector2(190, 36)
	mode_button.pressed.connect(func(): preparation_requested.emit())
	top.add_child(mode_button)
	for index in 4:
		var speed := Button.new()
		speed.custom_minimum_size = Vector2(48, 36)
		speed.pressed.connect(func(): time_scale_requested.emit(index))
		top.add_child(speed)
	var skills := Button.new()
	skills.name = "SkillButton"
	skills.text = "SKILLS [K]"
	skills.custom_minimum_size = Vector2(88, 36)
	skills.tooltip_text = "打开 NPC 技能矩阵"
	skills.pressed.connect(func(): skill_panel_requested.emit())
	top.add_child(skills)
	var loadout := Button.new()
	loadout.name = "LoadoutButton"
	loadout.text = "LOADOUT [E]"
	loadout.custom_minimum_size = Vector2(96, 36)
	loadout.tooltip_text = "打开舰队装配终端"
	loadout.pressed.connect(func(): loadout_panel_requested.emit())
	top.add_child(loadout)
	var template := Button.new()
	template.name = "TemplateButton"
	template.text = "UI [U]"
	template.custom_minimum_size = Vector2(64, 36)
	template.tooltip_text = "打开 XH-CAD UI 模板预览"
	template.pressed.connect(func(): template_panel_requested.emit())
	top.add_child(template)
	var ai_tree := Button.new()
	ai_tree.name = "BehaviorTreeButton"
	ai_tree.text = "AI TREE [B]"
	ai_tree.custom_minimum_size = Vector2(88, 36)
	ai_tree.tooltip_text = "Open live NPC behavior tree debugging."
	ai_tree.pressed.connect(func(): behavior_tree_requested.emit())
	top.add_child(ai_tree)
	var reset := Button.new()
	reset.text = "RESET"
	reset.custom_minimum_size = Vector2(64, 36)
	reset.pressed.connect(func(): reset_requested.emit())
	top.add_child(reset)

func _make_panel(position_value: Vector2, size: Vector2, title: String, subtitle: String, anchor_right := false, scrollable := false) -> VBoxContainer:
	var panel := CADPanel.new()
	panel.custom_minimum_size = size
	panel.hatch = CADPanel.Hatch.NONE
	panel.hatch_spacing = 24.0
	panel.hatch_color = CADUITheme.GRID
	panel.index_code = "OPS/%02d" % get_child_count()
	var panel_style := CADUITheme.panel_style(CADUITheme.PANEL, CADUITheme.GREEN, 1)
	panel.add_theme_stylebox_override("panel", panel_style)
	if anchor_right:
		panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		panel.position = position_value
	else:
		panel.position = position_value
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	margin.add_child(body)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 16)
	heading.modulate = CADUITheme.GREEN
	body.add_child(heading)
	var subheading := Label.new()
	subheading.text = subtitle
	subheading.add_theme_font_size_override("font_size", 10)
	subheading.modulate = CADUITheme.MUTED
	body.add_child(subheading)
	if scrollable:
		right_scroll = ScrollContainer.new()
		right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		right_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
		body.add_child(right_scroll)
		var scroll_body := VBoxContainer.new()
		scroll_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll_body.add_theme_constant_override("separation", 6)
		right_scroll.add_child(scroll_body)
		return scroll_body
	return body

func refresh() -> void:
	if session == null or left_body == null:
		return
	layer_button.text = "LAYER: %s  [L]" % String(session._tactical_layer_name())
	mode_button.text = "BACK TO CAMPAIGN [M]"
	command_label.text = "CMD %.1f / %.0f" % [float(session.command_points), float(session.COMMAND_MAX)]
	command_bar.value = clampf(float(session.command_points) / float(session.COMMAND_MAX), 0.0, 1.0) * 100.0
	var top: HBoxContainer = layer_button.get_parent()
	for index in session.TIME_SCALES.size():
		var button := top.get_child(index + 2) as Button
		button.text = "%0.2fx" % float(session.TIME_SCALES[index])
		button.disabled = index == session.time_scale_index
	_clear_dynamic(left_body)
	for entry in session.event_log:
		_add_text(left_body, "> " + String(entry), CADUITheme.INK, 10)
	_add_text(left_body, "ENEMY FLEET  %02d" % session._alive_enemy_kind("standard"), CADUITheme.GREEN, 11)
	_add_text(left_body, "CA %02d  //  BB %02d" % [int(session.enemy_configuration.cruiser), int(session.enemy_configuration.battleship)], CADUITheme.RED, 11)
	_clear_dynamic(right_body, false)
	for ship in session.ships:
		if ship.team == "friendly" and ship.alive:
			_add_ship_card(ship)
	_add_team_telemetry()
	_refresh_command_menu()

func _build_command_menu() -> void:
	command_menu = PanelContainer.new()
	command_menu.custom_minimum_size = Vector2(462, 330)
	command_menu.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = CADUITheme.VOID
	style.border_color = CADUITheme.WHITE
	style.set_border_width_all(1)
	command_menu.add_theme_stylebox_override("panel", style)
	add_child(command_menu)
	command_body = HBoxContainer.new()
	command_body.add_theme_constant_override("separation", 8)
	command_menu.add_child(command_body)

func _refresh_command_menu() -> void:
	if command_menu == null or session.menu_ship_id.is_empty():
		if command_menu != null:
			command_menu.visible = false
		command_menu_ship_id = ""
		return
	command_menu.position = session.menu_position
	command_menu.visible = true
	if command_menu_ship_id == session.menu_ship_id:
		return
	command_menu_ship_id = session.menu_ship_id
	for child in command_body.get_children():
		child.queue_free()
	var ship: Dictionary = session._get_ship(session.menu_ship_id)
	if ship.is_empty():
		command_menu.visible = false
		return
	command_action_body = VBoxContainer.new()
	command_action_body.custom_minimum_size = Vector2(186, 0)
	command_action_body.add_theme_constant_override("separation", 5)
	command_body.add_child(command_action_body)
	var title := Label.new()
	title.text = "ACTION / " + String(ship.name)
	title.modulate = CADUITheme.GREEN
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	command_action_body.add_child(title)
	for action_variant in COMMAND_ACTION_ORDER:
		var action := String(action_variant)
		var spec: Dictionary = COMMAND_ACTIONS[action]
		var button := Button.new()
		button.custom_minimum_size = Vector2(180, 43)
		button.text = "%s   %0.2f CP" % [String(spec.label), float(spec.cost)]
		button.tooltip_text = String(spec.description)
		button.mouse_entered.connect(func(): _show_action_variants(action))
		button.pressed.connect(func(): _apply_menu_action(action, float(spec.cost)))
		command_action_body.add_child(button)
	var gear_hint := Label.new()
	gear_hint.text = "[1/2/3/4] low / mid / high / extreme"
	gear_hint.modulate = CADUITheme.MUTED
	gear_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear_hint.add_theme_font_size_override("font_size", 9)
	command_action_body.add_child(gear_hint)
	var divider := VSeparator.new()
	command_body.add_child(divider)
	command_variant_body = VBoxContainer.new()
	command_variant_body.custom_minimum_size = Vector2(246, 0)
	command_variant_body.add_theme_constant_override("separation", 6)
	command_body.add_child(command_variant_body)
	var current_action := String(ship.get("tactical_action", "attack"))
	_show_action_variants(current_action if current_action in COMMAND_ACTIONS else "attack")

func _show_action_variants(action: String) -> void:
	if command_variant_body == null or action not in COMMAND_ACTIONS:
		return
	command_hover_action = action
	for child in command_variant_body.get_children():
		child.queue_free()
	var spec: Dictionary = COMMAND_ACTIONS[action]
	var heading := Label.new()
	heading.text = "动作 / " + String(spec.label)
	heading.modulate = CADUITheme.MAGENTA
	heading.add_theme_font_size_override("font_size", 13)
	command_variant_body.add_child(heading)
	var description := Label.new()
	description.text = String(spec.description)
	description.modulate = CADUITheme.MUTED
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size = Vector2(235, 42)
	command_variant_body.add_child(description)
	for variant_value in spec.variants:
		var variant: Dictionary = variant_value
		var variant_id := String(variant.id)
		var button := Button.new()
		button.custom_minimum_size = Vector2(235, 43)
		button.text = "%s  //  %s" % [String(variant.label), variant_id.to_upper()]
		button.tooltip_text = String(variant.description)
		button.pressed.connect(func(): _apply_menu_variant(action, variant_id, float(spec.cost)))
		command_variant_body.add_child(button)

func _apply_menu_intent(intent: String, cost: float) -> void:
	if session == null or session.menu_ship_id.is_empty():
		return
	session.commands.apply_intent(session.menu_ship_id, intent, cost)
	session.menu_ship_id = ""
	refresh()

func _apply_menu_action(action: String, cost: float) -> void:
	if session == null or session.menu_ship_id.is_empty():
		return
	session.commands.apply_action(session.menu_ship_id, action, "", cost)
	session.menu_ship_id = ""
	refresh()

func _apply_menu_variant(action: String, variant: String, cost: float) -> void:
	if session == null or session.menu_ship_id.is_empty():
		return
	session.commands.apply_action(session.menu_ship_id, action, variant, cost)
	session.menu_ship_id = ""
	refresh()

func _add_ship_card(ship: Dictionary) -> void:
	var name_line := "%s  生命 %03.0f%%  能量 %03.0f%%" % [String(ship.name), _ratio(ship, "hull", "hull_max") * 100.0, _ratio(ship, "energy", "energy_max") * 100.0]
	_add_text(right_body, name_line, CADUITheme.BLUE, 12)
	_add_text(right_body, "当前意图  " + String(ship.get("intent", "formation")), CADUITheme.YELLOW, 10)
	if String(ship.get("ai_profile", "")) == "npc_pressure_bid":
		_add_text(right_body, "竞标决策  %s / %s" % [String(ship.get("tactical_action", "mission")).to_upper(), String(ship.get("tactical_variant", "mission")).to_upper()], CADUITheme.MAGENTA, 9)
	var pressures: Dictionary = ship.get("pressures", {})
	for pair in [["防御压力", "defense", CADUITheme.RED], ["攻击压力", "attack", CADUITheme.ORANGE], ["能量压力", "energy", CADUITheme.CYAN], ["编队压力", "cohesion", CADUITheme.GREEN]]:
		_add_bar(right_body, String(pair[0]), float(pressures.get(String(pair[1]), 0.0)), pair[2])
	if String(ship.get("ai_profile", "")) == "npc_pressure_bid":
		_add_bar(right_body, "主观势能", float(ship.get("subjective_momentum", 0.0)), CADUITheme.YELLOW)
		_add_bar(right_body, "心理压力", float(ship.get("psychological_stress", 0.0)), CADUITheme.MAGENTA)
	_add_skill_icons(right_body, ship)

func _add_skill_icons(parent: VBoxContainer, ship: Dictionary) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	parent.add_child(line)
	var header := Label.new()
	header.text = "技能"
	header.custom_minimum_size = Vector2(43, 0)
	header.modulate = CADUITheme.MUTED
	header.add_theme_font_size_override("font_size", 9)
	line.add_child(header)
	var equipped: Array = ship.get("equipped_skills", [])
	for index in 3:
		var badge := Label.new()
		badge.custom_minimum_size = Vector2(84, 24)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", 9)
		var style := StyleBoxFlat.new()
		style.bg_color = CADUITheme.PANEL
		style.set_border_width_all(1)
		if index >= equipped.size():
			badge.text = "-- EMPTY"
			badge.modulate = CADUITheme.MUTED
			style.border_color = CADUITheme.GRID
		else:
			var skill_id := String(equipped[index])
			var state: Dictionary = ship.get("skill_states", {}).get(skill_id, {})
			var active := float(state.get("active_remaining", 0.0)) > 0.0
			var cooldown := float(state.get("cooldown", 0.0))
			var status := "ON" if active else ("CD" if cooldown > 0.0 else "RDY")
			var color := CADUITheme.CYAN if active else (CADUITheme.MUTED if cooldown > 0.0 else CADUITheme.GREEN)
			badge.text = "%s %s" % [skill_id.left(6), status]
			badge.modulate = color
			style.border_color = color
		badge.add_theme_stylebox_override("normal", style)
		line.add_child(badge)

func _add_team_telemetry() -> void:
	var count := 0.0
	var hull := 0.0
	var energy := 0.0
	for ship in session.ships:
		if ship.team == "friendly" and ship.alive:
			count += 1.0
			hull += _ratio(ship, "hull", "hull_max")
			energy += _ratio(ship, "energy", "energy_max")
	if count <= 0.0:
		return
	_add_text(right_body, "舰队概览", CADUITheme.GREEN, 12)
	_add_bar(right_body, "平均生命", hull / count, CADUITheme.BLUE)
	_add_bar(right_body, "平均能量", energy / count, CADUITheme.CYAN)

func _add_bar(parent: VBoxContainer, caption: String, value: float, color: Color) -> void:
	var line := HBoxContainer.new()
	parent.add_child(line)
	var label := Label.new()
	label.text = "%s %03.0f" % [caption, value * 100.0]
	label.custom_minimum_size = Vector2(72, 0)
	label.modulate = color
	line.add_child(label)
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.value = clampf(value, 0.0, 1.0) * 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 11)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.modulate = color
	line.add_child(bar)

func _add_text(parent: VBoxContainer, value: String, color: Color, size: int) -> void:
	var label := Label.new()
	label.text = value
	label.modulate = color
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

func _clear_dynamic(body: VBoxContainer, preserve_headers := true) -> void:
	var start := 2 if preserve_headers else 0
	for child in body.get_children().slice(start):
		child.queue_free()

func _ratio(ship: Dictionary, value_key: String, max_key: String) -> float:
	return float(ship.get(value_key, 0.0)) / maxf(1.0, float(ship.get(max_key, 1.0)))
