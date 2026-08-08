class_name TacticalNavigationSystem
extends RefCounted

## Converts an NPC intent into a world-space movement target. Route handling
## and low-level steering remain separate services.

func desired_position(session: Node, ship: Dictionary, target: Dictionary) -> Vector2:
	var route: Dictionary
	if ship.team == "friendly":
		route = session._route_anchor(ship)
	else:
		route = {
			"anchor": ship.pos,
			"forward": Vector2.RIGHT.rotated(float(ship.get("heading", 0.0)))
		}
	var tactical_goal: Vector2 = route.anchor
	match String(ship.intent):
		"path":
			tactical_goal = route.anchor
		"formation":
			tactical_goal = formation_anchor(session, ship, target, route)
		"attack":
			if not target.is_empty():
				var away: Vector2 = (ship.pos - target.pos).normalized()
				tactical_goal = target.pos + away * float(ship.get("preferred_range", 330.0))
		"wander":
			if not target.is_empty():
				var to_target: Vector2 = target.pos - ship.pos
				var distance: float = maxf(1.0, to_target.length())
				var away: Vector2 = -to_target.normalized()
				var lateral: Vector2 = Vector2(-away.y, away.x) * float(ship.flank_side)
				var own_range: float = float(ship.get("combat_curve", {}).get("max_range", 330.0))
				var enemy_range: float = float(target.get("combat_curve", {}).get("max_range", 330.0))
				var desired_range: float = minf(own_range * 0.94, maxf(own_range * 0.72, enemy_range + 44.0))
				tactical_goal = ship.pos + to_target.normalized() * (distance - desired_range) + lateral * 150.0 + Vector2(route.forward) * 55.0
		"charge":
			if not target.is_empty():
				var away: Vector2 = (ship.pos - target.pos).normalized()
				var optimal_range: float = float(ship.get("preferred_range", ship.get("charge_range", 150.0)))
				tactical_goal = target.pos + away * maxf(float(ship.get("charge_range", 150.0)), optimal_range * 0.78)
		"flank":
			if not target.is_empty():
				tactical_goal = flank_goal(session, ship, target)
		"support", "guard":
			var threat_data: Dictionary = threatened_ally(session, ship)
			var ally: Dictionary = threat_data.get("ally", {})
			if not ally.is_empty():
				if String(ship.intent) == "guard":
					tactical_goal = guard_standoff_goal(ship, ally, target)
				else:
					var from_target: Vector2 = (ally.pos - target.pos).normalized() if not target.is_empty() else Vector2.RIGHT.rotated(float(ship.heading))
					tactical_goal = ally.pos + from_target * 105.0
		"defense":
			if not target.is_empty():
				var away: Vector2 = (ship.pos - target.pos).normalized()
				var own_range: float = float(ship.get("combat_curve", {}).get("max_range", 330.0))
				var enemy_range: float = float(target.get("combat_curve", {}).get("max_range", 330.0))
				# Defense reverses the guard weighting: enemy fire range is 60%,
				# friendly weapon advantage is 40%, then a small safety buffer.
				tactical_goal = target.pos + away * (own_range * 0.40 + enemy_range * 0.60 + 44.0)
		"evade":
			if not target.is_empty():
				var to_target: Vector2 = target.pos - ship.pos
				var distance: float = maxf(1.0, to_target.length())
				var away: Vector2 = -to_target.normalized()
				var lateral: Vector2 = Vector2(-away.y, away.x) * float(ship.flank_side)
				var retreat_range: float = float(target.get("combat_curve", {}).get("max_range", 330.0)) + 78.0
				tactical_goal = ship.pos + lateral * 80.0 if distance >= retreat_range else target.pos + away * retreat_range + lateral * 90.0
		"retreat":
			var regroup: Vector2 = dense_friendly_anchor(session, ship)
			if not target.is_empty():
				var retreat_direction: Vector2 = (regroup - target.pos).normalized()
				tactical_goal = regroup + retreat_direction * 130.0
			else:
				tactical_goal = regroup
	return apply_navigation_dispersion(session, ship, apply_navigation_bias(session, ship, tactical_goal, route.anchor))


func guard_standoff_goal(ship: Dictionary, ally: Dictionary, target: Dictionary) -> Vector2:
	if target.is_empty():
		return ally.pos
	var direction: Vector2 = (ally.pos - target.pos).normalized()
	if direction.length_squared() < 0.01:
		direction = (ship.pos - target.pos).normalized()
	var friendly_advantage_range: float = float(ship.get("combat_curve", {}).get("max_range", ship.get("preferred_range", 330.0)))
	var enemy_fire_range: float = float(target.get("combat_curve", {}).get("max_range", 330.0))
	# The interceptor sits between the two envelopes, with a 56/44 bias toward
	# its own weapon advantage. A shorter-ranged guardian cannot manufacture an
	# advantage, but it still holds the best available protecting line.
	var standoff: float = friendly_advantage_range * 0.56 + enemy_fire_range * 0.44
	return target.pos + direction * standoff


