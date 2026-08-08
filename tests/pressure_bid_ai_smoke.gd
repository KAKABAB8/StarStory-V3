extends SceneTree

const BattleSessionScript = preload("res://src/battle/battle_session.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var session: BattleSession = BattleSessionScript.new()
	root.add_child(session)
	await process_frame
	for index in session.ships.size():
		var ship: Dictionary = session.ships[index]
		if ship.team != "friendly":
			continue
		ship.ai_profile = "npc_pressure_bid"
		ship.hull = float(ship.hull_max) * 0.32
		ship.recent_damage_taken = float(ship.hull_max) * 0.20
		ship.decision_metrics = {
			"weapon_advantage": 0.35, "friendly_attacks": 0.25, "hull_advantage": 0.25,
			"defense_pressure": 0.92, "energy_pressure": 0.40, "team_distance_pressure": 0.35
		}
		session.ships[index] = ship
	for tick in 5:
		session._refresh_autonomous_intents()
	var valid := true
	var signal_emitted := false
	for ship in session.ships:
		if ship.team != "friendly":
			continue
		var state: Dictionary = ship.get("pressure_bid_state", {})
		var field: Dictionary = state.get("signal_field", {})
		valid = valid and String(ship.get("ai_profile", "")) == "npc_pressure_bid"
		valid = valid and String(ship.get("tactical_action", "")) in ["attack", "assist", "support", "retreat", "evade", "mission"]
		valid = valid and not String(ship.get("tactical_variant", "")).is_empty()
		valid = valid and state.get("plan", []).size() == 2
		valid = valid and ship.get("decision_metrics", {}).has("organization_pressure")
		signal_emitted = signal_emitted or float(field.get("retreat_assist", 0.0)) > 0.0
	valid = valid and signal_emitted
	session.selected_ship_ids = ["lin_ce"]
	session.commands.apply_action("lin_ce", "attack", "sniper", 1.0)
	session._refresh_autonomous_intents()
	var commanded: Dictionary = session._get_ship("lin_ce")
	valid = valid and String(commanded.intent) == "attack" and String(commanded.tactical_variant) == "sniper"
	session.player_command_system.update_preferences(session, 5.0)
	session._refresh_autonomous_intents()
	commanded = session._get_ship("lin_ce")
	valid = valid and String(commanded.tactical_action) == "attack" and String(commanded.tactical_variant) == "sniper" and float(commanded.command_bias) > 0.90
	var emergency_index: int = session._ship_index("lin_ce")
	var emergency: Dictionary = session.ships[emergency_index]
	emergency.hull = float(emergency.hull_max) * 0.03
	emergency.energy = 0.0
	emergency.recent_damage_taken = float(emergency.hull_max) * 0.50
	emergency.command_action = "attack"
	emergency.command_intent = "attack"
	emergency.command_variant = "sniper"
	emergency.command_bias = 1.0
	emergency.decision_metrics = {
		"self_weapon_advantage": 0.0, "weapon_advantage": 0.0, "friendly_attacks": 0.0,
		"hull_advantage": 0.0, "defense_pressure": 1.0, "team_distance_pressure": 1.0
	}
	emergency.pressure_bid_state.inertia = {}
	emergency.pressure_bid_state.last_action = "retreat"
	emergency.pressure_bid_state.momentum = 0.0
	emergency.pressure_bid_state.stress = 1.0
	session.ships[emergency_index] = emergency
	session._refresh_autonomous_intents()
	emergency = session._get_ship("lin_ce")
	valid = valid and String(emergency.tactical_action) == "retreat"
	print("pressure bid AI smoke: %s" % ("PASS" if valid else "FAIL"))
	quit(0 if valid else 1)
