extends SceneTree

const HeightmapLoader = preload("res://src/tools/terrain_generator/heightmap_loader.gd")
const Analyzer = preload("res://src/tools/terrain_generator/terrain_analyzer.gd")
const Classifier = preload("res://src/tools/terrain_generator/terrain_classifier.gd")
const BSPBuilder = preload("res://src/tools/terrain_generator/bsp_builder.gd")
const Renderer = preload("res://src/tools/terrain_generator/terrain_renderer.gd")


func _init() -> void:
	var image := HeightmapLoader.make_demo(Vector2i(96, 80), 42)
	var analysis := Analyzer.analyze(image)
	var terrain := Classifier.classify(analysis, Classifier.default_rules())
	var tree := BSPBuilder.new().build(analysis, terrain, {
		"max_depth": 12, "initial_cell_size": 8, "min_size": 2, "threshold": 0.12,
		"random_offset": 0.1, "preserve_aspect": true, "seed": 42,
	})
	var leaves := Renderer.leaf_regions(tree)
	var merged := Renderer.merge_same_terrain_rectangles(leaves)
	var seen := PackedByteArray([0, 0, 0, 0, 0])
	for kind in terrain:
		seen[kind] = 1
	var valid: bool = analysis.width == 96 and analysis.height == 80 and terrain.size() == 7680
	valid = valid and not tree.is_empty() and tree.has("children") and seen.count(1) >= 4
	valid = valid and merged.size() <= leaves.size()
	print("Terrain generator smoke: %s" % ("PASS" if valid else "FAIL"))
	quit(0 if valid else 1)
