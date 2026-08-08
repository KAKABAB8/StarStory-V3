class_name CombatSystem
extends RefCounted

const WeaponCatalogClass = preload("res://src/model/weapon_catalog.gd")

func rebuild_combat_curve(ship: Dictionary) -> void:
	var step := 25.0
	var max_range := 0.0
	for weapon_id_variant in ship.get("equipped_weapons", []):
		var spec: Dictionary = WeaponCatalogClass.get_spec(String(weapon_id_variant))
		if not spec.is_empty():
			max_range = maxf(max_range, weapon_range(ship, spec))
	var values: Array[float] = []
	var damage_band := clampi(int(floor(float(ship.hull) / maxf(1.0, float(ship.hull_max)) * 4.0)), 0, 4)
	var operational_factor: float = 0.70 + 0.075 * damage_band
	var peak_value := -1.0
	var peak_range := 80.0
	for distance_index in range(int(ceil(max_range / step)) + 1):
		var distance: float = distance_index * step
		var value := 0.0
		for weapon_id_variant in ship.get("equipped_weapons", []):
			var spec: Dictionary = WeaponCatalogClass.get_spec(String(weapon_id_variant))
			if not spec.is_empty():
				value += weapon_advantage_output(ship, spec, distance)
		value *= operational_factor
		values.append(value)
		if distance >= 80.0 and value > peak_value:
			peak_value = value
			peak_range = distance
	ship.curve_damage_band = damage_band
	ship.combat_curve = {"step": step, "max_range": max_range, "values": values, "peak_range": peak_range, "peak_value": maxf(0.01, peak_value)}


func weapon_range(ship: Dictionary, spec: Dictionary) -> float:
	var states: Dictionary = ship.get("skill_states", {})
	var precision: Dictionary = states.get("precision", {})
	var skill_multiplier := 1.45 if float(precision.get("active_remaining", 0.0)) > 0.0 else 1.0
	return float(spec.range) * float(ship.get("weapon_range_multiplier", 1.0)) * skill_multiplier


func weapon_accuracy(ship: Dictionary, spec: Dictionary, distance: float) -> float:
	var current_range := weapon_range(ship, spec)
	if distance > current_range:
		return 0.0
	var precision: Dictionary = ship.get("skill_states", {}).get("precision", {})
	var accuracy_range := current_range * (1.62 if float(precision.get("active_remaining", 0.0)) > 0.0 else 1.0)
	return lerpf(float(spec.accuracy_near), float(spec.accuracy_far), clampf(distance / maxf(1.0, accuracy_range), 0.0, 1.0)) * float(ship.combat_scale)


func weapon_expected_output(ship: Dictionary, spec: Dictionary, distance: float) -> float:
	return weapon_advantage_output(ship, spec, distance)


## Distance advantage used by both AI and tactical fields. Every equipped slot
## contributes independently, so duplicate weapons and mixed ranges stack.
func weapon_advantage_output(ship: Dictionary, spec: Dictionary, distance: float) -> float:
	# The range profile is a broad hump: close fighting carries positioning risk,
	# while maximum-range shots are low-confidence. DPS sets the peak height;
	# shell speed and shot damage only shift the peak inside 50–60% range.
	var sustained_dps := weapon_damage(ship, spec) / maxf(0.05, float(spec.cooldown))
	return weapon_accuracy(ship, spec, distance) * sustained_dps * weapon_range_efficiency(ship, spec, distance)


func weapon_range_efficiency(ship: Dictionary, spec: Dictionary, distance: float) -> float:
	var current_range: float = weapon_range(ship, spec)
	if current_range <= 0.0 or distance > current_range:
		return 0.0
	var dps: float = float(spec.damage) / maxf(0.05, float(spec.cooldown))
	var shell_speed: float = projectile_speed(spec)
	var speed_bias: float = clampf((shell_speed - 545.0) / 175.0, -1.0, 1.0)
	var damage_bias: float = clampf((float(spec.damage) - 8.0) / 10.0, -1.0, 1.0)
	var dps_bias: float = clampf((dps - 8.0) / 20.0, -1.0, 1.0)
	var peak_ratio: float = clampf(0.55 + speed_bias * 0.025 + damage_bias * 0.015 - dps_bias * 0.010, 0.50, 0.60)
	var ratio: float = clampf(distance / current_range, 0.0, 1.0)
	if ratio <= peak_ratio:
		var rise: float = ratio / maxf(0.01, peak_ratio)
		return lerpf(0.30, 1.0, rise * rise * (3.0 - 2.0 * rise))
	var fall: float = (ratio - peak_ratio) / maxf(0.01, 1.0 - peak_ratio)
	var fall_shape: float = lerpf(1.20, 0.82, maxf(0.0, speed_bias))
	return lerpf(1.0, 0.10, pow(fall, fall_shape))


