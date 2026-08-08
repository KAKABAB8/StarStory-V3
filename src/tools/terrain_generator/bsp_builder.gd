class_name TerrainBSPBuilder
extends RefCounted

var _analysis: Dictionary
var _terrain: PackedByteArray
var _settings: Dictionary
var _hydrology: Dictionary = {}
var _ecology: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func build(analysis: Dictionary, terrain: PackedByteArray, settings: Dictionary) -> Dictionary:
	_analysis = analysis
	_terrain = terrain
	_settings = settings
	_hydrology = settings.get("hydrology", {})
	_ecology = settings.get("ecology", {})
	_rng.seed = int(settings.seed)
	return _subdivide(Rect2i(0, 0, analysis.width, analysis.height), 0)


func _subdivide(rect: Rect2i, level: int) -> Dictionary:
	var metrics := _measure(rect)
	var node := {
		"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
		"level": level,
		"terrain_type": metrics.dominant,
		"terrain_name": TerrainTypes.name_of(metrics.dominant),
		"mean_height": snappedf(metrics.mean_height, 0.0001),
		"water": metrics.water_ratio > 0.2,
		"error": snappedf(metrics.error, 0.0001),
		"subdivision_stop_chance": 0.0,
		"random_subdivision_chance": 0.0,
		"max_flow": snappedf(metrics.max_flow, 0.0001),
		"mean_flow": snappedf(metrics.mean_flow, 0.0001),
		"mean_erosion": snappedf(metrics.mean_erosion, 0.0001),
		"river_core_ratio": snappedf(metrics.river_core_ratio, 0.0001),
		"tree_density": snappedf(metrics.tree_density, 0.0001),
		"water_level": float(_settings.get("water_level", 0.28)),
		"ecology_type": "forest" if metrics.tree_density > 0.35 else "none",
		"hydrology_target_cell": metrics.hydrology_target_cell,
		"children": [],
	}
	# A base grid is always established before adaptive error-driven subdivision.
	# This keeps large, visually flat regions from becoming one oversized leaf.
	var requires_hydrology_split: bool = metrics.river_ratio > 0.0 and max(rect.size.x, rect.size.y) > metrics.hydrology_target_cell
	var requires_base_split: bool = max(rect.size.x, rect.size.y) > int(_settings.initial_cell_size) or requires_hydrology_split
	if level >= int(_settings.max_depth):
		return node
	var needs_adaptive_split: bool = requires_base_split or metrics.error > float(_settings.threshold)
	if not requires_base_split and not needs_adaptive_split and bool(_settings.get("enable_random_subdivision", false)):
		var depth_ratio := float(level) / maxf(1.0, float(_settings.max_depth))
		var random_chance := clampf(float(_settings.get("random_subdivision_multiplier", 0.0)) * (1.0 - depth_ratio * 0.6), 0.0, 0.85)
		node.random_subdivision_chance = snappedf(random_chance, 0.0001)
		needs_adaptive_split = _rng.randf() < random_chance
	if not needs_adaptive_split:
		return node
	if not requires_base_split and bool(_settings.get("enable_probability_stop", false)):
		var depth_ratio := float(level) / maxf(1.0, float(_settings.max_depth))
		var stop_chance := clampf(pow(depth_ratio, 1.55) * float(_settings.get("stop_probability_multiplier", 1.0)), 0.0, 0.92)
		node.subdivision_stop_chance = snappedf(stop_chance, 0.0001)
		if _rng.randf() < stop_chance:
			return node
	var split_vertical := _choose_split_axis(rect)
	var length := rect.size.x if split_vertical else rect.size.y
	if length < int(_settings.min_size) * 2:
		return node
	var center := length / 2
	var offset_limit := int(length * float(_settings.random_offset))
	var split := clampi(center + _rng.randi_range(-offset_limit, offset_limit), int(_settings.min_size), length - int(_settings.min_size))
	var first: Rect2i
	var second: Rect2i
	if split_vertical:
		first = Rect2i(rect.position, Vector2i(split, rect.size.y))
		second = Rect2i(rect.position + Vector2i(split, 0), Vector2i(rect.size.x - split, rect.size.y))
	else:
		first = Rect2i(rect.position, Vector2i(rect.size.x, split))
		second = Rect2i(rect.position + Vector2i(0, split), Vector2i(rect.size.x, rect.size.y - split))
	node.children = [_subdivide(first, level + 1), _subdivide(second, level + 1)]
	return node


