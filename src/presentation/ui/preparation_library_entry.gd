class_name PreparationLibraryEntry
extends Button

var payload: Dictionary = {}


func _get_drag_data(_at_position: Vector2) -> Variant:
	var preview := Label.new()
	preview.text = text
	preview.add_theme_font_size_override("font_size", 11)
	preview.add_theme_color_override("font_color", CADUITheme.WHITE)
	set_drag_preview(preview)
	return payload