func projectile_speed(spec: Dictionary) -> float:
	# Explicit weapon speeds keep weapon identity meaningful. Older content can
	# still use the range-derived fallback.
	if spec.has("projectile_speed"):
		return float(spec.projectile_speed)
	return lerpf(410.0, 680.0, clampf(float(spec.get("range", 300.0)) / 650.0, 0.0, 1.0)) * 1.30


func weapon_damage(ship: Dictionary, spec: Dictionary) -> float:
	var multiplier: float = float(ship.get("ranged_damage_multiplier", 1.0)) if float(spec.range) >= 450.0 else float(ship.get("close_damage_multiplier", 1.0))
	return float(spec.damage) * multiplier


func curve_value(ship: Dictionary, distance: float) -> float:
	var curve: Dictionary = ship.get("combat_curve", {})
	var values: Array = curve.get("values", [])
	if values.is_empty() or distance > float(curve.get("max_range", 0.0)):
		return 0.0
	var step: float = float(curve.get("step", 25.0))
	var position := distance / step
	var lower := clampi(int(floor(position)), 0, values.size() - 1)
	var upper := mini(lower + 1, values.size() - 1)
	return lerpf(float(values[lower]), float(values[upper]), position - float(lower))


func range_assessment(ship: Dictionary, target: Dictionary) -> Dictionary:
	var cautiousness: float = float(ship.get("personality", {}).get("prudence", 0.50))
	var own_curve: Dictionary = ship.get("combat_curve", {})
	var target_curve: Dictionary = target.get("combat_curve", {})
	var max_range: float = maxf(float(own_curve.get("max_range", 0.0)), float(target_curve.get("max_range", 0.0)))
	var best_score := -INF
	var preferred_range: float = float(own_curve.get("peak_range", 220.0))
	for distance_index in range(int(ceil(max_range / 25.0)) + 1):
		var distance: float = distance_index * 25.0
		var own_value: float = curve_value(ship, distance)
		if own_value <= 0.01:
			continue
		var enemy_value: float = curve_value(target, distance)
		var score: float = own_value - enemy_value * lerpf(0.55, 1.35, cautiousness)
		if score > best_score:
			best_score = score
			preferred_range = distance
	var current_distance: float = ship.pos.distance_to(target.pos)
	var own_now: float = curve_value(ship, current_distance)
	var enemy_now: float = curve_value(target, current_distance)
	var normalization: float = maxf(0.01, float(own_curve.get("peak_value", 1.0)) + float(target_curve.get("peak_value", 1.0)))
	return {"preferred_range": preferred_range, "charge_range": float(own_curve.get("peak_range", 150.0)), "own_now": own_now, "enemy_now": enemy_now, "advantage": clampf((own_now - enemy_now) / normalization, -1.0, 1.0)}


func update_lasers(laser_traces: Array[Dictionary], delta: float) -> void:
	for index in range(laser_traces.size() - 1, -1, -1):
		var laser: Dictionary = laser_traces[index]
		laser.time = float(laser.time) - delta
		if laser.time <= 0.0:
			laser_traces.remove_at(index)
		else:
			laser_traces[index] = laser


## Resolves a visual trace and its damage in one place.  Session supplies RNG,
## skill state and the authoritative ship collection.
func fire_laser(session: Node, source: Dictionary, target: Dictionary, hit_chance: float, damage: float, color: Color, width: float, trace_time: float) -> bool:
	var hit: bool = session.rng.randf() < hit_chance
	var end: Vector2 = target.pos
	if not hit:
		end += Vector2(session.rng.randf_range(-25.0, 25.0), session.rng.randf_range(-25.0, 25.0))
	var trace_color: Color = color if hit else Color("aaaaaa")
	if trace_time > 0.0:
		session.laser_traces.append({"from": source.pos, "to": end, "time": trace_time, "color": trace_color, "width": width, "hit": hit})
	if not hit:
		return false
	source.last_attack_time = session.sim_time
	for index in session.ships.size():
		if String(session.ships[index].id) != String(target.id):
			continue
		var victim: Dictionary = session.ships[index]
		var final_damage := damage
		if source.team == "friendly" and session._skill_active(source, "focus") and bool(victim.get("attacked_friendly", false)):
			final_damage *= 1.75
		if victim.team == "friendly" and session._skill_active(victim, "defense"):
			var shield_forward := Vector2.RIGHT.rotated(float(victim.get("defense_facing", victim.heading)))
			var incoming_from: Vector2 = source.pos - victim.pos
			if incoming_from.length_squared() > 0.01 and shield_forward.dot(incoming_from.normalized()) >= 0.0:
				final_damage *= 0.20
		final_damage *= 1.0 - clampf(float(victim.get("damage_reduction", 0.0)), 0.0, 0.90)
		if source.team == "enemy" and victim.team == "friendly":
			source.attacked_friendly = true
			source.last_attacked_friendly_time = session.sim_time
		victim.hull = maxf(0.0, float(victim.hull) - final_damage)
		victim.recent_damage_taken = float(victim.get("recent_damage_taken", 0.0)) + final_damage
		session._record_damage_number(victim, final_damage)
		session.equipment_system.record_damage(victim, final_damage)
		if source.team == "friendly":
			victim.last_friendly_attack_time = session.sim_time
		var new_damage_band: int = clampi(int(floor(float(victim.hull) / maxf(1.0, float(victim.hull_max)) * 4.0)), 0, 4)
		if new_damage_band != int(victim.get("curve_damage_band", 4)):
			session._rebuild_combat_curve(victim)
		if victim.hull <= 0.0:
			victim.alive = false
			victim.speed = 0.0
			session.ship_destroyed.emit(Vector2(victim.pos))
			session._add_log("%s destroyed." % victim.name)
		session.ships[index] = victim
		return true
	return false


