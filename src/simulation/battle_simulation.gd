class_name BattleSimulation
extends RefCounted

## Owns frame scheduling for one battle. Systems mutate the supplied session
## state through its domain methods; this keeps Node lifecycle out of combat
## orchestration and makes the order explicit for later fixed-step migration.

func update(session: Node, delta: float) -> void:
	var simulation_delta: float = delta * float(session.TIME_SCALES[session.time_scale_index]) * float(session.SIMULATION_RATE)
	session.sim_time += simulation_delta
	session.command_points = minf(session.COMMAND_MAX, session.command_points + session.COMMAND_RECOVERY * simulation_delta)
	session._update_command_preferences(simulation_delta)
	session._update_enemy_mode(simulation_delta)
	session.decision_clock -= simulation_delta
	if session.decision_clock <= 0.0:
		session.decision_clock = 0.85
		session._refresh_autonomous_intents()
	session._update_skills(simulation_delta)
	session.equipment_system.update(session, simulation_delta)
	session._try_auto_skills()
	update_ships(session, simulation_delta)
	session._update_projectiles(simulation_delta)
	session._update_lasers(simulation_delta)


func update_ships(session: Node, delta: float) -> void:
	for index in session.ships.size():
		var ship: Dictionary = session.ships[index]
		if not ship.alive:
			continue
		var target: Dictionary = session._tactical_target(ship, session._nearest_enemy(ship))
		if not target.is_empty():
			ship.last_target = String(target.id)
		session._update_route_progress(ship)
		var desired: Vector2 = session._desired_position(ship, target)
		session._steer_ship(ship, desired, delta)
		ship.energy = minf(float(ship.energy_max), float(ship.energy) + session.ENERGY_REGEN * float(ship.get("energy_regen_multiplier", 1.0)) * delta)
		var speed_ratio: float = float(ship.speed) / maxf(1.0, float(ship.top_speed))
		var movement_drain: float = (0.72 + speed_ratio * speed_ratio * 5.8) * float(ship.get("energy_drain_multiplier", 1.0))
		ship.energy = maxf(0.0, float(ship.energy) - movement_drain * delta)
		ship.energy_drain_rate = lerpf(float(ship.get("energy_drain_rate", 0.0)), movement_drain, 1.0 - exp(-1.4 * delta))
		ship.recent_damage_taken = maxf(0.0, float(ship.get("recent_damage_taken", 0.0)) * exp(-0.55 * delta))
		var weapon_cooldowns: Dictionary = ship.get("weapon_cooldowns", {})
		for weapon_id_variant in weapon_cooldowns.keys():
			var weapon_id := String(weapon_id_variant)
			weapon_cooldowns[weapon_id] = maxf(0.0, float(weapon_cooldowns[weapon_id]) - delta)
		ship.weapon_cooldowns = weapon_cooldowns
		session._update_energy_mode(ship)
		session._update_pressure_telemetry(ship, target, delta)
		session._update_team_state(ship, delta)
		ship.received_team_state = session._received_team_state(ship)
		session.ships[index] = ship
		if not target.is_empty():
			session._try_fire_weapons(index, target)
