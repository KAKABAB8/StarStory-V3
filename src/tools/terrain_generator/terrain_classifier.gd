class_name TerrainClassifier
extends RefCounted


static func default_rules() -> Dictionary:
	return {
		"water_level": 0.28,
		"shore_width": 0.055,
		"sand_max_height": 0.43,
		"rock_min_height": 0.68,
		"rock_min_slope": 0.46,
		"gravel_min_delta": 0.10,
		"random_strength": 0.025,
		"smooth_passes": 1,
		"seed": 1847,
	}


static func classify(analysis: Dictionary, rules: Dictionary, hydrology: Dictionary = {}) -> PackedByteArray:
	var width: int = analysis.width
	var height: int = analysis.height
	var count := width * height
	var result := PackedByteArray()
	result.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rules.seed)
	for i in count:
		var h: float = analysis.height_field[i] + rng.randf_range(-rules.random_strength, rules.random_strength)
		var slope: float = analysis.slope[i]
		var delta: float = analysis.local_delta[i]
		var hydro_river: bool = bool(hydrology.get("enabled", false)) and hydrology.river[i] != 0
		var hydro_shore: bool = bool(hydrology.get("enabled", false)) and hydrology.shore[i] != 0
		if hydro_river or h <= rules.water_level:
			result[i] = TerrainTypes.Kind.RIVER
		elif hydro_shore or h <= rules.water_level + rules.shore_width:
			result[i] = TerrainTypes.Kind.SHORE
		elif h >= rules.rock_min_height or slope >= rules.rock_min_slope:
			result[i] = TerrainTypes.Kind.ROCK
		elif h <= rules.sand_max_height or delta >= rules.gravel_min_delta:
			result[i] = TerrainTypes.Kind.SAND
		else:
			result[i] = TerrainTypes.Kind.GROUND
	for pass_index in int(rules.smooth_passes):
		result = _smooth(result, width, height)
	return result


static func _smooth(source: PackedByteArray, width: int, height: int) -> PackedByteArray:
	var output := source.duplicate()
	for y in range(1, height - 1):
		for x in range(1, width - 1):
			if source[y * width + x] == TerrainTypes.Kind.RIVER:
				continue # Hydrology channels must survive categorical boundary smoothing.
			var counts := PackedInt32Array([0, 0, 0, 0, 0])
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					counts[source[(y + oy) * width + x + ox]] += 1
			var best := int(source[y * width + x])
			for kind in counts.size():
				if counts[kind] > counts[best]:
					best = kind
			output[y * width + x] = best
	return output
