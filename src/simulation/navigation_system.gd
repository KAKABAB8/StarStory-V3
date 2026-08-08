class_name NavigationSystem
extends RefCounted

## Keeps route progress and route orientation independent from battle state.

func update_route_progress(ship: Dictionary, waypoints: Array[Vector2]) -> void:
	if waypoints.is_empty():
		ship.route_index = 0
		return
	var route_index := clampi(int(ship.route_index), 0, waypoints.size() - 1)
	while route_index < waypoints.size() - 1 and ship.pos.distance_to(waypoints[route_index]) < 96.0:
		route_index += 1
	ship.route_index = route_index


func route_anchor(ship: Dictionary, waypoints: Array[Vector2], fallback_anchor: Vector2) -> Dictionary:
	if waypoints.is_empty():
		return {"anchor": fallback_anchor, "forward": Vector2.RIGHT}
	var current := clampi(int(ship.route_index), 0, waypoints.size() - 1)
	var next := mini(current + 1, waypoints.size() - 1)
	var forward := (waypoints[next] - waypoints[current]).normalized()
	if forward.length_squared() < 0.01:
		forward = Vector2.RIGHT
	return {"anchor": waypoints[current], "forward": forward}
