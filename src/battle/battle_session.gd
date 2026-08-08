class_name BattleSession
extends Node

signal ship_destroyed(position: Vector2)

const TacticalAIClass = preload("res://src/ai/fleet_tactical_ai.gd")
const AIRegistryClass = preload("res://src/ai/ai_registry.gd")
const NPCCatalogClass = preload("res://src/model/npc_catalog.gd")
const ShipSteeringClass = preload("res://src/simulation/ship_steering.gd")
const SkillCatalogClass = preload("res://src/model/skill_catalog.gd")
const EquipmentCatalogClass = preload("res://src/equipment/equipment_catalog.gd")
const EquipmentSystemClass = preload("res://src/equipment/equipment_system.gd")
const DamageNumberEffectsClass = preload("res://src/presentation/damage_number_effects.gd")
const SkillDeciderClass = preload("res://src/ai/skill_decider.gd")
const WeaponCatalogClass = preload("res://src/model/weapon_catalog.gd")
const ShipCatalogClass = preload("res://src/model/ship_catalog.gd")
const EnemySpawnerClass = preload("res://src/generation/enemy_spawner.gd")
const CombatSystemClass = preload("res://src/simulation/combat_system.gd")
const BattleSimulationClass = preload("res://src/simulation/battle_simulation.gd")
const ProjectileSystemClass = preload("res://src/simulation/projectile_system.gd")
const BattleQueriesClass = preload("res://src/battle/battle_queries.gd")
const EnergySystemClass = preload("res://src/simulation/energy_system.gd")
const TacticalPressureSystemClass = preload("res://src/ai/tactical_pressure_system.gd")
const NavigationSystemClass = preload("res://src/simulation/navigation_system.gd")
const PlayerCommandSystemClass = preload("res://src/simulation/player_command_system.gd")
const TacticalStateSystemClass = preload("res://src/ai/tactical_state_system.gd")
const TacticalNavigationSystemClass = preload("res://src/ai/tactical_navigation_system.gd")
const NPCBehaviorTreeSystemClass = preload("res://src/ai/npc_behavior_tree_system.gd")
const BattleCommandsClass = preload("res://src/battle/battle_commands.gd")

const LEFT_PANEL := Rect2(18.0, 102.0, 212.0, 778.0)
const WORLD := Rect2(248.0, 102.0, 800.0, 778.0)
const OBSTACLES := [
	{"name": "近轨碎岩", "pos": Vector2(610.0, 455.0), "radius": 54.0, "color": Color("526b63")},
	{"name": "废弃中继站", "pos": Vector2(980.0, 1080.0), "radius": 96.0, "color": Color("68745f")},
	{"name": "裂隙残骸带", "pos": Vector2(1330.0, 590.0), "radius": 142.0, "color": Color("75665b")},
	{"name": "远端冰岩", "pos": Vector2(1820.0, 1015.0), "radius": 78.0, "color": Color("53687c")},
	{"name": "深空巨构残片", "pos": Vector2(2440.0, 430.0), "radius": 218.0, "color": Color("796655")}
]
const HUD_X := 1068.0
const COMMAND_MAX := 6.0
const COMMAND_RECOVERY := 0.24
const SIMULATION_RATE := 0.85
const ENERGY_MAX := 153.0 # 原 90 的 1.7 倍
const ENERGY_REGEN := 19.2 # Base recovery x3; ship-class multiplier applies after this.
const ENERGY_COST_MULTIPLIER := 2.0
const SWARM_MAX := 10
const SWARM_AI_INTERVAL := Vector2(2.8, 4.2)
const FRIENDLY_CONFIG_PATH := "user://fleet_loadout.json"
const INTENTS := ["attack", "charge", "support", "wander", "flank", "defense", "evade", "retreat", "guard", "path", "formation"]
const INTENT_GROUPS := [
	{"name": "攻击类", "items": ["attack", "charge", "support", "wander", "flank"]},
	{"name": "防御类", "items": ["defense", "evade", "retreat", "guard"]},
	{"name": "路径类", "items": ["path", "formation"]}
]
const INTENT_NAMES := {
	"attack": "攻击", "charge": "冲锋", "support": "支援", "wander": "游走", "flank": "包抄",
	"defense": "防御", "evade": "闪避", "retreat": "撤退", "guard": "守护",
	"path": "路径点", "formation": "保持队伍"
}
## Low / medium / high / extreme. High and extreme are intentionally decisive
## mobility commitments and therefore carry steep energy costs.
const GEAR_SPEED := [28.0, 52.0, 84.0]
const LONG_RANGE := 490.0
const SHORT_RANGE := 235.0
const TIME_SCALES := [0.25, 0.5, 1.0, 2.0]
const FRIENDLY_COLOR := Color("42a5ff")
const ENEMY_COLOR := Color("ff3d3d")
const PANEL := Color("000000e8")
const TEXT := Color("f2fff5")
const TERMINAL_GREEN := Color("00ff66")
const TERMINAL_CYAN := Color("00ffff")
const TERMINAL_YELLOW := Color("ffff00")
const TERMINAL_DIM := Color("79a98a")
const TERMINAL_LINE := Color("ffffff")

var ships: Array[Dictionary] = []
var waypoints: Array[Vector2] = []
var command_points := 4.0
var sim_time := 0.0
var decision_clock := 0.0
var skill_energy_tick := 0.0
var time_scale_index := 2
var shift_path_clock := 0.0
var map_zoom := 0.46
var camera_center := Vector2(1100.0, 750.0)
var selected_ship_id := ""
var selected_ship_ids: Array[String] = []
var selected_enemy_id := ""
var selected_enemy_ids: Array[String] = []
var menu_ship_id := ""
var menu_position := Vector2.ZERO
var dragging_waypoint_index := -1
var is_panning := false
var pan_last_mouse := Vector2.ZERO
var pending_click_position := Vector2.ZERO
var is_pointer_down := false
var is_box_selecting := false
var selection_box := Rect2()
var laser_traces: Array[Dictionary] = []
var continuous_lasers: Array[Dictionary] = []
var damage_numbers = DamageNumberEffectsClass.new()
var projectiles: Array[Dictionary] = []
var explosions: Array[Dictionary] = []
var deployment_pairs: Array[Dictionary] = []
var apply_preparation_state_on_ready := true
var event_log: Array[String] = []
var rng := RandomNumberGenerator.new()
var font: Font
var tactical_ai: FleetTacticalAI = TacticalAIClass.new()
var ai_registry = AIRegistryClass.new()
var skill_decider: SkillDecider = SkillDeciderClass.new()
var enemy_mode := "standard"
var enemy_configuration := {"cruiser": 2, "battleship": 1, "drone_nest": 0}
var enemy_ai_profile := "enemy_standard"
var swarm_spawn_clock := 2.0
var swarm_serial := 0
var enemy_spawner: EnemySpawner = EnemySpawnerClass.new()
var combat_system: CombatSystem = CombatSystemClass.new()
var battle_simulation: BattleSimulation = BattleSimulationClass.new()
var projectile_system = ProjectileSystemClass.new()
var battle_queries: BattleQueries = BattleQueriesClass.new()
var energy_system: EnergySystem = EnergySystemClass.new()
var tactical_pressure_system: TacticalPressureSystem = TacticalPressureSystemClass.new()
var navigation_system: NavigationSystem = NavigationSystemClass.new()
var player_command_system: PlayerCommandSystem = PlayerCommandSystemClass.new()
var tactical_state_system: TacticalStateSystem = TacticalStateSystemClass.new()
var tactical_navigation_system: TacticalNavigationSystem = TacticalNavigationSystemClass.new()
var behavior_tree_system: NPCBehaviorTreeSystem = NPCBehaviorTreeSystemClass.new()
var commands: BattleCommands = BattleCommandsClass.new()
var equipment_system = EquipmentSystemClass.new()
var tactical_layer := "none"
var terrain_obstacles: Array = []
var bsp_map: Node


func get_obstacles() -> Array:
	return terrain_obstacles


func _ready() -> void:
	commands.bind(self)
	rng.seed = 1701
	font = ThemeDB.fallback_font
	_build_demo_fleet()
	var preparation_state := get_node_or_null("/root/BattlePreparationState")
	if apply_preparation_state_on_ready and preparation_state != null:
		preparation_state.apply_to(self)
	equipment_system.initialize_battle(self)
	projectile_system.reset(self)
	_add_log("RTS 指令：左键选择/框选，右键为选中舰船设置独立目标点。")


func _process(delta: float) -> void:
	battle_simulation.update(self, delta)


func _add_waypoint(point: Vector2) -> void:
	if not waypoints.is_empty() and waypoints.back().distance_to(point) < 24.0:
		return
	if waypoints.is_empty():
		for index in ships.size():
			var ship: Dictionary = ships[index]
			ship.route_index = 0
			ships[index] = ship
	waypoints.append(point)
	_add_log("新增路径点 %d。" % waypoints.size())


func _issue_path_point(point: Vector2, append: bool) -> void:
	if not append:
		waypoints.clear()
		for index in ships.size():
			var ship: Dictionary = ships[index]
			ship.route_index = 0
			ships[index] = ship
		_add_log("新导航命令：覆盖旧路径。")
	_add_waypoint(point)


func set_manual_targets(ship_ids: Array[String], point: Vector2) -> void:
	var applied := 0
	for index in ships.size():
		var ship: Dictionary = ships[index]
		if not ship.alive or ship.team != "friendly" or String(ship.id) not in ship_ids:
			continue
		ship.manual_target = point
		ship.has_manual_target = true
		ship.intent = "path"
		ship.command_intent = "path"
		ship.command_action = "mission"
		ship.command_variant = "mission"
		ship.command_time = PlayerCommandSystem.COMMAND_DURATION
		ship.command_lock_time = 0.0
		ship.command_bias = 1.0
		ship.tactical_action = "mission"
		ship.tactical_variant = "mission"
		ship.decision = "RTS target assigned"
		ship.gear = _recommended_gear("path")
		_mark_flash(ship, "cohesion")
		ships[index] = ship
		applied += 1
	if applied > 0:
		_add_log("RTS 目标点已分配给 %d 艘舰船。" % applied)