func _choose_split_axis(rect: Rect2i) -> bool:
	# true = vertical cut (left/right children), false = horizontal cut (top/bottom children).
	if bool(_settings.preserve_aspect):
		return rect.size.x >= rect.size.y
	var long_axis_chance := float(rect.size.x) / maxf(1.0, float(rect.size.x + rect.size.y))
	var requested_vertical := float(_settings.get("vertical_split_ratio", 0.5))
	var randomness := float(_settings.get("direction_randomness", 0.55))
	var vertical_chance := lerpf(long_axis_chance, requested_vertical, randomness)
	var split_vertical := _rng.randf() < vertical_chance
	var min_aspect := float(_settings.get("minimum_aspect_ratio", 0.22))
	if not _axis_preserves_aspect(rect, split_vertical, min_aspect) and _axis_preserves_aspect(rect, not split_vertical, min_aspect):
		split_vertical = not split_vertical
	return split_vertical


func _axis_preserves_aspect(rect: Rect2i, split_vertical: bool, minimum_aspect: float) -> bool:
	var child_width := float(rect.size.x) * (0.5 if split_vertical else 1.0)
	var child_height := float(rect.size.y) * (1.0 if split_vertical else 0.5)
	var ratio := minf(child_width, child_height) / maxf(1.0, maxf(child_width, child_height))
	return ratio >= minimum_aspect


func _measure(rect: Rect2i) -> Dictionary:
	var counts := PackedInt32Array([0, 0, 0, 0, 0])
	var min_height := 1.0
	var max_height := 0.0
	var sum_height := 0.0
	var max_flow := 0.0
	var min_flow := 1.0
	var sum_flow := 0.0
	var sum_erosion := 0.0
	var river_samples := 0
	var min_tree := 1.0
	var max_tree := 0.0
	var sum_tree := 0.0
	# River cores are only a few pixels wide.  Sample hydrology at pixel scale so
	# a corridor cannot disappear merely because a coarse BSP metric skipped it.
	var stride := 1 if bool(_hydrology.get("enabled", false)) else maxi(1, mini(rect.size.x, rect.size.y) / 24)
	var samples := 0
	for y in range(rect.position.y, rect.end.y, stride):
		for x in range(rect.position.x, rect.end.x, stride):
			var i := y * int(_analysis.width) + x
			var kind := int(_terrain[i])
			counts[kind] += 1
			var h: float = _analysis.height_field[i]
			var flow := float(_hydrology.flow[i]) if bool(_hydrology.get("enabled", false)) else 0.0
			max_flow = maxf(max_flow, flow)
			min_flow = minf(min_flow, flow)
			sum_flow += flow
			var erosion := float(_hydrology.erosion[i]) if bool(_hydrology.get("enabled", false)) else 0.0
			sum_erosion += erosion
			if bool(_hydrology.get("enabled", false)) and _hydrology.river[i] != 0:
				river_samples += 1
			var tree := float(_ecology.density[i]) if bool(_ecology.get("enabled", false)) else 0.0
			min_tree = minf(min_tree, tree)
			max_tree = maxf(max_tree, tree)
			sum_tree += tree
			min_height = minf(min_height, h)
			max_height = maxf(max_height, h)
			sum_height += h
			samples += 1
	var dominant := 0
	for kind in counts.size():
		if counts[kind] > counts[dominant]:
			dominant = kind
	var terrain_difference := 1.0 - float(counts[dominant]) / maxf(1.0, samples)
	var water_ratio := float(counts[TerrainTypes.Kind.RIVER] + counts[TerrainTypes.Kind.SHORE]) / maxf(1.0, samples)
	var water_difference := minf(water_ratio, 1.0 - water_ratio) * 2.0
	var river_ratio := float(river_samples) / maxf(1.0, samples)
	var hydro_error := 0.0
	var hydro_target := int(_settings.initial_cell_size)
	if bool(_hydrology.get("enabled", false)):
		hydro_error = river_ratio * (max_flow * 0.65 + (max_flow - min_flow) * 0.35) * float(_settings.get("hydrology_subdivision_strength", 1.0))
		hydro_target = roundi(lerpf(float(_settings.initial_cell_size), float(_settings.get("main_river_min_region", 3)), pow(max_flow * river_ratio, 0.65)))
	var tree_density := sum_tree / maxf(1.0, samples)
	var ecology_error := (max_tree - min_tree) * float(_settings.get("vegetation_subdivision_strength", 0.65))
	var error := terrain_difference * 0.52 + (max_height - min_height) * 0.34 + water_difference * 0.14 + hydro_error + ecology_error
	return {"dominant": dominant, "mean_height": sum_height / maxf(1.0, samples), "water_ratio": water_ratio, "river_ratio": river_ratio, "river_core_ratio": river_ratio, "max_flow": max_flow, "mean_flow": sum_flow / maxf(1.0, samples), "mean_erosion": sum_erosion / maxf(1.0, samples), "tree_density": tree_density, "hydrology_target_cell": hydro_target, "error": error}
