class_name LoadoutPanel
extends Control

const WeaponCatalogClass = preload("res://src/model/weapon_catalog.gd")
const ShipCatalogClass = preload("res://src/model/ship_catalog.gd")

class DragItemButton extends Button:
	var payload: Dictionary = {}

	func _get_drag_data(_at_position: Vector2) -> Variant:
		var preview := PanelContainer.new()
		preview.custom_minimum_size = Vector2(190, 58)
		var style := StyleBoxFlat.new()
		style.bg_color = CADUITheme.PANEL
		style.border_color = CADUITheme.CYAN
		style.set_border_width_all(2)
		style.set_corner_radius_all(4)
		preview.add_theme_stylebox_override("panel", style)
		var label := Label.new()
		label.text = "INSTALL MODULE\n" + text.replace("\n", "  ")
		label.modulate = CADUITheme.INK
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		preview.add_child(label)
		set_drag_preview(preview)
		return payload.duplicate(true)

class InstallSlotButton extends Button:
	var accepted_kind := ""
	var ship_id := ""
	var slot_index := -1
	var owner_panel: Control

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and String(data.get("kind", "")) == accepted_kind

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if owner_panel != null:
			owner_panel.apply_drop(ship_id, accepted_kind, slot_index, data)

var session: Node
var window_panel: PanelContainer
var left_list: VBoxContainer
var center: VBoxContainer
var right_list: VBoxContainer
var selected_kind := ""
var selected_id := ""


func bind(bound_session: Node) -> void:
	session = bound_session
	refresh()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = CADUITheme.create_theme()
	z_index = 90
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
	backdrop.hatch_spacing = 32.0
	backdrop.hatch_color = CADUITheme.GRID
	backdrop.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.VOID, CADUITheme.GRID, 0))
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)


func _build_window() -> void:
	window_panel = CADPanel.new()
	window_panel.hatch = CADPanel.Hatch.NONE
	window_panel.hatch_spacing = 19.0
	window_panel.hatch_color = CADUITheme.GRID
	window_panel.index_code = "CFG/03"
	window_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	window_panel.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL, CADUITheme.CYAN, 2))
	add_child(window_panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	window_panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title_group := VBoxContainer.new()
	title_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_group)
	var title := Label.new()
	title.text = "E / FLEET LOADOUT TERMINAL"
	title.add_theme_font_size_override("font_size", 22)
	title.modulate = CADUITheme.CYAN
	title_group.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "舰船与 NPC → 中央装配槽 ← 武器仓库"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.modulate = CADUITheme.MUTED
	title_group.add_child(subtitle)
	var close := Button.new()
	close.text = "关闭  [E / ESC]"
	close.custom_minimum_size = Vector2(138, 38)
	close.pressed.connect(hide)
	var save := Button.new()
	save.text = "SAVE"
	save.custom_minimum_size = Vector2(72, 38)
	save.tooltip_text = "Save current friendly crew and ship loadouts locally."
	save.pressed.connect(_save_configuration)
	header.add_child(save)
	var load := Button.new()
	load.text = "LOAD"
	load.custom_minimum_size = Vector2(72, 38)
	load.tooltip_text = "Load the saved friendly crew and ship loadouts."
	load.pressed.connect(_load_configuration)
	header.add_child(load)
	header.add_child(close)
	var divider := HSeparator.new()
	divider.modulate = CADUITheme.CYAN
	root.add_child(divider)

	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(content)
	left_list = _column(content, "01 / NPC + SHIP ROSTER", "NPC above · ships below · drag modules", 250, CADUITheme.BLUE)
	center = _column(content, "02 / 舰型与装配槽", "可更换舰型 · 同型号武器可重复安装", 500, CADUITheme.GREEN)
	right_list = _column(content, "03 / 武器仓库", "选择查看 · 拖拽武器", 230, CADUITheme.ORANGE)

	var footer := Label.new()
	footer.text = "DRAG & DROP ENABLED  //  点击舰船显示 NPC 与武器槽；点击 NPC 显示技能装配。"
	footer.modulate = CADUITheme.MUTED
	footer.add_theme_font_size_override("font_size", 10)
	root.add_child(footer)


