class_name CADPanel
extends PanelContainer

enum Hatch { NONE, GRID, DIAGONAL, DOTS, CROSS }

@export var hatch := Hatch.NONE:
	set(value):
		hatch = value
		queue_redraw()
@export var hatch_color := CADUITheme.GRID:
	set(value):
		hatch_color = value
		queue_redraw()
@export_range(4.0, 32.0, 1.0) var hatch_spacing := 12.0:
	set(value):
		hatch_spacing = value
		queue_redraw()
@export var corner_marks := true
@export var index_code := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	queue_redraw()


func _draw() -> void:
	if hatch != Hatch.NONE:
		_draw_hatch()
	if corner_marks:
		_draw_corner_marks()
	if not index_code.is_empty():
		_draw_index_code()


func _draw_hatch() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	match hatch:
		Hatch.GRID, Hatch.CROSS:
			var x := 0.0
			while x <= size.x:
				draw_line(Vector2(x, 0), Vector2(x, size.y), hatch_color, 1.0)
				x += hatch_spacing
			var y := 0.0
			while y <= size.y:
				draw_line(Vector2(0, y), Vector2(size.x, y), hatch_color, 1.0)
				y += hatch_spacing
			if hatch == Hatch.CROSS:
				_draw_diagonals(bounds)
		Hatch.DIAGONAL:
			_draw_diagonals(bounds)
		Hatch.DOTS:
			var y := hatch_spacing * 0.5
			while y < size.y:
				var x := hatch_spacing * 0.5
				while x < size.x:
					draw_circle(Vector2(x, y), 1.0, hatch_color)
					x += hatch_spacing
				y += hatch_spacing


func _draw_diagonals(_bounds: Rect2) -> void:
	var offset := -size.y
	while offset < size.x:
		draw_line(Vector2(offset, size.y), Vector2(offset + size.y, 0), hatch_color, 1.0)
		offset += hatch_spacing


func _draw_corner_marks() -> void:
	var color := hatch_color
	var length := minf(13.0, minf(size.x, size.y) * 0.2)
	var inset := 3.0
	for corner in [Vector2(inset, inset), Vector2(size.x - inset, inset), Vector2(inset, size.y - inset), Vector2(size.x - inset, size.y - inset)]:
		var sx := 1.0 if corner.x < size.x * 0.5 else -1.0
		var sy := 1.0 if corner.y < size.y * 0.5 else -1.0
		draw_line(corner, corner + Vector2(length * sx, 0), color, 1.0)
		draw_line(corner, corner + Vector2(0, length * sy), color, 1.0)


func _draw_index_code() -> void:
	var font := get_theme_default_font()
	var font_size := 9
	var label_size := font.get_string_size(index_code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var plate := Rect2(Vector2(size.x - label_size.x - 13, 0), Vector2(label_size.x + 13, 16))
	draw_rect(plate, CADUITheme.GRID)
	draw_string(font, plate.position + Vector2(5, 11), index_code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, CADUITheme.INK)
