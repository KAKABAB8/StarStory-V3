class_name ProjectileSystem
extends RefCounted

## Data-only projectile pool. Active bullets never create SceneTree nodes, so
## hundreds of simultaneous shots remain cheap and queryable by defense skills.

const POOL_LIMIT := 640
const SHIP_HIT_RADIUS := 19.0
const THREAT_SCAN_RADIUS := 420.0
const THREAT_SCAN_INTERVAL := 0.12
const SPATIAL_CELL_SIZE := 160.0
const CombatSystemClass = preload("res://src/simulation/combat_system.gd")

var active: Array[Dictionary] = []
var free: Array[Dictionary] = []
var next_id := 1
var defense_scan_elapsed := 0.0
var threat_cache: Dictionary = {}
var spatial_cells: Dictionary = {}


func reset(session: Node) -> void:
	for projectile in active:
		free.append(projectile)
	active.clear()
	defense_scan_elapsed = 0.0
	threat_cache.clear()
	session.projectiles = active


func spawn(session: Node, source: Dictionary, target: Dictionary, spec: Dictionary, _accuracy: float, damage: float) -> bool:
	if active.size() >= POOL_LIMIT:
		return false
	var projectile: Dictionary = free.pop_back() if not free.is_empty() else {}
	projectile.clear()
	var speed: float = CombatSystemClass.new().projectile_speed(spec)
	var intercept: Dictionary = predict_intercept(source, target, speed)
	var aim_point: Vector2 = Vector2(intercept.point)
	var aim: Vector2 = aim_point - source.pos
	if aim.length_squared() < 0.01:
		aim = Vector2.RIGHT.rotated(float(source.get("heading", 0.0)))
	# Dispersion is deliberately distance-independent. Use each weapon's fixed
	# accuracy profile midpoint instead of its current range-based hit estimate.
	var base_accuracy: float = (float(spec.get("accuracy_near", 0.70)) + float(spec.get("accuracy_far", 0.70))) * 0.5
	base_accuracy *= float(source.get("combat_scale", 1.0))
	var spread: float = lerpf(0.010, 0.135, 1.0 - clampf(base_accuracy, 0.0, 1.0)) * float(spec.get("spread_multiplier", 1.0))
	var burst_spread := float(spec.get("burst_spread", 0.0))
	var direction: Vector2 = aim.normalized().rotated(session.rng.randf_range(-spread - burst_spread, spread + burst_spread))
	var muzzle: Vector2 = source.pos + direction * 17.0
	projectile.merge({
		"id": next_id, "team": String(source.team), "source_id": String(source.id), "target_id": String(target.id),
		"pos": muzzle, "previous_pos": muzzle, "origin": muzzle, "velocity": direction * speed,
		"aim_point": aim_point, "lead_time": float(intercept.time),
		"damage": damage * float(source.get("projectile_damage_multiplier", 1.0)), "color": spec.get("color", Color.WHITE), "width": float(spec.get("width", 1.0)),
		"remaining": maxf(0.8, float(spec.get("range", 300.0)) / speed + 0.55),
		"interceptable": true, "weapon_id": String(spec.get("id", "")), "high_threat": bool(spec.get("high_threat", false)),
		"blast_radius": float(spec.get("blast_radius", 0.0)), "proximity_radius": float(spec.get("proximity_radius", SHIP_HIT_RADIUS)),
		"homing_turn_rate": float(spec.get("homing_turn_rate", 0.0)),
		"can_split": bool(source.get("split_projectiles", false)), "split_at": 0.0
	})
	projectile.split_at = float(projectile.remaining) * 0.5 if bool(projectile.can_split) else -1.0
	next_id += 1
	active.append(projectile)
	session.projectiles = active
	return true


