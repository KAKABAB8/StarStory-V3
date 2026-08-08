extends SceneTree

const BattleSessionScript = preload("res://src/battle/battle_session.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var session: BattleSession = BattleSessionScript.new()
	root.add_child(session)
	await process_frame
	var ship: Dictionary = session._get_ship("lin_ce")
	ship.pos = Vector2(0, 0)
	ship.energy = 80.0
	session.projectile_system.active.append({
		"team": "enemy", "pos": Vector2(-360, 5), "velocity": Vector2(520, 0),
		"remaining": 1.4, "damage": 14.0, "high_threat": true
	})
	var threat: Dictionary = session.projectile_system.assess_threats(session, ship)
	ship.projectile_threat = threat
	session._react_to_projectile_threat(ship)
	var reaction_ok: bool = float(threat.pressure) > 0.20 and float(threat.imminent) > 0.20 and float(ship.evade_burst_remaining) > 0.0 and Vector2(ship.evade_vector).length_squared() > 0.1 and String(ship.tactical_action) == "evade"
	ship.evade_burst_remaining = 0.0
	ship.evade_rebid_pending = true
	ship = session._immediate_npc_rebid(ship)
	var rebid_ok: bool = not bool(ship.get("evade_rebid_pending", true)) and String(ship.get("tactical_action", "")) in ["attack", "assist", "support", "retreat", "mission"]
	var valid: bool = reaction_ok and rebid_ok
	print("projectile threat smoke: %s" % ("PASS" if valid else "FAIL"))
	quit(0 if valid else 1)
