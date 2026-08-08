extends SceneTree

const HeightmapLoader = preload("res://src/tools/terrain_generator/heightmap_loader.gd")
const Analyzer = preload("res://src/tools/terrain_generator/terrain_analyzer.gd")
const Hydrology = preload("res://src/tools/terrain_generator/terrain_hydrology.gd")


func _init() -> void:
	var analysis := Analyzer.analyze(HeightmapLoader.make_demo(Vector2i(96, 80), 42))
	var result := Hydrology.simulate(analysis, {"enabled": true, "flow_threshold": 0.38, "shore_radius": 2, "water_level": 0.28})
	var rivers := 0
	for cell in result.river:
		rivers += 1 if cell != 0 else 0
	var valid: bool = result.enabled and result.flow.size() == 7680 and result.shore.size() == 7680 and result.max_accumulation >= 1.0 and rivers > 0
	print("Terrain hydrology smoke: %s (%d river cells)" % ["PASS" if valid else "FAIL", rivers])
	quit(0 if valid else 1)
