class_name TerrainEcology
extends RefCounted

static func generate(analysis: Dictionary, terrain: PackedByteArray, hydrology: Dictionary, settings: Dictionary) -> Dictionary:
	if not bool(settings.get("enabled", false)):
		return {"enabled": false}
	var width: int = analysis.width
	var height: int = analysis.height
	var density := PackedFloat32Array()
	density.resize(width * height)
	var noise := FastNoiseLite.new()
	noise.seed = int(settings.get("seed", 1847)) + 701
	noise.frequency = float(settings.get("noise_frequency", 0.035))
	var habitat := PackedFloat32Array()
	habitat.resize(width * height)
	for y in height:
		for x in width:
			var i := y * width + x
			var h: float = analysis.height_field[i]
			var slope: float = analysis.slope[i]
			var wetness := 0.35 + (1.0 - clampf(float(hydrology.flow[i]), 0.0, 1.0)) * 0.65 if bool(hydrology.get("enabled", false)) else 0.68
			var suitability := clampf((1.0 - slope * 0.72) * wetness * (1.0 - absf(h - 0.52) * 1.15), 0.0, 1.0)
			if terrain[i] == TerrainTypes.Kind.ROCK or terrain[i] == TerrainTypes.Kind.RIVER:
				suitability = 0.0
			habitat[i] = suitability
			density[i] = clampf(suitability * (0.55 + noise.get_noise_2d(x, y) * 0.45), 0.0, 1.0)
	# Diffusive growth turns seeds into contiguous forest patches rather than isolated points.
	for pass_index in int(settings.get("growth_passes", 5)):
		var next := density.duplicate()
		for y in range(1, height - 1):
			for x in range(1, width - 1):
				var i := y * width + x
				var neighbors := density[i - 1] + density[i + 1] + density[i - width] + density[i + width]
				next[i] = 0.0 if habitat[i] < 0.05 else clampf((density[i] * 0.42 + neighbors * 0.145) * lerpf(0.78, 1.16, habitat[i]), 0.0, 1.0)
		density = next
	return {"enabled": true, "density": density}
