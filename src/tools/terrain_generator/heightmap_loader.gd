class_name TerrainHeightmapLoader
extends RefCounted

const MAX_DIMENSION := 512


static func load_file(path: String, raw_size := Vector2i(256, 256)) -> Dictionary:
	var image := Image.new()
	var error := OK
	if path.get_extension().to_lower() == "raw":
		image = _load_raw(path, raw_size)
		if image.is_empty():
			return {"error": "RAW size does not match %dx%d (8-bit or 16-bit little-endian)." % [raw_size.x, raw_size.y]}
	else:
		error = image.load(path)
		if error != OK:
			return {"error": "Could not load image: %s" % error_string(error)}
	if image.get_width() > MAX_DIMENSION or image.get_height() > MAX_DIMENSION:
		var scale := minf(float(MAX_DIMENSION) / image.get_width(), float(MAX_DIMENSION) / image.get_height())
		image.resize(maxi(1, roundi(image.get_width() * scale)), maxi(1, roundi(image.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RF)
	return {"image": image, "error": ""}


static func make_demo(size := Vector2i(320, 320), seed := 1847) -> Image:
	var continental := FastNoiseLite.new()
	continental.seed = seed
	continental.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	continental.frequency = 0.008
	continental.fractal_octaves = 5
	continental.fractal_gain = 0.52
	var detail := FastNoiseLite.new()
	detail.seed = seed + 91
	detail.frequency = 0.027
	detail.fractal_octaves = 3
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RF)
	var center := Vector2(size) * 0.5
	var radius := minf(size.x, size.y) * 0.54
	for y in size.y:
		for x in size.x:
			var island := clampf(1.0 - Vector2(x, y).distance_to(center) / radius, 0.0, 1.0)
			island = smoothstep(0.0, 0.82, island)
			var value := 0.52 + continental.get_noise_2d(x, y) * 0.34 + detail.get_noise_2d(x, y) * 0.08
			value = clampf(value * (0.32 + island * 0.88), 0.0, 1.0)
			image.set_pixel(x, y, Color(value, 0.0, 0.0, 1.0))
	return image


static func _load_raw(path: String, size: Vector2i) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path)
	var pixels := size.x * size.y
	var bits := 16 if bytes.size() == pixels * 2 else 8 if bytes.size() == pixels else 0
	if bits == 0:
		return Image.new()
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RF)
	for i in pixels:
		var value := float(bytes.decode_u16(i * 2)) / 65535.0 if bits == 16 else float(bytes[i]) / 255.0
		image.set_pixel(i % size.x, i / size.x, Color(value, 0.0, 0.0, 1.0))
	return image
