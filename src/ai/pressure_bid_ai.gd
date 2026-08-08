class_name PressureBidAI
extends RefCounted

## A stateful friendly-fleet AI built around pressure aggregation, team signals,
## action auctions and per-action tactical variants.  The state is stored on
## each ship so save/restore and HUD inspection do not depend on this object.

const DECISION_STEP := 0.85
const SIGNAL_HOLD_THRESHOLD := 1.70
const SIGNAL_RADIUS := 680.0

const ACTION_TO_INTENTS := {
	"attack": ["attack", "charge", "wander"],
	"assist": ["support", "formation"],
	"support": ["support", "guard"],
	"retreat": ["retreat", "defense"],
	"evade": ["evade"],
	"mission": ["path"]
}


func choose(session: BattleSession, ship: Dictionary) -> Dictionary:
	var target: Dictionary = session._nearest_enemy(ship)
	if not target.is_empty():
		var range_data: Dictionary = session._range_assessment(ship, target)
		ship.preferred_range = float(range_data.get("preferred_range", ship.get("preferred_range", 330.0)))
		ship.charge_range = float(range_data.get("charge_range", 150.0))
	var state: Dictionary = _state(ship)
	var personality: Dictionary = ship.get("personality", {})
	var aggression: float = float(personality.get("aggression", 0.50))
	var prudence: float = float(personality.get("prudence", 0.50))
	var coordination: float = float(personality.get("coordination", 0.50))
	var discipline: float = float(personality.get("discipline", 0.50))
	var adaptability: float = clampf(float(personality.get("adaptability", 0.35 + (1.0 - discipline) * 0.45)), 0.0, 1.0)
	var sanity: float = clampf(float(personality.get("san", 0.45 + discipline * 0.45)), 0.0, 1.0)
	var metrics: Dictionary = ship.get("decision_metrics", {})
	var received_team: Dictionary = session._received_team_state(ship)
	var hull_ratio: float = float(ship.hull) / maxf(1.0, float(ship.hull_max))
	var energy_ratio: float = float(ship.energy) / maxf(1.0, float(ship.energy_max))
	var skill: Dictionary = session._skill_readiness(ship)
	var threat: Dictionary = session.tactical_navigation_system.threatened_ally(session, ship)
	var team_hull_ratio: float = _team_hull_ratio(session, ship)
	var projectile_pressure: float = float(metrics.get("projectile_pressure", 0.0))
	var imminent_projectile_pressure: float = float(metrics.get("imminent_projectile_pressure", 0.0))
	var mobility: float = clampf(float(ship.get("top_speed", 90.0)) / 120.0, 0.0, 1.2)

	var attack_pressure: float = clampf(
		float(metrics.get("self_weapon_advantage", metrics.get("weapon_advantage", 0.0))) * 0.30
		+ float(skill.get("attack", 0.0)) * 0.17
		+ float(metrics.get("friendly_attacks", 0.0)) * 0.20
		+ float(metrics.get("hull_advantage", 0.5)) * 0.18
		+ clampf((float(received_team.get("mood", 0.0)) + 1.0) * 0.5, 0.0, 1.0) * 0.15,
		0.0, 1.0
	)
	var defense_pressure: float = clampf(
		float(metrics.get("defense_pressure", 0.0)) * 0.30
		+ projectile_pressure * 0.34
		+ imminent_projectile_pressure * 0.20
		+ float(skill.get("defense_gap", 0.5)) * 0.06
		+ (1.0 - hull_ratio) * 0.16
		+ clampf(float(ship.get("recent_damage_taken", 0.0)) / maxf(1.0, float(ship.hull_max) * 0.22), 0.0, 1.0) * 0.12
		+ clampf(-float(received_team.get("mood", 0.0)), 0.0, 1.0) * 0.06,
		0.0, 1.0
	)
	var drain_horizon: float = lerpf(3.0, 7.0, prudence)
	var projected_energy: float = float(ship.energy) - float(ship.get("energy_drain_rate", 0.0)) * drain_horizon
	var energy_pressure: float = clampf(
		(1.0 - energy_ratio) * 0.48
		+ (1.0 - clampf(projected_energy / maxf(1.0, float(ship.energy_max)), 0.0, 1.0)) * 0.52,
		0.0, 1.0
	)
	var organization_pressure: float = clampf(
		float(metrics.get("team_distance_pressure", 0.0)) * 0.40
		+ (1.0 - team_hull_ratio) * 0.22
		+ clampf(-float(received_team.get("organization", 0.0)), 0.0, 1.0) * 0.20
		+ float(threat.get("pressure", 0.0)) * 0.12
		- float(ship.get("command_bias", 0.0)) * 0.14
		- float(skill.get("general", 0.0)) * 0.06,
		0.0, 1.0
	)

	state = _update_internal_drives(state, ship, attack_pressure, defense_pressure, received_team, sanity, personality)
	state = _update_outgoing_signals(state, attack_pressure, defense_pressure, organization_pressure, skill, coordination)
	ship.pressure_bid_state = state
	var signals: Dictionary = _received_signals(session, ship)
	var energy_readiness: float = 1.0 - energy_pressure
	var momentum: float = float(state.momentum)
	var stress: float = float(state.stress)
	var low_team_pressure_response: float = 1.0 - organization_pressure
	var assist_signal: float = maxf(float(signals.attack_assist), float(signals.retreat_assist) * 0.72)
	var support_signal: float = maxf(float(signals.retreat_assist), float(signals.attack_assist) * 0.52)
	var has_mission: float = 1.0 if bool(ship.get("has_manual_target", false)) or not session.waypoints.is_empty() else 0.0

	var bids := {
		"attack": attack_pressure * 0.56 + energy_readiness * 0.22 + momentum * 0.15 + aggression * 0.10 - defense_pressure * 0.22,
		"assist": assist_signal * (0.38 + low_team_pressure_response * 0.22) + energy_readiness * 0.14 + (1.0 - organization_pressure) * 0.14 + coordination * 0.15 + float(skill.get("support", 0.0)) * 0.22,
		"support": support_signal * (0.46 + low_team_pressure_response * 0.18) + organization_pressure * 0.22 + coordination * 0.18 + float(threat.get("pressure", 0.0)) * 0.18 + float(skill.get("support", 0.0)) * 0.24,
		"retreat": defense_pressure * 0.62 + energy_pressure * 0.27 + prudence * 0.12 + stress * 0.10 - attack_pressure * aggression * 0.12,
		"evade": defense_pressure * 0.42 + projectile_pressure * 0.18 + mobility * 0.10 - energy_pressure * 0.18,
		"mission": has_mission * (0.50 + discipline * 0.24) + (1.0 - defense_pressure) * 0.10 + (1.0 - organization_pressure) * 0.08
	}
	var command_intent: String = String(ship.get("command_intent", ""))
	var command_action: String = _action_for_intent(command_intent)
	if not command_action.is_empty():
		bids[command_action] = float(bids[command_action]) + float(ship.get("command_bias", 0.0)) * 0.70

	var inertia: Dictionary = state.get("inertia", {})
	for action_variant in bids.keys():
		var action: String = String(action_variant)
		var decay: float = 0.24 if action == String(state.last_action) else 0.36
		inertia[action] = maxf(0.0, float(inertia.get(action, 0.0)) - DECISION_STEP * decay)
		bids[action] = float(bids[action]) + float(inertia[action])
	var ranking: Array[String] = _rank_actions(bids)
	var selected_action: String = ranking[0]
	var runner_up_bid: float = float(bids[ranking[1]]) if ranking.size() > 1 else 0.0
	var last_action: String = String(state.last_action)
	if not last_action.is_empty() and last_action != selected_action:
		var response_threshold: float = runner_up_bid * lerpf(0.22, 0.04, adaptability) + stress * 0.08
		if float(bids[selected_action]) - float(bids.get(last_action, 0.0)) < response_threshold:
			selected_action = last_action
	var switched: bool = not last_action.is_empty() and last_action != selected_action
	inertia[selected_action] = minf(0.72, float(inertia.get(selected_action, 0.0)) + (0.28 if switched else 0.10))
	state.inertia = inertia
	state.last_action = selected_action
	state.stress = clampf(float(state.stress) + (0.18 + (1.0 - adaptability) * 0.10 if switched else 0.0), 0.0, 1.0)

	var variant: Dictionary = _choose_variant(selected_action, ship, target, state, {
		"attack": attack_pressure, "defense": defense_pressure, "energy": energy_pressure,
		"organization": organization_pressure, "signals": signals, "skill": skill
	})
	ship.intent = String(variant.intent)
	ship.tactical_action = selected_action
	ship.tactical_variant = String(variant.name)
	if String(variant.name) in ["skirmish", "sniper"]:
		ship.preferred_range = float(ship.get("combat_curve", {}).get("max_range", ship.preferred_range)) * (0.96 if String(variant.name) == "skirmish" else 0.92)
	ship.tactical_plan = state.plan.duplicate()
	ship.weapon_silent = String(variant.name) == "stealth"
	ship.skill_use_bias = float(variant.get("skill_bias", 0.0))
	ship.subjective_momentum = float(state.momentum)
	ship.psychological_stress = float(state.stress)
	ship.pressure_bid_state = state
	ship.decision_metrics = metrics.merged({
		"attack_pressure": attack_pressure, "defense_pressure": defense_pressure,
		"energy_pressure": energy_pressure, "organization_pressure": organization_pressure,
		"projectile_pressure": projectile_pressure, "imminent_projectile_pressure": imminent_projectile_pressure,
		"subjective_momentum": float(state.momentum), "psychological_stress": float(state.stress),
		"attack_assist_signal": float(signals.attack_assist), "retreat_assist_signal": float(signals.retreat_assist),
		"action_bids": bids.duplicate(true)
	}, true)
	ship.decision = "%s / %s  bid %.0f%%" % [selected_action.to_upper(), String(variant.label), float(bids[selected_action]) * 100.0]
	if session.behavior_tree_system != null:
		session.behavior_tree_system.record_pressure_bid(session, ship, {
			"pressures": {"attack": attack_pressure, "defense": defense_pressure, "energy": energy_pressure, "organization": organization_pressure},
			"signals": signals, "action_bids": bids, "variant_bids": variant.get("debug_bids", {}),
			"selected_action": selected_action, "selected_variant": String(variant.name)
		})
	if ship.gear_lock <= 0.0:
		ship.gear = int(variant.gear)
	return ship


