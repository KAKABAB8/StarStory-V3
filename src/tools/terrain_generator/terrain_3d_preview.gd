class_name Terrain3DPreview
extends SubViewportContainer

var _viewport: SubViewport
var _camera: Camera3D
var _mesh_instance: MeshInstance3D
var _glitch_instance: MeshInstance3D
var _ripple_instance: MeshInstance3D
var _light: DirectionalLight3D
var _material: StandardMaterial3D
var _lighting_enabled := false
var _yaw := -0.72
var _pitch := -0.48
var _dragging := false
var _regions: Array = []
var _resolved_colours: Array = []
var _map_size := Vector2i.ONE
var _map_scale := 1.0
var _glitch_enabled := false
var _ripple_enabled := false
var _glitch_time := 0.0
var _glitch_events: Array = []
var _ripples: Array = []
var _effect_rng := RandomNumberGenerator.new()
var _ripple_distance_cap := 220.0
var _glitch_frequency := 10.0
var _glitch_batch_size := 10
var _glitch_duration := 0.65
var _glitch_duration_randomness := 0.45


func _ready() -> void:
	stretch = false
	_viewport = SubViewport.new()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.handle_input_locally = true
	add_child(_viewport)
	var environment := WorldEnvironment.new()
	var environment_data := Environment.new()
	environment_data.background_mode = Environment.BG_COLOR
	environment_data.background_color = Color("1a1a1a")
	environment_data.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment_data.ambient_light_color = Color("e7f4f2")
	environment_data.ambient_light_energy = 0.72
	environment.environment = environment_data
	_viewport.add_child(environment)
	_camera = Camera3D.new()
	_camera.position = Vector3(0.0, 14.0, 25.0)
	_camera.fov = 58.0
	_viewport.add_child(_camera)
	_mesh_instance = MeshInstance3D.new()
	_viewport.add_child(_mesh_instance)
	_glitch_instance = MeshInstance3D.new()
	_viewport.add_child(_glitch_instance)
	_ripple_instance = MeshInstance3D.new()
	_viewport.add_child(_ripple_instance)
	_light = DirectionalLight3D.new()
	_light.rotation_degrees = Vector3(-52, -28, 0)
	_light.light_energy = 1.25
	_light.shadow_enabled = true
	_light.visible = _lighting_enabled
	_viewport.add_child(_light)
	resized.connect(_resize_viewport)
	_resize_viewport()
	_update_camera_rotation()


func set_map(map_size: Vector2i, regions: Array, palette: String, custom_colours: Array, offset_mode: Variant = "none", offset_strength := 1.0, trees: Array = [], river_colours: Array = [], erosion_depth := 0.24, tree_colours: Array = [], resolved_colours: Array = []) -> void:
	if not is_node_ready():
		return
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var scale: float = 22.0 / maxf(map_size.x, map_size.y)
	_map_size = map_size
	_map_scale = scale
	_regions = regions.duplicate(true)
	_resolved_colours = resolved_colours.duplicate(true)
	var max_area := 1.0
	for region_index in regions.size():
		var region: Dictionary = regions[region_index]
		var max_rect: Array = region.rect
		max_area = maxf(max_area, max_rect[2] * max_rect[3])
	for region_index in regions.size():
		var region: Dictionary = regions[region_index]
		var values: Array = region.rect
		var width: float = values[2] * scale
		var depth: float = values[3] * scale
		# Erosion is deliberately subtle: its 0..1 field removes at most a few
		# tenths of a 3D unit instead of carving deep canals through the terrain.
		var is_water: bool = int(region.terrain_type) == TerrainTypes.Kind.RIVER or float(region.get("river_core_ratio", 0.0)) > 0.0
		var height: float = maxf(0.08, float(region.get("water_level", 0.28)) * 5.4) if is_water else maxf(0.08, float(region.mean_height) * 5.4 - float(region.get("mean_erosion", 0.0)) * erosion_depth)
		var center: Vector3 = Vector3((values[0] + values[2] * 0.5 - map_size.x * 0.5) * scale, height * 0.5, (values[1] + values[3] * 0.5 - map_size.y * 0.5) * scale)
		var colour: Color = resolved_colours[region_index] if region_index < resolved_colours.size() else TerrainRenderer.region_colour(region, palette, custom_colours, offset_mode, offset_strength, max_area)
		if river_colours.size() >= 2:
			if float(region.get("river_core_ratio", 0.0)) > 0.0:
				colour = river_colours[0]
			elif int(region.terrain_type) == TerrainTypes.Kind.SHORE:
				colour = river_colours[1]
		_append_box(vertices, normals, colours, center, Vector3(width, height, depth), colour)
	for tree in trees:
		var rect: Array = tree.rect
		var tree_height := float(tree.height)
		var ground := float(tree.ground_height) * 5.4
		var center := Vector3((rect[0] + rect[2] * 0.5 - map_size.x * 0.5) * scale, ground + tree_height * 0.5, (rect[1] + rect[3] * 0.5 - map_size.y * 0.5) * scale)
		var tree_dark: Color = tree_colours[0] if tree_colours.size() >= 2 else Color("245f3d")
		var tree_light: Color = tree_colours[1] if tree_colours.size() >= 2 else Color("9ae681")
		var tree_colour := tree_dark.lerp(tree_light, clampf(float(tree.get("density", 0.5)), 0.0, 1.0))
		_append_box(vertices, normals, colours, center, Vector3(rect[2] * scale, tree_height, rect[3] * scale), tree_colour)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if _lighting_enabled else BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.roughness = 0.78
	mesh.surface_set_material(0, _material)
	_mesh_instance.mesh = mesh
	_rebuild_effect_meshes()


