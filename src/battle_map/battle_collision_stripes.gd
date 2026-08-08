class_name BattleCollisionStripes
extends RefCounted

var phase := 0.0

func update(delta: float) -> void:
	phase = fmod(phase + delta * 92.0, 24.0)

func draw(canvas: CanvasItem, session: Node, rectangles: Array) -> void:
	for world_rect in rectangles:
		var rect := Rect2(session._world_to_screen(world_rect.position), world_rect.size * session.map_zoom).grow(-2.0)
		canvas.draw_rect(rect, Color(1.0, 0.9, 0.22, 0.68), false, 1.6)
		_draw_warning_edge(canvas, Vector2(rect.position.x, rect.position.y + 3.0), Vector2(rect.end.x, rect.position.y + 3.0), 1.0)
		_draw_warning_edge(canvas, Vector2(rect.end.x - 3.0, rect.position.y), Vector2(rect.end.x - 3.0, rect.end.y), 1.0)
		_draw_warning_edge(canvas, Vector2(rect.end.x, rect.end.y - 3.0), Vector2(rect.position.x, rect.end.y - 3.0), 1.0)
		_draw_warning_edge(canvas, Vector2(rect.position.x + 3.0, rect.end.y), Vector2(rect.position.x + 3.0, rect.position.y), 1.0)


func _draw_warning_edge(canvas: CanvasItem, from: Vector2, to: Vector2, direction: float) -> void:
	var vector := to - from
	var length := vector.length()
	if length < 6.0:
		return
	var forward := vector / length
	var side := Vector2(-forward.y, forward.x) * direction
	for distance in range(int(phase), int(length), 10):
		var start := from + forward * float(distance)
		var end := start + forward * 6.0 + side * 4.0
		canvas.draw_line(start, end, Color(1.0, 0.9, 0.22, 0.72), 1.5)
