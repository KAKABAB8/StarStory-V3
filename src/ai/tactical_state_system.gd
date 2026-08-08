class_name TacticalStateSystem
extends RefCounted

const SkillCatalogClass = preload("res://src/model/skill_catalog.gd")

## Produces the smoothed NPC telemetry consumed by tactical AI and the HUD.

func update_pressure_telemetry(session: Node, ship: Dictionary, target: Dictionary, delta: float) -> void:
	if ship.team != "friendly":
		return
	var combat_pressure: Dictionary = session._combat_pressure(ship, target)
	var energy_pressure: float = clampf((session._energy_reserve(ship) + 18.0 - float(ship.energy)) / maxf(1.0, float(ship.energy_max)), 0.0, 1.0)
	var closest_ally: float = INF
	for ally in session.ships:
		if ally.alive and ally.team == "friendly" and ally.id != ship.id:
			closest_ally = minf(closest_ally, ship.pos.distance_to(ally.pos))
	var cohesion_pressure: float = clampf((closest_ally - 180.0) / 560.0, 0.0, 1.0)
	var metrics: Dictionary = build_decision_metrics(session, ship, target, combat_pressure, energy_pressure, cohesion_pressure)
	var projectile_threat: Dictionary = session.projectile_system.assess_threats(session, ship)
	metrics.projectile_pressure = float(projectile_threat.pressure)
	metrics.imminent_projectile_pressure = float(projectile_threat.imminent)
	metrics.projectile_count = int(projectile_threat.count)
	metrics.dodge_direction = projectile_threat.dodge_direction
	metrics.defense_pressure = clampf(float(metrics.defense_pressure) * 0.58 + float(projectile_threat.pressure) * 0.42, 0.0, 1.0)
	var previous: Dictionary = ship.get("pressures", {})
	var defense_rate: float = 12.0 if float(projectile_threat.imminent) >= 0.18 else 3.2
	ship.pressures = {
		"defense": lerpf(float(previous.get("defense", 0.0)), float(metrics.defense_pressure), 1.0 - exp(-defense_rate * delta)),
		"attack": session._smooth_pressure(float(previous.get("attack", 0.0)), float(metrics.attack_pressure), delta),
		"energy": session._smooth_pressure(float(previous.get("energy", 0.0)), float(metrics.energy_pressure), delta),
		"cohesion": session._smooth_pressure(float(previous.get("cohesion", 0.0)), cohesion_pressure, delta)
	}
	ship.projectile_threat = projectile_threat
	ship.decision_metrics = metrics
	ship.pressure_initialized = true


func build_decision_metrics(session: Node, ship: Dictionary, target: Dictionary, combat_pressure: Dictionary, base_energy_pressure: float, team_distance_pressure: float) -> Dictionary:
	var hull_ratio: float = float(ship.hull) / maxf(1.0, float(ship.hull_max))
	var target_hull_ratio: float = 1.0 if target.is_empty() else float(target.hull) / maxf(1.0, float(target.hull_max))
	var distance: float = INF if target.is_empty() else ship.pos.distance_to(target.pos)
	var own_peak: float = maxf(0.01, float(ship.get("combat_curve", {}).get("peak_value", 1.0)))
	# This is deliberately a single-ship weapon window. Enemy output belongs to
	# defense pressure, while allied fire belongs to friendly_attack_score.
	# Neither enemy nor allied weapon curves may leak into weapon_advantage.
	var self_weapon_advantage: float = 0.0 if target.is_empty() else clampf(session._curve_value(ship, distance) / own_peak, 0.0, 1.0)
	var friendly_attacks := 0
	if not target.is_empty():
		for ally in session.ships:
			if ally.alive and ally.team == ship.team and String(ally.get("last_target", "")) == String(target.id) and session.sim_time - float(ally.get("last_attack_time", -999.0)) < 2.5:
				friendly_attacks += 1
	var friendly_attack_score: float = clampf(float(friendly_attacks) / 3.0, 0.0, 1.0)
	var skill_values: Dictionary = skill_readiness(session, ship)
	var hull_advantage: float = clampf((hull_ratio - target_hull_ratio + 1.0) * 0.5, 0.0, 1.0)
	var attack_pressure: float = clampf(self_weapon_advantage * 0.38 + float(skill_values.attack) * 0.18 + friendly_attack_score * 0.24 + hull_advantage * 0.20, 0.0, 1.0)
	var recent_damage_ratio: float = clampf(float(ship.get("recent_damage_taken", 0.0)) / maxf(1.0, float(ship.hull_max) * 0.32), 0.0, 1.0)
	var defense_pressure: float = clampf(float(combat_pressure.defense) * 0.48 + float(skill_values.defense_gap) * 0.14 + (1.0 - hull_ratio) * 0.20 + recent_damage_ratio * 0.18, 0.0, 1.0)
	var personality: Dictionary = ship.get("personality", {})
	var drain_horizon: float = lerpf(3.2, 6.5, float(personality.get("prudence", 0.5)))
	var active_skill_drain := 0.0
	for active_skill_id_variant in ship.get("equipped_skills", []):
		var active_skill_id: String = String(active_skill_id_variant)
		var active_state: Dictionary = ship.get("skill_states", {}).get(active_skill_id, {})
		if float(active_state.get("active_remaining", 0.0)) > 0.0:
			active_skill_drain += float(SkillCatalogClass.get_spec(active_skill_id).get("energy_per_second", 0.0)) * float(session.ENERGY_COST_MULTIPLIER)
	var estimated_cost: float = (float(ship.get("energy_drain_rate", 0.0)) + active_skill_drain) * drain_horizon
	var energy_remaining_score: float = clampf((float(ship.energy) - estimated_cost) / maxf(1.0, float(ship.energy_max)), 0.0, 1.0)
	var energy_pressure: float = clampf(base_energy_pressure * 0.45 + (1.0 - energy_remaining_score) * 0.55, 0.0, 1.0)
	var command_strength: float = float(ship.get("command_bias", 0.0))
	var aggression_drive: float = clampf(float(personality.get("aggression", 0.5)) + (attack_pressure - defense_pressure) * 0.42 + float(skill_values.general) * 0.16 - energy_pressure * 0.26 - team_distance_pressure * 0.14 + command_strength * 0.12, 0.0, 1.0)
	return {
		"attack_pressure": attack_pressure, "defense_pressure": defense_pressure, "energy_pressure": energy_pressure,
		"skill_pressure": float(skill_values.pressure), "skill_advantage": float(skill_values.general),
		"team_distance_pressure": team_distance_pressure, "command_strength": command_strength,
		"aggression_drive": aggression_drive, "weapon_advantage": self_weapon_advantage,
		"self_weapon_advantage": self_weapon_advantage,
		"friendly_attacks": friendly_attack_score, "hull_advantage": hull_advantage
	}


