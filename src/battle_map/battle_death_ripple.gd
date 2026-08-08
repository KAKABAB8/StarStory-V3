class_name BattleDeathRipple
extends RefCounted

const RIPPLE_SPEED := 165.0
const MAX_RIPPLES := 4

var regions: Array = []
var ripples: Array = []
var map_origin := Vector2.ZERO
var map_size := Vector2.ONE
var metres_per_pixel := 1.0
var maximum_distance := 220.0


func configure(next_regions: Array, next_origin: Vector2, next_metres_per_pixel: float, next_map_size: Vector2, fade_distance := 220.0) -> void:
	regions = next_regions
	map_origin = next_origin
	metres_per_pixel = maxf(next_metres_per_pixel, 0.001)
	map_size = next_map_size
	maximum_distance = maxf(20.0, fade_distance)


func ship_destroyed(world_position: Vector2) -> void:
	var ripple_origin := (world_position - map_origin) / metres_per_pixel
	var maximum_radius := minf(map_size.length() * 0.78, maximum_distance)
	ripples.append({"origin": ripple_origin, "radius": 0.0, "maximum_radius": maximum_radius, "age": 0.0, "seed": randf() * 100.0})
	if ripples.size() > MAX_RIPPLES:
		ripples.pop_front()


func update(delta: float) -> void:
	for index in range(ripples.size() - 1, -1, -1):
		ripples[index].age = float(ripples[index].age) + delta
		ripples[index].radius = float(ripples[index].radius) + delta * RIPPLE_SPEED
		if float(ripples[index].radius) > float(ripples[index].maximum_radius):
			ripples.remove_at(index)


func draw(canvas: CanvasItem, session: Node) -> void:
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
			var world_rect := Rect2(map_origin + Vector2(values[0], values[1]) * metres_per_pixel, Vector2(values[2], values[3]) * metres_per_pixel)
			var screen_rect := Rect2(session._world_to_screen(world_rect.position), world_rect.size * session.map_zoom)
			canvas.draw_rect(screen_rect, Color(0.94, 1.0, 1.0, alpha * 0.16), true)
			canvas.draw_rect(screen_rect, Color(1.0, 1.0, 1.0, alpha), false, thickness)
