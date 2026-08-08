class_name TerrainPreview
extends Control

const GlitchOverlay = preload("res://src/tools/terrain_generator/terrain_glitch_overlay.gd")
const RippleOverlay = preload("res://src/tools/terrain_generator/terrain_ripple_overlay.gd")

var texture: Texture2D
var _source_image: Image
var bsp_root: Dictionary = {}
var show_bsp := false
var source_size := Vector2i.ONE
var border_regions: Array = []
var zoom := 1.0
var pan := Vector2.ZERO
var _dragging := false
var _height_displacement_enabled := false
var _height_displacement_frequency := 0.0
var _height_displacement_batch_size := 32
var _height_displacement_duration := 0.65
var _height_displacement_duration_randomness := 0.45
var _height_regions: Array = []
var _height_displacements: Array = []
var _displacement_accumulator := 0.0
var _rng := RandomNumberGenerator.new()
var _glitch_overlay: TerrainGlitchOverlay
var _ripple_overlay: TerrainRippleOverlay
var _ripple_enabled := false
var _ripple_regions: Array = []
var _region_buckets: Dictionary = {}
const BUCKET_SIZE := 32


func _ready() -> void:
	_glitch_overlay = GlitchOverlay.new()
	_glitch_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_glitch_overlay)
	_ripple_overlay = RippleOverlay.new()
	_ripple_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ripple_overlay)


func set_preview(image: Image, tree: Dictionary, draw_tree: bool, regions: Array = []) -> void:
	texture = ImageTexture.create_from_image(image)
	_source_image = image
	bsp_root = tree
	show_bsp = draw_tree
	border_regions = regions
	source_size = image.get_size()
	queue_redraw()


func set_height_displacement(enabled: bool, frequency: float, regions: Array, batch_size := 10, duration := 0.65, duration_randomness := 0.45) -> void:
	_height_displacement_enabled = enabled
	_height_displacement_frequency = maxf(0.0, frequency)
	_height_regions = regions
	_height_displacement_batch_size = clampi(batch_size, 1, 160)
	_height_displacement_duration = clampf(duration, 0.10, 10.0)
	_height_displacement_duration_randomness = clampf(duration_randomness, 0.0, 1.0)
	_rebuild_region_buckets()
	if not enabled:
		_height_displacements.clear()
		_displacement_accumulator = 0.0
	queue_redraw()


func set_click_ripple(enabled: bool, regions: Array, fade_distance := 220.0) -> void:
	_ripple_enabled = enabled
	_ripple_regions = regions
	if _ripple_overlay != null:
		_ripple_overlay.maximum_distance = maxf(20.0, fade_distance)
	if not enabled and _ripple_overlay != null:
		_ripple_overlay.ripples.clear()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("1a1a1a"))
	if texture == null:
		return
	var scale_factor := minf(size.x / source_size.x, size.y / source_size.y) * zoom
	var draw_size := Vector2(source_size) * scale_factor
	var offset := (size - draw_size) * 0.5 + pan
	draw_texture_rect(texture, Rect2(offset, draw_size), false)
	_glitch_overlay.configure(_height_displacements, offset, scale_factor)
	_ripple_overlay.configure(_ripple_regions, offset, scale_factor, source_size)
	if show_bsp and not bsp_root.is_empty():
		if border_regions.is_empty():
			_draw_node(bsp_root, offset, scale_factor)
		else:
			for region in border_regions:
				_draw_region(region, offset, scale_factor)


func _process(delta: float) -> void:
	if _height_displacement_enabled and texture != null and not _height_regions.is_empty() and _height_displacement_frequency > 0.0:
		_displacement_accumulator += delta * _height_displacement_frequency
		while _displacement_accumulator >= 1.0:
			_displacement_accumulator -= 1.0
			_spawn_displacement_batch()
	for index in range(_height_displacements.size() - 1, -1, -1):
		_height_displacements[index].life = float(_height_displacements[index].life) - delta
		if float(_height_displacements[index].life) <= 0.0:
			_height_displacements.remove_at(index)
	if not _height_displacements.is_empty():
		queue_redraw()


