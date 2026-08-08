class_name BSPBattleMapBuilder
extends RefCounted

const Loader = preload("res://src/tools/terrain_generator/heightmap_loader.gd")
const Analyzer = preload("res://src/tools/terrain_generator/terrain_analyzer.gd")
const Classifier = preload("res://src/tools/terrain_generator/terrain_classifier.gd")
const BSPBuilder = preload("res://src/tools/terrain_generator/bsp_builder.gd")
const Renderer = preload("res://src/tools/terrain_generator/terrain_renderer.gd")

const METRES_PER_PIXEL := 5.0


static func build(heightmap_path := "") -> Dictionary:
	var image: Image = Loader.make_demo(Vector2i(96, 96), 1847)
	if not heightmap_path.is_empty():
		var loaded: Dictionary = Loader.load_file(heightmap_path)
		if String(loaded.get("error", "")).is_empty():
			image = loaded.image
	var analysis := Analyzer.analyze(image)
	var rules := Classifier.default_rules()
	var preferences := ConfigFile.new()
	if preferences.load("user://terrain_generator_settings.cfg") == OK:
		var values: Dictionary = preferences.get_value("generator", "values", {})
		for key in rules:
			if values.has(key):
				rules[key] = values[key]
	var terrain := Classifier.classify(analysis, rules)
	var tree := BSPBuilder.new().build(analysis, terrain, {"max_depth": 12, "initial_cell_size": 8, "min_size": 2, "threshold": 0.10, "random_offset": 0.10, "preserve_aspect": true, "seed": int(rules.seed)})
	var leaves := Renderer.leaf_regions(tree)
	var merged := Renderer.merge_same_terrain_rectangles(leaves)
	# Reuse the editor's final BSP rendering path verbatim: flat monochrome
	# regions are rasterized from the same merged rectangles and data fields.
	var preview := Renderer.abstract_image(Vector2i(analysis.width, analysis.height), merged, "mono")
	return {"analysis": analysis, "terrain": terrain, "regions": merged, "leaf_regions": leaves, "preview_image": preview, "metres_per_pixel": METRES_PER_PIXEL}
