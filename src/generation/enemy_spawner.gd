class_name EnemySpawner
extends RefCounted

const SWARM_MAX := 10
const DRONE_NEST_MAX_DRONES := 18
const DRONE_NEST_COOLDOWN := 11.5

var drone_serial := 0

func enter_swarm_mode(session: BattleSession) -> void:
	remove_enemy_kind(session, "standard")
	if session._alive_enemy_kind("swarm") == 0:
		spawn_swarm_cluster(session, session.rng.randi_range(1, 3))
	session.swarm_spawn_clock = 1.4


func enter_standard_mode(session: BattleSession) -> void:
	remove_enemy_kind(session, "swarm")
	add_standard_enemy_roster(session)
	session.swarm_spawn_clock = 2.0

func update(session: BattleSession, delta: float) -> void:
	_update_drone_nests(session, delta)
	if session.enemy_mode != "swarm":
		return
	session.swarm_spawn_clock -= delta
	if session.swarm_spawn_clock > 0.0:
		return
	var active: int = session._alive_enemy_kind("swarm")
	if active >= SWARM_MAX:
		session.swarm_spawn_clock = 1.0
		return
	var requested := roll_swarm_batch_size(session.rng)
	var batch_size := mini(requested, SWARM_MAX - active)
	var spawn_chance: float = 0.88 - float(batch_size - 1) * 0.16
	if session.rng.randf() <= spawn_chance:
		spawn_swarm_cluster(session, batch_size)
		session.swarm_spawn_clock = 2.8 + float(batch_size) * 0.65
	else:
		session.swarm_spawn_clock = 1.15


func roll_swarm_batch_size(rng: RandomNumberGenerator) -> int:
	var roll := rng.randf()
	if roll < 0.42:
		return 1
	if roll < 0.70:
		return 2
	if roll < 0.87:
		return 3
	if roll < 0.96:
		return 4
	return 5


func spawn_swarm_cluster(session: BattleSession, batch_size: int) -> void:
	var anchor_ship := session._random_alive_friendly()
	if anchor_ship.is_empty():
		return
	var bearing := session.rng.randf_range(0.0, TAU)
	var anchor: Vector2 = anchor_ship.pos + Vector2.RIGHT.rotated(bearing) * session.rng.randf_range(300.0, 420.0)
	anchor = nudge_outside_obstacles(anchor, 46.0, session.OBSTACLES)
	for member in batch_size:
		var offset := Vector2.RIGHT.rotated(session.rng.randf_range(0.0, TAU)) * session.rng.randf_range(12.0, 68.0)
		session.ships.append(make_swarm_enemy(session, nudge_outside_obstacles(anchor + offset, 28.0, session.OBSTACLES)))
	session._add_log("蜂群增援：%d 艘敌人 B。" % batch_size)


func make_swarm_enemy(session: BattleSession, position: Vector2) -> Dictionary:
	session.swarm_serial += 1
	var swarm := session._make_ship("swarm_%03d" % session.swarm_serial, "敌B·蜂群 %02d" % session.swarm_serial, "enemy", position, session.rng.randf_range(-PI, PI), 118.0, 84.0, 0.92, {})
	swarm.equipped_weapons = ["pulse_laser", "scatter_cannon"]
	swarm.weapon_cooldowns = {"slot_0": session.rng.randf_range(0.0, 1.2), "slot_1": session.rng.randf_range(0.0, 0.7)}
	swarm.enemy_kind = "swarm"
	swarm.ai_tick = session.rng.randf_range(2.8, 4.2)
	swarm.weapon_range_multiplier = 0.85
	swarm.ranged_damage_multiplier = 0.60
	swarm.close_damage_multiplier = 0.80
	session._rebuild_combat_curve(swarm)
	return swarm


func nudge_outside_obstacles(point: Vector2, padding: float, obstacles: Array) -> Vector2:
	var adjusted := point
	for obstacle in obstacles:
		var offset: Vector2 = adjusted - obstacle.pos
		var safe_radius: float = float(obstacle.radius) + padding
		if offset.length() < safe_radius:
			adjusted = obstacle.pos + (offset.normalized() if offset.length() > 1.0 else Vector2.RIGHT) * safe_radius
	return adjusted


func remove_enemy_kind(session: BattleSession, kind: String) -> void:
	var remaining: Array[Dictionary] = []
	for ship in session.ships:
		if ship.team == "enemy" and String(ship.get("enemy_kind", "standard")) == kind:
			continue
		remaining.append(ship)
	session.ships = remaining


func add_standard_enemy_roster(session: BattleSession) -> void:
	if session._alive_enemy_kind("standard") > 0:
		return
	apply_configuration(session, session.enemy_configuration)


