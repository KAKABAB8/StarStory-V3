class_name CADAlertLabel
extends Label

@export var blink_enabled := true
@export_range(0.15, 2.0, 0.05) var interval := 0.55
var elapsed := 0.0


func _ready() -> void:
	text = "▲ ALERT / STANDBY"
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	custom_minimum_size = Vector2(132, 27)
	add_theme_color_override("font_color", CADUITheme.RED)
	add_theme_stylebox_override("normal", CADUITheme.panel_style(CADUITheme.VOID, CADUITheme.RED, 1))


func _process(delta: float) -> void:
	if not blink_enabled:
		add_theme_color_override("font_color", CADUITheme.RED)
		return
	elapsed = fmod(elapsed + delta, interval * 2.0)
	add_theme_color_override("font_color", CADUITheme.RED if elapsed < interval else CADUITheme.GRID)
