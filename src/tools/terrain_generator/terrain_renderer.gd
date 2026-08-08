class_name TerrainRenderer
extends RefCounted


static func height_image(analysis: Dictionary) -> Image:
	var image := Image.create(analysis.width, analysis.height, false, Image.FORMAT_RGB8)
	for y in int(analysis.height):
		for x in int(analysis.width):
			var value: float = analysis.height_field[y * int(analysis.width) + x]
			image.set_pixel(x, y, Color(value, value, value))
	return image


static func terrain_image(analysis: Dictionary, terrain: PackedByteArray, palette := "natural", custom_colors: Array = [], hydrology: Dictionary = {}, river_colours: Array = []) -> Image:
	var image := Image.create(analysis.width, analysis.height, false, Image.FORMAT_RGB8)
	for y in int(analysis.height):
		for x in int(analysis.width):
			var i := y * int(analysis.width) + x
			var base: Color = TerrainTypes.color_of(terrain[i], palette, custom_colors)
			if river_colours.size() >= 2 and bool(hydrology.get("enabled", false)):
				if terrain[i] == TerrainTypes.Kind.RIVER and hydrology.river[i] != 0:
					base = river_colours[0]
				elif terrain[i] == TerrainTypes.Kind.SHORE and hydrology.shore[i] != 0:
					base = river_colours[1]
			# Classification is categorical: do not introduce per-pixel colour interpolation.
			image.set_pixel(x, y, base)
	return image


static func leaf_regions(node: Dictionary) -> Array:
	if node.children.is_empty():
		return [{"rect": node.rect.duplicate(), "terrain_type": int(node.terrain_type), "level": int(node.level), "mean_height": float(node.mean_height), "mean_flow": float(node.get("mean_flow", 0.0)), "mean_erosion": float(node.get("mean_erosion", 0.0)), "river_core_ratio": float(node.get("river_core_ratio", 0.0)), "tree_density": float(node.get("tree_density", 0.0)), "water_level": float(node.get("water_level", 0.28))}]
	var result: Array = []
	result.append_array(leaf_regions(node.children[0]))
	result.append_array(leaf_regions(node.children[1]))
	return result


static func merge_same_terrain_rectangles(regions: Array) -> Array:
	var result := regions.duplicate(true)
	var changed := true
	while changed:
		var horizontal := _merge_axis(result, true)
		var vertical := _merge_axis(horizontal.regions, false)
		result = vertical.regions
		changed = horizontal.changed or vertical.changed
	return result


static func abstract_image(size: Vector2i, regions: Array, palette := "natural", custom_colors: Array = [], offset_mode: Variant = "none", offset_strength := 1.0, river_colours: Array = [], boundary_blend_width := 0, analysis: Dictionary = {}) -> Image:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var owners := PackedInt32Array()
	owners.resize(size.x * size.y)
	var blendable := PackedByteArray()
	blendable.resize(regions.size())
	var region_colours: Array = []
	var max_area := 1.0
	for region in regions:
		var max_rect: Array = region.rect
		max_area = maxf(max_area, max_rect[2] * max_rect[3])
	for region_index in regions.size():
		var region: Dictionary = regions[region_index]
		var values: Array = region.rect
		var color: Color = region_colour(region, palette, custom_colors, offset_mode, offset_strength, max_area)
		if river_colours.size() >= 2:
			if float(region.get("river_core_ratio", 0.0)) > 0.0:
				color = river_colours[0]
			elif int(region.terrain_type) == TerrainTypes.Kind.SHORE:
				color = river_colours[1]
		blendable[region_index] = 0 if float(region.get("river_core_ratio", 0.0)) > 0.0 else 1
		region_colours.append(color)
		for y in range(values[1], values[1] + values[3]):
			for x in range(values[0], values[0] + values[2]):
				owners[y * size.x + x] = region_index
	if str(offset_mode) == "region_boundary":
		_apply_region_colour_influence(region_colours, regions, owners, blendable, size.x, size.y, analysis.get("height_field", PackedFloat32Array()), offset_strength)
	for region_index in regions.size():
		var values: Array = regions[region_index].rect
		image.fill_rect(Rect2i(values[0], values[1], values[2], values[3]), region_colours[region_index])
	return image


static func _apply_region_colour_influence(colours: Array, regions: Array, owners: PackedInt32Array, blendable: PackedByteArray, width: int, height: int, heights: PackedFloat32Array, strength: float) -> void:
	# Build a region adjacency graph from the raster.  The final map remains
	# strictly one colour per BSP rectangle; only that colour is influenced by the
	# mix and amount of surrounding terrain types.
	var weights: Array = []
	for region in regions.size():
		weights.append({})
	for y in height:
		for x in width:
			var index := y * width + x
			var owner := owners[index]
			for direction in [Vector2i.RIGHT, Vector2i.DOWN]:
				var nx: int = x + direction.x
				var ny: int = y + direction.y
				if nx >= width or ny >= height:
					continue
				var neighbor := owners[ny * width + nx]
				if neighbor == owner or blendable[owner] == 0 or blendable[neighbor] == 0 or int(regions[owner].terrain_type) == int(regions[neighbor].terrain_type):
					continue
				var peak := float(heights[index]) if index < heights.size() else 0.5
				var neighbor_peak := float(heights[ny * width + nx]) if ny * width + nx < heights.size() else 0.5
				var weight := 0.35 + maxf(peak, neighbor_peak) * 0.65
				weights[owner][neighbor] = float(weights[owner].get(neighbor, 0.0)) + weight
				weights[neighbor][owner] = float(weights[neighbor].get(owner, 0.0)) + weight
	for region in regions.size():
		if weights[region].is_empty() or blendable[region] == 0:
			continue
		var mixed: Color = colours[region]
		var total := 1.0
		for neighbor in weights[region]:
			var weight: float = weights[region][neighbor]
			mixed += colours[neighbor] * weight
			total += weight
		var neighbor_mix: Color = mixed / total
		var contact_factor := clampf(float(weights[region].size()) * 0.12, 0.0, 0.42) * strength
		colours[region] = colours[region].lerp(neighbor_mix, contact_factor)