func apply_navigation_dispersion(session: Node, ship: Dictionary, goal: Vector2) -> Vector2:
	var travel: Vector2 = goal - ship.pos
	if travel.length_squared() < 1.0:
		return goal
	var forward: Vector2 = travel.normalized()
	var lateral: Vector2 = Vector2(-forward.y, forward.x)
	var lane_strength: float = 72.0 if ship.team == "enemy" else 38.0
	var lane_offset: Vector2 = lateral * float(ship.get("navigation_lane", 0.0)) * lane_strength
	var crowd_lateral := 0.0
	for other in session.ships:
		if not other.alive or other.team != ship.team or other.id == ship.id:
			continue
		var separation: Vector2 = ship.pos - other.pos
		var distance: float = separation.length()
		if distance <= 0.01 or distance >= 220.0:
			continue
		var strength: float = pow(1.0 - distance / 220.0, 1.65)
		crowd_lateral += separation.normalized().dot(lateral) * strength
	var crowd_strength: float = 96.0 if ship.team == "enemy" else 58.0
	return goal + lane_offset + lateral * crowd_lateral * crowd_strength


func flank_goal(session: Node, ship: Dictionary, target: Dictionary) -> Vector2:
	var away: Vector2 = (ship.pos - target.pos).normalized()
	if away.length_squared() < 0.01:
		away = (session._friendly_center() - target.pos).normalized()
	if away.length_squared() < 0.01:
		away = Vector2.LEFT
	var side: Vector2 = Vector2(-away.y, away.x) * float(ship.flank_side)
	var own_range: float = float(ship.get("combat_curve", {}).get("max_range", ship.get("preferred_range", 330.0)))
	var enemy_range: float = float(target.get("combat_curve", {}).get("max_range", 330.0))
	var balanced_standoff: float = own_range * 0.50 + enemy_range * 0.50
	var goal: Vector2 = target.pos + away * balanced_standoff + side * 190.0
	for ally in session.ships:
		if not ally.alive or ally.team != ship.team or ally.id == ship.id:
			continue
		var separation: Vector2 = ship.pos - ally.pos
		var distance: float = separation.length()
		if distance <= 0.01 or distance >= 300.0:
			continue
		goal += separation.normalized() * (300.0 - distance) * 0.80
	return goal


func apply_navigation_bias(session: Node, ship: Dictionary, tactical_goal: Vector2, navigation_point: Vector2) -> Vector2:
	if ship.team != "friendly" or session.waypoints.is_empty():
		return tactical_goal
	if String(ship.intent) == "path":
		# A declared Mission/Path action owns movement and goes to the point.
		return apply_cohesion_pressure(session, ship, navigation_point)
	var base_weight: float = {
		"formation": 0.08, "attack": 0.04, "wander": 0.05,
		"support": 0.03, "guard": 0.03, "defense": 0.06, "evade": 0.00,
		"retreat": 0.02, "flank": 0.02, "charge": 0.01
	}.get(String(ship.intent), 0.03)
	var discipline: float = float(ship.personality.get("discipline", 0.5))
	var weight: float = base_weight * lerpf(0.60, 1.0, discipline)
	var tactical_vector: Vector2 = tactical_goal - ship.pos
	var guide_vector: Vector2 = navigation_point - ship.pos
	if tactical_vector.length_squared() < 1.0 or guide_vector.length_squared() < 1.0:
		return apply_cohesion_pressure(session, ship, tactical_goal)
	# Non-path actions only borrow the route's direction.  They do not inherit
	# the route point's distance, so a far waypoint cannot drag combat AI away.
	guide_vector = guide_vector.normalized() * tactical_vector.length()
	var navigation_goal: Vector2 = ship.pos + tactical_vector.lerp(guide_vector, weight)
	return apply_cohesion_pressure(session, ship, navigation_goal)


