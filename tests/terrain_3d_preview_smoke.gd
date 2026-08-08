extends SceneTree

const Preview3D = preload("res://src/tools/terrain_generator/terrain_3d_preview.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var preview := Preview3D.new()
	preview.size = Vector2(640, 480)
	root.add_child(preview)
	await process_frame
	preview.set_map(Vector2i(16, 16), [
		{"rect": [0, 0, 8, 8], "terrain_type": TerrainTypes.Kind.GROUND, "mean_height": 0.7},
		{"rect": [8, 0, 8, 8], "terrain_type": TerrainTypes.Kind.ROCK, "mean_height": 0.9},
	], "cyber", [])
	await process_frame
	preview.set_lighting(true)
	var upward_normals := 0
	if preview._mesh_instance.mesh != null:
		var arrays: Array = preview._mesh_instance.mesh.surface_get_arrays(0)
		for normal in arrays[Mesh.ARRAY_NORMAL]:
			if normal.dot(Vector3.UP) > 0.99:
				upward_normals += 1
	var valid: bool = preview._mesh_instance.mesh != null and preview._mesh_instance.mesh.get_surface_count() == 1 and upward_normals >= 12
	valid = valid and preview._light.shadow_enabled and preview._material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL
	print("Terrain 3D preview smoke: %s" % ("PASS" if valid else "FAIL"))
	quit(0 if valid else 1)
