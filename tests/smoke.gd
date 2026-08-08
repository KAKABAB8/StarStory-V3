extends SceneTree

const DemoScene = preload("res://scenes/battle/battle_demo.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var demo = DemoScene.instantiate()
	root.add_child(demo)
	var session: Node = demo.session
	var command_facade_ok: bool = session.commands != null and session.commands.session == session
	var loadout: LoadoutPanel = demo.get_node("CanvasLayer/BattleHUD/LoadoutPanel")
	var skill_panel: SkillPanel = demo.get_node("CanvasLayer/BattleHUD/SkillPanel")
	var hud: BattleHUD = demo.get_node("CanvasLayer/BattleHUD")
	var battle_input: BattleInput = demo.get_node("BattleInput")
	var skill_button := hud.find_child("SkillButton", true, false) as Button
	var loadout_button := hud.find_child("LoadoutButton", true, false) as Button
	skill_button.pressed.emit()
	var skill_button_ok: bool = skill_panel.visible and not loadout.visible
	loadout_button.pressed.emit()
	var loadout_button_ok: bool = loadout.visible and not skill_panel.visible
	loadout.hide()
	if session.enemy_mode != "standard":
		session.commands.toggle_enemy_mode()
	hud.reset_requested.emit()
	var reset_ok: bool = session.enemy_mode == "standard" and session._alive_enemy_kind("standard") == 3
	var query_source: Dictionary = session._get_ship("lin_ce")
	var select_click := InputEventMouseButton.new()
	select_click.button_index = MOUSE_BUTTON_LEFT
	select_click.pressed = true
	select_click.position = session._world_to_screen(query_source.pos)
	battle_input._unhandled_input(select_click)
	var typed_selection_ok: bool = session.selected_ship_id == "lin_ce"
	var query_target: Dictionary = session.battle_queries.nearest_enemy(session.ships, query_source)
	var queries_ok: bool = not query_target.is_empty() and session.battle_queries.alive_count(session.ships, "friendly") == 5
	var target_spec: Dictionary = WeaponCatalog.get_spec(String(query_source.equipped_weapons[0]))
	var target_probe_source: Dictionary = query_source.duplicate(true)
	target_probe_source.pos = query_target.pos + Vector2(48.0, 0.0)
	var combat_target: Dictionary = session.combat_system.select_target(session, target_probe_source, target_spec)
	var target_selection_ok: bool = not combat_target.is_empty() and combat_target.team == "enemy"
	var pressure: Dictionary = session.tactical_pressure_system.combat_pressure(session, query_source, query_target)
	var pressure_system_ok: bool = float(pressure.defense) >= 0.0 and float(pressure.defense) <= 0.96 and float(pressure.attack) >= 0.0 and float(pressure.attack) <= 0.96
	var energy_probe: Dictionary = query_source.duplicate(true)
	energy_probe.energy = 0.0
	energy_probe.intent = "charge"
	session.energy_system.update_mode(energy_probe)
	var energy_system_ok: bool = String(energy_probe.energy_mode) == "conserve" and String(energy_probe.intent) == "formation" and session.energy_system.reserve(energy_probe) > 20.0
	var route_probe: Dictionary = {"pos": Vector2.ZERO, "route_index": 0}
	var route_points: Array[Vector2] = [Vector2.ZERO, Vector2(100.0, 0.0)]
	session.navigation_system.update_route_progress(route_probe, route_points)
	var route_data: Dictionary = session.navigation_system.route_anchor(route_probe, route_points, Vector2(420.0, 0.0))
	var navigation_system_ok: bool = int(route_probe.route_index) == 1 and Vector2(route_data.anchor).is_equal_approx(Vector2(100.0, 0.0))
	var tactical_goal: Vector2 = session.tactical_navigation_system.desired_position(session, query_source, query_target)
	var tactical_navigation_ok: bool = is_finite(tactical_goal.x) and is_finite(tactical_goal.y)
	var readiness: Dictionary = session.tactical_state_system.skill_readiness(session, query_source)
	var tactical_state_ok: bool = readiness.has("general") and readiness.has("pressure")
	var self_metrics_before: Dictionary = session.tactical_state_system.build_decision_metrics(session, query_source, query_target, pressure, 0.0, 0.0)
	var saved_ships: Array[Dictionary] = session.ships.duplicate(true)
	for ship_index in session.ships.size():
		var curve_probe: Dictionary = session.ships[ship_index]
		if String(curve_probe.id) != String(query_source.id):
			curve_probe.combat_curve = {"step": 25.0, "max_range": 5000.0, "values": [9999.0, 9999.0], "peak_range": 25.0, "peak_value": 9999.0}
			session.ships[ship_index] = curve_probe
	var target_curve_probe: Dictionary = query_target.duplicate(true)
	target_curve_probe.combat_curve = {"step": 25.0, "max_range": 5000.0, "values": [9999.0, 9999.0], "peak_range": 25.0, "peak_value": 9999.0}
	var self_metrics_after: Dictionary = session.tactical_state_system.build_decision_metrics(session, query_source, target_curve_probe, pressure, 0.0, 0.0)
	var weapon_self_only_ok: bool = is_equal_approx(float(self_metrics_before.self_weapon_advantage), float(self_metrics_after.self_weapon_advantage))
	session.ships = saved_ships
	session.waypoints.clear()
	var enemy_route_probe: Dictionary = query_target.duplicate(true)
	enemy_route_probe.intent = "wander"
	var enemy_goal_without_route: Vector2 = session.tactical_navigation_system.desired_position(session, enemy_route_probe, query_source)
	session.waypoints.append(enemy_route_probe.pos + Vector2(1800.0, 900.0))
	var enemy_goal_with_route: Vector2 = session.tactical_navigation_system.desired_position(session, enemy_route_probe, query_source)
	var enemy_ignores_friendly_route: bool = enemy_goal_with_route.is_equal_approx(enemy_goal_without_route)
	var charge_probe: Dictionary = query_source.duplicate(true)
	charge_probe.intent = "charge"
	var local_tactical_goal: Vector2 = charge_probe.pos + Vector2(300.0, 0.0)
	var distant_route_goal: Vector2 = charge_probe.pos + Vector2(0.0, 1200.0)
	var softly_biased_goal: Vector2 = session.tactical_navigation_system.apply_navigation_bias(session, charge_probe, local_tactical_goal, distant_route_goal)
	var route_bias_ratio: float = softly_biased_goal.distance_to(local_tactical_goal) / maxf(1.0, distant_route_goal.distance_to(local_tactical_goal))
	var route_bias_ok: bool = route_bias_ratio < 0.15
	session.waypoints.clear()
	var evade_probe: Dictionary = session._get_ship("han_lie").duplicate(true)
	evade_probe.pos = Vector2.ZERO
	evade_probe.heading = 0.0
	evade_probe.speed = 0.0
	evade_probe.energy = 60.0
	evade_probe.intent = "evade"
	evade_probe.gear = 0
	evade_probe.evade_burst_remaining = 0.42
	ShipSteering.step(evade_probe, Vector2(1000.0, 0.0), 1.0, session.GEAR_SPEED, [])
	var speed_tiers_ok: bool = session.GEAR_SPEED.size() == 4 and float(session.GEAR_SPEED[2]) == 88.0 and float(session.GEAR_SPEED[0]) < float(session.GEAR_SPEED[1]) and float(session.GEAR_SPEED[1]) < float(session.GEAR_SPEED[2]) and float(session.GEAR_SPEED[2]) < float(session.GEAR_SPEED[3]) and int(session._recommended_gear("charge")) == 2 and int(session._recommended_gear("retreat")) == 2
	var evade_sprint_ok: bool = int(session._recommended_gear("evade", 0.5, 1.0)) == 3 and float(evade_probe.speed) > float(session.GEAR_SPEED[2])
	var precision_probe: Dictionary = query_source.duplicate(true)
	precision_probe.equipped_skills = ["precision"]
	precision_probe.skill_states = {"precision": {"cooldown": 0.0, "active_remaining": 0.0}}
	precision_probe.energy = precision_probe.energy_max
	precision_probe.decision_metrics = {"aggression_drive": 1.0, "energy_pressure": 0.0}
	precision_probe.received_team_state = {"organization": 1.0}
	var precision_range: float = float(precision_probe.combat_curve.get("max_range", precision_probe.long_range))
	var precision_target: Dictionary = query_target.duplicate(true)
	precision_target.pos = precision_probe.pos + Vector2.RIGHT * precision_range * 1.41
	var precision_far_blocked: bool = session.skill_decider.choose(precision_probe, precision_target, 0.0, 1.0, session.sim_time).is_empty()
	precision_target.pos = precision_probe.pos + Vector2.RIGHT * precision_range * 1.20
	var precision_near_allowed: bool = session.skill_decider.choose(precision_probe, precision_target, 0.0, 1.0, session.sim_time) == "precision"
	var precision_range_gate_ok: bool = precision_far_blocked and precision_near_allowed
	var single_morale_ship: Dictionary = query_source.duplicate(true)
	single_morale_ship.team_state = {"mood": 0.0, "organization": 0.0}
	single_morale_ship.pressures = {"attack": 0.0, "defense": 0.0, "energy": 0.0}
	var single_morale_fleet: Array[Dictionary] = [single_morale_ship]
	session.tactical_state_system.update_team_state(single_morale_fleet, single_morale_ship, 10.0)
	var many_morale_ship: Dictionary = query_source.duplicate(true)
	many_morale_ship.team_state = {"mood": 0.0, "organization": 0.0}
	many_morale_ship.pressures = {"attack": 0.0, "defense": 0.0, "energy": 0.0}
	var many_morale_fleet: Array[Dictionary] = [many_morale_ship]
	for morale_index in 4:
		var ally_morale_probe: Dictionary = query_source.duplicate(true)
		ally_morale_probe.id = "morale_%d" % morale_index
		many_morale_fleet.append(ally_morale_probe)
	session.tactical_state_system.update_team_state(many_morale_fleet, many_morale_ship, 10.0)
	var numbers_morale_ok: bool = float(many_morale_ship.team_state.mood) > float(single_morale_ship.team_state.mood) and float(many_morale_ship.team_state.numbers_morale) > 0.0
	var expected_actions := ["attack", "charge", "support", "wander", "flank", "defense", "evade", "retreat", "guard", "path", "formation"]
	var action_catalog_ok: bool = session.INTENTS.size() == expected_actions.size() and session.INTENT_GROUPS.size() == 3
	for action_id in expected_actions:
		action_catalog_ok = action_catalog_ok and action_id in session.INTENTS
		var action_probe: Dictionary = query_source.duplicate(true)
		action_probe.intent = String(action_id)
		var action_goal: Vector2 = session.tactical_navigation_system.desired_position(session, action_probe, query_target)
		action_catalog_ok = action_catalog_ok and is_finite(action_goal.x) and is_finite(action_goal.y)
	var guard_ally_index: int = session._ship_index("han_lie")
	var guard_ally: Dictionary = session.ships[guard_ally_index]
	guard_ally.recent_damage_taken = float(guard_ally.hull_max) * 0.32
	session.ships[guard_ally_index] = guard_ally
	var attacker_index: int = session._ship_index(String(query_target.id))
	var attacker: Dictionary = session.ships[attacker_index]
	attacker.last_attack_target = String(guard_ally.id)
	attacker.last_attack_time = session.sim_time
	session.ships[attacker_index] = attacker
	var guard_probe: Dictionary = query_source.duplicate(true)
	guard_probe.intent = "guard"
	var guard_target: Dictionary = session._tactical_target(guard_probe, query_target)
	var guard_target_ok: bool = String(guard_target.get("id", "")) == String(query_target.id)
	var guard_goal: Vector2 = session.tactical_navigation_system.guard_standoff_goal(guard_probe, guard_ally, guard_target)
	var guard_standoff: float = float(guard_probe.combat_curve.max_range) * 0.56 + float(guard_target.combat_curve.max_range) * 0.44
	var guard_position_ok: bool = absf(guard_goal.distance_to(guard_target.pos) - guard_standoff) < 0.1
	var crowd_a: Dictionary = guard_target.duplicate(true)
	crowd_a.id = "crowd_a"
	crowd_a.pos = Vector2(1400.0, 650.0)
	crowd_a.intent = "charge"
	crowd_a.navigation_lane = -1.0
	var crowd_b: Dictionary = crowd_a.duplicate(true)
	crowd_b.id = "crowd_b"
	crowd_b.navigation_lane = 1.0
	session.ships.append(crowd_a)
	session.ships.append(crowd_b)
	var crowd_target: Dictionary = query_source.duplicate(true)
	crowd_target.pos = Vector2(700.0, 650.0)
	var crowd_goals_split: bool = not session.tactical_navigation_system.desired_position(session, crowd_a, crowd_target).is_equal_approx(session.tactical_navigation_system.desired_position(session, crowd_b, crowd_target))
	session.ships.pop_back()
	session.ships.pop_back()
	var mode_event := InputEventKey.new()
	mode_event.keycode = KEY_M
	mode_event.pressed = true
	battle_input._unhandled_input(mode_event)
	var input_mode_ok: bool = session.enemy_mode == "standard"
	var path_down := InputEventMouseButton.new()
	path_down.button_index = MOUSE_BUTTON_LEFT
	path_down.pressed = true
	path_down.position = Vector2(1000, 850)
	battle_input._unhandled_input(path_down)
	var path_up := InputEventMouseButton.new()
	path_up.button_index = MOUSE_BUTTON_LEFT
	path_up.pressed = false
	path_up.position = path_down.position
	battle_input._unhandled_input(path_up)
	var input_path_ok: bool = session.waypoints.is_empty()
	loadout.apply_drop("lin_ce", "weapon", 0, {"kind": "weapon", "id": "rail_lance"})
	var lin: Dictionary = session._get_ship("lin_ce")
	var weapon_installed: bool = String(lin.equipped_weapons[0]) == "rail_lance"
	loadout.apply_drop("lin_ce", "npc", -1, {"kind": "npc", "id": "han_lie", "npc_id": "han_lie"})
	lin = session._get_ship("lin_ce")
	var npc_installed: bool = String(lin.npc_id) == "han_lie"
	# Bring the inspected ship into the tactical viewport before simulating a click.
	session.camera_center = lin.pos
	var command_click := InputEventMouseButton.new()
	command_click.button_index = MOUSE_BUTTON_RIGHT
	command_click.pressed = true
	command_click.position = session._world_to_screen(lin.pos)
	battle_input._unhandled_input(command_click)
	hud.refresh()
	lin = session._get_ship("lin_ce")
	hud._show_action_variants("support")
	var action_menu_ok: bool = hud.command_menu.visible and hud.command_action_body.get_child_count() == 7 and hud.command_variant_body.get_child_count() >= 4 and hud.command_hover_action == "support"
	hud._apply_menu_variant("support", "cover", 0.75)
	lin = session._get_ship("lin_ce")
	var command_control_ok: bool = session.menu_ship_id.is_empty() and String(lin.command_intent) == "guard" and String(lin.command_variant) == "cover" and float(lin.command_lock_time) == 0.0 and float(lin.command_time) == 24.0
	var first_enemy: Dictionary = {}
	for ship in session.ships:
		if ship.team == "enemy":
			first_enemy = ship
			break
	var hull_before: float = float(first_enemy.hull)
	session.combat_system.fire_laser(session, lin, first_enemy, 1.0, 7.0, Color.WHITE, 1.0, 0.1)
	var damaged_enemy: Dictionary = session._get_ship(String(first_enemy.id))
	var combat_damage_ok: bool = float(damaged_enemy.hull) == hull_before - 7.0 and session.laser_traces.size() == 1
	var shield_victim_index: int = session._ship_index("lin_ce")
	var shield_source_index: int = session._ship_index(String(first_enemy.id))
	var shield_victim: Dictionary = session.ships[shield_victim_index]
	var shield_source: Dictionary = session.ships[shield_source_index]
	var saved_victim_pos: Vector2 = shield_victim.pos
	var saved_source_pos: Vector2 = shield_source.pos
	var saved_hull: float = float(shield_victim.hull)
	var saved_defense_state: Dictionary = shield_victim.skill_states.defense.duplicate(true)
	shield_source.pos = Vector2(800.0, 1300.0)
	shield_victim.pos = Vector2(1100.0, 1300.0)
	shield_victim.defense_facing = PI
	shield_victim.skill_states.defense = {"cooldown": 15.0, "active_remaining": 4.0}
	session.ships[shield_source_index] = shield_source
	session.ships[shield_victim_index] = shield_victim
	session.projectile_system.reset(session)
	var projectile_spec: Dictionary = WeaponCatalog.get_spec("pulse_laser")
	var projectile_spawned: bool = session.projectile_system.spawn(session, shield_source, shield_victim, projectile_spec, 1.0, 10.0)
	for projectile_step in 8:
		session._update_projectiles(0.1)
	var shielded_victim: Dictionary = session._get_ship("lin_ce")
	var shield_damage_ok: bool = absf(float(shielded_victim.hull) - (saved_hull - 2.0)) < 0.01 and session.projectiles.is_empty() and session.projectile_system.free.size() >= 1
	shielded_victim.pos = saved_victim_pos
	shielded_victim.hull = saved_hull
	shielded_victim.skill_states.defense = saved_defense_state
	shield_source = session._get_ship(String(first_enemy.id))
	shield_source.pos = saved_source_pos
	session.ships[shield_victim_index] = shielded_victim
	session.ships[shield_source_index] = shield_source
	session._rebuild_combat_curve(shielded_victim)
	for _step in 40:
		session.battle_simulation.update(session, 0.1)
	var friendlies := 0
	var standard_enemies := 0
	for ship in session.ships:
		if ship.team == "friendly":
			friendlies += 1
		elif String(ship.get("enemy_kind", "standard")) == "standard":
			standard_enemies += 1
	session._toggle_enemy_mode()
	var swarm_live: int = session._alive_enemy_kind("swarm")
	var standard_after_toggle: int = session._alive_enemy_kind("standard")
	session._cycle_tactical_layer()
	var layer_valid: bool = session.tactical_layer == "team_mood"
	var valid := command_facade_ok and skill_button_ok and loadout_button_ok and reset_ok and typed_selection_ok and queries_ok and target_selection_ok and pressure_system_ok and energy_system_ok and navigation_system_ok and tactical_navigation_ok and tactical_state_ok and weapon_self_only_ok and enemy_ignores_friendly_route and route_bias_ok and speed_tiers_ok and evade_sprint_ok and precision_range_gate_ok and numbers_morale_ok and action_catalog_ok and guard_target_ok and guard_position_ok and crowd_goals_split and action_menu_ok and input_mode_ok and input_path_ok and weapon_installed and npc_installed and command_control_ok and combat_damage_ok and projectile_spawned and shield_damage_ok and friendlies == 5 and standard_enemies == 3 and swarm_live >= 1 and standard_after_toggle == 0 and layer_valid
	if not valid:
		print({
			"command_facade": command_facade_ok, "skill_button": skill_button_ok, "loadout_button": loadout_button_ok,
			"reset": reset_ok, "typed_selection": typed_selection_ok,
			"queries": queries_ok, "target_selection": target_selection_ok, "pressure": pressure_system_ok,
			"energy": energy_system_ok, "navigation": navigation_system_ok, "tactical_navigation": tactical_navigation_ok,
			"tactical_state": tactical_state_ok, "weapon_self_only": weapon_self_only_ok, "enemy_route": enemy_ignores_friendly_route,
			"route_bias": route_bias_ok, "speed_tiers": speed_tiers_ok, "evade_sprint": evade_sprint_ok,
			"precision_gate": precision_range_gate_ok, "numbers_morale": numbers_morale_ok,
			"action_catalog": action_catalog_ok, "guard_target": guard_target_ok, "guard_position": guard_position_ok, "crowd_split": crowd_goals_split, "action_menu": action_menu_ok,
			"input_mode": input_mode_ok, "input_path": input_path_ok,
			"weapon": weapon_installed, "npc": npc_installed, "command": command_control_ok,
			"combat": combat_damage_ok, "projectile_spawned": projectile_spawned, "shield": shield_damage_ok, "friendlies": friendlies, "standard": standard_enemies,
			"swarm": swarm_live, "standard_after": standard_after_toggle, "layer": layer_valid
		})
	print("fleet refactor smoke: %s" % ("PASS" if valid else "FAIL"))
	quit(0 if valid else 1)
