class_name TerrainHydrology
extends RefCounted

class MinHeap:
	var items: Array = []
	func push(height: float, index: int) -> void:
		items.append([height, index])
		var child := items.size() - 1
		while child > 0:
			var parent := (child - 1) / 2
			if items[parent][0] <= height:
				break
			items[child] = items[parent]
			child = parent
		items[child] = [height, index]
	func pop() -> Array:
		var result: Array = items[0]
		var tail: Array = items.pop_back()
		if not items.is_empty():
			var parent := 0
			while parent * 2 + 1 < items.size():
				var child := parent * 2 + 1
				if child + 1 < items.size() and items[child + 1][0] < items[child][0]:
					child += 1
				if items[child][0] >= tail[0]:
					break
				items[parent] = items[child]
				parent = child
			items[parent] = tail
		return result
	func is_empty() -> bool: return items.is_empty()


static func simulate(analysis: Dictionary, settings: Dictionary) -> Dictionary:
	var width: int = analysis.width
	var height: int = analysis.height
	var count := width * height
	if not bool(settings.get("enabled", false)):
		return {"enabled": false}
	var heights: PackedFloat32Array = analysis.height_field
	var filled := heights.duplicate()
	var visited := PackedByteArray()
	visited.resize(count)
	var flow_to := PackedInt32Array()
	flow_to.resize(count)
	flow_to.fill(-1)
	var order := PackedInt32Array()
	var heap := MinHeap.new()
	for y in height:
		for x in width:
			if x != 0 and y != 0 and x != width - 1 and y != height - 1:
				continue
			var index := y * width + x
			if visited[index] == 0:
				visited[index] = 1
				heap.push(filled[index], index)
	while not heap.is_empty():
		var current: Array = heap.pop()
		var current_height: float = current[0]
		var current_index: int = current[1]
		order.append(current_index)
		var cx := current_index % width
		var cy := current_index / width
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				if ox == 0 and oy == 0:
					continue
				var nx := cx + ox
				var ny := cy + oy
				if nx < 0 or ny < 0 or nx >= width or ny >= height:
					continue
				var neighbor := ny * width + nx
				if visited[neighbor] != 0:
					continue
				visited[neighbor] = 1
				filled[neighbor] = maxf(heights[neighbor], current_height)
				flow_to[neighbor] = current_index
				heap.push(filled[neighbor], neighbor)
	var accumulation := PackedFloat32Array()
	accumulation.resize(count)
	accumulation.fill(1.0)
	for position in range(order.size() - 1, -1, -1):
		var index := order[position]
		if flow_to[index] >= 0:
			accumulation[flow_to[index]] += accumulation[index]
	var convergence: float = clampf(float(settings.get("flow_convergence", 1.0)), 0.30, 2.50)
	var maximum := 1.0
	for value in accumulation:
		maximum = maxf(maximum, pow(value, convergence))
	var flow := PackedFloat32Array()
	flow.resize(count)
	var river := PackedByteArray()
	river.resize(count)
	var threshold: float = float(settings.get("flow_threshold", 0.68))
	var water_level: float = float(settings.get("water_level", 0.28))
	var lowland_suppression: float = clampf(float(settings.get("lowland_source_suppression", 0.14)), 0.0, 0.35)
	var denominator := log(1.0 + maximum)
	var sources := PackedByteArray()
	sources.resize(count)
	for index in count:
		flow[index] = log(1.0 + pow(accumulation[index], convergence)) / denominator
		var relative_height := clampf((heights[index] - water_level) / maxf(0.001, 1.0 - water_level), 0.0, 1.0)
		# Low terrain may carry an established river, but is less likely to start
		# a new one.  This removes isolated water-level fragments.
		if heights[index] > water_level and flow[index] >= threshold + (1.0 - relative_height) * lowland_suppression:
			sources[index] = 1
	# Trace each accepted source along its drainage path.  The result is connected
	# by construction, including its low-elevation downstream continuation.
	for source_index in count:
		if sources[source_index] == 0:
			continue
		var index := source_index
		var safety := 0
		while index >= 0 and safety < count and heights[index] > water_level:
			river[index] = 1
			index = flow_to[index]
			safety += 1
	# A river's width is measured in heightmap cells.  It expands only from cells
	# already selected by accumulated flow, so tributaries remain narrow and the
	# downstream trunk becomes wider without forcing unrelated BSP regions apart.
	river = _widen_by_flow(river, flow, heights, width, height, threshold, water_level, int(settings.get("max_width", 3)))
	var shore_distance := _shore_distance(river, heights, width, height, int(settings.get("shore_radius", 2)), water_level)
	var shore := PackedByteArray()
	var erosion := PackedFloat32Array()
	shore.resize(count)
	erosion.resize(count)
	var radius := maxi(1, int(settings.get("shore_radius", 2)))
	for index in count:
		if shore_distance[index] >= 0:
			shore[index] = 1
			erosion[index] = 1.0 - float(shore_distance[index]) / float(radius + 1)
	return {"enabled": true, "flow": flow, "river": river, "shore": shore, "shore_distance": shore_distance, "erosion": erosion, "max_accumulation": maximum}


static func _widen_by_flow(source: PackedByteArray, flow: PackedFloat32Array, heights: PackedFloat32Array, width: int, height: int, threshold: float, water_level: float, max_width: int) -> PackedByteArray:
	var widened := source.duplicate()
	var maximum_radius := clampi(max_width, 1, 8)
	var span := maxf(0.001, 1.0 - threshold)
	for index in source.size():
		if source[index] == 0:
			continue
		var radius := clampi(floori((flow[index] - threshold) / span * float(maximum_radius)), 0, maximum_radius)
		if radius == 0:
			continue
		var cx := index % width
		var cy := index / width
		for oy in range(-radius, radius + 1):
			for ox in range(-radius, radius + 1):
				if ox * ox + oy * oy > radius * radius:
					continue
				var nx := cx + ox
				var ny := cy + oy
				if nx < 0 or ny < 0 or nx >= width or ny >= height:
					continue
				var neighbor := ny * width + nx
				# Do not turn the existing sea/lake surface into a second river layer.
				if heights[neighbor] > water_level:
					widened[neighbor] = 1
	return widened


static func _shore_distance(river: PackedByteArray, heights: PackedFloat32Array, width: int, height: int, radius: int, water_level: float) -> PackedInt32Array:
	var distances := PackedInt32Array()
	distances.resize(width * height)
	distances.fill(-1)
	for index in distances.size():
		if river[index] != 0:
			distances[index] = 0
	for step in range(1, radius + 1):
		for y in height:
			for x in width:
				var index := y * width + x
				if distances[index] >= 0 or heights[index] <= water_level:
					continue
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						var nx := x + ox
						var ny := y + oy
						if nx >= 0 and ny >= 0 and nx < width and ny < height and heights[ny * width + nx] > water_level and distances[ny * width + nx] == step - 1:
							distances[index] = step
							break
					if distances[index] == step:
						break
	return distances