func _state(ship: Dictionary) -> Dictionary:
	var state: Dictionary = ship.get("pressure_bid_state", {}).duplicate(true)
	if state.is_empty():
		state = {
			"momentum": 0.38,
			"stress": 0.08,
			"last_action": "",
			"last_attack_time": float(ship.get("last_attack_time", -999.0)),
			"inertia": {},
			"signal_hold": {"attack_assist": 0.0, "retreat_assist": 0.0},
			"signal_field": {"attack_assist": 0.0, "retreat_assist": 0.0},
			"plan": _default_plan(ship)
		}
	return state


func _update_internal_drives(state: Dictionary, ship: Dictionary, attack_pressure: float, defense_pressure: float, team: Dictionary, sanity: float, personality: Dictionary) -> Dictionary:
	var prior_action: String = String(state.get("last_action", ""))
	var low_momentum_action: float = 1.0 if prior_action in ["support", "assist", "mission"] else 0.0
	var high_momentum_action: float = 1.0 if prior_action in ["attack", "retreat"] else 0.0
	var attacked_since_last: float = 1.0 if float(ship.get("last_attack_time", -999.0)) > float(state.get("last_attack_time", -999.0)) else 0.0
	var cooldown_load := 0.0
	var equipped: Array = ship.get("equipped_skills", [])
	for skill_id_variant in equipped:
		var skill_state: Dictionary = ship.get("skill_states", {}).get(String(skill_id_variant), {})
		if float(skill_state.get("cooldown", 0.0)) > 0.0:
			cooldown_load += 1.0 / maxf(1.0, float(equipped.size()))
	var team_growth: float = clampf((float(team.get("mood", 0.0)) + float(team.get("organization", 0.0)) + 2.0) * 0.25, 0.0, 1.0)
	var temperament: float = float(personality.get("aggression", 0.5)) * 0.55 + float(personality.get("discipline", 0.5)) * 0.45
	var momentum_delta: float = (team_growth * 0.07 + low_momentum_action * 0.08 + attacked_since_last * 0.14 + temperament * 0.05) - (cooldown_load * 0.10 + clampf(float(ship.get("recent_damage_taken", 0.0)) / maxf(1.0, float(ship.hull_max) * 0.25), 0.0, 1.0) * 0.17 + high_momentum_action * 0.08)
	state.momentum = clampf(float(state.get("momentum", 0.38)) + momentum_delta * DECISION_STEP, 0.0, 1.0)
	state.last_attack_time = float(ship.get("last_attack_time", -999.0))
	var stress_gain: float = defense_pressure * lerpf(0.11, 0.22, 1.0 - sanity)
	var stress_relief: float = sanity * 0.12 + clampf(float(team.get("organization", 0.0)), 0.0, 1.0) * 0.05
	state.stress = clampf(float(state.get("stress", 0.08)) + (stress_gain - stress_relief) * DECISION_STEP, 0.0, 1.0)
	return state