func _spawn_displacement_batch() -> void:
	var phase := _rng.randf_range(-20.0, 20.0)
	var seeds: Array = []
	for seed_index in maxi(1, _height_displacement_batch_size / 7):
		seeds.append(_height_regions[_rng.randi_range(0, _height_regions.size() - 1)])
	for count in _height_displacement_batch_size:
		var seed: Dictionary = seeds[count % seeds.size()]
		var region: Dictionary = seed if count < seeds.size() else _nearby_region(seed)
		var values: Array = region.rect
		var center := Vector2(float(values[0]) + float(values[2]) * 0.5, float(values[1]) + float(values[3]) * 0.5)
		var noise := sin(center.x * 0.075 + phase) + cos(center.y * 0.093 - phase)
		var direction := Vector2.RIGHT if noise >= 0.0 else Vector2.LEFT
		if absf(sin(center.x * 0.041 - center.y * 0.057 + phase)) > 0.52:
			direction = Vector2.DOWN if noise >= 0.0 else Vector2.UP
		var height: float = float(region.get("mean_height", 0.5))
		var magnitude := lerpf(1.0, 5.5, height) * _rng.randf_range(0.45, 1.35)
		var sample_x := clampi(roundi(center.x), 0, _source_image.get_width() - 1)
		var sample_y := clampi(roundi(center.y), 0, _source_image.get_height() - 1)
		var duration := clampf(_height_displacement_duration * (1.0 + _rng.randf_range(-1.0, 1.0) * _height_displacement_duration_randomness), 0.10, 10.0)
		var channel_start := _rng.randi_range(0, 2)
		var second_channel := (channel_start + _rng.randi_range(1, 2)) % 3
		var use_second := _rng.randf() < 0.58
		_height_displacements.append({"region": region, "colour": _source_image.get_pixel(sample_x, sample_y), "red_shift": direction * magnitude, "green_shift": -direction * magnitude * 0.62, "blue_shift": direction * magnitude * 0.94, "red_enabled": channel_start == 0 or (use_second and second_channel == 0), "green_enabled": channel_start == 1 or (use_second and second_channel == 1), "blue_enabled": channel_start == 2 or (use_second and second_channel == 2), "life": duration, "duration": duration})
	if _height_displacements.size() > 420:
		_height_displacements = _height_displacements.slice(_height_displacements.size() - 420)


func _rebuild_region_buckets() -> void:
	_region_buckets.clear()
	for region in _height_regions:
		var values: Array = region.rect
		var key := Vector2i((int(values[0]) + int(values[2]) / 2) / BUCKET_SIZE, (int(values[1]) + int(values[3]) / 2) / BUCKET_SIZE)
		if not _region_buckets.has(key):
			_region_buckets[key] = []
		_region_buckets[key].append(region)


func _nearby_region(seed: Dictionary) -> Dictionary:
	var values: Array = seed.rect
	var center := Vector2i((int(values[0]) + int(values[2]) / 2) / BUCKET_SIZE, (int(values[1]) + int(values[3]) / 2) / BUCKET_SIZE)
	for attempt in 6:
		var key := center + Vector2i(_rng.randi_range(-2, 2), _rng.randi_range(-2, 2))
		if _region_buckets.has(key) and not _region_buckets[key].is_empty():
			return _region_buckets[key][_rng.randi_range(0, _region_buckets[key].size() - 1)]
	return seed


func _draw_node(node: Dictionary, offset: Vector2, scale_factor: float) -> void:
	if node.children.is_empty():
		var values: Array = node.rect
		var rect := Rect2(offset + Vector2(values[0], values[1]) * scale_factor, Vector2(values[2], values[3]) * scale_factor)
		draw_rect(rect, Color(0.98, 0.98, 0.98, 0.32), false, 1.0)
		return
	for child in node.children:
		_draw_node(child, offset, scale_factor)


func _draw_region(region: Dictionary, offset: Vector2, scale_factor: float) -> void:
	var values: Array = region.rect
	var rect := Rect2(offset + Vector2(values[0], values[1]) * scale_factor, Vector2(values[2], values[3]) * scale_factor)
	draw_rect(rect, Color(0.98, 0.98, 0.98, 0.32), false, 1.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var old_zoom := zoom
			zoom = clampf(zoom * (1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 0.35, 8.0)
			pan = event.position - size * 0.5 - (event.position - size * 0.5 - pan) * (zoom / old_zoom)
			queue_redraw()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.button_index == MOUSE_BUTTON_LEFT and _ripple_enabled:
				var map_scale := minf(size.x / source_size.x, size.y / source_size.y) * zoom
				var map_offset := (size - Vector2(source_size) * map_scale) * 0.5 + pan
				var map_position: Vector2 = (event.position - map_offset) / map_scale
				if Rect2(Vector2.ZERO, Vector2(source_size)).has_point(map_position):
					_ripple_overlay.start_ripple(map_position)
				accept_event()
				return
			_dragging = event.pressed
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		pan += event.relative
		queue_redraw()
		accept_event()