func apply_cohesion_pressure(session: Node, ship: Dictionary, goal: Vector2) -> Vector2:
	if ship.team != "friendly":
		return goal
	var action_weight: float = {
		"path": 0.76, "formation": 0.92, "attack": 0.52, "wander": 0.58,
		"support": 0.54, "guard": 0.72, "defense": 0.78, "evade": 0.16,
		"retreat": 0.86, "flank": 0.12, "charge": 0.34
	}.get(String(ship.intent), 0.50)
	match String(ship.get("tactical_variant", "")):
		"skirmish": action_weight = 0.06
		"sniper": action_weight = 0.84
		"auxiliary", "wingman", "hold_ground": action_weight = 0.90
		"cover": action_weight = 0.82
	if String(ship.intent) == "charge":
		action_weight = lerpf(0.24, 0.48, float(ship.personality.get("discipline", 0.50)))
	var pull_vector := Vector2.ZERO
	var far_pressure := 0.0
	var nearby_relief := 0.0
	for ally in session.ships:
		if not ally.alive or ally.team != "friendly" or ally.id == ship.id:
			continue
		var offset: Vector2 = ally.pos - ship.pos
		var distance: float = maxf(1.0, offset.length())
		var pull: float = pow(clampf((distance - 210.0) / 620.0, 0.0, 1.0), 2.25)
		pull_vector += offset.normalized() * pull
		far_pressure += pull
		nearby_relief = maxf(nearby_relief, exp(-pow(distance / 175.0, 2.0)))
	if pull_vector.length_squared() < 0.001:
		return goal
	var combined_pressure: float = (1.0 - exp(-far_pressure)) * lerpf(1.0, 0.34, nearby_relief)
	return goal + pull_vector.normalized() * 260.0 * action_weight * combined_pressure


func formation_anchor(session: Node, ship: Dictionary, target: Dictionary, route: Dictionary) -> Vector2:
	var leader: Dictionary = formation_leader(session.ships, ship)
	if not leader.is_empty():
		var forward := Vector2.RIGHT.rotated(float(leader.heading))
		var side := Vector2(-forward.y, forward.x) * float(ship.flank_side)
		var spacing := lerpf(145.0, 78.0, float(ship.personality.get("discipline", 0.5)))
		return leader.pos - forward * spacing + side * spacing * 0.52
	if not target.is_empty():
		return target.pos + (ship.pos - target.pos).normalized() * 370.0
	if not session.waypoints.is_empty():
		return route.anchor
	return session._friendly_center() + Vector2.RIGHT * 120.0


func formation_leader(ships: Array[Dictionary], ship: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var best_score := -INF
	var own_rank: int = int(ship.get("formation_rank", 99))
	for other in ships:
		if not other.alive or other.team != "friendly" or other.id == ship.id:
			continue
		if int(other.get("formation_rank", 99)) >= own_rank:
			continue
		var distance: float = ship.pos.distance_to(other.pos)
		if distance > 680.0:
			continue
		var intent_bonus: float = {"formation": 220.0, "path": 180.0, "attack": 145.0, "charge": 120.0, "guard": 110.0, "wander": 65.0}.get(String(other.intent), 0.0)
		var score := intent_bonus - distance
		if score > best_score:
			best_score = score
			result = other
	return result


func threatened_ally(session: Node, ship: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var best_score := -INF
	for ally in session.ships:
		if not ally.alive or ally.team != "friendly" or ally.id == ship.id:
			continue
		var hull_loss: float = 1.0 - float(ally.hull) / maxf(1.0, float(ally.hull_max))
		var recent_damage: float = clampf(float(ally.get("recent_damage_taken", 0.0)) / maxf(1.0, float(ally.hull_max) * 0.25), 0.0, 1.0)
		var attackers := 0
		for enemy in session.ships:
			if enemy.alive and enemy.team != "friendly" and String(enemy.get("last_attack_target", "")) == String(ally.id) and session.sim_time - float(enemy.get("last_attack_time", -999.0)) < 4.0:
				attackers += 1
		var pressure: float = clampf(hull_loss * 0.42 + recent_damage * 0.38 + float(attackers) * 0.22, 0.0, 1.0)
		var score: float = pressure * 760.0 - ship.pos.distance_to(ally.pos) * 0.22
		if score > best_score:
			best_score = score
			result = {"ally": ally, "pressure": pressure, "attackers": attackers}
	return result


func attacker_of_ally(session: Node, ally: Dictionary, fallback: Dictionary) -> Dictionary:
	if ally.is_empty():
		return fallback
	var result: Dictionary = {}
	var best_score := -INF
	for enemy in session.ships:
		if not enemy.alive or enemy.team == "friendly":
			continue
		var attacks_ally: float = 1.0 if String(enemy.get("last_attack_target", "")) == String(ally.id) and session.sim_time - float(enemy.get("last_attack_time", -999.0)) < 4.0 else 0.0
		var score: float = attacks_ally * 500.0 + float(enemy.get("enemy_value", 0.12)) * 60.0 - enemy.pos.distance_to(ally.pos) * 0.08
		if score > best_score:
			best_score = score
			result = enemy
	return result if not result.is_empty() else fallback


func dense_friendly_anchor(session: Node, ship: Dictionary) -> Vector2:
	var best_position: Vector2 = session._friendly_center()
	var best_density := -INF
	for candidate in session.ships:
		if not candidate.alive or candidate.team != "friendly":
			continue
		var density := 0.0
		for ally in session.ships:
			if ally.alive and ally.team == "friendly":
				density += exp(-pow(candidate.pos.distance_to(ally.pos) / 380.0, 2.0))
		if density > best_density:
			best_density = density
			best_position = candidate.pos
	return best_position
