class_name NPCTacticalAI
extends RefCounted

## NPC action adapter. It is deliberately separate from BattleSession so NPC
## behavior can be replaced by a new AI without touching presentation or rules.

func choose(session: BattleSession, ship: Dictionary) -> Dictionary:
	var target := session._nearest_enemy(ship)
	if target.is_empty():
		return ship
	var prior_intent: String = String(ship.intent)
	var range_data: Dictionary = session._range_assessment(ship, target)
	var combat_pressure: Dictionary = ship.get("pressures", {}) if bool(ship.get("pressure_initialized", false)) else session._combat_pressure(ship, target)
	var metrics: Dictionary = ship.get("decision_metrics", {})
	ship.preferred_range = float(range_data.get("preferred_range", 330.0))
	ship.charge_range = float(range_data.get("charge_range", 150.0))
	var threat_data: Dictionary = session.tactical_navigation_system.threatened_ally(session, ship)
	var decision: Dictionary = session.tactical_ai.choose_friendly({
		"ship": ship, "target": target, "ally": threat_data.get("ally", session._lowest_hull_ally(ship)), "threat_data": threat_data,
		"has_formation_leader": not session._formation_leader(ship).is_empty(), "range_data": range_data,
		"nearby_enemy_count": session._nearby_count(ship, "enemy", 520.0), "nearby_ally_count": session._nearby_count(ship, "friendly", 520.0),
		"defense_pressure": float(combat_pressure.defense), "attack_pressure": float(combat_pressure.attack),
		"team_state": session._received_team_state(ship), "metrics": metrics, "command_intent": String(ship.get("command_intent", ""))
	})
	ship.intent = decision.intent
	ship.decision = "%s: %s" % [session.INTENT_NAMES[ship.intent], decision.reason]
	if session.behavior_tree_system != null:
		session.behavior_tree_system.record_legacy(session, ship, decision)
	if prior_intent != String(ship.intent):
		session._mark_flash(ship, "intent")
		session._mark_flash(ship, session._factor_for_intent(String(ship.intent)))
	if ship.gear_lock <= 0.0:
		ship.gear = session._recommended_gear(String(ship.intent), float(metrics.get("aggression_drive", float(ship.personality.get("aggression", 0.5)))), float(metrics.get("energy_pressure", 0.0)))
	return ship