func _update_outgoing_signals(state: Dictionary, attack: float, defense: float, organization: float, skill: Dictionary, coordination: float) -> Dictionary:
	var hold: Dictionary = state.signal_hold
	var field: Dictionary = state.signal_field
	var attack_desire: float = clampf(attack * 0.52 + float(skill.get("attack", 0.0)) * 0.18 + organization * 0.10 + coordination * 0.20, 0.0, 1.0)
	var retreat_desire: float = clampf(defense * 0.58 + float(skill.get("defense_gap", 0.5)) * 0.12 + organization * 0.12 + coordination * 0.18, 0.0, 1.0)
	for signal_name in ["attack_assist", "retreat_assist"]:
		var desire: float = attack_desire if signal_name == "attack_assist" else retreat_desire
		hold[signal_name] = clampf(float(hold.get(signal_name, 0.0)) + (DECISION_STEP if desire >= 0.56 else -DECISION_STEP * 1.35), 0.0, 4.0)
		field[signal_name] = float(field.get(signal_name, 0.0)) * exp(-0.62 * DECISION_STEP)
		if float(hold[signal_name]) >= SIGNAL_HOLD_THRESHOLD:
			field[signal_name] = maxf(float(field[signal_name]), desire)
	state.signal_hold = hold
	state.signal_field = field
	return state


