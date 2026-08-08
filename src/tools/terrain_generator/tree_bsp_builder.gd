class_name TreeBSPBuilder
extends RefCounted

var _analysis: Dictionary
var _ecology: Dictionary
var _settings: Dictionary
var blocks: Array = []

func build(analysis: Dictionary, ecology: Dictionary, settings: Dictionary, source_regions: Array = []) -> Array:
	_analysis = analysis
	_ecology = ecology
	_settings = settings
	blocks = []
	if not bool(ecology.get("enabled", false)):
		return blocks
	# Trees are an overlay BSP.  Each terrain leaf is its root, preserving the
	# visible correspondence between tree patches and the base map.
	if source_regions.is_empty():
		source_regions = [{"rect": [0, 0, analysis.width, analysis.height]}]
	for region in source_regions:
		var values: Array = region.rect
		_subdivide(Rect2i(int(values[0]), int(values[1]), int(values[2]), int(values[3])), 0)
	return blocks

func _subdivide(rect: Rect2i, level: int) -> void:
	var metrics := _measure(rect)
	var min_size: int = int(_settings.get("min_size", 6))
	if level >= int(_settings.get("extra_depth", 2)) or min(rect.size.x, rect.size.y) < min_size * 2 or metrics.variation <= float(_settings.get("threshold", 0.16)):
		if metrics.density >= float(_settings.get("density_threshold", 0.52)):
			var maximum_height: float = float(_settings.get("max_height", 0.35))
			blocks.append({"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y], "density": metrics.density, "height": lerpf(0.04, maximum_height, metrics.density), "ground_height": metrics.ground_height})
		return
	var vertical := rect.size.x >= rect.size.y
	var split := (rect.size.x if vertical else rect.size.y) / 2
	if vertical:
		_subdivide(Rect2i(rect.position, Vector2i(split, rect.size.y)), level + 1)
		_subdivide(Rect2i(rect.position + Vector2i(split, 0), Vector2i(rect.size.x - split, rect.size.y)), level + 1)
	else:
		_subdivide(Rect2i(rect.position, Vector2i(rect.size.x, split)), level + 1)
		_subdivide(Rect2i(rect.position + Vector2i(0, split), Vector2i(rect.size.x, rect.size.y - split)), level + 1)

func _measure(rect: Rect2i) -> Dictionary:
	var low := 1.0
	var high := 0.0
	var sum := 0.0
	var ground := 0.0
	var samples := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var i := y * int(_analysis.width) + x
			var density: float = _ecology.density[i]
			low = minf(low, density)
			high = maxf(high, density)
			sum += density
			ground += _analysis.height_field[i]
			samples += 1
	return {"density": sum / maxf(1.0, samples), "variation": high - low, "ground_height": ground / maxf(1.0, samples)}