func _cycle_tactical_layer() -> void:
	var layers := ["none", "team_mood", "friendly_weapon", "enemy_weapon"]
	var index := (layers.find(tactical_layer) + 1) % layers.size()
	tactical_layer = String(layers[index])
	_add_log("战术场图层：%s。" % _tactical_layer_name())


func _tactical_layer_name() -> String:
	return {
		"none": "关闭",
		"team_mood": "团队氛围场",
		"friendly_weapon": "友方武器优势场",
		"enemy_weapon": "敌方武器优势场"
	}.get(tactical_layer, "关闭")


func _toggle_enemy_mode() -> void:
	enemy_mode = "swarm" if enemy_mode == "standard" else "standard"
	if enemy_mode == "swarm":
		enemy_spawner.enter_swarm_mode(self)
	else:
		enemy_spawner.enter_standard_mode(self)
	_add_log("敌方模式：%s。" % ("蜂群增援" if enemy_mode == "swarm" else "标准编队"))
	return
	if enemy_mode == "swarm":
		# 切换模式立即给出可见的首批增援，之后才走随机持续刷新。
		_remove_enemy_kind("standard")
		if _alive_enemy_kind("swarm") == 0:
			_spawn_swarm_cluster(rng.randi_range(1, 3))
		swarm_spawn_clock = 1.4
	else:
		_remove_enemy_kind("swarm")
		_add_standard_enemy_roster()
		swarm_spawn_clock = 2.0
	_add_log("敌方模式：%s。" % ("蜂群增援" if enemy_mode == "swarm" else "标准编队"))


func _reset_demo() -> void:
	var npc_configuration := _capture_npc_configuration()
	var reset_pairs: Array = deployment_pairs.duplicate(true)
	rng.seed = 1701
	ships.clear()
	waypoints.clear()
	laser_traces.clear()
	continuous_lasers.clear()
	damage_numbers.clear()
	explosions.clear()
	projectile_system.reset(self)
	event_log.clear()
	command_points = 4.0
	sim_time = 0.0
	decision_clock = 0.0
	swarm_spawn_clock = 2.0
	swarm_serial = 0
	selected_ship_id = ""
	selected_enemy_id = ""
	selected_enemy_ids.clear()
	menu_ship_id = ""
	_build_demo_fleet()
	if enemy_mode == "swarm":
		_remove_enemy_kind("standard")
		_spawn_swarm_cluster(rng.randi_range(1, 3))
	_restore_npc_configuration(npc_configuration)
	if not reset_pairs.is_empty():
		set_deployment_pairs(reset_pairs)
		apply_deployment_pairs(true)
	equipment_system.initialize_battle(self)
	_add_log("演习重置：已保留 NPC 分配、性格与技能装配。")


func _capture_npc_configuration() -> Dictionary:
	var configuration: Dictionary = {}
	for ship in ships:
		if ship.team != "friendly":
			continue
		configuration[String(ship.id)] = {
			"ship_class": ship.get("ship_class", "cruiser"),
			"npc_id": ship.get("npc_id", ""),
			"npc_name": ship.get("npc_name", ""),
			"personality": ship.get("personality", {}).duplicate(true),
			"skill_library": ship.get("skill_library", []).duplicate(),
			"equipped_skills": ship.get("equipped_skills", []).duplicate(),
			"equipped_equipment": ship.get("equipped_equipment", []).duplicate(),
			"equipped_weapons": ship.get("equipped_weapons", []).duplicate(),
			"ai_profile": ship.get("ai_profile", "npc_tactical"),
			"tactical_plan": ship.get("tactical_plan", []).duplicate(),
			"base_hull_max": ship.get("base_hull_max", 100.0),
			"base_top_speed": ship.get("base_top_speed", 70.0), "hull_max": ship.get("hull_max", 100.0),
			"top_speed": ship.get("top_speed", 70.0), "energy_max": ship.get("energy_max", ENERGY_MAX),
			"formation_rank": ship.get("formation_rank", 0)
		}
	return configuration


func _restore_npc_configuration(configuration: Dictionary) -> void:
	for index in ships.size():
		var ship: Dictionary = ships[index]
		var saved: Dictionary = configuration.get(String(ship.id), {})
		if saved.is_empty():
			continue
		if saved.has("ship_class"):
			set_ship_class(String(ship.id), String(saved.ship_class))
			ship = ships[index]
		for key in ["npc_id", "npc_name", "personality", "skill_library", "equipped_skills", "equipped_equipment", "equipped_weapons", "ai_profile", "tactical_plan", "base_hull_max", "base_top_speed", "hull_max", "top_speed", "energy_max", "formation_rank"]:
			if saved.has(key):
				ship[key] = saved[key]
		var restored_weapons: Array = ship.get("equipped_weapons", [])
		restored_weapons.resize(int(ship.get("weapon_slots", 2)))
		for slot_index in restored_weapons.size():
			if restored_weapons[slot_index] == null:
				restored_weapons[slot_index] = ""
		ship.equipped_weapons = restored_weapons
		var fresh_states: Dictionary = {}
		for skill_id in SkillCatalogClass.ids():
			fresh_states[skill_id] = {"cooldown": 0.0, "active_remaining": 0.0}
		ship.skill_states = fresh_states
		ship.equipment_battle_start_applied = false
		ship.hull = minf(float(ship.get("hull", ship.hull_max)), float(ship.hull_max))
		ship.energy = minf(float(ship.get("energy", ship.energy_max)), float(ship.energy_max))
		var fresh_weapon_cooldowns: Dictionary = {}
		var equipped: Array = ship.get("equipped_weapons", [])
		for slot_index in equipped.size():
			var weapon_id_variant = equipped[slot_index]
			var weapon_id := String(weapon_id_variant)
			if not weapon_id.is_empty():
				fresh_weapon_cooldowns["slot_%d" % slot_index] = 0.0
		ship.weapon_cooldowns = fresh_weapon_cooldowns
		_rebuild_combat_curve(ship)
		ships[index] = ship


func save_friendly_configuration() -> bool:
	var file := FileAccess.open(FRIENDLY_CONFIG_PATH, FileAccess.WRITE)
	if file == null:
		_add_log("Unable to save fleet configuration.")
		return false
	file.store_string(JSON.stringify({"version": 3, "ships": _capture_npc_configuration(), "deployment_pairs": deployment_pairs}))
	_add_log("Fleet configuration saved locally.")
	return true


func load_friendly_configuration() -> bool:
	if not FileAccess.file_exists(FRIENDLY_CONFIG_PATH):
		_add_log("No local fleet configuration found.")
		return false
	var file := FileAccess.open(FRIENDLY_CONFIG_PATH, FileAccess.READ)
	if file == null:
		_add_log("Unable to read fleet configuration.")
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not parsed.has("ships"):
		_add_log("Fleet configuration file is invalid.")
		return false
	_restore_npc_configuration(parsed.ships)
	equipment_system.initialize_battle(self)
	if parsed.has("deployment_pairs") and not Array(parsed.deployment_pairs).is_empty():
		set_deployment_pairs(parsed.deployment_pairs)
		apply_npc_pairing(deployment_pairs)
	_add_log("Fleet configuration loaded.")
	return true


func set_deployment_pairs(pairs: Array) -> void:
	var source_pairs: Array = pairs.duplicate(true)
	deployment_pairs.clear()
	for pair_variant in source_pairs:
		if not pair_variant is Dictionary:
			continue
		var pair: Dictionary = pair_variant
		var ship_id := String(pair.get("ship_id", ""))
		var npc_id := String(pair.get("npc_id", ""))
		if ship_id.is_empty() or npc_id.is_empty():
			continue
		if deployment_pairs.any(func(existing): return String(existing.ship_id) == ship_id or String(existing.npc_id) == npc_id):
			continue
		deployment_pairs.append({"ship_id": ship_id, "npc_id": npc_id})


func apply_npc_pairing(pairs: Array) -> void:
	var npc_data: Dictionary = {}
	for ship in ships:
		if ship.team == "friendly":
			npc_data[String(ship.get("npc_id", ""))] = {
				"npc_id": ship.get("npc_id", ""), "npc_name": ship.get("npc_name", ""),
				"personality": ship.get("personality", {}).duplicate(true), "skill_library": ship.get("skill_library", []).duplicate(),
				"equipped_skills": ship.get("equipped_skills", []).duplicate(), "skill_states": ship.get("skill_states", {}).duplicate(true),
				"tactical_plan": ship.get("tactical_plan", []).duplicate(), "ai_profile": ship.get("ai_profile", "npc_tactical")
			}
	set_deployment_pairs(pairs)
	for pair in deployment_pairs:
		var ship_index := _ship_index(String(pair.ship_id))
		var pilot: Dictionary = npc_data.get(String(pair.npc_id), {})
		if ship_index < 0 or pilot.is_empty():
			continue
		var ship: Dictionary = ships[ship_index]
		for key in pilot:
			ship[key] = pilot[key]
		ships[ship_index] = ship


func apply_deployment_pairs(require_pairs := false) -> void:
	if deployment_pairs.is_empty() and not require_pairs:
		return
	var applied_pairs: Array = deployment_pairs.duplicate(true)
	var deployed_ids: Dictionary = {}
	apply_npc_pairing(applied_pairs)
	for pair in applied_pairs:
		deployed_ids[String(pair.ship_id)] = true
		var index := _ship_index(String(pair.ship_id))
		if index >= 0:
			var ship: Dictionary = ships[index]
			ships[index] = ship
	for index in range(ships.size() - 1, -1, -1):
		var ship: Dictionary = ships[index]
		if ship.team == "friendly" and not deployed_ids.has(String(ship.id)):
			ships.remove_at(index)