## Returns an exact constant-velocity intercept when one exists.  Ships can
## change direction after the shot, so the result is intentionally a one-shot
## prediction; invalid and overly distant solutions fall back to current pos.
func predict_intercept(source: Dictionary, target: Dictionary, projectile_speed_value: float) -> Dictionary:
	var source_position := Vector2(source.get("pos", Vector2.ZERO))
	var target_position := Vector2(target.get("pos", source_position))
	var target_velocity := Vector2.RIGHT.rotated(float(target.get("heading", 0.0))) * float(target.get("speed", 0.0))
	var relative_position := target_position - source_position
	var a := target_velocity.length_squared() - projectile_speed_value * projectile_speed_value
	var b := 2.0 * relative_position.dot(target_velocity)
	var c := relative_position.length_squared()
	var intercept_time := -1.0
	if absf(a) < 0.001:
		if absf(b) > 0.001:
			intercept_time = -c / b
	else:
		var discriminant := b * b - 4.0 * a * c
		if discriminant >= 0.0:
			var root: float = sqrt(discriminant)
			var time_a: float = (-b - root) / (2.0 * a)
			var time_b: float = (-b + root) / (2.0 * a)
			if time_a > 0.0 and time_b > 0.0:
				intercept_time = minf(time_a, time_b)
			elif time_a > 0.0:
				intercept_time = time_a
			elif time_b > 0.0:
				intercept_time = time_b
	var max_time := maxf(0.8, float(speculative_lifetime(projectile_speed_value, relative_position.length())))
	if intercept_time <= 0.0 or intercept_time > max_time:
		return {"point": target_position, "time": 0.0}
	return {"point": target_position + target_velocity * intercept_time, "time": intercept_time}


func speculative_lifetime(projectile_speed_value: float, distance: float) -> float:
	# Match the projectile lifetime allowance with a broad distance estimate.
	return distance / maxf(1.0, projectile_speed_value) + 0.55


func update(session: Node, delta: float) -> void:
	_build_spatial_index(session)
	defense_scan_elapsed += delta
	if defense_scan_elapsed >= 1.0 / 30.0:
		_update_defense_facings(session, defense_scan_elapsed)
		defense_scan_elapsed = 0.0
	for index in range(active.size() - 1, -1, -1):
		var projectile: Dictionary = active[index]
		_update_homing(session, projectile, delta)
		var previous: Vector2 = projectile.pos
		projectile.previous_pos = previous
		projectile.pos = previous + Vector2(projectile.velocity) * delta
		projectile.remaining = float(projectile.remaining) - delta
		if bool(projectile.get("can_split", false)) and float(projectile.get("remaining", 0.0)) <= float(projectile.get("split_at", -1.0)):
			_split_projectile(session, projectile)
			_release(session, index)
			continue
		if float(projectile.remaining) <= 0.0 or _hits_obstacle(session, previous, projectile.pos):
			_release(session, index)
			continue
		var victim_index := _hit_ship(session, projectile, previous, projectile.pos)
		if victim_index >= 0:
			if float(projectile.get("blast_radius", 0.0)) > 0.0:
				_explode(session, projectile, projectile.pos)
			else:
				session._resolve_projectile_hit(projectile, victim_index)
			_release(session, index)
		else:
			active[index] = projectile
	session.projectiles = active


func _split_projectile(session: Node, projectile: Dictionary) -> void:
	for child_index in 2:
		if active.size() >= POOL_LIMIT:
			return
		var child: Dictionary = free.pop_back() if not free.is_empty() else {}
		child.clear()
		var base_velocity: Vector2 = Vector2(projectile.velocity)
		var deviation: float = deg_to_rad(session.rng.randf_range(3.0, 30.0)) * (-1.0 if child_index == 0 else 1.0)
		var velocity: Vector2 = base_velocity.rotated(deviation)
		child = projectile.duplicate(true)
		child.id = next_id
		next_id += 1
		child.pos = Vector2(projectile.pos)
		child.previous_pos = Vector2(projectile.pos)
		child.origin = Vector2(projectile.pos)
		child.velocity = velocity
		child.damage = float(projectile.damage) * 0.5
		child.remaining = maxf(0.10, float(projectile.remaining))
		child.can_split = false
		child.split_at = -1.0
		active.append(child)


