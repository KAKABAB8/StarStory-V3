class_name CADIconSlot
extends Control

@export_enum("weapon", "npc", "ship", "skill") var category := "ship":
	set(value):
		category = value
		queue_redraw()
@export var code := "--":
	set(value):
		code = value
		queue_redraw()
@export var empty := true:
	set(value):
		empty = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(64, 64)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var accent := CADUITheme.accent_for(category)
	var rect := Rect2(Vector2.ONE * 2, size - Vector2.ONE * 4)
	draw_rect(rect, CADUITheme.VOID, true)
	draw_rect(rect, accent, false, 1.0)
	for offset in range(-int(size.y), int(size.x), 9):
		draw_line(Vector2(offset, size.y - 3), Vector2(offset + size.y, 3), CADUITheme.PANEL, 1.0)
	_draw_brackets(rect, accent)
	_draw_glyph(rect.get_center(), minf(size.x, size.y) * 0.23, accent)
	var font := get_theme_default_font()
	var caption := "%s / %s" % [category.to_upper(), code]
	draw_string(font, Vector2(7, size.y - 7), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 14, 8, accent)


func _draw_brackets(rect: Rect2, color: Color) -> void:
	var l := 9.0
	for p in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
		var sx := 1.0 if p.x < size.x * 0.5 else -1.0
		var sy := 1.0 if p.y < size.y * 0.5 else -1.0
		draw_line(p, p + Vector2(l * sx, 0), color, 2.0)
		draw_line(p, p + Vector2(0, l * sy), color, 2.0)


func _draw_glyph(center: Vector2, radius: float, color: Color) -> void:
	match category:
		"weapon":
			draw_line(center - Vector2(radius, 0), center + Vector2(radius, 0), color, 2.0)
			draw_polyline(PackedVector2Array([center + Vector2(radius * 0.25, -radius * 0.35), center + Vector2(radius, 0), center + Vector2(radius * 0.25, radius * 0.35)]), color, 2.0)
		"npc":
			draw_circle(center + Vector2(0, -radius * 0.35), radius * 0.33, color, false, 2.0)
			draw_arc(center + Vector2(0, radius * 0.75), radius * 0.82, PI * 1.12, PI * 1.88, 12, color, 2.0)
		"skill":
			var points := PackedVector2Array()
			for i in 8:
				var r := radius if i % 2 == 0 else radius * 0.45
				points.append(center + Vector2.from_angle(-PI * 0.5 + i * TAU / 8.0) * r)
			points.append(points[0])
			draw_polyline(points, color, 2.0)
		_:
			var ship := PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius * 0.7, radius), center, radius * Vector2(0, 0.55), center + Vector2(-radius * 0.7, radius), center + Vector2(0, -radius)])
			draw_polyline(ship, color, 2.0)
	if empty:
		draw_line(center - Vector2(radius, radius), center + Vector2(radius, radius), CADUITheme.GRID, 1.0)