func _build_demo_fleet() -> void:
	ships = [
		_make_ship("mei_yan", "梅燕·要塞舰", "friendly", Vector2(220, 330), 0.0, 325.0, 94.0, 1.04, {
			"aggression": 0.56, "prudence": 0.67, "coordination": 0.72, "discipline": 0.76,
			"label": "稳压火力"
		}, "battleship"),
		_make_ship("lin_ce", "林策·重装舰", "friendly", Vector2(230, 520), 0.0, 300.0, 98.0, 1.0, {
			"aggression": 0.36, "prudence": 0.84, "coordination": 0.78, "discipline": 0.86,
			"label": "稳健统筹"
		}, "battleship"),
		_make_ship("han_lie", "韩烈·突击舰", "friendly", Vector2(230, 750), 0.0, 290.0, 104.0, 1.05, {
			"aggression": 0.88, "prudence": 0.24, "coordination": 0.28, "discipline": 0.32,
			"label": "锋锐突击"
		}),
		_make_ship("su_lan", "苏岚·护卫舰", "friendly", Vector2(230, 980), 0.0, 285.0, 101.0, 1.02, {
			"aggression": 0.66, "prudence": 0.52, "coordination": 0.92, "discipline": 0.68,
			"label": "侧翼护航"
		}),
		_make_ship("qiao_ning", "乔宁·游击舰", "friendly", Vector2(220, 1160), 0.0, 278.0, 108.0, 1.01, {
			"aggression": 0.78, "prudence": 0.38, "coordination": 0.58, "discipline": 0.52,
			"label": "机动侧击"
		})
	]
	for index in ships.size():
		var ship: Dictionary = ships[index]
		_rebuild_combat_curve(ship)
		ships[index] = ship
	if deployment_pairs.is_empty():
		var defaults: Array = []
		for ship in ships:
			if ship.team == "friendly":
				defaults.append({"ship_id": String(ship.id), "npc_id": String(ship.npc_id)})
		set_deployment_pairs(defaults)
	enemy_spawner.apply_configuration(self, enemy_configuration)


func _make_ship(
	id: String, display_name: String, team: String, position: Vector2, heading: float,
	hull_max: float, top_speed: float, combat_scale: float, personality: Dictionary, ship_class := "cruiser"
) -> Dictionary:
	var class_spec: Dictionary = ShipCatalogClass.get_spec(ship_class)
	var mech_name: String = String({
		"mei_yan": "要塞机甲·玄垒", "lin_ce": "重装机甲·磐石", "han_lie": "突击机甲·破阵",
		"su_lan": "护卫机甲·静盾", "qiao_ning": "侦察机甲·流星"
	}.get(id, display_name))
	var weapon_slots := int(class_spec.weapon_slots)
	var equipped_weapons: Array[String] = []
	equipped_weapons.assign({
		"mei_yan": ["siege_cannon", "beam_array", "pulse_laser", "beam_array"],
		"lin_ce": ["beam_array", "pulse_laser", "rail_lance", "beam_array"],
		"han_lie": ["scatter_cannon", "siege_cannon"],
		"su_lan": ["rail_lance", "pulse_laser"],
		"qiao_ning": ["rail_lance", "ember_laser"]
	}.get(id, ["pulse_laser", "beam_array", "pulse_laser", "rail_lance"] if ship_class == "battleship" else ["pulse_laser", "beam_array"]))
	while equipped_weapons.size() < weapon_slots:
		equipped_weapons.append("")
	if equipped_weapons.size() > weapon_slots:
		equipped_weapons.resize(weapon_slots)
	var weapon_cooldowns: Dictionary = {}
	for slot_index in equipped_weapons.size():
		var weapon_id_variant = equipped_weapons[slot_index]
		var weapon_id := String(weapon_id_variant)
		if not weapon_id.is_empty():
			weapon_cooldowns["slot_%d" % slot_index] = rng.randf_range(0.0, 1.8)
	var skill_library: Array[String] = []
	if team == "friendly":
		var starting_skills: Array = NPCCatalogClass.get_profile(id).get("learned_skills", [])
		for skill_id_variant in starting_skills:
			skill_library.append(String(skill_id_variant))
	var skill_states: Dictionary = {}
	for skill_id in SkillCatalogClass.ids():
		skill_states[skill_id] = {"cooldown": 0.0, "active_remaining": 0.0}
	return {
		"id": id, "name": mech_name, "mech_name": mech_name, "team": team, "pos": position, "heading": heading,
		"speed": 0.0, "top_speed": top_speed * float(class_spec.speed_multiplier), "base_top_speed": top_speed,
		"hull": hull_max * float(class_spec.hull_multiplier), "hull_max": hull_max * float(class_spec.hull_multiplier), "base_hull_max": hull_max, "defense_facing": heading,
		"energy": ENERGY_MAX * float(class_spec.energy_multiplier), "energy_max": ENERGY_MAX * float(class_spec.energy_multiplier), "energy_regen_multiplier": float(class_spec.energy_regen_multiplier), "gear": 1, "gear_lock": 0.0,
		"evade_burst_remaining": 0.0, "evade_reaction_cooldown": 0.0, "evade_vector": Vector2.ZERO,
		"evade_rebid_pending": false,
		"route_index": 0, "manual_target": Vector2.ZERO, "has_manual_target": false,
		"formation_rank": {"lin_ce": 0, "mei_yan": 1, "han_lie": 2, "su_lan": 3, "qiao_ning": 4}.get(id, 0),
		"intent": "formation" if team == "friendly" else "wander", "intent_lock": 0.0,
		"command_intent": "", "command_action": "", "command_variant": "", "command_time": 0.0, "command_lock_time": 0.0, "command_bias": 0.0, "command_strength": 1.0,
		"decision": "等待态势", "personality": personality, "flank_side": -1.0 if rng.randf() < 0.5 else 1.0,
		"navigation_lane": rng.randf_range(-1.0, 1.0),
		"long_cd": rng.randf_range(0.0, 2.8), "short_cd": rng.randf_range(0.0, 1.4),
		"combat_scale": combat_scale, "long_range": LONG_RANGE * (0.90 if team == "enemy" else 1.0),
		"short_range": SHORT_RANGE * (0.90 if team == "enemy" else 1.0), "alive": true, "last_target": "",
		"ship_class": ship_class, "weapon_slots": weapon_slots,
		"equipped_weapons": equipped_weapons, "weapon_cooldowns": weapon_cooldowns, "combat_curve": {}, "curve_damage_band": 4, "preferred_range": 330.0,
		"skill_library": skill_library, "equipped_skills": skill_library.duplicate(), "skill_states": skill_states,
		"equipped_equipment": EquipmentCatalogClass.default_loadout(id) if team == "friendly" else [], "equipment_states": {}, "equipment_battle_start_applied": false,
		"attacked_friendly": false, "energy_mode": "balanced", "skill_reason": "等待技能窗口",
		"enemy_kind": "standard", "enemy_value": {"raider_1": 0.22, "raider_2": 0.30, "raider_3": 0.48, "raider_4": 0.34, "raider_5": 0.42}.get(id, 0.12), "ai_tick": 0.0, "weapon_range_multiplier": 1.0,
		"ranged_damage_multiplier": 1.0, "close_damage_multiplier": 1.0,
		"npc_id": id if team == "friendly" else "", "npc_name": String(NPCCatalogClass.get_profile(id).get("name", "")),
		"ai_profile": String(NPCCatalogClass.get_profile(id).get("ai_profile", "npc_tactical")) if team == "friendly" else enemy_ai_profile,
		"tactical_action": "mission", "tactical_variant": "mission", "tactical_plan": NPCCatalogClass.get_profile(id).get("tactical_plan", []).duplicate() if team == "friendly" else [], "weapon_silent": false,
		"subjective_momentum": 0.38, "psychological_stress": 0.08, "skill_use_bias": 0.0,
		"pressures": {"defense": 0.0, "attack": 0.0, "energy": 0.0, "cohesion": 0.0}, "pressure_initialized": false,
		"team_state": {"mood": 0.0, "organization": 0.0},
		"recent_damage_taken": 0.0, "energy_drain_rate": 0.0,
		"last_attack_time": -999.0, "last_attack_target": "", "last_attacked_friendly_time": -999.0, "last_friendly_attack_time": -999.0,
		"flash_factors": {}, "status_effects": {}, "speed_multiplier": 1.0, "fire_rate_multiplier": 1.0,
		"damage_reduction": 0.0, "target_priority_bonus": 0.0, "energy_drain_multiplier": 1.0
	}


func _update_enemy_mode(delta: float) -> void:
	enemy_spawner.update(self, delta)
	return
	if enemy_mode != "swarm":
		return
	swarm_spawn_clock -= delta
	if swarm_spawn_clock > 0.0:
		return
	var active: int = _alive_enemy_kind("swarm")
	if active >= SWARM_MAX:
		swarm_spawn_clock = 1.0
		return
	var requested: int = _roll_swarm_batch_size()
	var batch_size: int = mini(requested, SWARM_MAX - active)
	# 编队越大，出现概率越低：1 艘为高频骚扰，5 艘为少见的高压增援。
	var spawn_chance: float = 0.88 - float(batch_size - 1) * 0.16
	if rng.randf() <= spawn_chance:
		_spawn_swarm_cluster(batch_size)
		swarm_spawn_clock = 2.8 + float(batch_size) * 0.65
	else:
		swarm_spawn_clock = 1.15


func _roll_swarm_batch_size() -> int:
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


func _spawn_swarm_cluster(batch_size: int) -> void:
	var anchor_ship := _random_alive_friendly()
	if anchor_ship.is_empty():
		return
	var bearing := rng.randf_range(0.0, TAU)
	var anchor: Vector2 = anchor_ship.pos + Vector2.RIGHT.rotated(bearing) * rng.randf_range(300.0, 420.0)
	anchor = _nudge_outside_obstacles(anchor, 46.0)
	for member in batch_size:
		var offset := Vector2.RIGHT.rotated(rng.randf_range(0.0, TAU)) * rng.randf_range(12.0, 68.0)
		ships.append(_make_swarm_enemy(_nudge_outside_obstacles(anchor + offset, 28.0)))
	_add_log("蜂群增援：%d 艘敌人 B 在 %s 周边跃迁。" % [batch_size, String(anchor_ship.name)])