static func region_colour(region: Dictionary, palette := "natural", custom_colors: Array = [], offset_mode: Variant = "none", offset_strength := 1.0, max_area := 1.0) -> Color:
	var base := TerrainTypes.color_of(int(region.terrain_type), palette, custom_colors)
	# Boolean support keeps previously generated/editor-cached callers compatible with the new menu API.
	var mode: String = "deep" if offset_mode is bool and offset_mode else "none" if offset_mode is bool else str(offset_mode)
	if mode == "none":
		return base
	var values: Array = region.rect
	var area_factor := sqrt(float(values[2] * values[3]) / maxf(1.0, max_area))
	var height_factor := clampf(float(region.mean_height), 0.0, 1.0)
	var saturation: float
	var value: float
	match mode:
		"region_boundary":
			return base
		"deep":
			var factor := height_factor * 0.62 + area_factor * 0.38
			var signed_strength := (factor - 0.5) * offset_strength
			saturation = clampf(base.s + signed_strength * 0.68, maxf(0.15, base.s * 0.38), 1.0)
			value = clampf(base.v - signed_strength * 0.50, maxf(0.20, base.v * 0.42), minf(0.98, base.v * 1.22))
		"inverse_size":
			# Small blocks push toward vivid terrain colour; large blocks relax toward muted terrain colour.
			var target_saturation := lerpf(1.0, maxf(0.12, base.s * 0.25), area_factor)
			var target_value := lerpf(minf(0.98, base.v * 1.14), maxf(0.25, base.v * 0.58), height_factor)
			saturation = clampf(base.s + (target_saturation - base.s) * offset_strength, 0.10, 1.0)
			value = clampf(base.v + (target_value - base.v) * offset_strength, 0.20, 0.98)
		_:
			return base
	return Color.from_hsv(base.h, saturation, value, base.a)


static func tree_image(size: Vector2i, trees: Array, tree_colours: Array = []) -> Image:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	image.fill(Color("1a1a1a"))
	for tree in trees:
		var rect: Array = tree.rect
		var dark: Color = tree_colours[0] if tree_colours.size() >= 2 else Color("245f3d")
		var light: Color = tree_colours[1] if tree_colours.size() >= 2 else Color("9ae681")
		var color := dark.lerp(light, clampf(float(tree.get("density", 0.5)), 0.0, 1.0))
		image.fill_rect(Rect2i(rect[0], rect[1], rect[2], rect[3]), color)
	return image


static func overlay_trees(base: Image, trees: Array, tree_colours: Array = []) -> Image:
	var image := base.duplicate()
	for tree in trees:
		var rect: Array = tree.rect
		var dark: Color = tree_colours[0] if tree_colours.size() >= 2 else Color("245f3d")
		var light: Color = tree_colours[1] if tree_colours.size() >= 2 else Color("9ae681")
		var color := dark.lerp(light, clampf(float(tree.get("density", 0.5)), 0.0, 1.0))
		image.fill_rect(Rect2i(rect[0], rect[1], rect[2], rect[3]), color)
	return image


static func _merge_axis(regions: Array, horizontal: bool) -> Dictionary:
	var groups := {}
	for region in regions:
		var values: Array = region.rect
		var key := "%d:%d:%d" % [int(region.terrain_type), values[1] if horizontal else values[0], values[3] if horizontal else values[2]]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(region)
	var result: Array = []
	var changed := false
	for group in groups.values():
		group.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.rect[0] if horizontal else a.rect[1]) < int(b.rect[0] if horizontal else b.rect[1])
		)
		var current: Dictionary = group[0].duplicate(true)
		for index in range(1, group.size()):
			var candidate: Dictionary = group[index]
			var current_rect: Array = current.rect
			var candidate_rect: Array = candidate.rect
			var adjacent: bool = current_rect[0] + current_rect[2] == candidate_rect[0] if horizontal else current_rect[1] + current_rect[3] == candidate_rect[1]
			if adjacent:
				var current_area: int = current_rect[2] * current_rect[3]
				var candidate_area: int = candidate_rect[2] * candidate_rect[3]
				if horizontal:
					current_rect[2] += candidate_rect[2]
				else:
					current_rect[3] += candidate_rect[3]
				current.rect = current_rect
				current.mean_height = (float(current.mean_height) * current_area + float(candidate.mean_height) * candidate_area) / float(current_area + candidate_area)
				current.mean_erosion = (float(current.get("mean_erosion", 0.0)) * current_area + float(candidate.get("mean_erosion", 0.0)) * candidate_area) / float(current_area + candidate_area)
				changed = true
			else:
				result.append(current)
				current = candidate.duplicate(true)
		result.append(current)
	return {"regions": result, "changed": changed}


static func count_leaves(node: Dictionary) -> int:
	if node.children.is_empty():
		return 1
	return count_leaves(node.children[0]) + count_leaves(node.children[1])