func apply_configuration(session: BattleSession, configuration: Dictionary) -> void:
	var remaining: Array[Dictionary] = []
	for ship in session.ships:
		if ship.team != "enemy":
			remaining.append(ship)
	session.ships = remaining
	drone_serial = 0
	var roster: Array[Dictionary] = []
	var serial := 0
	for class_id in ["battleship", "cruiser"]:
		var count := int(configuration.get(class_id, 0))
		for class_index in count:
			serial += 1
			var column := (serial - 1) / 6
			var row := (serial - 1) % 6
			var position := Vector2(1870.0 + float(column) * 180.0, 300.0 + float(row) * 180.0)
			var code := "BB" if class_id == "battleship" else "CA"
			var enemy := session._make_ship("enemy_%s_%02d" % [code.to_lower(), class_index + 1], "敌·%s-%02d" % [code, class_index + 1], "enemy", position, PI, 220.0, 92.0, 0.84, {}, class_id)
			enemy.enemy_kind = "standard"
			roster.append(enemy)
	session.ships.append_array(roster)
	var nest_count := clampi(int(configuration.get("drone_nest", 0)), 0, 4)
	for nest_index in nest_count:
		session.ships.append(make_drone_nest(session, nest_index, nest_count))
	for index in session.ships.size():
		var ship: Dictionary = session.ships[index]
		if ship.team == "enemy" and String(ship.get("enemy_kind", "standard")) == "standard":
			session._rebuild_combat_curve(ship)
			session.ships[index] = ship


func make_drone_nest(session: BattleSession, nest_index: int, nest_count: int) -> Dictionary:
	var center: Vector2 = session._friendly_center()
	var bearing: float = TAU * float(nest_index) / maxf(1.0, float(nest_count)) + session.rng.randf_range(-0.28, 0.28)
	var position: Vector2 = center + Vector2.RIGHT.rotated(bearing) * session.rng.randf_range(820.0, 1080.0)
	position = nudge_outside_obstacles(position, 86.0, session.OBSTACLES)
	var nest_id := "drone_nest_%02d" % (nest_index + 1)
	var nest := session._make_ship(nest_id, "Drone Nest %02d" % (nest_index + 1), "enemy", position, bearing + PI, 650.0, 0.0, 0.72, {}, "battleship")
	nest.equipped_weapons = []
	nest.weapon_cooldowns = {}
	nest.enemy_kind = "drone_nest"
	nest.enemy_value = 0.30
	nest.spawn_cooldown = 2.0 + float(nest_index) * 0.65
	nest.drone_nest_id = nest_id
	nest.intent = "defense"
	nest.decision = "Drone deployment node"
	session._rebuild_combat_curve(nest)
	return nest


func _update_drone_nests(session: BattleSession, delta: float) -> void:
	for index in session.ships.size():
		var nest: Dictionary = session.ships[index]
		if not nest.alive or String(nest.get("enemy_kind", "")) != "drone_nest":
			continue
		nest.spawn_cooldown = float(nest.get("spawn_cooldown", DRONE_NEST_COOLDOWN)) - delta
		if float(nest.spawn_cooldown) > 0.0:
			session.ships[index] = nest
			continue
		var active_drones := 0
		for ship in session.ships:
			if ship.alive and String(ship.get("enemy_kind", "")) == "drone" and String(ship.get("drone_nest_id", "")) == String(nest.id):
				active_drones += 1
		var batch_size := mini(session.rng.randi_range(3, 6), DRONE_NEST_MAX_DRONES - active_drones)
		if batch_size > 0:
			for member in batch_size:
				var offset := Vector2.RIGHT.rotated(session.rng.randf_range(0.0, TAU)) * session.rng.randf_range(34.0, 112.0)
				session.ships.append(make_drone(session, nest, nudge_outside_obstacles(nest.pos + offset, 24.0, session.OBSTACLES)))
			session._add_log("Drone nest %s launched %d drones." % [String(nest.id), batch_size])
		nest.spawn_cooldown = DRONE_NEST_COOLDOWN
		session.ships[index] = nest


func make_drone(session: BattleSession, nest: Dictionary, position: Vector2) -> Dictionary:
	drone_serial += 1
	var drone := session._make_ship("drone_%04d" % drone_serial, "Drone %03d" % drone_serial, "enemy", position, session.rng.randf_range(-PI, PI), 46.0, 118.0, 0.70, {})
	drone.equipped_weapons = ["drone_blaster", ""]
	drone.weapon_cooldowns = {"slot_0": session.rng.randf_range(0.0, 0.45)}
	drone.enemy_kind = "drone"
	drone.drone_nest_id = String(nest.id)
	drone.enemy_value = 0.035
	drone.weapon_range_multiplier = 0.92
	drone.ranged_damage_multiplier = 0.72
	drone.close_damage_multiplier = 0.72
	drone.intent = "charge"
	drone.decision = "Simple approach-and-fire"
	session._rebuild_combat_curve(drone)
	return drone
