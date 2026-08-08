class_name TerrainRippleOverlay
extends Control

var regions: Array = []
var ripples: Array = []
var map_offset := Vector2.ZERO
var map_scale := 1.0
var map_size := Vector2i.ONE
var maximum_distance := 220.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(next_regions: Array, next_offset: Vector2, next_scale: float, next_map_size: Vector2i) -> void:
	regions = next_regions
	map_offset = next_offset
	map_scale = next_scale
	map_size = next_map_size
	queue_redraw()


func start_ripple(origin: Vector2) -> void:
	var maximum_radius := minf(Vector2(map_size).length() * 0.78, maximum_distance)
	ripples.append({"origin": origin, "radius": 0.0, "maximum_radius": maximum_radius, "age": 0.0, "seed": randf() * 100.0})
	if ripples.size() > 4:
		ripples.pop_front()
	queue_redraw()


func _process(delta: float) -> void:
	for index in range(ripples.size() - 1, -1, -1):
		ripples[index].age = float(ripples[index].age) + delta
		ripples[index].radius = float(ripples[index].radius) + delta * 165.0
		if float(ripples[index].radius) > float(ripples[index].maximum_radius):
			ripples.remove_at(index)
	if not ripples.is_empty():
		queue_redraw()


func _draw() -> void:
	for ripple in ripples:
		var radius: float = float(ripple.radius)
		var maximum_radius: float = float(ripple.maximum_radius)
		var progress := clampf(radius / maximum_radius, 0.0, 1.0)
		var thickness := lerpf(4.2, 0.75, progress)
		var band := lerpf(18.0, 5.0, progress)
		var flash_rate := lerpf(58.0, 26.0, pow(progress, 0.55))
		for region in regions:
			var values: Array = region.rect
			var center := Vector2(float(values[0]) + float(values[2]) * 0.5, float(values[1]) + float(values[3]) * 0.5)
			var distance := center.distance_to(Vector2(ripple.origin))
			if absf(distance - radius) > band + maxf(float(values[2]), float(values[3])) * 0.5:
				continue
			var proximity := 1.0 - clampf(absf(distance - radius) / band, 0.0, 1.0)
			var flicker := 0.45 + 0.55 * sin(float(ripple.age) * flash_rate + float(ripple.seed) + center.x * 0.13 + center.y * 0.09)
			var alpha := proximity * flicker * pow(1.0 - progress, 0.48) * 0.92
			var rect := Rect2(map_offset + Vector2(values[0], values[1]) * map_scale, Vector2(values[2], values[3]) * map_scale)
			draw_rect(rect, Color(0.94, 1.0, 1.0, alpha * 0.16), true)
			draw_rect(rect, Color(1.0, 1.0, 1.0, alpha), false, thickness)
