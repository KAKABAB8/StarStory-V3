extends SceneTree

const TemplateScene = preload("res://scenes/ui/cad_ui_template.tscn")
const CADPanelScript = preload("res://src/presentation/ui/cad_panel.gd")
const CADIconSlotScript = preload("res://src/presentation/ui/cad_icon_slot.gd")
const CADAlertLabelScript = preload("res://src/presentation/ui/cad_alert_label.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var template := TemplateScene.instantiate()
	root.add_child(template)
	await process_frame
	var counts := {"panels": 0, "slots": 0, "alerts": 0}
	_count_components(template, counts)
	var palette_ok := CADUITheme.PALETTE.size() == 11
	for color in CADUITheme.PALETTE:
		palette_ok = palette_ok and is_equal_approx(color.a, 1.0)
	var valid: bool = palette_ok and int(counts.panels) >= 6 and int(counts.slots) >= 10 and int(counts.alerts) == 1
	print("CAD UI template smoke: %s (%d panels, %d slots, %d alert)" % ["PASS" if valid else "FAIL", counts.panels, counts.slots, counts.alerts])
	quit(0 if valid else 1)


func _count_components(node: Node, counts: Dictionary) -> void:
	if node.get_script() == CADPanelScript:
		counts.panels += 1
	elif node.get_script() == CADIconSlotScript:
		counts.slots += 1
	elif node.get_script() == CADAlertLabelScript:
		counts.alerts += 1
	for child in node.get_children():
		_count_components(child, counts)
