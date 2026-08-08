class_name TerrainAnalyzer
extends RefCounted


static func analyze(image: Image) -> Dictionary:
	var width := image.get_width()
	var height := image.get_height()
	var count := width * height
	var heights := PackedFloat32Array()
	var slopes := PackedFloat32Array()
	var curvatures := PackedFloat32Array()
	var local_deltas := PackedFloat32Array()
	heights.resize(count)
	slopes.resize(count)
	curvatures.resize(count)
	local_deltas.resize(count)
	for y in height:
		for x in width:
			heights[y * width + x] = image.get_pixel(x, y).r
	var max_slope := 0.0001
	var max_curve := 0.0001
	for y in height:
		for x in width:
			var i := y * width + x
			var left := _sample(heights, width, height, x - 1, y)
			var right := _sample(heights, width, height, x + 1, y)
			var up := _sample(heights, width, height, x, y - 1)
			var down := _sample(heights, width, height, x, y + 1)
			var slope := Vector2(right - left, down - up).length() * 0.5
			var curve := absf(left + right + up + down - heights[i] * 4.0)
			slopes[i] = slope
			curvatures[i] = curve
			max_slope = maxf(max_slope, slope)
			max_curve = maxf(max_curve, curve)
			var low := 1.0
			var high := 0.0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var nearby := _sample(heights, width, height, x + ox, y + oy)
					low = minf(low, nearby)
					high = maxf(high, nearby)
			local_deltas[i] = high - low
	for i in count:
		slopes[i] = clampf(slopes[i] / max_slope, 0.0, 1.0)
		curvatures[i] = clampf(curvatures[i] / max_curve, 0.0, 1.0)
	return {
		"width": width, "height": height,
		"height_field": heights, "slope": slopes,
		"curvature": curvatures, "local_delta": local_deltas,
	}


static func _sample(field: PackedFloat32Array, width: int, height: int, x: int, y: int) -> float:
	return field[clampi(y, 0, height - 1) * width + clampi(x, 0, width - 1)]