func _make_swarm_enemy(position: Vector2) -> Dictionary:
	swarm_serial += 1
	var swarm := _make_ship("swarm_%03d" % swarm_serial, "敌B·蜂群 %02d" % swarm_serial, "enemy", position, rng.randf_range(-PI, PI), 118.0, 84.0, 0.92, {})
	swarm.equipped_weapons = ["pulse_laser", "scatter_cannon"]
	swarm.weapon_cooldowns = {"slot_0": rng.randf_range(0.0, 1.2), "slot_1": rng.randf_range(0.0, 0.7)}
	swarm.enemy_kind = "swarm"
	swarm.enemy_value = 0.08
	swarm.ai_tick = rng.randf_range(SWARM_AI_INTERVAL.x, SWARM_AI_INTERVAL.y)
	swarm.weapon_range_multiplier = 0.85
	swarm.ranged_damage_multiplier = 0.60
	swarm.close_damage_multiplier = 0.80
	_rebuild_combat_curve(swarm)
	return swarm


func _remove_enemy_kind(kind: String) -> void:
	var remaining: Array[Dictionary] = []
	for ship in ships:
		if ship.team == "enemy" and String(ship.get("enemy_kind", "standard")) == kind:
			continue
		remaining.append(ship)
	ships = remaining


func _add_standard_enemy_roster() -> void:
	if _alive_enemy_kind("standard") > 0:
		return
	ships.append_array([
		_make_ship("raider_1", "Raider Vanguard", "enemy", Vector2(1870, 300), PI, 220.0, 91.0, 0.84, {}),
		_make_ship("raider_2", "Raider Assault", "enemy", Vector2(1960, 520), PI, 214.0, 93.0, 0.84, {}),
		_make_ship("raider_3", "Raider Gunship", "enemy", Vector2(1820, 750), PI, 210.0, 89.0, 0.82, {}),
		_make_ship("raider_4", "Raider Guard", "enemy", Vector2(1980, 980), PI, 220.0, 94.0, 0.84, {}),
		_make_ship("raider_5", "Raider Suppressor", "enemy", Vector2(1840, 1200), PI, 214.0, 88.0, 0.80, {})
	])
	for index in ships.size():
		var ship: Dictionary = ships[index]
		if ship.team == "enemy" and String(ship.get("enemy_kind", "standard")) == "standard":
			_rebuild_combat_curve(ship)
			ships[index] = ship


func _random_alive_friendly() -> Dictionary:
	var candidates: Array[Dictionary] = []
	for ship in ships:
		if ship.alive and ship.team == "friendly":
			candidates.append(ship)
	return {} if candidates.is_empty() else candidates[rng.randi_range(0, candidates.size() - 1)]


func _nudge_outside_obstacles(point: Vector2, padding: float) -> Vector2:
	var adjusted := point
	for obstacle in get_obstacles():
		var rect: Rect2 = obstacle.rect.grow(padding)
		if rect.has_point(adjusted):
			var distances := [adjusted.x - rect.position.x, rect.end.x - adjusted.x, adjusted.y - rect.position.y, rect.end.y - adjusted.y]
			var side: int = distances.find(distances.min())
			adjusted = [Vector2(rect.position.x, adjusted.y), Vector2(rect.end.x, adjusted.y), Vector2(adjusted.x, rect.position.y), Vector2(adjusted.x, rect.end.y)][side]
	return adjusted


func _refresh_autonomous_intents() -> void:
	for index in ships.size():
		var ship: Dictionary = ships[index]
		if not ship.alive:
			continue
		ship.gear_lock = maxf(0.0, float(ship.gear_lock) - 0.85)
		if ship.team == "friendly":
			ship = ai_registry.choose_npc(self, ship)
		elif ship.team == "enemy":
			var enemy_kind := String(ship.get("enemy_kind", "standard"))
			if enemy_kind == "drone_nest":
				ship.intent = "defense"
				ship.gear = 0
				ship.decision = "Drone deployment node"
			elif enemy_kind == "swarm":
				ship.ai_tick = float(ship.get("ai_tick", 0.0)) - 0.85
				if float(ship.ai_tick) <= 0.0:
					_choose_enemy_intent(ship)
					ship.ai_tick = rng.randf_range(SWARM_AI_INTERVAL.x, SWARM_AI_INTERVAL.y)
			else:
				_choose_enemy_intent(ship)
		ships[index] = ship


func _choose_npc_intent(ship: Dictionary) -> void:
	var target := _nearest_enemy(ship)
	if target.is_empty():
		return
	var prior_intent: String = String(ship.intent)
	var range_data: Dictionary = _range_assessment(ship, target)
	var combat_pressure: Dictionary = ship.get("pressures", {}) if bool(ship.get("pressure_initialized", false)) else _combat_pressure(ship, target)
	var metrics: Dictionary = ship.get("decision_metrics", {})
	ship.preferred_range = float(range_data.get("preferred_range", 330.0))
	ship.charge_range = float(range_data.get("charge_range", 150.0))
	var threat_data: Dictionary = tactical_navigation_system.threatened_ally(self, ship)
	var decision: Dictionary = tactical_ai.choose_friendly({
		"ship": ship, "target": target, "ally": threat_data.get("ally", _lowest_hull_ally(ship)), "threat_data": threat_data,
		"has_formation_leader": not _formation_leader(ship).is_empty(), "range_data": range_data,
		"nearby_enemy_count": _nearby_count(ship, "enemy", 520.0),
		"nearby_ally_count": _nearby_count(ship, "friendly", 520.0),
		"defense_pressure": float(combat_pressure.defense), "attack_pressure": float(combat_pressure.attack),
		"team_state": _received_team_state(ship), "metrics": metrics,
		"command_intent": String(ship.get("command_intent", ""))
	})
	ship.intent = decision.intent
	ship.decision = "%s：%s" % [INTENT_NAMES[ship.intent], decision.reason]
	var command_intent: String = String(ship.get("command_intent", ""))
	var command_bias: float = float(ship.get("command_bias", 0.0))
	if not command_intent.is_empty() and command_bias > 0.0 and rng.randf() < command_bias:
		ship.intent = command_intent
		ship.decision = "玩家偏好 %.0f%%：%s；AI 仍保留改判空间" % [command_bias * 100.0, INTENT_NAMES[command_intent]]
	if prior_intent != String(ship.intent):
		_mark_flash(ship, "intent")
		_mark_flash(ship, _factor_for_intent(String(ship.intent)))
	if ship.gear_lock <= 0.0:
		ship.gear = _recommended_gear(String(ship.intent), float(metrics.get("aggression_drive", float(ship.personality.get("aggression", 0.5)))), float(metrics.get("energy_pressure", 0.0)))


func _update_command_preferences(delta: float) -> void:
	player_command_system.update_preferences(self, delta)

func _choose_enemy_intent(ship: Dictionary) -> void:
	var target := _nearest_enemy(ship)
	if target.is_empty():
		return
	var range_data: Dictionary = _range_assessment(ship, target)
	ship.preferred_range = float(range_data.get("preferred_range", 330.0))
	ship.charge_range = float(range_data.get("charge_range", 150.0))
	ship.intent = ai_registry.choose_enemy(ship, target)
	ship.gear = _recommended_gear(String(ship.intent))
	ship.decision = "敌方自主：%s" % INTENT_NAMES[ship.intent]


func _recommended_gear(intent: String, aggression_drive: float = 0.5, energy_pressure: float = 0.0) -> int:
	if energy_pressure > 0.72:
		return 0
	match intent:
		"charge": return 2 if aggression_drive > 0.42 else 1
		"evade": return 2 if aggression_drive < 0.66 else 1
		"retreat", "flank": return 2
		"wander": return 2 if aggression_drive > 0.78 else 1
		"attack", "support", "guard", "path": return 1
		"defense": return 1 if aggression_drive > 0.72 else 0
		_: return 1


func _update_pressure_telemetry(ship: Dictionary, target: Dictionary, delta: float) -> void:
	tactical_state_system.update_pressure_telemetry(self, ship, target, delta)


func _react_to_projectile_threat(ship: Dictionary) -> void:
	# Threat sensing is retained as pressure input only; evasion now returns to
	# the normal action auction and no longer injects a movement burst.
	return
	if ship.team != "friendly" or float(ship.get("evade_burst_remaining", 0.0)) > 0.0 or float(ship.get("evade_reaction_cooldown", 0.0)) > 0.0:
		return
	var threat: Dictionary = ship.get("projectile_threat", {})
	var imminent: float = float(threat.get("imminent", 0.0))
	var pressure: float = float(threat.get("pressure", 0.0))
	if imminent < 0.34 or pressure < 0.22 or float(ship.energy) <= _energy_reserve(ship) + 9.0:
		return
	var direction := Vector2(threat.get("dodge_direction", Vector2.ZERO))
	if direction.length_squared() < 0.01:
		direction = Vector2.RIGHT.rotated(float(ship.heading) + PI * 0.5)
	ship.evade_vector = direction.normalized()
	ship.evade_burst_remaining = 0.42
	ship.evade_reaction_cooldown = 1.15
	ship.intent = "evade"
	ship.tactical_action = "evade"
	ship.tactical_variant = "evade"
	ship.evade_rebid_pending = true
	var state: Dictionary = ship.get("pressure_bid_state", {}).duplicate(true)
	if not state.is_empty():
		var inertia: Dictionary = state.get("inertia", {})
		inertia.evade = minf(0.34, float(inertia.get("evade", 0.0)) + 0.18)
		state.inertia = inertia
		state.last_action = "evade"
		ship.pressure_bid_state = state
	ship.gear = 3
	ship.decision = "来袭弹体预警：闪避翻滚"
	_mark_flash(ship, "defense")


func _immediate_npc_rebid(ship: Dictionary) -> Dictionary:
	if ship.team != "friendly":
		return ship
	ship.evade_rebid_pending = false
	# A roll is a one-shot interrupt. Its action inertia must not retain the
	# winner after the burst, otherwise the next auction can endlessly select it.
	var state: Dictionary = ship.get("pressure_bid_state", {}).duplicate(true)
	if String(state.get("last_action", "")) == "evade":
		var inertia: Dictionary = state.get("inertia", {})
		inertia.evade = 0.0
		state.inertia = inertia
		state.last_action = ""
		ship.pressure_bid_state = state
	return ai_registry.choose_npc(self, ship)