func set_lighting(enabled: bool) -> void:
	_lighting_enabled = enabled
	if _light != null:
		_light.visible = enabled
	if _material != null:
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if enabled else BaseMaterial3D.SHADING_MODE_UNSHADED


func set_light_intensity(value: float) -> void:
	if _light != null:
		_light.light_energy = clampf(value, 0.0, 3.0)


func set_effect_options(glitch_enabled: bool, ripple_enabled: bool, glitch_frequency := 10.0, glitch_batch_size := 10, glitch_duration := 0.65, glitch_duration_randomness := 0.45, ripple_distance_cap := 220.0) -> void:
	_glitch_enabled = glitch_enabled
	_ripple_enabled = ripple_enabled
	_glitch_frequency = clampf(glitch_frequency, 0.0, 30.0)
	_glitch_batch_size = clampi(glitch_batch_size, 1, 120)
	_glitch_duration = clampf(glitch_duration, 0.10, 10.0)
	_glitch_duration_randomness = clampf(glitch_duration_randomness, 0.0, 1.0)
	_ripple_distance_cap = maxf(20.0, ripple_distance_cap)
	if not glitch_enabled:
		_glitch_events.clear()
	if not ripple_enabled:
		_ripples.clear()
	_rebuild_effect_meshes()


func _region_top(region: Dictionary) -> float:
	var is_water: bool = int(region.terrain_type) == TerrainTypes.Kind.RIVER or float(region.get("river_core_ratio", 0.0)) > 0.0
	return maxf(0.08, float(region.get("water_level", 0.28)) * 5.4) if is_water else maxf(0.08, float(region.mean_height) * 5.4 - float(region.get("mean_erosion", 0.0)) * 0.24)


func _rebuild_effect_meshes() -> void:
	if _glitch_instance == null or _ripple_instance == null:
		return
	var glitch_vertices := PackedVector3Array()
	var glitch_normals := PackedVector3Array()
	var glitch_colours := PackedColorArray()
	for event in _glitch_events:
		var region: Dictionary = event.region
		var values: Array = region.rect
		var fade: float = clampf(float(event.life) / float(event.duration), 0.0, 1.0)
		var travel := 1.0 - fade
		var base_colour: Color = _resolved_colours[int(event.region_index)] if int(event.region_index) < _resolved_colours.size() else Color.WHITE
		var block_height := _region_top(region)
		var dims := Vector3(float(values[2]) * _map_scale, block_height, float(values[3]) * _map_scale)
		var base_center := Vector3((float(values[0]) + float(values[2]) * 0.5 - float(_map_size.x) * 0.5) * _map_scale, block_height * 0.5, (float(values[1]) + float(values[3]) * 0.5 - float(_map_size.y) * 0.5) * _map_scale)
		for channel in event.channels:
			var channel_colour: Color = Color(base_colour.r, 0.0, 0.0, 0.30 * fade) if int(channel) == 0 else Color(0.0, base_colour.g, 0.0, 0.26 * fade) if int(channel) == 1 else Color(0.0, 0.0, base_colour.b, 0.30 * fade)
			var sign := 1.0 if int(channel) != 1 else -1.0
			_append_box(glitch_vertices, glitch_normals, glitch_colours, base_center + Vector3(event.direction.x * sign * travel, 0.0, event.direction.y * sign * travel), dims, channel_colour)
	_set_effect_mesh(_glitch_instance, glitch_vertices, glitch_normals, glitch_colours, true)
	var ripple_vertices := PackedVector3Array()
	var ripple_normals := PackedVector3Array()
	var ripple_colours := PackedColorArray()
	for ripple in _ripples:
		var progress := clampf(float(ripple.radius) / float(ripple.maximum_radius), 0.0, 1.0)
		var band := lerpf(1.4, 0.35, progress)
		for region in _regions:
			var values: Array = region.rect
			var center_2d := Vector2(float(values[0]) + float(values[2]) * 0.5, float(values[1]) + float(values[3]) * 0.5)
			if absf(center_2d.distance_to(Vector2(ripple.origin)) - float(ripple.radius)) > band + maxf(float(values[2]), float(values[3])) * 0.5:
				continue
			var flash := 0.35 + 0.65 * sin(float(ripple.age) * lerpf(58.0, 26.0, pow(progress, 0.55)) + center_2d.x * 0.11)
			var alpha := flash * pow(1.0 - progress, 0.48) * 0.92
			_append_outline(ripple_vertices, ripple_normals, ripple_colours, values, _region_top(region) + 0.07, Color(0.85, 1.0, 1.0, alpha))
	_set_effect_mesh(_ripple_instance, ripple_vertices, ripple_normals, ripple_colours, true)


