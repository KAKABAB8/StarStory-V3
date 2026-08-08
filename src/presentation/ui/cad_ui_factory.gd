class_name CADUIFactory
extends RefCounted


static func panel(title: String, subtitle := "", accent := CADUITheme.CYAN, pattern := CADPanel.Hatch.NONE, code := "") -> Dictionary:
	var frame := CADPanel.new()
	frame.hatch = pattern
	frame.hatch_color = CADUITheme.GRID
	frame.index_code = code
	frame.add_theme_stylebox_override("panel", CADUITheme.panel_style(CADUITheme.PANEL, accent, 1))
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	frame.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	margin.add_child(body)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 15)
	heading.add_theme_color_override("font_color", accent)
	body.add_child(heading)
	if not subtitle.is_empty():
		var hint := Label.new()
		hint.text = subtitle
		hint.add_theme_font_size_override("font_size", 9)
		hint.add_theme_color_override("font_color", CADUITheme.MUTED)
		body.add_child(hint)
	var divider := HSeparator.new()
	divider.modulate = accent
	body.add_child(divider)
	return {"panel": frame, "body": body}


static func section_label(text: String, accent := CADUITheme.CYAN) -> Label:
	var label := Label.new()
	label.text = "▸ " + text.to_upper()
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", accent)
	return label


static func icon_slot(kind: String, slot_code: String, is_empty := true, minimum := Vector2(68, 68)) -> CADIconSlot:
	var slot := CADIconSlot.new()
	slot.category = kind
	slot.code = slot_code
	slot.empty = is_empty
	slot.custom_minimum_size = minimum
	return slot