func _build_decision_metrics(ship: Dictionary, target: Dictionary, combat_pressure: Dictionary, base_energy_pressure: float, team_distance_pressure: float) -> Dictionary:
	return tactical_state_system.build_decision_metrics(self, ship, target, combat_pressure, base_energy_pressure, team_distance_pressure)

func _skill_readiness(ship: Dictionary) -> Dictionary:
	return tactical_state_system.skill_readiness(self, ship)

func _update_team_state(ship: Dictionary, delta: float) -> void:
	tactical_state_system.update_team_state(ships, ship, delta)

func _received_team_state(ship: Dictionary) -> Dictionary:
	return tactical_state_system.received_team_state(ships, ship)

func _smooth_pressure(previous: float, target: float, delta: float) -> float:
	return tactical_pressure_system.smooth(previous, target, delta)


func _combat_pressure(ship: Dictionary, target: Dictionary) -> Dictionary:
	return tactical_pressure_system.combat_pressure(self, ship, target)

func _mark_flash(ship: Dictionary, factor: String) -> void:
	var flashes: Dictionary = ship.get("flash_factors", {})
	flashes[factor] = 0.95
	ship.flash_factors = flashes


func _factor_for_intent(intent: String) -> String:
	match intent:
		"defense", "evade", "retreat", "guard": return "defense"
		"support", "formation", "path": return "cohesion"
		"attack", "charge", "flank", "wander": return "attack"
		_: return "energy"


func _update_energy_mode(ship: Dictionary) -> void:
	energy_system.update_mode(ship)

func _energy_reserve(ship: Dictionary) -> float:
	return energy_system.reserve(ship)

func _rebuild_combat_curve(ship: Dictionary) -> void:
	combat_system.rebuild_combat_curve(ship)


func _weapon_range(ship: Dictionary, spec: Dictionary) -> float:
	return combat_system.weapon_range(ship, spec)


func _weapon_accuracy(ship: Dictionary, spec: Dictionary, distance: float) -> float:
	return combat_system.weapon_accuracy(ship, spec, distance)


func _weapon_expected_output(ship: Dictionary, spec: Dictionary, distance: float) -> float:
	return combat_system.weapon_expected_output(ship, spec, distance)


func _weapon_damage(ship: Dictionary, spec: Dictionary) -> float:
	return combat_system.weapon_damage(ship, spec)


func _curve_value(ship: Dictionary, distance: float) -> float:
	return combat_system.curve_value(ship, distance)


func _range_assessment(ship: Dictionary, target: Dictionary) -> Dictionary:
	return combat_system.range_assessment(ship, target)

func _update_skills(delta: float) -> void:
	for index in ships.size():
		var reset_ship: Dictionary = ships[index]
		reset_ship.speed_multiplier = 1.0
		reset_ship.fire_rate_multiplier = 1.0
		reset_ship.damage_reduction = 0.0
		reset_ship.target_priority_bonus = 0.0
		reset_ship.weapon_range_multiplier = 1.0
		reset_ship.energy_drain_multiplier = 1.0
		var effects: Dictionary = reset_ship.get("status_effects", {})
		for effect_id_variant in effects.keys():
			var effect_id := String(effect_id_variant)
			var effect: Dictionary = effects[effect_id]
			# Persistent stack effects (for example flame) own their lifetime and
			# must not be treated as a zero-second timed effect.
			if not effect.has("remaining"):
				effects[effect_id] = effect
				continue
			effect.remaining = float(effect.get("remaining", 0.0)) - delta
			if float(effect.remaining) <= 0.0:
				effects.erase(effect_id)
			else:
				effects[effect_id] = effect
				if effect.has("speed_multiplier"):
					reset_ship.speed_multiplier = minf(float(reset_ship.speed_multiplier), float(effect.speed_multiplier))
		reset_ship.status_effects = effects
		ships[index] = reset_ship
	skill_energy_tick += delta
	var energy_tick_delta := 0.0
	if skill_energy_tick >= 0.20:
		energy_tick_delta = skill_energy_tick
		skill_energy_tick = 0.0
	for index in ships.size():
		var ship: Dictionary = ships[index]
		if ship.team != "friendly" or not ship.alive:
			continue
		var states: Dictionary = ship.skill_states
		var curve_changed := false
		for skill_id_variant in ship.get("equipped_skills", []):
			var skill_id: String = String(skill_id_variant)
			var state: Dictionary = states.get(skill_id, {"cooldown": 0.0, "active_remaining": 0.0})
			var was_active: bool = float(state.active_remaining) > 0.0
			state.cooldown = maxf(0.0, float(state.cooldown) - delta)
			if was_active and energy_tick_delta > 0.0:
				var spec: Dictionary = equipment_system.get_skill_spec(skill_id)
				var energy_cost: float = float(spec.get("energy_per_second", 0.0)) * ENERGY_COST_MULTIPLIER * energy_tick_delta
				if float(ship.energy) >= energy_cost:
					ship.energy -= energy_cost
				else:
					state.active_remaining = 0.0
			state.active_remaining = maxf(0.0, float(state.active_remaining) - delta)
			if was_active != (float(state.active_remaining) > 0.0):
				curve_changed = true
			states[skill_id] = state
		var flashes: Dictionary = ship.get("flash_factors", {})
		for factor_variant in flashes.keys():
			var factor: String = String(factor_variant)
			flashes[factor] = maxf(0.0, float(flashes[factor]) - delta)
		ship.flash_factors = flashes
		ship.skill_states = states
		_apply_active_skill_effects(index, ship, delta)
		equipment_system.update_ship(ship)
		if curve_changed:
			_rebuild_combat_curve(ship)
		ships[index] = ship
	for explosion_index in range(explosions.size() - 1, -1, -1):
		var explosion: Dictionary = explosions[explosion_index]
		explosion.time = float(explosion.time) - delta
		if float(explosion.time) <= 0.0:
			explosions.remove_at(explosion_index)
		else:
			explosions[explosion_index] = explosion


func _apply_active_skill_effects(index: int, ship: Dictionary, delta: float) -> void:
	if _skill_active(ship, "repair"):
		var repair_target := _lowest_hull_friendly_in_range(ship, 430.0)
		if repair_target >= 0:
			var ally: Dictionary = ships[repair_target]
			ally.hull = minf(float(ally.hull_max), float(ally.hull) + float(ally.hull_max) * 0.02 * delta)
			ally.speed_multiplier = minf(float(ally.get("speed_multiplier", 1.0)), 0.72)
			var ally_effects: Dictionary = ally.get("status_effects", {})
			ally_effects["repair_slow"] = {"remaining": 0.30, "speed_multiplier": 0.72}
			ally.status_effects = ally_effects
			ships[repair_target] = ally
			ship.speed_multiplier = minf(float(ship.speed_multiplier), 0.72)
			var source_effects: Dictionary = ship.get("status_effects", {})
			source_effects["repair_slow"] = {"remaining": 0.30, "speed_multiplier": 0.72}
			ship.status_effects = source_effects
	if _skill_active(ship, "taunt"):
		ship.target_priority_bonus = 0.65
		ship.damage_reduction = 0.15
	if _skill_active(ship, "dispatch"):
		ship.fire_rate_multiplier = 0.5
		for ally_index in ships.size():
			var ally: Dictionary = ships[ally_index]
			if ally.alive and ally.team == "friendly" and ally_index != index and ship.pos.distance_to(ally.pos) <= 460.0:
				ally.fire_rate_multiplier = maxf(float(ally.get("fire_rate_multiplier", 1.0)), 1.5)
				ships[ally_index] = ally
	if _skill_active(ship, "boost"):
		ship.speed_multiplier = maxf(float(ship.speed_multiplier), 1.15)


func _lowest_hull_friendly_in_range(source: Dictionary, radius: float) -> int:
	var best_index := -1
	var best_ratio := INF
	for index in ships.size():
		var ally: Dictionary = ships[index]
		if not ally.alive or ally.team != "friendly" or source.pos.distance_to(ally.pos) > radius:
			continue
		var ratio := float(ally.hull) / maxf(1.0, float(ally.hull_max))
		if ratio < best_ratio:
			best_ratio = ratio
			best_index = index
	return best_index


func _try_auto_skills() -> void:
	for index in ships.size():
		var ship: Dictionary = ships[index]
		if ship.team != "friendly" or not ship.alive:
			continue
		var target: Dictionary = _tactical_target(ship, _nearest_enemy(ship))
		if target.is_empty():
			continue
		var combat_pressure: Dictionary = ship.get("pressures", {}) if bool(ship.get("pressure_initialized", false)) else _combat_pressure(ship, target)
		var defense_pressure: float = float(combat_pressure.defense)
		var attack_window: float = float(combat_pressure.attack)
		var released: Array[String] = []
		for attempt in 3:
			var chosen: String = skill_decider.choose(ship, target, defense_pressure, attack_window, sim_time)
			if chosen.is_empty():
				chosen = equipment_system.choose_auto_skill(ship, defense_pressure, attack_window)
			var spec: Dictionary = equipment_system.get_skill_spec(chosen)
			if spec.is_empty():
				break
			if not _try_activate_skill(index, chosen, target):
				break
			ship = ships[index]
			if float(ship.energy) < float(spec.get("energy_per_second", 0.0)) * ENERGY_COST_MULTIPLIER * 0.25 + _energy_reserve(ship):
				ship.skill_reason = "保留能量，暂缓%s" % String(spec.name)
				break
			var state: Dictionary = ship.skill_states.get(chosen, {})
			state.cooldown = float(spec.cooldown)
			state.active_remaining = float(spec.duration)
			ship.skill_states[chosen] = state
			_rebuild_combat_curve(ship)
			released.append(String(spec.name))
			_mark_flash(ship, "skill")
			_mark_flash(ship, "defense" if chosen == "defense" else "attack")
		if not released.is_empty():
			ship.skill_reason = "释放 " + " + ".join(released)
			if String(ship.get("ai_profile", "")) == "npc_pressure_bid":
				var bid_state: Dictionary = ship.get("pressure_bid_state", {})
				bid_state.momentum = maxf(0.0, float(bid_state.get("momentum", 0.0)) - 0.16 * float(released.size()))
				ship.pressure_bid_state = bid_state
				ship.subjective_momentum = float(bid_state.momentum)
			_add_log("%s：%s" % [ship.name, ship.skill_reason])
		ships[index] = ship