func skill_readiness(session: Node, ship: Dictionary) -> Dictionary:
	var equipped: Array = ship.get("equipped_skills", [])
	if equipped.is_empty():
		return {"general": 0.0, "attack": 0.0, "defense_gap": 0.45, "pressure": 0.45}
	var ready := 0.0
	var blocked := 0.0
	var attack_ready := 0.0
	var defense_ready := 0.0
	for skill_id_variant in equipped:
		var skill_id: String = String(skill_id_variant)
		var state: Dictionary = ship.skill_states.get(skill_id, {})
		var spec: Dictionary = SkillCatalogClass.get_spec(skill_id)
		var activation_cost := float(spec.get("energy_cost", float(spec.get("energy_per_second", 0.0)) * float(session.ENERGY_COST_MULTIPLIER) * 0.25))
		if skill_id == "barrage":
			activation_cost = float(ship.get("equipped_weapons", []).size() * 4)
		var usable: bool = float(state.get("cooldown", 0.0)) <= 0.0 and float(state.get("active_remaining", 0.0)) <= 0.0 and float(ship.energy) >= activation_cost + session._energy_reserve(ship)
		if usable:
			ready += 1.0
			if skill_id == "defense":
				defense_ready += 1.0
			elif skill_id in ["focus", "precision", "barrage", "blink"]:
				attack_ready += 1.0
		else:
			blocked += 1.0
	var count: float = float(equipped.size())
	var general: float = clampf((ready - blocked * 0.55) / count, -0.55, 1.0)
	var support_ready := 0.0
	for skill_id_variant in equipped:
		var support_id := String(skill_id_variant)
		var support_state: Dictionary = ship.skill_states.get(support_id, {})
		if support_id in ["repair", "taunt", "dispatch", "boost"] and float(support_state.get("cooldown", 0.0)) <= 0.0 and float(support_state.get("active_remaining", 0.0)) <= 0.0:
			support_ready += 1.0
	return {"general": general, "attack": attack_ready / count, "support": support_ready / count, "defense_gap": 1.0 - defense_ready / count, "pressure": clampf(blocked / count, 0.0, 1.0)}


func update_team_state(ships: Array[Dictionary], ship: Dictionary, delta: float) -> void:
	if ship.team != "friendly":
		return
	var pressures: Dictionary = ship.get("pressures", {})
	var friendly_count := 0
	for ally in ships:
		if ally.alive and ally.team == "friendly":
			friendly_count += 1
	# More surviving friendly ships create a bounded, diminishing morale bonus.
	# It is kept separate from organization: numbers feel safer, but do not
	# automatically make the fleet more coordinated.
	var numbers_morale: float = 0.32 * (1.0 - exp(-float(maxi(0, friendly_count - 1)) / 3.0))
	var mood_target: float = clampf(float(pressures.get("attack", 0.0)) - float(pressures.get("defense", 0.0)) - float(pressures.get("energy", 0.0)) * 0.65 + numbers_morale, -1.0, 1.0)
	var organization_target := 0.0
	match String(ship.intent):
		"formation", "path", "support", "guard": organization_target = 0.75
		"attack": organization_target = 0.45
		"defense": organization_target = 0.62
		"evade": organization_target = 0.20
		"retreat": organization_target = 0.58
		"charge": organization_target = -0.20
		"flank", "wander": organization_target = -0.72
	var previous: Dictionary = ship.get("team_state", {})
	var smoothing: float = 1.0 - exp(-1.25 * delta)
	ship.team_state = {
		"mood": lerpf(float(previous.get("mood", 0.0)), mood_target, smoothing),
		"organization": lerpf(float(previous.get("organization", 0.0)), organization_target, smoothing),
		"numbers_morale": numbers_morale
	}


func received_team_state(ships: Array[Dictionary], ship: Dictionary) -> Dictionary:
	var weighted := Vector2.ZERO
	var weight_sum := 0.0
	for ally in ships:
		if not ally.alive or ally.team != "friendly" or ally.id == ship.id:
			continue
		var distance: float = ship.pos.distance_to(ally.pos)
		var weight: float = exp(-pow(distance / 560.0, 2.0))
		var state: Dictionary = ally.get("team_state", {})
		weighted += Vector2(float(state.get("mood", 0.0)), float(state.get("organization", 0.0))) * weight
		weight_sum += weight
	if weight_sum <= 0.001:
		return {"mood": 0.0, "organization": 0.0}
	return {"mood": weighted.x / weight_sum, "organization": weighted.y / weight_sum}
