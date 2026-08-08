class_name BattleBSPMap
extends Node2D

const Builder = preload("res://src/battle_map/bsp_battle_map_builder.gd")
const DeathRipple = preload("res://src/battle_map/battle_death_ripple.gd")
const Stripes = preload("res://src/battle_map/battle_collision_stripes.gd")
const RGBEffects = preload("res://src/battle_map/battle_map_rgb_effects.gd")
const TerrainTypes = preload("res://src/tools/terrain_generator/terrain_types.gd")

var data: Dictionary = {}
var origin := Vector2.ZERO
var death_ripple: BattleDeathRipple = DeathRipple.new()
var collision_stripes: BattleCollisionStripes = Stripes.new()
var rgb_effects: BattleMapRGBEffects = RGBEffects.new()
var collision_rects: Array = []


func bind(session: Node) -> void:
	var state := get_node_or_null("/root/BattlePreparationState")
	data = Builder.build(String(state.heightmap_path) if state != null else "")
	var preferences := ConfigFile.new()
	var generator_values: Dictionary = {}
	if preferences.load("user://terrain_generator_settings.cfg") == OK:
		generator_values = preferences.get_value("generator", "values", {})
		rgb_effects.configure(generator_values)
	var analysis: Dictionary = data.analysis
	origin = session.camera_center - Vector2(float(analysis.width), float(analysis.height)) * float(data.metres_per_pixel) * 0.5
	death_ripple.configure(data.get("regions", []), origin, float(data.metres_per_pixel), Vector2(float(analysis.width), float(analysis.height)), float(generator_values.get("ripple_fade_distance", 220.0)))
	_build_collision_boxes(session)
	session.terrain_obstacles = _simulation_obstacles()
	session.ship_destroyed.connect(death_ripple.ship_destroyed)


func _process(delta: float) -> void:
	death_ripple.update(delta)
	collision_stripes.update(delta)
	rgb_effects.update(delta, data.get("regions", []))


func draw_to_view(canvas: CanvasItem, session: Node) -> void:
	if data.is_empty():
		return
	for region in data.regions:
		var values: Array = region.rect
		var rect := Rect2(origin + Vector2(values[0], values[1]) * float(data.metres_per_pixel), Vector2(values[2], values[3]) * float(data.metres_per_pixel))
		var screen_rect := Rect2(session._world_to_screen(rect.position), rect.size * session.map_zoom)
		var sample_x := clampi(int(values[0]) + int(values[2]) / 2, 0, data.preview_image.get_width() - 1)
		var sample_y := clampi(int(values[1]) + int(values[3]) / 2, 0, data.preview_image.get_height() - 1)
		canvas.draw_rect(screen_rect, data.preview_image.get_pixel(sample_x, sample_y))
		canvas.draw_rect(screen_rect, Color(0.98, 0.98, 0.98, 0.32), false, 0.75)
	collision_stripes.draw(canvas, session, _collision_rects())
	rgb_effects.draw(canvas, session, origin, float(data.metres_per_pixel))
	death_ripple.draw(canvas, session)


func _build_collision_boxes(session: Node) -> void:
	for child in get_children():
		child.queue_free()
	collision_rects = _merged_mountain_rects()
	for world_rect in collision_rects:
		var body := StaticBody2D.new()
		var polygon := CollisionPolygon2D.new()
		polygon.polygon = PackedVector2Array([world_rect.position, Vector2(world_rect.end.x, world_rect.position.y), world_rect.end, Vector2(world_rect.position.x, world_rect.end.y)])
		body.add_child(polygon)
		add_child(body)


func _simulation_obstacles() -> Array:
	var obstacles: Array = []
	for world_rect in collision_rects:
		obstacles.append({"name": "Mountain BSP", "rect": world_rect, "color": Color("555555")})
	return obstacles


func _collision_rects() -> Array:
	return collision_rects


func _merged_mountain_rects() -> Array:
	var groups: Array = []
	for region in data.regions:
		if int(region.terrain_type) != TerrainTypes.Kind.ROCK or float(region.mean_height) < 0.62:
			continue
		var values: Array = region.rect
		var rect := Rect2(origin + Vector2(values[0], values[1]) * float(data.metres_per_pixel), Vector2(values[2], values[3]) * float(data.metres_per_pixel))
		if rect.size.x * rect.size.y < 100.0:
			continue
		var joined := false
		for index in groups.size():
			var candidate: Rect2 = groups[index]
			if candidate.grow(1.0).intersects(rect.grow(1.0)):
				groups[index] = candidate.merge(rect)
				joined = true
				break
		if not joined:
			groups.append(rect)
	return groups