func _try_activate_skill(index: int, skill_id: String, target: Dictionary) -> bool:
	var ship: Dictionary = ships[index]
	if not ship.get("equipped_skills", []).has(skill_id):
		return false
	var spec: Dictionary = equipment_system.get_skill_spec(skill_id)
	var state: Dictionary = ship.get("skill_states", {}).get(skill_id, {})
	if spec.is_empty() or float(state.get("cooldown", 0.0)) > 0.0 or float(state.get("active_remaining", 0.0)) > 0.0:
		return false
	if skill_id == "blink" and String(ship.get("intent", "")) not in ["evade", "charge"]:
		return false
	var energy_cost := float(spec.get("energy_cost", float(spec.get("energy_per_second", 0.0)) * ENERGY_COST_MULTIPLIER * 0.25))
	if skill_id == "barrage":
		var weapon_count := 0
		for weapon_id in ship.get("equipped_weapons", []):
			if not String(weapon_id).is_empty():
				weapon_count += 1
		energy_cost = float(weapon_count * 4)
	if float(ship.energy) < energy_cost + _energy_reserve(ship):
		return false
	ship.energy -= energy_cost
	state.cooldown = float(spec.cooldown)
	state.active_remaining = float(spec.duration)
	ship.skill_states[skill_id] = state
	if skill_id == "blink":
		var direction: Vector2 = Vector2(ship.get("evade_vector", Vector2.ZERO))
		if direction.length_squared() < 0.01:
			direction = Vector2.RIGHT.rotated(float(ship.heading) + (PI * 0.5 if String(ship.intent) == "evade" else 0.0))
		ship.pos = _nudge_outside_obstacles(ship.pos + direction.normalized() * 170.0, 22.0)
	elif skill_id == "barrage":
		ships[index] = ship
		_try_fire_weapons(index, target, true)
		ship = ships[index]
	ships[index] = ship
	return true


func _skill_active(ship: Dictionary, skill_id: String) -> bool:
	var state: Dictionary = ship.get("skill_states", {}).get(skill_id, {})
	return float(state.get("active_remaining", 0.0)) > 0.0


## Public loadout API for hangar UI, rewards and scripted missions.  A caller
## only supplies equipment IDs; skill grants and state setup stay centralized.
func set_equipped_equipment(ship_id: String, equipment_ids: Array[String]) -> bool:
	var seen: Dictionary = {}
	for equipment_id in equipment_ids:
		if EquipmentCatalogClass.get_spec(equipment_id).is_empty() or seen.has(equipment_id):
			return false
		seen[equipment_id] = true
	for index in ships.size():
		var ship: Dictionary = ships[index]
		if String(ship.get("id", "")) != ship_id or String(ship.get("team", "")) != "friendly":
			continue
		ship.equipped_equipment = equipment_ids.duplicate()
		ship.equipment_battle_start_applied = false
		equipment_system.initialize_ship(ship)
		ships[index] = ship
		equipment_system.initialize_battle(self)
		_add_log("%s 的装备已更新。" % String(ship.get("name", ship_id)))
		return true
	return false


func get_equipment_loadout(ship_id: String) -> Array[String]:
	for ship in ships:
		if String(ship.get("id", "")) == ship_id:
			var result: Array[String] = []
			for equipment_id in ship.get("equipped_equipment", []):
				result.append(String(equipment_id))
			return result
	return []


func _desired_position(ship: Dictionary, target: Dictionary) -> Vector2:
	if ship.team == "friendly" and bool(ship.get("has_manual_target", false)) and String(ship.get("intent", "")) == "path":
		return tactical_navigation_system.apply_navigation_dispersion(self, ship, Vector2(ship.manual_target))
	return tactical_navigation_system.desired_position(self, ship, target)

func _flank_goal(ship: Dictionary, target: Dictionary) -> Vector2:
	return tactical_navigation_system.flank_goal(self, ship, target)

func _apply_navigation_bias(ship: Dictionary, tactical_goal: Vector2, navigation_point: Vector2) -> Vector2:
	return tactical_navigation_system.apply_navigation_bias(self, ship, tactical_goal, navigation_point)

func _apply_cohesion_pressure(ship: Dictionary, goal: Vector2) -> Vector2:
	return tactical_navigation_system.apply_cohesion_pressure(self, ship, goal)

func _formation_anchor(ship: Dictionary, target: Dictionary, route: Dictionary) -> Vector2:
	return tactical_navigation_system.formation_anchor(self, ship, target, route)

func _formation_leader(ship: Dictionary) -> Dictionary:
	return tactical_navigation_system.formation_leader(ships, ship)

func _update_route_progress(ship: Dictionary) -> void:
	if ship.team != "friendly":
		ship.route_index = 0
		return
	if bool(ship.get("has_manual_target", false)):
		if ship.pos.distance_to(Vector2(ship.manual_target)) < 42.0:
			ship.has_manual_target = false
			ship.command_intent = ""
			ship.command_bias = 0.0
			ship.intent = "formation"
			ship.decision = "RTS target reached; resuming formation"
		return
	navigation_system.update_route_progress(ship, waypoints)


func _route_anchor(ship: Dictionary) -> Dictionary:
	return navigation_system.route_anchor(ship, waypoints, _friendly_center() + Vector2.RIGHT * 420.0)

func _steer_ship(ship: Dictionary, desired_position: Vector2, delta: float) -> void:
	ShipSteeringClass.step(ship, desired_position, delta, GEAR_SPEED, get_obstacles())


func _world_to_screen(world_position: Vector2) -> Vector2:
	return WORLD.get_center() + (world_position - camera_center) * map_zoom


func _screen_to_world(screen_position: Vector2) -> Vector2:
	return camera_center + (screen_position - WORLD.get_center()) / map_zoom


func _clamp_camera() -> void:
	# 深空战场没有逻辑地图边界；镜头可以自由平移。
	pass


func _ship_at_screen(screen_point: Vector2, required_team: String = "") -> Dictionary:
	var result: Dictionary = {}
	var best_distance := 22.0
	for ship in ships:
		if not ship.alive or (not required_team.is_empty() and ship.team != required_team):
			continue
		var distance: float = screen_point.distance_to(_world_to_screen(ship.pos))
		if distance <= best_distance:
			best_distance = distance
			result = ship
	return result


func _set_selection(ship_ids: Array[String]) -> void:
	selected_ship_ids.clear()
	selected_ship_ids.assign(ship_ids)
	selected_ship_id = selected_ship_ids[0] if not selected_ship_ids.is_empty() else ""
	selected_enemy_id = ""
	selected_enemy_ids.clear()


func _select_ships_in_rect(rect: Rect2) -> void:
	var friendlies: Array[String] = []
	var enemies: Array[String] = []
	for ship in ships:
		if not ship.alive or not rect.has_point(_world_to_screen(ship.pos)):
			continue
		if ship.team == "friendly":
			friendlies.append(String(ship.id))
		else:
			enemies.append(String(ship.id))
	selected_ship_ids.clear()
	selected_ship_ids.assign(friendlies)
	selected_ship_id = friendlies[0] if not friendlies.is_empty() else ""
	selected_enemy_ids.clear()
	selected_enemy_ids.assign(enemies)
	selected_enemy_id = enemies[0] if not enemies.is_empty() else ""
	if not friendlies.is_empty() or not enemies.is_empty():
		_add_log("框选：%d 友军，%d 敌军。" % [friendlies.size(), enemies.size()])


func _normalized_rect(start: Vector2, finish: Vector2) -> Rect2:
	return Rect2(start.min(finish), (finish - start).abs())


func _waypoint_at_screen(screen_point: Vector2) -> int:
	for index in waypoints.size():
		if screen_point.distance_to(_world_to_screen(waypoints[index])) <= 13.0:
			return index
	return -1


func _remove_waypoint(index: int) -> void:
	if index < 0 or index >= waypoints.size():
		return
	waypoints.remove_at(index)
	for ship_index in ships.size():
		var ship: Dictionary = ships[ship_index]
		ship.route_index = clampi(int(ship.route_index), 0, maxi(0, waypoints.size() - 1))
		ships[ship_index] = ship
	_add_log("已删除路径点。")


func _try_fire_weapons(source_index: int, target: Dictionary, forced_salvo := false) -> void:
	var source: Dictionary = ships[source_index]
	if not source.alive or bool(source.get("weapon_silent", false)):
		return
	var reserve: float = _energy_reserve(source)
	var weapon_cooldowns: Dictionary = source.get("weapon_cooldowns", {})
	var equipped: Array = source.get("equipped_weapons", [])
	for slot_index in equipped.size():
		var weapon_id_variant = equipped[slot_index]
		var weapon_id: String = String(weapon_id_variant)
		var cooldown_key := "slot_%d" % slot_index
		var spec: Dictionary = WeaponCatalogClass.get_spec(weapon_id)
		if spec.is_empty():
			continue
		var weapon_target: Dictionary = _most_threatening_target_for_weapon(source, spec)
		if weapon_target.is_empty():
			continue
		var distance: float = source.pos.distance_to(weapon_target.pos)
		if (float(weapon_cooldowns.get(cooldown_key, 0.0)) > 0.0 and not forced_salvo) or distance > _weapon_range(source, spec):
			continue
		var energy_cost := float(spec.energy) * ENERGY_COST_MULTIPLIER
		if float(source.energy) < energy_cost + reserve:
			continue
		weapon_cooldowns[cooldown_key] = float(spec.cooldown) / maxf(0.1, float(source.get("fire_rate_multiplier", 1.0))) + (0.5 if forced_salvo else 0.0)
		source.energy -= energy_cost
		source.last_target = String(weapon_target.id)
		source.last_attack_target = String(weapon_target.id)
		var shot_count := maxi(1, int(spec.get("burst_count", 1)))
		for shot in shot_count:
			if bool(spec.get("laser_weapon", false)):
				# Continuous ember laser is a pure heat applicator. Its damage is
				# entirely produced by the independently timed flame debuff.
				_sustain_laser(source, weapon_target, cooldown_key, spec)
				source = _track_flame_weapon(source, weapon_target, cooldown_key, spec)
			else:
				projectile_system.spawn(self, source, weapon_target, spec, _weapon_accuracy(source, spec, distance), _weapon_damage(source, spec) * float(source.combat_scale))
	source.weapon_cooldowns = weapon_cooldowns
	ships[source_index] = source


