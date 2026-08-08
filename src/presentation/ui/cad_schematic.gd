class_name CADSchematic
extends Control

var nodes := [
	{"p": Vector2(0.17, 0.22), "s": Vector2(76, 38), "id": "A1", "c": CADUITheme.BLUE},
	{"p": Vector2(0.39, 0.16), "s": Vector2(94, 50), "id": "B4", "c": CADUITheme.GREEN},
	{"p": Vector2(0.66, 0.24), "s": Vector2(82, 42), "id": "C7", "c": CADUITheme.ORANGE},
	{"p": Vector2(0.31, 0.52), "s": Vector2(118, 62), "id": "D2", "c": CADUITheme.CYAN},
	{"p": Vector2(0.68, 0.57), "s": Vector2(106, 58), "id": "E9", "c": CADUITheme.MAGENTA},
	{"p": Vector2(0.49, 0.79), "s": Vector2(132, 48), "id": "F3", "c": CADUITheme.YELLOW},
]
var links := [[0, 1], [1, 2], [0, 3], [1, 3], [2, 4], [3, 4], [3, 5], [4, 5]]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(360, 300)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	_draw_grid()
	for link in links:
		var a: Dictionary = nodes[link[0]]
		var b: Dictionary = nodes[link[1]]
		var start := Vector2(size.x * a.p.x, size.y * a.p.y)
		var finish := Vector2(size.x * b.p.x, size.y * b.p.y)
		_draw_orthogonal_link(start, finish, CADUITheme.MUTED)
	for node_data in nodes:
		_draw_node(node_data)
	_draw_crosshair(size * Vector2(0.50, 0.47))


func _draw_grid() -> void:
	for x in range(0, int(size.x) + 1, 24):
		draw_line(Vector2(x, 0), Vector2(x, size.y), CADUITheme.GRID, 1.0)
	for y in range(0, int(size.y) + 1, 24):
		draw_line(Vector2(0, y), Vector2(size.x, y), CADUITheme.GRID, 1.0)


func _draw_orthogonal_link(start: Vector2, finish: Vector2, color: Color) -> void:
	var middle_x := (start.x + finish.x) * 0.5
	var points := PackedVector2Array([start, Vector2(middle_x, start.y), Vector2(middle_x, finish.y), finish])
	draw_polyline(points, color, 1.0)
	for point in [start, finish]:
		draw_circle(point, 3.0, CADUITheme.VOID)
		draw_circle(point, 3.0, color, false, 1.0)


func _draw_node(data: Dictionary) -> void:
	var center := Vector2(size.x * data.p.x, size.y * data.p.y)
	var rect := Rect2(center - data.s * 0.5, data.s)
	var accent: Color = data.c
	draw_rect(rect, CADUITheme.PANEL_2, true)
	draw_rect(rect, accent, false, 1.0)
	for offset in range(-int(rect.size.y), int(rect.size.x), 10):
		var from := rect.position + Vector2(offset, rect.size.y)
		var to := rect.position + Vector2(offset + rect.size.y, 0)
		draw_line(from, to, CADUITheme.PANEL, 1.0)
	var font := get_theme_default_font()
	draw_string(font, rect.position + Vector2(7, 14), String(data.id), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, accent)
	draw_string(font, rect.position + Vector2(7, rect.size.y - 7), "LINK/READY", HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 14, 8, CADUITheme.INK)


func _draw_crosshair(center: Vector2) -> void:
	draw_arc(center, 30, 0, TAU, 48, CADUITheme.CYAN, 1.0)
	draw_line(center - Vector2(44, 0), center + Vector2(44, 0), CADUITheme.CYAN, 1.0)
	draw_line(center - Vector2(0, 44), center + Vector2(0, 44), CADUITheme.CYAN, 1.0)
