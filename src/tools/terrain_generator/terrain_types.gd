class_name TerrainTypes
extends RefCounted

enum Kind { ROCK, GROUND, SAND, SHORE, RIVER }

const NAMES := ["Rock", "Ground", "Sand / Gravel", "Shore", "River"]


static func name_of(kind: int) -> String:
	return NAMES[clampi(kind, 0, NAMES.size() - 1)]


static func palette_names() -> PackedStringArray:
	return PackedStringArray(["Natural Terrain", "Cyber Signal", "Frame Glitch", "Monochrome", "Custom"])


static func color_of(kind: int, palette := "natural", custom_colors: Array = []) -> Color:
	var safe_kind := clampi(kind, 0, NAMES.size() - 1)
	if palette == "custom" and custom_colors.size() == NAMES.size():
		return custom_colors[safe_kind]
	match palette:
		"cyber":
			match safe_kind:
				Kind.ROCK: return Color("a26ce8") # Cyber Purple
				Kind.GROUND: return Color("00ffc3") # Matrix Green
				Kind.SAND: return Color("fafafa") # Static White
				Kind.SHORE: return Color("00f0ff") # Electric Cyan
				_: return Color("ff003c") # Signal Red
		"mono":
			return [Color("313131"), Color("4d4d4d"), Color("747474"), Color("a5a5a5"), Color("d8d8d8")][safe_kind]
		"frame_glitch":
			# Extracted from the supplied Frame / Magdiel Lopez poster: teal, coral, pink, ice and paper.
			return [Color("ad8290"), Color("079797"), Color("ef9294"), Color("bce5ef"), Color("ed5f98")][safe_kind]
		_:
			return [Color("59636b"), Color("718a50"), Color("b59b68"), Color("6fb5b0"), Color("2878a7")][safe_kind]


static func colours_for_palette(palette := "natural", custom_colors: Array = []) -> Array:
	var result: Array = []
	for kind in NAMES.size():
		result.append(color_of(kind, palette, custom_colors))
	return result


static func ramp_colour(position: float, colours: Array) -> Color:
	if colours.is_empty():
		return Color.WHITE
	if colours.size() == 1:
		return colours[0]
	var scaled := clampf(position, 0.0, 1.0) * float(colours.size() - 1)
	var lower := floori(scaled)
	var upper := mini(lower + 1, colours.size() - 1)
	return colours[lower].lerp(colours[upper], scaled - lower)