func _most_threatening_target_for_weapon(source: Dictionary, spec: Dictionary) -> Dictionary:
	return combat_system.select_target(self, source, spec)

func _can_attack_target(source: Dictionary, target: Dictionary) -> bool:
	if not source.alive or not target.alive or not _has_clear_line(source.pos, target.pos):
		return false
	var distance: float = source.pos.distance_to(target.pos)
	for weapon_id_variant in source.get("equipped_weapons", []):
		var spec: Dictionary = WeaponCatalogClass.get_spec(String(weapon_id_variant))
		if not spec.is_empty() and distance <= _weapon_range(source, spec):
			return true
	return false


func _fire_laser(source: Dictionary, target: Dictionary, hit_chance: float, damage: float, color: Color, width: float, trace_time: float) -> bool:
	return combat_system.fire_laser(self, source, target, hit_chance, damage, color, width, trace_time)


func _track_flame_weapon(source: Dictionary, target: Dictionary, slot_key: String, spec: Dictionary) -> Dictionary:
	var tracking: Dictionary = source.get("flame_tracking", {})
	var slot: Dictionary = tracking.get(slot_key, {"target_id": "", "elapsed": 0.0, "last_shot_time": -999.0})
	var shot_gap: float = sim_time - float(slot.get("last_shot_time", -999.0))
	var started_new_beam: bool = String(slot.get("target_id", "")) != String(target.id) or shot_gap > float(spec.get("cooldown", 0.25)) * 1.75
	if started_new_beam:
		slot = {"target_id": String(target.id), "elapsed": 0.0, "last_shot_time": sim_time}
		var initial_target_index: int = _ship_index(String(target.id))
		if initial_target_index >= 0:
			var initial_flame_target: Dictionary = ships[initial_target_index]
			equipment_system.add_flame(initial_flame_target)
			ships[initial_target_index] = initial_flame_target
	else:
		slot.elapsed = float(slot.get("elapsed", 0.0)) + shot_gap
		slot.last_shot_time = sim_time
	if not started_new_beam and float(slot.get("elapsed", 0.0)) >= float(spec.get("flame_interval", 1.5)):
		slot.elapsed = 0.0
		var target_index: int = _ship_index(String(target.id))
		if target_index >= 0:
			var flame_target: Dictionary = ships[target_index]
			equipment_system.add_flame(flame_target)
			ships[target_index] = flame_target
	tracking[slot_key] = slot
	source.flame_tracking = tracking
	return source


func _sustain_laser(source: Dictionary, target: Dictionary, slot_key: String, spec: Dictionary) -> void:
	var key: String = "%s:%s" % [String(source.id), slot_key]
	var replacement := {
		"key": key, "source_id": String(source.id), "target_id": String(target.id),
		"color": Color(spec.color), "width": float(spec.width),
		"cooldown_key": slot_key,
		"expires_at": sim_time + float(spec.get("cooldown", 0.25)) * 1.70
	}
	for index in continuous_lasers.size():
		if String(continuous_lasers[index].get("key", "")) == key:
			continuous_lasers[index] = replacement
			return
	continuous_lasers.append(replacement)

func _update_lasers(delta: float) -> void:
	combat_system.update_lasers(laser_traces, delta)
	damage_numbers.update(delta)
	for index in range(continuous_lasers.size() - 1, -1, -1):
		var beam: Dictionary = continuous_lasers[index]
		var source_index: int = _ship_index(String(beam.get("source_id", "")))
		var target_index: int = _ship_index(String(beam.get("target_id", "")))
		if float(beam.get("expires_at", 0.0)) < sim_time or source_index < 0 or target_index < 0 or not bool(ships[source_index].get("alive", false)) or not bool(ships[target_index].get("alive", false)):
			if source_index >= 0 and bool(ships[source_index].get("alive", false)):
				var source: Dictionary = ships[source_index]
				var weapon_cooldowns: Dictionary = source.get("weapon_cooldowns", {})
				var cooldown_key: String = String(beam.get("cooldown_key", ""))
				if not cooldown_key.is_empty():
					weapon_cooldowns[cooldown_key] = maxf(float(weapon_cooldowns.get(cooldown_key, 0.0)), 1.0)
					source.weapon_cooldowns = weapon_cooldowns
					ships[source_index] = source
			continuous_lasers.remove_at(index)


func _update_projectiles(delta: float) -> void:
	projectile_system.update(self, delta)


func _hostile_projectiles_near(ship: Dictionary, radius: float) -> Array:
	return projectile_system.query_hostile_projectiles(self, ship, radius)


func _intercept_projectile(projectile_id: int) -> bool:
	return projectile_system.intercept(self, projectile_id)


func _resolve_projectile_hit(projectile: Dictionary, victim_index: int) -> void:
	_resolve_projectile_damage(projectile, victim_index, 1.0)


func _resolve_projectile_damage(projectile: Dictionary, victim_index: int, multiplier := 1.0) -> void:
	var victim: Dictionary = ships[victim_index]
	var source_index: int = _ship_index(String(projectile.get("source_id", "")))
	var source: Dictionary = ships[source_index] if source_index >= 0 else {}
	var final_damage: float = float(projectile.get("damage", 0.0)) * multiplier
	if not source.is_empty() and source.team == "friendly" and _skill_active(source, "focus") and bool(victim.get("attacked_friendly", false)):
		final_damage *= 1.75
	if victim.team == "friendly" and _skill_active(victim, "defense"):
		var shield_forward := Vector2.RIGHT.rotated(float(victim.get("defense_facing", victim.heading)))
		var incoming_from: Vector2 = Vector2(projectile.get("origin", projectile.pos)) - victim.pos
		if incoming_from.length_squared() > 0.01 and shield_forward.dot(incoming_from.normalized()) >= 0.0:
			final_damage *= 0.20
	final_damage *= 1.0 - clampf(float(victim.get("damage_reduction", 0.0)), 0.0, 0.90)
	if not source.is_empty():
		source.last_attack_time = sim_time
		if source.team == "enemy" and victim.team == "friendly":
			source.attacked_friendly = true
			source.last_attacked_friendly_time = sim_time
		ships[source_index] = source
	victim.hull = maxf(0.0, float(victim.hull) - final_damage)
	victim.recent_damage_taken = float(victim.get("recent_damage_taken", 0.0)) + final_damage
	_record_damage_number(victim, final_damage)
	equipment_system.record_damage(victim, final_damage)
	if not source.is_empty() and source.team == "friendly":
		victim.last_friendly_attack_time = sim_time
	var new_damage_band: int = clampi(int(floor(float(victim.hull) / maxf(1.0, float(victim.hull_max)) * 4.0)), 0, 4)
	if new_damage_band != int(victim.get("curve_damage_band", 4)):
		_rebuild_combat_curve(victim)
	if victim.hull <= 0.0:
		victim.alive = false
		victim.speed = 0.0
		ship_destroyed.emit(Vector2(victim.pos))
		_add_log("%s destroyed." % victim.name)
	ships[victim_index] = victim


func _apply_status_damage(victim_index: int, damage: float) -> void:
	if victim_index < 0 or victim_index >= ships.size() or damage <= 0.0:
		return
	var victim: Dictionary = ships[victim_index]
	if not bool(victim.get("alive", false)):
		return
	var final_damage: float = damage * (1.0 - clampf(float(victim.get("damage_reduction", 0.0)), 0.0, 0.90))
	victim.hull = maxf(0.0, float(victim.hull) - final_damage)
	victim.recent_damage_taken = float(victim.get("recent_damage_taken", 0.0)) + final_damage
	_record_damage_number(victim, final_damage, Color("ff9d3c"))
	equipment_system.record_damage(victim, final_damage)
	if float(victim.hull) <= 0.0:
		victim.alive = false
		victim.speed = 0.0
		ship_destroyed.emit(Vector2(victim.pos))
		_add_log("%s destroyed." % String(victim.name))
	ships[victim_index] = victim


func _record_damage_number(victim: Dictionary, damage: float, color: Color = Color.WHITE) -> void:
	damage_numbers.record(String(victim.get("id", "")), damage, color)


func _has_clear_line(from: Vector2, to: Vector2) -> bool:
	return combat_system.has_clear_line(from, to, get_obstacles())


func _segment_intersects_circle(from: Vector2, to: Vector2, center: Vector2, radius: float) -> bool:
	return combat_system.segment_intersects_circle(from, to, center, radius)


func _ship_at(point: Vector2, required_team: String = "") -> Dictionary:
	return battle_queries.ship_at(ships, point, required_team)


func _nearest_enemy(ship: Dictionary) -> Dictionary:
	return battle_queries.nearest_enemy(ships, ship)


func _tactical_target(ship: Dictionary, fallback: Dictionary) -> Dictionary:
	if String(ship.get("intent", "")) in ["support", "guard"]:
		var threat_data: Dictionary = tactical_navigation_system.threatened_ally(self, ship)
		return tactical_navigation_system.attacker_of_ally(self, threat_data.get("ally", {}), fallback)
	return fallback


func _lowest_hull_ally(ship: Dictionary) -> Dictionary:
	return battle_queries.lowest_hull_ally(ships, ship)


func _friendly_center() -> Vector2:
	return battle_queries.friendly_center(ships)


func _alive_count(team: String) -> int:
	return battle_queries.alive_count(ships, team)


func _alive_enemy_kind(kind: String) -> int:
	return battle_queries.alive_enemy_kind(ships, kind)