func _column(root: HBoxContainer, heading: String, subtitle: String, width: int, accent: Color) -> VBoxContainer:
	var panel := CADPanel.new()
	panel.hatch = CADPanel.Hatch.NONE
	panel.hatch_spacing = 14.0
	panel.hatch_color = CADUITheme.GRID
	panel.index_code = "%02d" % root.get_child_count()
	panel.custom_minimum_size = Vector2(width, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL_2, accent, 1))
	root.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 7)
	margin.add_child(wrapper)
	var title := Label.new()
	title.text = heading
	title.add_theme_font_size_override("font_size", 16)
	title.modulate = accent
	wrapper.add_child(title)
	var hint := Label.new()
	hint.text = subtitle
	hint.add_theme_font_size_override("font_size", 9)
	hint.modulate = CADUITheme.MUTED
	wrapper.add_child(hint)
	var separator := HSeparator.new()
	separator.modulate = accent
	wrapper.add_child(separator)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	wrapper.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	return list


func _layout_window() -> void:
	if window_panel == null:
		return
	var viewport_size := get_viewport_rect().size
	var target_size := Vector2(minf(1160.0, viewport_size.x - 56.0), minf(720.0, viewport_size.y - 116.0))
	window_panel.size = target_size
	window_panel.position = (viewport_size - target_size) * 0.5 + Vector2(0, 24)


func refresh() -> void:
	if session == null or left_list == null:
		return
	_clear(left_list)
	_clear(right_list)
	_add_section_title(left_list, "NPC ROSTER", CADUITheme.GREEN)
	for ship in session.ships:
		if ship.team != "friendly":
			continue
		_add_item_button(left_list, "NPC   /  " + String(ship.npc_name), "npc", String(ship.id), String(ship.npc_id))
	var roster_divider := HSeparator.new()
	roster_divider.modulate = CADUITheme.BLUE
	left_list.add_child(roster_divider)
	_add_section_title(left_list, "SHIP ROSTER", CADUITheme.BLUE)
	for ship in session.ships:
		if ship.team != "friendly":
			continue
		_add_item_button(left_list, "SHIP  /  " + String(ship.name), "ship", String(ship.id))
	for weapon_id in WeaponCatalogClass.ids():
		var spec: Dictionary = WeaponCatalogClass.get_spec(weapon_id)
		_add_item_button(right_list, "%s\nR %.0f  DMG %.0f  EN %.0f" % [String(spec.name), float(spec.range), float(spec.damage), float(spec.energy) * float(session.ENERGY_COST_MULTIPLIER)], "weapon", weapon_id)
	if selected_id.is_empty():
		for ship in session.ships:
			if ship.team == "friendly":
				selected_kind = "ship"
				selected_id = String(ship.id)
				break
	_show_selection()


func _add_item_button(parent: VBoxContainer, caption: String, kind: String, id: String, npc_id := "") -> void:
	var button := DragItemButton.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 42)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.tooltip_text = "点击查看详情；拖到中央允许的槽位。"
	button.payload = {"kind": kind, "id": id, "npc_id": npc_id}
	button.pressed.connect(func(): selected_kind = kind; selected_id = id; _show_selection())
	parent.add_child(button)


func _show_selection() -> void:
	_clear(center)
	if session == null or selected_id.is_empty():
		_add_label(center, "请选择舰船、NPC 或武器查看详情。", CADUITheme.MUTED, 13)
		return
	if selected_kind == "weapon":
		var spec: Dictionary = WeaponCatalogClass.get_spec(selected_id)
		_add_section_title(center, String(spec.name), CADUITheme.ORANGE)
		center.add_child(CADUIFactory.icon_slot("weapon", selected_id.left(8), false, Vector2(0, 128)))
		_add_label(center, "射程  %.0f\n伤害  %.0f\n能耗  %.0f\n\n%s" % [float(spec.range), float(spec.damage), float(spec.energy) * float(session.ENERGY_COST_MULTIPLIER), String(spec.description)], CADUITheme.INK, 13)
		return
	var ship: Dictionary = session._get_ship(selected_id)
	if ship.is_empty():
		return
	if selected_kind == "npc":
		_show_npc_detail(ship)
	else:
		_show_ship_detail(ship)


