class_name BattleQueries
extends RefCounted

## Read-only fleet queries shared by simulation, AI and presentation adapters.

func ship_at(ships: Array[Dictionary], point: Vector2, required_team := "") -> Dictionary:
	for ship in ships:
		if not ship.alive:
			continue
		if not required_team.is_empty() and ship.team != required_team:
			continue
		if point.distance_to(ship.pos) <= 18.0:
			return ship
	return {}

func nearest_enemy(ships: Array[Dictionary], ship: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var best_distance := INF
	for other in ships:
		if not other.alive or other.team == ship.team:
			continue
		var distance: float = ship.pos.distance_squared_to(other.pos)
		if distance < best_distance:
			best_distance = distance
			result = other
	return result

func lowest_hull_ally(ships: Array[Dictionary], ship: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var lowest := INF
	for other in ships:
		if not other.alive or other.team != ship.team or other.id == ship.id:
			continue
		var hull_ratio: float = float(other.hull) / maxf(1.0, float(other.hull_max))
		if hull_ratio < lowest:
			lowest = hull_ratio
			result = other
	return result

func friendly_center(ships: Array[Dictionary]) -> Vector2:
	var total := Vector2.ZERO
	var count := 0
	for ship in ships:
		if ship.alive and ship.team == "friendly":
			total += ship.pos
			count += 1
	return total / maxf(1.0, float(count))

func alive_count(ships: Array[Dictionary], team: String) -> int:
	var total := 0
	for ship in ships:
		if ship.alive and ship.team == team:
			total += 1
	return total

func alive_enemy_kind(ships: Array[Dictionary], kind: String) -> int:
	var total := 0
	for ship in ships:
		if ship.alive and ship.team == "enemy" and String(ship.get("enemy_kind", "standard")) == kind:
			total += 1
	return total

func nearby_count(ships: Array[Dictionary], ship: Dictionary, team: String, radius: float) -> int:
	var total := 0
	for other in ships:
		if other.alive and other.team == team and ship.pos.distance_to(other.pos) <= radius:
			total += 1
	return total