func _append_outline(vertices: PackedVector3Array, normals: PackedVector3Array, colours: PackedColorArray, values: Array, top: float, colour: Color) -> void:
	var width := float(values[2]) * _map_scale
	var depth := float(values[3]) * _map_scale
	var center := Vector3((float(values[0]) + float(values[2]) * 0.5 - float(_map_size.x) * 0.5) * _map_scale, top, (float(values[1]) + float(values[3]) * 0.5 - float(_map_size.y) * 0.5) * _map_scale)
	var line := maxf(0.018, _map_scale * 0.55)
	_append_box(vertices, normals, colours, center + Vector3(0, 0, -depth * 0.5), Vector3(width, line, line), colour)
	_append_box(vertices, normals, colours, center + Vector3(0, 0, depth * 0.5), Vector3(width, line, line), colour)
	_append_box(vertices, normals, colours, center + Vector3(-width * 0.5, 0, 0), Vector3(line, line, depth), colour)
	_append_box(vertices, normals, colours, center + Vector3(width * 0.5, 0, 0), Vector3(line, line, depth), colour)


func _set_effect_mesh(instance: MeshInstance3D, vertices: PackedVector3Array, normals: PackedVector3Array, colours: PackedColorArray, additive: bool) -> void:
	if vertices.is_empty():
		instance.mesh = null
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var effect_material := StandardMaterial3D.new()
	effect_material.vertex_color_use_as_albedo = true
	effect_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	effect_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	effect_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	effect_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, effect_material)
	instance.mesh = mesh


func _append_box(vertices: PackedVector3Array, normals: PackedVector3Array, colours: PackedColorArray, center: Vector3, dimensions: Vector3, colour: Color) -> void:
	var half := dimensions * 0.5
	var corners := [
		center + Vector3(-half.x, -half.y, -half.z), center + Vector3(half.x, -half.y, -half.z), center + Vector3(half.x, -half.y, half.z), center + Vector3(-half.x, -half.y, half.z),
		center + Vector3(-half.x, half.y, -half.z), center + Vector3(half.x, half.y, -half.z), center + Vector3(half.x, half.y, half.z), center + Vector3(-half.x, half.y, half.z),
	]
	# Top face explicitly uses upward winding; double-sided material keeps every cap visible.
	var faces := [[0, 3, 2, 1, Vector3.DOWN], [4, 5, 6, 7, Vector3.UP], [0, 1, 5, 4, Vector3.BACK], [1, 2, 6, 5, Vector3.RIGHT], [2, 3, 7, 6, Vector3.FORWARD], [3, 0, 4, 7, Vector3.LEFT]]
	for face in faces:
		for index in [0, 1, 2, 0, 2, 3]:
			vertices.append(corners[face[index]])
			normals.append(face[4])
			# Every vertex of this cuboid receives the same region colour: no face or vertex gradient.
			colours.append(colour)


