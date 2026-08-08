class_name FleetTacticalAI
extends RefCounted

## Chooses a tactical action only. Navigation, target acquisition and weapons
## consume the selected action in their own systems.

func choose_friendly(context: Dictionary) -> Dictionary:
	var ship: Dictionary = context.ship
	var target: Dictionary = context.target
	var personality: Dictionary = ship.get("personality", {})
	var hull_ratio: float = float(ship.hull) / maxf(1.0, float(ship.hull_max))
	var energy_ratio: float = float(ship.energy) / maxf(1.0, float(ship.energy_max))
	var aggression: float = float(personality.get("aggression", 0.50))
	var prudence: float = float(personality.get("prudence", 0.50))
	var coordination: float = float(personality.get("coordination", 0.50))
	var discipline: float = float(personality.get("discipline", 0.50))
	var metrics: Dictionary = context.get("metrics", {})
	var defense_pressure: float = float(metrics.get("defense_pressure", context.get("defense_pressure", 0.0)))
	var attack_pressure: float = float(metrics.get("attack_pressure", context.get("attack_pressure", 0.0)))
	var energy_pressure: float = float(metrics.get("energy_pressure", 0.0))
	var skill_pressure: float = float(metrics.get("skill_pressure", 0.0))
	var team_distance_pressure: float = float(metrics.get("team_distance_pressure", 0.0))
	var command_strength: float = float(metrics.get("command_strength", 0.0))
	var aggression_drive: float = float(metrics.get("aggression_drive", aggression))
	var range_data: Dictionary = context.get("range_data", {})
	var preferred_range: float = float(range_data.get("preferred_range", float(ship.long_range) * 0.68))
	var enemy_range: float = 0.0 if target.is_empty() else float(target.get("combat_curve", {}).get("max_range", 330.0))
	var distance: float = INF if target.is_empty() else ship.pos.distance_to(target.pos)
	var range_fit: float = 0.0 if target.is_empty() else 1.0 - clampf(absf(distance - preferred_range) / maxf(80.0, preferred_range * 0.72), 0.0, 1.0)
	var team_state: Dictionary = context.get("team_state", {})
	var received_mood: float = float(team_state.get("mood", 0.0))
	var received_organization: float = float(team_state.get("organization", 0.0))
	var threat_data: Dictionary = context.get("threat_data", {})
	var ally_threat: float = float(threat_data.get("pressure", 0.0))
	var flank_data: Dictionary = context.get("flank_opportunity", {})
	var flank_safety: float = float(flank_data.get("safety", 0.55))

	if energy_ratio < lerpf(0.15, 0.34, prudence) or energy_pressure > 0.90:
		return _result("retreat" if hull_ratio < 0.72 else "formation", "energy reserve is critical")

	var attack_score: float = attack_pressure * (0.52 + discipline * 0.18 + coordination * 0.10) * (0.58 + range_fit * 0.42) * (1.0 - defense_pressure * 0.34)
	var charge_score: float = attack_pressure * aggression_drive * (0.52 + aggression * 0.48) * (1.0 - defense_pressure * 0.62) * (1.0 - skill_pressure * 0.16)
	var charge_commitment: float = clampf((aggression_drive - 0.62) / 0.38, 0.0, 1.0)
	charge_score *= lerpf(0.12, 1.0, charge_commitment)
	if distance <= preferred_range * 0.72:
		charge_score *= 0.35
	var support_score: float = ally_threat * coordination * (0.56 + attack_pressure * 0.28) * (1.0 - defense_pressure * 0.22)
	var wander_score: float = attack_pressure * (0.42 + (1.0 - prudence) * 0.20) * (1.0 - defense_pressure * 0.46) + range_fit * 0.16
	var flank_score: float = attack_pressure * (0.34 + aggression_drive * 0.40 + (1.0 - coordination) * 0.18) * flank_safety
	flank_score -= team_distance_pressure * 0.13 + defense_pressure * 0.20
	var defense_score: float = defense_pressure * (0.58 + prudence * 0.34) + maxf(0.0, 1.0 - hull_ratio) * 0.18
	if distance < enemy_range * 0.98:
		defense_score += 0.16
	var evade_score: float = defense_pressure * (0.44 + aggression * 0.38) + maxf(0.0, 1.0 - hull_ratio) * 0.25
	if distance < enemy_range * 1.03:
		evade_score += 0.22
	var evade_emergency: float = clampf((defense_pressure - 0.58) / 0.42, 0.0, 1.0)
	if hull_ratio < 0.42:
		evade_emergency = maxf(evade_emergency, 0.70)
	evade_score *= lerpf(0.16, 1.0, evade_emergency)
	var retreat_score: float = (1.0 - hull_ratio) * (0.50 + prudence * 0.30) + energy_pressure * 0.28 + team_distance_pressure * 0.28
	var guard_score: float = ally_threat * coordination * (0.62 + prudence * 0.16) + defense_pressure * 0.08
	var formation_score: float = discipline * 0.34 + team_distance_pressure * 0.42 + received_organization * 0.12
	if not bool(context.get("has_formation_leader", false)):
		formation_score *= 0.72
	var path_score: float = discipline * 0.16 + team_distance_pressure * 0.10

	var command_intent: String = String(context.get("command_intent", ""))
	if not command_intent.is_empty():
		var command_scores := {
			"attack": attack_score, "charge": charge_score, "support": support_score, "wander": wander_score, "flank": flank_score,
			"defense": defense_score, "evade": evade_score, "retreat": retreat_score, "guard": guard_score,
			"path": path_score, "formation": formation_score
		}
		if command_scores.has(command_intent):
			# A command is a strong, continuously decaying bid bonus, never a lock.
			command_scores[command_intent] = float(command_scores[command_intent]) + command_strength * 0.75
			attack_score = float(command_scores.attack)
			charge_score = float(command_scores.charge)
			support_score = float(command_scores.support)
			wander_score = float(command_scores.wander)
			flank_score = float(command_scores.flank)
			defense_score = float(command_scores.defense)
			evade_score = float(command_scores.evade)
			retreat_score = float(command_scores.retreat)
			guard_score = float(command_scores.guard)
			path_score = float(command_scores.path)
			formation_score = float(command_scores.formation)

	charge_score += received_mood * 0.14
	attack_score += received_mood * 0.08 + received_organization * 0.06
	flank_score += received_mood * 0.12 - received_organization * 0.12
	evade_score -= received_mood * 0.08
	retreat_score -= received_mood * 0.10
	support_score += received_organization * 0.12
	guard_score += received_organization * 0.16
	formation_score += received_organization * 0.12

	var scores := {
		"attack": attack_score, "charge": charge_score, "support": support_score, "wander": wander_score, "flank": flank_score,
		"defense": defense_score, "evade": evade_score, "retreat": retreat_score, "guard": guard_score,
		"path": path_score, "formation": formation_score
	}
	var selected := "attack"
	var best := -INF
	for action in ["guard", "support", "evade", "retreat", "defense", "flank", "charge", "attack", "wander", "formation", "path"]:
		if float(scores[action]) > best:
			best = float(scores[action])
			selected = action
	return _result(selected, "score %.0f%% / aggressive %.0f%%" % [best * 100.0, aggression_drive * 100.0])


func _result(intent: String, reason: String) -> Dictionary:
	return {"intent": intent, "reason": reason}


func choose_enemy(ship: Dictionary, target: Dictionary) -> String:
	var distance: float = ship.pos.distance_to(target.pos)
	var hull_ratio: float = float(ship.hull) / maxf(1.0, float(ship.hull_max))
	if hull_ratio < 0.27 and distance < 260.0:
		return "evade"
	return "charge" if distance > 245.0 else "wander"