func _update_homing(session: Node, projectile: Dictionary, delta: float) -> void:
	var turn_rate := float(projectile.get("homing_turn_rate", 0.0))
	if turn_rate <= 0.0:
		return
	var target_index: int = session._ship_index(String(projectile.get("target_id", "")))
	if target_index < 0 or not session.ships[target_index].alive:
		return
	var target: Dictionary = session.ships[target_index]
	var velocity := Vector2(projectile.velocity)
	var desired := (Vector2(target.pos) - Vector2(projectile.pos)).normalized()
	if desired.length_squared() <= 0.01:
		return
	var new_heading := rotate_toward(velocity.angle(), desired.angle(), turn_rate * delta)
	projectile.velocity = Vector2.RIGHT.rotated(new_heading) * velocity.length()


func query_hostile_projectiles(session: Node, ship: Dictionary, radius: float) -> Array:
	var result: Array = []
	var radius_squared: float = radius * radius
	for projectile in active:
		if String(projectile.team) != String(ship.team) and Vector2(projectile.pos).distance_squared_to(ship.pos) <= radius_squared:
			result.append(projectile)
	return result


## Two-stage projectile awareness: a small-radius count is sampled at 8 Hz;
## only weapons carrying the high_threat tag receive intercept-path analysis.
## This keeps dense future bullet pools from becoming an every-frame AI cost.
func assess_threats(session: Node, ship: Dictionary) -> Dictionary:
	var cache_key := String(ship.get("id", ""))
	var cached: Dictionary = threat_cache.get(cache_key, {})
	if float(cached.get("next_scan", -INF)) > float(session.sim_time):
		return cached.get("assessment", {})
	var combined := 0.0
	var strongest := 0.0
	var dodge_direction := Vector2.ZERO
	var imminent_count := 0
	var nearby_count := 0
	for projectile in active:
		if String(projectile.get("team", "")) == String(ship.get("team", "")):
			continue
		if Vector2(projectile.get("pos", Vector2.ZERO)).distance_squared_to(Vector2(ship.get("pos", Vector2.ZERO))) > THREAT_SCAN_RADIUS * THREAT_SCAN_RADIUS:
			continue
		nearby_count += 1
		if not bool(projectile.get("high_threat", false)):
			continue
		var velocity := Vector2(projectile.get("velocity", Vector2.ZERO))
		var speed_squared := velocity.length_squared()
		if speed_squared < 1.0:
			continue
		var to_ship := Vector2(ship.get("pos", Vector2.ZERO)) - Vector2(projectile.get("pos", Vector2.ZERO))
		var closest_time: float = to_ship.dot(velocity) / speed_squared
		if closest_time <= 0.015 or closest_time > minf(2.25, float(projectile.get("remaining", 0.0))):
			continue
		var closest_point := Vector2(projectile.pos) + velocity * closest_time
		var miss_distance: float = closest_point.distance_to(Vector2(ship.pos))
		var path_fit: float = clampf(1.0 - miss_distance / 72.0, 0.0, 1.0)
		if path_fit <= 0.0:
			continue
		var time_urgency: float = clampf(1.0 - closest_time / 2.25, 0.0, 1.0)
		var damage_weight: float = clampf(float(projectile.get("damage", 0.0)) / 18.0, 0.16, 1.0)
		var threat: float = path_fit * lerpf(0.28, 1.0, time_urgency) * damage_weight
		combined += threat
		if threat > 0.12:
			imminent_count += 1
		if threat > strongest:
			strongest = threat
			var escape := Vector2(ship.pos) - closest_point
			if escape.length_squared() < 4.0:
				escape = velocity.normalized().rotated(PI * 0.5)
			dodge_direction = escape.normalized()
	var density_pressure: float = clampf(float(nearby_count) / 8.0, 0.0, 1.0) * 0.22
	var assessment := {
		"pressure": clampf(density_pressure + (1.0 - exp(-combined * 1.35)) * 0.86, 0.0, 1.0),
		"imminent": strongest,
		"count": imminent_count,
		"nearby_count": nearby_count,
		"dodge_direction": dodge_direction
	}
	threat_cache[cache_key] = {"next_scan": float(session.sim_time) + THREAT_SCAN_INTERVAL, "assessment": assessment}
	return assessment


func intercept(session: Node, projectile_id: int) -> bool:
	for index in active.size():
		if int(active[index].id) == projectile_id and bool(active[index].get("interceptable", false)):
			_release(session, index)
			return true
	return false