func _append_tree(vertices: PackedVector3Array, normals: PackedVector3Array, colours: PackedColorArray, center: Vector3, height: float, trunk_colour: Color, crown_colour: Color) -> void:
	_append_box(vertices, normals, colours, center - Vector3(0, height * 0.18, 0), Vector3(0.13, height * 0.38, 0.13), trunk_colour)
	var base_y := center.y
	var radius := height * 0.18
	var base := [Vector3(center.x - radius, base_y, center.z - radius), Vector3(center.x + radius, base_y, center.z - radius), Vector3(center.x + radius, base_y, center.z + radius), Vector3(center.x - radius, base_y, center.z + radius)]
	var top := Vector3(center.x, base_y + height * 0.65, center.z)
	for face in [[0, 1], [1, 2], [2, 3], [3, 0]]:
		var normal := Plane(base[face[0]], base[face[1]], top).normal
		for point in [base[face[0]], base[face[1]], top]:
			vertices.append(point)
			normals.append(normal)
			colours.append(crown_colour)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var direction := Vector3.ZERO
	var forward := -_camera.global_transform.basis.z
	var right := _camera.global_transform.basis.x
	if Input.is_key_pressed(KEY_W): direction += forward
	if Input.is_key_pressed(KEY_S): direction -= forward
	if Input.is_key_pressed(KEY_A): direction -= right
	if Input.is_key_pressed(KEY_D): direction += right
	if Input.is_key_pressed(KEY_Q): direction += Vector3.UP
	if Input.is_key_pressed(KEY_E): direction += Vector3.DOWN
	if direction.length_squared() > 0.0:
		_camera.position += direction.normalized() * delta * (20.0 if Input.is_key_pressed(KEY_SHIFT) else 9.0)
	var effects_changed := not _glitch_events.is_empty() or not _ripples.is_empty()
	if _glitch_enabled and not _regions.is_empty() and _glitch_frequency > 0.0:
		_glitch_time += delta
		if _glitch_time >= 1.0 / _glitch_frequency:
			_glitch_time = 0.0
			_spawn_glitch_batch()
			effects_changed = true
	for index in range(_glitch_events.size() - 1, -1, -1):
		_glitch_events[index].life = float(_glitch_events[index].life) - delta
		if float(_glitch_events[index].life) <= 0.0:
			_glitch_events.remove_at(index)
			effects_changed = true
	for index in range(_ripples.size() - 1, -1, -1):
		_ripples[index].age = float(_ripples[index].age) + delta
		_ripples[index].radius = float(_ripples[index].radius) + delta * 95.0
		if float(_ripples[index].radius) > float(_ripples[index].maximum_radius):
			_ripples.remove_at(index)
			effects_changed = true
	if effects_changed:
		_rebuild_effect_meshes()


func _spawn_glitch_batch() -> void:
	for amount in _glitch_batch_size:
		var region_index := _effect_rng.randi_range(0, _regions.size() - 1)
		var region: Dictionary = _regions[region_index]
		var values: Array = region.rect
		var horizontal := _effect_rng.randf() < 0.5
		var direction := Vector2.RIGHT if _effect_rng.randf() < 0.5 else Vector2.LEFT
		if not horizontal:
			direction = Vector2.DOWN if _effect_rng.randf() < 0.5 else Vector2.UP
		var channels: Array = [_effect_rng.randi_range(0, 2)]
		if _effect_rng.randf() < 0.55:
			var second := _effect_rng.randi_range(0, 2)
			if second != channels[0]:
				channels.append(second)
		var duration := clampf(_glitch_duration * (1.0 + _effect_rng.randf_range(-1.0, 1.0) * _glitch_duration_randomness), 0.10, 10.0)
		var distance := _effect_rng.randf_range(0.035, 0.15) * (1.0 + float(values[2] + values[3]) * 0.015)
		_glitch_events.append({"region": region, "region_index": region_index, "channels": channels, "direction": direction * distance, "life": duration, "duration": duration})
	if _glitch_events.size() > 180:
		_glitch_events = _glitch_events.slice(_glitch_events.size() - 180)


func _start_ripple(screen_position: Vector2) -> void:
	var ray_origin := _camera.project_ray_origin(screen_position)
	var ray_direction := _camera.project_ray_normal(screen_position)
	var world_hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(ray_origin, ray_direction)
	if world_hit == null:
		return
	var hit: Vector3 = world_hit
	var origin := Vector2(hit.x / _map_scale + float(_map_size.x) * 0.5, hit.z / _map_scale + float(_map_size.y) * 0.5)
	if not Rect2(Vector2.ZERO, Vector2(_map_size)).has_point(origin):
		return
	_ripples.append({"origin": origin, "radius": 0.0, "maximum_radius": minf(Vector2(_map_size).length() * 0.78, _ripple_distance_cap), "age": 0.0})
	if _ripples.size() > 3:
		_ripples.pop_front()
	_rebuild_effect_meshes()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.button_index == MOUSE_BUTTON_LEFT and event.ctrl_pressed and _ripple_enabled:
				_start_ripple(event.position)
				accept_event()
				return
			_dragging = event.pressed
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera.fov = clampf(_camera.fov + (-3.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 3.0), 28.0, 90.0)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch - event.relative.y * 0.008, -1.54, 1.54)
		_update_camera_rotation()
		accept_event()


func _update_camera_rotation() -> void:
	_camera.rotation = Vector3(_pitch, _yaw, 0.0)


func _resize_viewport() -> void:
	if _viewport != null:
		_viewport.size = Vector2i(maxi(1, roundi(size.x)), maxi(1, roundi(size.y)))