## Scores legal weapon targets using immediate threat, range efficiency,
## finishing opportunity and short-lived fleet coordination signals.
func select_target(session: Node, source: Dictionary, spec: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var best_score := -INF
	var organization: float = float(session._received_team_state(source).get("organization", 0.0))
	var weapon_range_value: float = session._weapon_range(source, spec)
	for enemy in session.ships:
		if not enemy.alive or enemy.team == source.team:
			continue
		var distance: float = source.pos.distance_to(enemy.pos)
		if distance > weapon_range_value or not session._has_clear_line(source.pos, enemy.pos):
			continue
		var current_threat: float = session._curve_value(enemy, distance)
		var hull_ratio: float = float(enemy.hull) / maxf(1.0, float(enemy.hull_max))
		var finish_value: float = 1.0 - hull_ratio
		var archetype_value: float = clampf(float(enemy.get("enemy_value", 0.12)), 0.0, 1.0)
		var proximity: float = 1.0 - clampf(distance / maxf(1.0, weapon_range_value), 0.0, 1.0)
		var score: float = current_threat * 0.48 + proximity * 0.21 + finish_value * 0.12 + archetype_value * 0.05
		if String(spec.get("target_priority", "")) == "low_hull":
			score += finish_value * 0.42
		elif String(spec.get("target_priority", "")) == "high_value":
			score += archetype_value * 0.42
		var relation_adjust: float = organization * 0.03
		if String(source.intent) == "support":
			relation_adjust += 0.02
		elif String(source.intent) in ["flank", "charge"]:
			relation_adjust -= 0.02
		var attacked_friendly: bool = session.sim_time - float(enemy.get("last_attacked_friendly_time", -999.0)) < 3.0
		var attacked_self: bool = String(enemy.get("last_attack_target", "")) == String(source.id) and session.sim_time - float(enemy.get("last_attack_time", -999.0)) < 3.0
		if attacked_friendly or attacked_self:
			score += maxf(0.03, 0.08 + relation_adjust)
		# Taunt is deliberately a target-selection nudge, rather than a hard lock.
		score += float(enemy.get("target_priority_bonus", 0.0)) * 0.26
		if session.sim_time - float(enemy.get("last_friendly_attack_time", -999.0)) < 2.5:
			score += maxf(0.03, 0.08 + relation_adjust)
		if score > best_score:
			best_score = score
			result = enemy
	return result


func has_clear_line(from: Vector2, to: Vector2, obstacles: Array) -> bool:
	for obstacle in obstacles:
		if segment_intersects_rect(from, to, obstacle.rect.grow(8.0)):
			return false
	return true


func segment_intersects_circle(from: Vector2, to: Vector2, center: Vector2, radius: float) -> bool:
	var segment: Vector2 = to - from
	var length_squared: float = segment.length_squared()
	if length_squared <= 0.001:
		return from.distance_to(center) <= radius
	var projection: float = clampf((center - from).dot(segment) / length_squared, 0.0, 1.0)
	return from.lerp(to, projection).distance_to(center) <= radius


func segment_intersects_rect(from: Vector2, to: Vector2, rect: Rect2) -> bool:
	if rect.has_point(from) or rect.has_point(to):
		return true
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for index in corners.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(from, to, corners[index], corners[(index + 1) % corners.size()])
		if hit != null:
			return true
	return false
