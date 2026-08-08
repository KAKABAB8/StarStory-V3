extends SceneTree

const HeightmapLoader = preload("res://src/tools/terrain_generator/heightmap_loader.gd")
const Analyzer = preload("res://src/tools/terrain_generator/terrain_analyzer.gd")
const Classifier = preload("res://src/tools/terrain_generator/terrain_classifier.gd")
const Hydrology = preload("res://src/tools/terrain_generator/terrain_hydrology.gd")
const Ecology = preload("res://src/tools/terrain_generator/terrain_ecology.gd")


func _init() -> void:
	var analysis := Analyzer.analyze(HeightmapLoader.make_demo(Vector2i(80, 80), 79))
	var rules := Classifier.default_rules()
	var hydro := Hydrology.simulate(analysis, {"enabled": true, "flow_threshold": 0.42, "shore_radius": 2, "water_level": rules.water_level})
	var terrain := Classifier.classify(analysis, rules, hydro)
	var ecology := Ecology.generate(analysis, terrain, hydro, {"enabled": true, "seed": 79, "density_threshold": 0.48, "spacing": 5, "max_tree_height": 4.0, "growth_passes": 5})
	var coverage := 0
	for value in ecology.density:
		coverage += 1 if value > 0.25 else 0
	var valid: bool = ecology.enabled and ecology.density.size() == 6400 and coverage > 0
	print("Terrain ecology smoke: %s (%d forest cells)" % ["PASS" if valid else "FAIL", coverage])
	quit(0 if valid else 1)