func _show_ship_detail(ship: Dictionary) -> void:
	_add_section_title(center, "SHIP / " + String(ship.name), CADUITheme.BLUE)
	var class_id := String(ship.get("ship_class", "cruiser"))
	var class_spec: Dictionary = ShipCatalogClass.get_spec(class_id)
	_add_label(center, "舰型：%s  //  武器槽 %d\nHP %.0f  SPD %.0f  EN %.0f  REGEN ×%.1f" % [String(class_spec.name), int(class_spec.weapon_slots), float(ship.hull_max), float(ship.top_speed), float(ship.energy_max), float(ship.get("energy_regen_multiplier", 1.0))], CADUITheme.YELLOW, 11)
	var class_row := HBoxContainer.new()
	class_row.add_theme_constant_override("separation", 8)
	for target_class in ShipCatalogClass.ids():
		var selected_class := String(target_class)
		var target_spec: Dictionary = ShipCatalogClass.get_spec(selected_class)
		var class_button := Button.new()
		class_button.text = "%s / %s" % [String(target_spec.code), String(target_spec.name)]
		class_button.disabled = selected_class == class_id
		class_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		class_button.pressed.connect(func(): _change_ship_class(String(ship.id), selected_class))
		class_row.add_child(class_button)
	center.add_child(class_row)
	var identity_row := HBoxContainer.new()
	identity_row.add_theme_constant_override("separation", 8)
	identity_row.add_child(CADUIFactory.icon_slot("ship", String(ship.id).left(8), false, Vector2(0, 92)))
	identity_row.add_child(CADUIFactory.icon_slot("npc", String(ship.npc_id).left(8), false, Vector2(0, 92)))
	for child in identity_row.get_children():
		child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(identity_row)
	_add_label(center, "选择左侧 NPC 或右侧武器并拖入下方槽位。", CADUITheme.MUTED, 11)
	_add_install_slot("NPC SLOT\n" + String(ship.npc_name), String(ship.id), "npc", -1)
	var equipped: Array = ship.get("equipped_weapons", [])
	for index in int(ship.get("weapon_slots", 2)):
		var weapon_id := String(equipped[index]) if index < equipped.size() else ""
		var spec: Dictionary = WeaponCatalogClass.get_spec(weapon_id)
		var slot_name: String = ["A", "B", "C", "D"][index]
		var module_name: String = String(spec.get("name", "-- EMPTY --"))
		_add_install_slot("WEAPON %s  //  SLOT %d\n%s" % [slot_name, index + 1, module_name], String(ship.id), "weapon", index)


func _change_ship_class(ship_id: String, class_id: String) -> void:
	if session != null and session.commands.set_ship_class(ship_id, class_id):
		selected_kind = "ship"
		selected_id = ship_id
		refresh()


func _show_npc_detail(ship: Dictionary) -> void:
	_add_section_title(center, "NPC / " + String(ship.npc_name), CADUITheme.GREEN)
	center.add_child(CADUIFactory.icon_slot("npc", String(ship.npc_id).left(8), false, Vector2(0, 112)))
	_add_label(center, "当前舰船：%s\n点击技能可装备或移除，最多 3 个。" % String(ship.name), CADUITheme.INK, 12)
	var equipped: Array = ship.get("equipped_skills", [])
	for skill_id_variant in ship.get("skill_library", []):
		var skill_id := String(skill_id_variant)
		var button := Button.new()
		button.text = ("● 已装备  " if skill_id in equipped else "○ 未装备  ") + skill_id
		button.custom_minimum_size = Vector2(0, 40)
		button.pressed.connect(func(): session._toggle_npc_skill(String(ship.id), skill_id); refresh())
		center.add_child(button)


func _add_install_slot(caption: String, ship_id: String, accepted_kind: String, slot_index: int) -> void:
	var slot := InstallSlotButton.new()
	slot.text = caption
	slot.accepted_kind = accepted_kind
	slot.ship_id = ship_id
	slot.slot_index = slot_index
	slot.owner_panel = self
	slot.custom_minimum_size = Vector2(0, 70)
	slot.tooltip_text = "拖入 %s 条目进行安装。" % accepted_kind
	center.add_child(slot)


func apply_drop(target_ship_id: String, accepted_kind: String, slot_index: int, data: Dictionary) -> void:
	if session == null:
		return
	if accepted_kind == "weapon":
		session._set_equipped_weapon(target_ship_id, slot_index, String(data.get("id", "")))
	elif accepted_kind == "npc":
		var npc_id := String(data.get("npc_id", ""))
		if not npc_id.is_empty():
			session._swap_npc_assignment(target_ship_id, npc_id)
	selected_kind = "ship"
	selected_id = target_ship_id
	refresh()


func _save_configuration() -> void:
	if session != null:
		session.save_friendly_configuration()


func _load_configuration() -> void:
	if session != null:
		session.load_friendly_configuration()
		refresh()


func _add_section_title(parent: VBoxContainer, value: String, color: Color) -> void:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", 19)
	label.modulate = color
	parent.add_child(label)


func _add_label(parent: VBoxContainer, value: String, color := CADUITheme.INK, font_size := 12) -> void:
	var label := Label.new()
	label.text = value
	label.modulate = color
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)


func _clear(box: VBoxContainer) -> void:
	for child in box.get_children():
		child.queue_free()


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