func _nearby_count(ship: Dictionary, team: String, radius: float) -> int:
	return battle_queries.nearby_count(ships, ship, team, radius)


func _clamp_menu_position(position: Vector2) -> Vector2:
	return Vector2(clampf(position.x, WORLD.position.x + 12.0, WORLD.end.x - 470.0), clampf(position.y, WORLD.position.y + 12.0, WORLD.end.y - 338.0))


func _apply_player_intent(ship_id: String, intent: String, cost: float) -> void:
	player_command_system.apply_intent(self, ship_id, intent, cost)

func _apply_player_action(ship_id: String, action: String, variant: String, cost: float) -> void:
	player_command_system.apply_action(self, ship_id, action, variant, cost)

func _set_manual_gear(ship_id: String, gear: int) -> void:
	gear = clampi(gear, 0, 3)
	for index in ships.size():
		var ship: Dictionary = ships[index]
		if ship.id != ship_id:
			continue
		ship.gear = gear
		ship.gear_lock = 12.0
		ship.decision = "玩家调速：%s档（12 秒）" % [["低", "中", "高速", "极速"][gear]]
		ships[index] = ship
		_add_log("%s 速度档设为 %d。" % [ship.name, gear + 1])
		return


func _add_log(message: String) -> void:
	event_log.push_front(message)
	if event_log.size() > 4:
		event_log.pop_back()


func _tactical_field_sample(world_point: Vector2, supplied_brightness_unit := -1.0) -> Dictionary:
	match tactical_layer:
		"team_mood":
			var total_weight := 0.0
			var atmosphere := 0.0
			for ship in ships:
				if not ship.alive or ship.team != "friendly":
					continue
				var distance: float = ship.pos.distance_to(world_point)
				var weight := exp(-pow(distance / 440.0, 2.0))
				var state: Dictionary = ship.get("team_state", {})
				var mood: float = (float(state.get("mood", 0.0)) + 1.0) * 0.5
				var organization: float = (float(state.get("organization", 0.0)) + 1.0) * 0.5
				atmosphere += weight * (mood * 0.62 + organization * 0.38)
				total_weight += weight
			if total_weight <= 0.01:
				return {"intensity": 0.0, "color": Color.TRANSPARENT}
			var strength: float = clampf(total_weight * 0.55, 0.0, 1.0)
			var tone: float = clampf(atmosphere / total_weight, 0.0, 1.0)
			return {"intensity": strength, "color": CADUITheme.CYAN if tone >= 0.5 else CADUITheme.MAGENTA, "field_kind": "mood"}
		"friendly_weapon", "enemy_weapon":
			# Tactical fields are presentation-only team overlays. AI pressure and
			# skirmish/sniper voting never consume this stacked output.
			var wanted_team := "friendly" if tactical_layer == "friendly_weapon" else "enemy"
			var output_sum := 0.0
			for ship in ships:
				if not ship.alive or ship.team != wanted_team or not _has_clear_line(ship.pos, world_point):
					continue
				var peak: float = maxf(0.01, float(ship.get("combat_curve", {}).get("peak_value", 1.0)))
				output_sum += _curve_value(ship, ship.pos.distance_to(world_point))
			var brightness_unit: float = supplied_brightness_unit if supplied_brightness_unit > 0.0 else _tactical_weapon_brightness_unit(wanted_team)
			return {"intensity": output_sum, "brightness_unit": brightness_unit, "color": CADUITheme.CYAN if wanted_team == "friendly" else CADUITheme.RED, "field_kind": "weapon"}
	return {"intensity": 0.0, "color": Color.TRANSPARENT}


func _tactical_weapon_brightness_unit(team: String) -> float:
	# Use one installed weapon at its own favourable distance as one exposure
	# stop.  This preserves visual headroom for four weapon slots and overlap
	# from several ships instead of normalizing every ship to the same peak.
	var total := 0.0
	var count := 0
	for ship in ships:
		if not ship.alive or ship.team != team:
			continue
		for weapon_id_variant in ship.get("equipped_weapons", []):
			var spec: Dictionary = WeaponCatalogClass.get_spec(String(weapon_id_variant))
			if spec.is_empty():
				continue
			var favourable_distance := _weapon_range(ship, spec) * 0.55
			total += combat_system.weapon_advantage_output(ship, spec, favourable_distance)
			count += 1
	return maxf(0.01, total / maxf(1.0, float(count)))


func _get_ship(ship_id: String) -> Dictionary:
	for ship in ships:
		if ship.id == ship_id:
			return ship
	return {}


func _ship_index(ship_id: String) -> int:
	for index in ships.size():
		if String(ships[index].id) == ship_id:
			return index
	return -1


func _set_equipped_weapon(ship_id: String, slot: int, weapon_id: String) -> void:
	var index: int = _ship_index(ship_id)
	if index < 0:
		return
	var ship: Dictionary = ships[index]
	var equipped: Array = ship.equipped_weapons
	var weapon_slots := int(ship.get("weapon_slots", 2))
	while equipped.size() < weapon_slots:
		equipped.append("")
	if slot < 0 or slot >= weapon_slots or WeaponCatalogClass.get_spec(weapon_id).is_empty():
		return
	equipped[slot] = weapon_id
	ship.equipped_weapons = equipped
	ship.weapon_cooldowns["slot_%d" % slot] = 0.0
	_rebuild_combat_curve(ship)
	ships[index] = ship
	_add_log("%s 装备 %s" % [ship.name, WeaponCatalogClass.get_spec(weapon_id).name])


func set_ship_class(ship_id: String, class_id: String) -> bool:
	var index := _ship_index(ship_id)
	var spec := ShipCatalogClass.get_spec(class_id)
	if index < 0 or spec.is_empty():
		return false
	var ship: Dictionary = ships[index]
	if ship.team != "friendly":
		return false
	var hull_ratio := float(ship.hull) / maxf(1.0, float(ship.hull_max))
	var energy_ratio := float(ship.energy) / maxf(1.0, float(ship.energy_max))
	ship.ship_class = class_id
	ship.weapon_slots = int(spec.weapon_slots)
	ship.hull_max = float(ship.get("base_hull_max", ship.hull_max)) * float(spec.hull_multiplier)
	ship.hull = ship.hull_max * hull_ratio
	ship.top_speed = float(ship.get("base_top_speed", ship.top_speed)) * float(spec.speed_multiplier)
	ship.energy_max = ENERGY_MAX * float(spec.energy_multiplier)
	ship.energy = ship.energy_max * energy_ratio
	ship.energy_regen_multiplier = float(spec.energy_regen_multiplier)
	var equipped: Array = ship.get("equipped_weapons", [])
	equipped.resize(int(spec.weapon_slots))
	for slot_index in equipped.size():
		if equipped[slot_index] == null:
			equipped[slot_index] = ""
	ship.equipped_weapons = equipped
	ship.weapon_cooldowns.clear()
	for slot_index in equipped.size():
		ship.weapon_cooldowns["slot_%d" % slot_index] = 0.0
	_rebuild_combat_curve(ship)
	ships[index] = ship
	_add_log("%s 更换为 %s。" % [ship.name, String(spec.name)])
	return true


func configure_enemy_fleet(cruisers: int, battleships: int, drone_nests: int = -1) -> void:
	enemy_mode = "standard"
	var resolved_nests: int = int(enemy_configuration.get("drone_nest", 0)) if drone_nests < 0 else drone_nests
	enemy_configuration = {"cruiser": clampi(cruisers, 0, 12), "battleship": clampi(battleships, 0, 6), "drone_nest": clampi(resolved_nests, 0, 4)}
	if int(enemy_configuration.cruiser) + int(enemy_configuration.battleship) + int(enemy_configuration.drone_nest) <= 0:
		enemy_configuration.cruiser = 1
	enemy_spawner.apply_configuration(self, enemy_configuration)
	selected_enemy_id = ""
	selected_enemy_ids.clear()
	_add_log("Enemy configuration: CA %d, BB %d, drone nests %d." % [enemy_configuration.cruiser, enemy_configuration.battleship, enemy_configuration.drone_nest])


func set_ship_ai_profile(ship_id: String, profile: String) -> bool:
	var index := _ship_index(ship_id)
	if index < 0:
		return false
	var ship: Dictionary = ships[index]
	var allowed: Array[String] = NPCCatalogClass.ai_profiles() if ship.team == "friendly" else AIRegistryClass.enemy_profiles()
	if profile not in allowed:
		return false
	ship.ai_profile = profile
	ships[index] = ship
	return true


func set_enemy_ai_profile(profile: String) -> bool:
	if profile not in AIRegistryClass.enemy_profiles():
		return false
	enemy_ai_profile = profile
	for index in ships.size():
		var ship: Dictionary = ships[index]
		if ship.team == "enemy":
			ship.ai_profile = profile
			ships[index] = ship
	return true


func _swap_npc_assignment(ship_id: String, npc_id: String) -> void:
	var left_index: int = _ship_index(ship_id)
	var right_index := -1
	for index in ships.size():
		if ships[index].team == "friendly" and String(ships[index].npc_id) == npc_id:
			right_index = index
			break
	if left_index < 0 or right_index < 0 or left_index == right_index:
		return
	var left: Dictionary = ships[left_index]
	var right: Dictionary = ships[right_index]
	for key in ["npc_id", "npc_name", "personality", "skill_library", "equipped_skills", "skill_states", "tactical_plan"]:
		var temporary = left[key]
		left[key] = right[key]
		right[key] = temporary
	ships[left_index] = left
	ships[right_index] = right
	_add_log("%s 与 %s 交换了 NPC。" % [left.name, right.name])


func _toggle_npc_skill(ship_id: String, skill_id: String) -> void:
	var index: int = _ship_index(ship_id)
	if index < 0:
		return
	var ship: Dictionary = ships[index]
	if skill_id in ship.equipped_skills:
		ship.equipped_skills.erase(skill_id)
	elif ship.equipped_skills.size() < 3:
		ship.equipped_skills.append(skill_id)
	else:
		_add_log("该 NPC 的技能槽已满。")
		return
	ships[index] = ship