func _update_defense_facings(session: Node, delta: float) -> void:
	for ship_index in session.ships.size():
		var ship: Dictionary = session.ships[ship_index]
		if not ship.alive or not session._skill_active(ship, "defense"):
			continue
		var threats: Array = query_hostile_projectiles(session, ship, 760.0)
		var threat_position: Vector2 = Vector2.ZERO
		var best_score := -INF
		for projectile in threats:
			var distance: float = maxf(1.0, ship.pos.distance_to(Vector2(projectile.pos)))
			var score: float = float(projectile.damage) * 150.0 / distance
			if score > best_score:
				best_score = score
				threat_position = Vector2(projectile.pos)
		if best_score == -INF:
			var enemy: Dictionary = session._nearest_enemy(ship)
			if not enemy.is_empty():
				threat_position = enemy.pos
		if threat_position.length_squared() <= 0.01:
			continue
		var desired: float = (threat_position - ship.pos).angle()
		ship.defense_facing = rotate_toward(float(ship.get("defense_facing", ship.heading)), desired, 2.9 * delta)
		session.ships[ship_index] = ship


func _hits_obstacle(session: Node, from: Vector2, to: Vector2) -> bool:
	for obstacle in session.get_obstacles():
		if _segment_intersects_rect(from, to, obstacle.rect.grow(3.0)):
			return true
	return false


func _segment_intersects_rect(from: Vector2, to: Vector2, rect: Rect2) -> bool:
	if rect.has_point(from) or rect.has_point(to):
		return true
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for index in corners.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(from, to, corners[index], corners[(index + 1) % corners.size()])
		if hit != null:
			return true
	return false


func _hit_ship(session: Node, projectile: Dictionary, from: Vector2, to: Vector2) -> int:
	var hit_radius := float(projectile.get("proximity_radius", SHIP_HIT_RADIUS))
	for ship_index in _nearby_ship_indices((from + to) * 0.5, from.distance_to(to) * 0.5 + hit_radius + 20.0):
		var ship: Dictionary = session.ships[ship_index]
		if not ship.alive or ship.team == projectile.team:
			continue
		if session._segment_intersects_circle(from, to, ship.pos, hit_radius):
			return ship_index
	return -1


func _build_spatial_index(session: Node) -> void:
	spatial_cells.clear()
	for ship_index in session.ships.size():
		var ship: Dictionary = session.ships[ship_index]
		if not ship.alive:
			continue
		var cell := _cell_for(Vector2(ship.pos))
		if not spatial_cells.has(cell):
			spatial_cells[cell] = []
		spatial_cells[cell].append(ship_index)


func _nearby_ship_indices(center: Vector2, radius: float) -> Array:
	var result: Array = []
	var min_cell := _cell_for(center - Vector2(radius, radius))
	var max_cell := _cell_for(center + Vector2(radius, radius))
	for x in range(min_cell.x, max_cell.x + 1):
		for y in range(min_cell.y, max_cell.y + 1):
			result.append_array(spatial_cells.get(Vector2i(x, y), []))
	return result


func _cell_for(position: Vector2) -> Vector2i:
	return Vector2i(floori(position.x / SPATIAL_CELL_SIZE), floori(position.y / SPATIAL_CELL_SIZE))


func _explode(session: Node, projectile: Dictionary, center: Vector2) -> void:
	var radius := float(projectile.get("blast_radius", 0.0))
	if radius <= 0.0:
		return
	session.explosions.append({"pos": center, "radius": radius, "time": 0.22, "color": projectile.get("color", Color.ORANGE)})
	for ship_index in _nearby_ship_indices(center, radius + SHIP_HIT_RADIUS):
		var ship: Dictionary = session.ships[ship_index]
		if not ship.alive or ship.team == String(projectile.team):
			continue
		var distance := center.distance_to(Vector2(ship.pos))
		if distance > radius + SHIP_HIT_RADIUS:
			continue
		var falloff := lerpf(1.0, 0.35, clampf(distance / maxf(1.0, radius), 0.0, 1.0))
		session._resolve_projectile_damage(projectile, ship_index, falloff)


func _release(session: Node, index: int) -> void:
	free.append(active[index])
	active.remove_at(index)
	session.projectiles = active