func _received_signals(session: BattleSession, ship: Dictionary) -> Dictionary:
	var result := {"attack_assist": 0.0, "retreat_assist": 0.0}
	for ally in session.ships:
		if not ally.alive or ally.team != ship.team or ally.id == ship.id:
			continue
		var distance: float = ship.pos.distance_to(ally.pos)
		if distance > SIGNAL_RADIUS:
			continue
		var falloff: float = exp(-pow(distance / (SIGNAL_RADIUS * 0.62), 2.0))
		var ally_field: Dictionary = ally.get("pressure_bid_state", {}).get("signal_field", {})
		result.attack_assist = maxf(float(result.attack_assist), float(ally_field.get("attack_assist", 0.0)) * falloff)
		result.retreat_assist = maxf(float(result.retreat_assist), float(ally_field.get("retreat_assist", 0.0)) * falloff)
	return result


func _rank_actions(bids: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for action_variant in bids.keys():
		var action: String = String(action_variant)
		var inserted := false
		for index in result.size():
			if float(bids[action]) > float(bids[result[index]]):
				result.insert(index, action)
				inserted = true
				break
		if not inserted:
			result.append(action)
	return result


func _choose_variant(action: String, ship: Dictionary, target: Dictionary, state: Dictionary, pressure: Dictionary) -> Dictionary:
	var p: Dictionary = ship.get("personality", {})
	var aggression: float = float(p.get("aggression", 0.5))
	var prudence: float = float(p.get("prudence", 0.5))
	var coordination: float = float(p.get("coordination", 0.5))
	var momentum: float = float(state.momentum)
	var stress: float = float(state.stress)
	var speed_value: float = float(ship.get("top_speed", 90.0)) / 110.0
	var plan: Array = state.plan
	var variants: Dictionary = {}
	var self_weapon_advantage: float = float(ship.get("decision_metrics", {}).get("self_weapon_advantage", ship.get("decision_metrics", {}).get("weapon_advantage", 0.0)))
	match action:
		"attack":
			variants = {
				"assault": float(pressure.attack) * 0.48 + prudence * 0.16 + _plan_bonus(plan, "assault"),
				"charge": aggression * 0.38 + momentum * 0.30 + (1.0 - float(pressure.energy)) * 0.18 + speed_value * 0.14 + _plan_bonus(plan, "charge"),
				"skirmish": speed_value * 0.28 + aggression * 0.16 + (1.0 - coordination) * 0.18 + (1.0 - stress) * 0.08 + self_weapon_advantage * 0.20 + _plan_bonus(plan, "skirmish"),
				"sniper": prudence * 0.26 + coordination * 0.22 + float(pressure.skill.get("attack", 0.0)) * 0.16 + self_weapon_advantage * 0.24 + _plan_bonus(plan, "sniper")
			}
		"retreat":
			variants = {
				"withdraw": float(pressure.defense) * 0.35 + prudence * 0.24 + _plan_bonus(plan, "withdraw"),
				"evade": stress * 0.32 + speed_value * 0.30 + float(pressure.defense) * 0.24 + _plan_bonus(plan, "evade"),
				"breakaway": speed_value * 0.34 + aggression * 0.16 + (1.0 - float(pressure.energy)) * 0.12 + _plan_bonus(plan, "breakaway"),
				"hold_ground": prudence * 0.28 + coordination * 0.26 + (1.0 - float(pressure.energy)) * 0.18 + _plan_bonus(plan, "hold_ground")
			}
		"evade":
			variants = {"evade": float(pressure.defense) * 0.42 + stress * 0.26 + speed_value * 0.24 + _plan_bonus(plan, "evade")}
		"support":
			variants = {
				"fire_support": float(pressure.attack) * 0.30 + coordination * 0.28 + momentum * 0.18 + _plan_bonus(plan, "fire_support"),
				"cover": float(pressure.signals.retreat_assist) * 0.38 + coordination * 0.36 + _plan_bonus(plan, "cover")
			}
		"assist":
			variants = {
				"auxiliary": float(pressure.skill.get("general", 0.0)) * 0.26 + momentum * 0.28 + coordination * 0.30 + _plan_bonus(plan, "auxiliary"),
				"wingman": coordination * 0.42 + float(pressure.organization) * 0.24 + _plan_bonus(plan, "wingman")
			}
		_:
			variants = {
				"stealth": (1.0 - float(pressure.defense)) * 0.30 + prudence * 0.22 + _plan_bonus(plan, "stealth"),
				"mission": 0.40 + _plan_bonus(plan, "mission")
			}
	var commanded_variant: String = String(ship.get("command_variant", ""))
	if commanded_variant in variants:
		# Precise commands compete in the same action-variant vote. They receive
		# a large decaying preference, but survival or resource pressure can win.
		variants[commanded_variant] = float(variants[commanded_variant]) + float(ship.get("command_bias", 0.0)) * 0.55
	var best_name := "mission"
	var best_score := -INF
	for name_variant in variants.keys():
		var name: String = String(name_variant)
		if float(variants[name]) > best_score:
			best_score = float(variants[name])
			best_name = name
	var result: Dictionary = _variant_spec(best_name)
	result.debug_bids = variants.duplicate(true)
	return result


func _variant_spec(name: String) -> Dictionary:
	return {
		"assault": {"name": name, "label": "攻坚", "intent": "attack", "gear": 1, "skill_bias": 0.06},
		"charge": {"name": name, "label": "冲锋", "intent": "charge", "gear": 2, "skill_bias": 0.24},
		"skirmish": {"name": name, "label": "游击", "intent": "wander", "gear": 2, "skill_bias": 0.02},
		"sniper": {"name": name, "label": "狙击", "intent": "attack", "gear": 1, "skill_bias": 0.16},
		"withdraw": {"name": name, "label": "撤退", "intent": "retreat", "gear": 2, "skill_bias": 0.02},
		"evade": {"name": name, "label": "闪避", "intent": "evade", "gear": 3, "skill_bias": -0.08},
		"breakaway": {"name": name, "label": "穿插", "intent": "evade", "gear": 2, "skill_bias": 0.0},
		"hold_ground": {"name": name, "label": "坚守", "intent": "defense", "gear": 1, "skill_bias": 0.15},
		"fire_support": {"name": name, "label": "火力", "intent": "support", "gear": 1, "skill_bias": 0.10},
		"cover": {"name": name, "label": "援护", "intent": "guard", "gear": 2, "skill_bias": 0.14},
		"auxiliary": {"name": name, "label": "辅助", "intent": "support", "gear": 1, "skill_bias": 0.38},
		"wingman": {"name": name, "label": "僚机", "intent": "formation", "gear": 1, "skill_bias": 0.04},
		"stealth": {"name": name, "label": "潜行", "intent": "path", "gear": 0, "skill_bias": -0.30},
		"mission": {"name": name, "label": "任务", "intent": "path", "gear": 1, "skill_bias": 0.0}
	}.get(name, {"name": "mission", "label": "任务", "intent": "path", "gear": 1, "skill_bias": 0.0})


func _default_plan(ship: Dictionary) -> Array[String]:
	var profile_plan: Array = ship.get("tactical_plan", [])
	if profile_plan.size() >= 2:
		return [String(profile_plan[0]), String(profile_plan[1])]
	var p: Dictionary = ship.get("personality", {})
	if float(p.get("coordination", 0.5)) >= 0.78:
		return ["cover", "wingman"]
	if float(p.get("aggression", 0.5)) >= 0.72:
		return ["charge", "skirmish"]
	return ["assault", "hold_ground"]


func _plan_bonus(plan: Array, variant: String) -> float:
	return 0.24 if variant in plan else 0.0


func _action_for_intent(intent: String) -> String:
	if intent.is_empty():
		return ""
	for action_variant in ACTION_TO_INTENTS.keys():
		var action: String = String(action_variant)
		if intent in ACTION_TO_INTENTS[action]:
			return action
	return ""


func _team_hull_ratio(session: BattleSession, ship: Dictionary) -> float:
	var current := 0.0
	var maximum := 0.0
	for ally in session.ships:
		if ally.alive and ally.team == ship.team:
			current += float(ally.hull)
			maximum += float(ally.hull_max)
	return 1.0 if maximum <= 0.0 else clampf(current / maximum, 0.0, 1.0)
