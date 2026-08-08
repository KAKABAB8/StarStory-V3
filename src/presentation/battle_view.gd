class_name BattleView
extends Node2D

const WeaponCatalogClass = preload("res://src/model/weapon_catalog.gd")
const SkillCatalogClass = preload("res://src/model/skill_catalog.gd")

var session: Node
var battle_input: BattleInput
var font: Font

func bind(bound_session: Node, bound_input: BattleInput) -> void:
	session = bound_session
	battle_input = bound_input
	font = ThemeDB.fallback_font
	z_index = 1
	queue_redraw()

func _process(_delta: float) -> void:
	if session != null:
		queue_redraw()

## The field is intentionally rendered by the view layer, not BattleSession.
## Sampling still delegates to the simulation's LOS/combat data.
func _draw() -> void:
	if session == null:
		return
	var world: Rect2 = session.WORLD
	_draw_background(world)
	if session.get("bsp_map") != null:
		session.bsp_map.draw_to_view(self, session)
	_draw_tactical_field(world)
	_draw_waypoints(world)
	_draw_obstacles(world)
	_draw_manual_targets()
	_draw_target_links()
	for ship in session.ships:
		_draw_weapon_ranges(ship)
	for laser in session.laser_traces:
		draw_line(session._world_to_screen(laser.from), session._world_to_screen(laser.to), CADUITheme.snap(laser.color), float(laser.width))
	for beam in session.continuous_lasers:
		var source_index: int = session._ship_index(String(beam.get("source_id", "")))
		var target_index: int = session._ship_index(String(beam.get("target_id", "")))
		if source_index < 0 or target_index < 0:
			continue
		var source: Dictionary = session.ships[source_index]
		var target: Dictionary = session.ships[target_index]
		if not bool(source.get("alive", false)) or not bool(target.get("alive", false)):
			continue
		var beam_color: Color = CADUITheme.snap(beam.get("color", Color.WHITE))
		var glow_color := beam_color
		glow_color.a = 0.24
		var from: Vector2 = session._world_to_screen(Vector2(source.pos))
		var to: Vector2 = session._world_to_screen(Vector2(target.pos))
		draw_line(from, to, glow_color, float(beam.get("width", 1.0)) + 4.0)
		draw_line(from, to, beam_color, float(beam.get("width", 1.0)))
	for ship in session.ships:
		var damage_entry: Dictionary = session.damage_numbers.get_entry(String(ship.get("id", "")))
		if damage_entry.is_empty() or not bool(ship.get("alive", false)):
			continue
		var age: float = float(damage_entry.get("age", 0.0))
		var drift: float = age * 28.0
		var number_color: Color = damage_entry.get("color", Color.WHITE)
		number_color.a = clampf(1.0 - age / 0.72, 0.0, 1.0)
		var number_position: Vector2 = session._world_to_screen(Vector2(ship.pos)) + Vector2(-10.0, -26.0 - drift)
		draw_string(font, number_position, "-%d" % roundi(float(damage_entry.get("damage", 0.0))), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, number_color)
	_draw_projectiles()
	_draw_explosions()
	for ship in session.ships:
		_draw_ship(ship)
	if session.is_box_selecting:
		draw_rect(session.selection_box, CADUITheme.PANEL, true)
		draw_rect(session.selection_box, CADUITheme.CYAN, false, 1.0)

func _draw_background(world: Rect2) -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), CADUITheme.VOID, true)
	draw_rect(world, CADUITheme.PAPER, true)
	draw_rect(world, CADUITheme.INK, false, 1.0)
	for x in range(int(world.position.x) + 38, int(world.end.x), 80):
		draw_line(Vector2(x, world.position.y), Vector2(x, world.end.y), CADUITheme.GRID, 1.0)
	for y in range(int(world.position.y) + 28, int(world.end.y), 60):
		draw_line(Vector2(world.position.x, y), Vector2(world.end.x, y), CADUITheme.GRID, 1.0)
	_draw_corner_brackets(world, CADUITheme.GREEN)
	draw_string(font, world.position + Vector2(13, 19), "TACTICAL SPACE / UNBOUNDED", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CADUITheme.GREEN)

func _draw_corner_brackets(rect: Rect2, color: Color) -> void:
	var length := 12.0
	for corner in [[rect.position, Vector2.RIGHT, Vector2.DOWN], [Vector2(rect.end.x, rect.position.y), Vector2.LEFT, Vector2.DOWN], [Vector2(rect.position.x, rect.end.y), Vector2.RIGHT, Vector2.UP], [rect.end, Vector2.LEFT, Vector2.UP]]:
		draw_line(corner[0], corner[0] + corner[1] * length, color, 1.0)
		draw_line(corner[0], corner[0] + corner[2] * length, color, 1.0)

func _draw_tactical_field(world: Rect2) -> void:
	if session.tactical_layer == "none":
		return
	# Small, alpha-blended samples make the field visually continuous while the
	# simulation remains authoritative. Brightness uses log exposure so multiple
	# weapon slots and overlapping ships retain readable steps before clipping.
	var cell := 12.0
	var wanted_team := "friendly" if session.tactical_layer == "friendly_weapon" else "enemy"
	var brightness_unit: float = session._tactical_weapon_brightness_unit(wanted_team) if session.tactical_layer in ["friendly_weapon", "enemy_weapon"] else -1.0
	for screen_y in range(int(world.position.y), int(world.end.y), int(cell)):
		for screen_x in range(int(world.position.x), int(world.end.x), int(cell)):
			var center := Vector2(screen_x + cell * 0.5, screen_y + cell * 0.5)
			var sample: Dictionary = session._tactical_field_sample(session._screen_to_world(center), brightness_unit)
			var raw_intensity: float = float(sample.get("intensity", 0.0))
			if raw_intensity <= 0.001:
				continue
			var exposure: float = raw_intensity
			if String(sample.get("field_kind", "")) == "weapon":
				exposure /= maxf(0.01, float(sample.get("brightness_unit", 1.0)))
			var lightness: float = clampf(log(1.0 + exposure) / log(13.0), 0.0, 1.0)
			var shaped: float = pow(lightness, 0.72)
			var base: Color = Color(sample.get("color", CADUITheme.GRID))
			var field_color := Color(base.r * lerpf(0.14, 1.0, shaped), base.g * lerpf(0.14, 1.0, shaped), base.b * lerpf(0.14, 1.0, shaped), lerpf(0.05, 0.78, shaped))
			draw_rect(Rect2(screen_x, screen_y, cell + 1.0, cell + 1.0), field_color, true)
	draw_string(font, world.position + Vector2(214, 19), "FIELD: %s" % String(session._tactical_layer_name()), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CADUITheme.CYAN)

func _draw_waypoints(world: Rect2) -> void:
	if session.waypoints.is_empty():
		draw_string(font, world.position + Vector2(18, 40), "ROUTE: NONE / FLEET AUTONOMOUS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CADUITheme.MUTED)
		return
	for index in session.waypoints.size():
		var point: Vector2 = session._world_to_screen(session.waypoints[index])
		if index > 0:
			draw_dashed_line(session._world_to_screen(session.waypoints[index - 1]), point, CADUITheme.GREEN, 1.2, 7.0)
		draw_circle(point, 7.0, CADUITheme.VOID)
		draw_arc(point, 7.0, 0.0, TAU, 16, CADUITheme.GREEN, 1.5)
		draw_string(font, point + Vector2(10, -9), "NAV-%02d" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CADUITheme.GREEN)

func _draw_obstacles(world: Rect2) -> void:
	for obstacle in session.get_obstacles():
		var rect: Rect2 = obstacle.rect
		var screen_rect := Rect2(session._world_to_screen(rect.position), rect.size * session.map_zoom)
		if not world.intersects(screen_rect):
			continue
		var collision_fill: Color = CADUITheme.snap(obstacle.color)
		collision_fill.a = 0.10
		draw_rect(screen_rect, collision_fill, true)
		draw_rect(screen_rect, CADUITheme.YELLOW, false, 1.2)


func _draw_manual_targets() -> void:
	for ship in session.ships:
		if not ship.alive or ship.team != "friendly" or not bool(ship.get("has_manual_target", false)):
			continue
		var origin: Vector2 = session._world_to_screen(ship.pos)
		var destination: Vector2 = session._world_to_screen(Vector2(ship.manual_target))
		draw_dashed_line(origin, destination, CADUITheme.GREEN, 1.5, 8.0)
		draw_circle(destination, 9.0, CADUITheme.VOID)
		draw_arc(destination, 9.0, 0.0, TAU, 16, CADUITheme.GREEN, 1.5)
		draw_line(destination - Vector2(14, 0), destination + Vector2(14, 0), CADUITheme.GREEN, 1.0)
		draw_line(destination - Vector2(0, 14), destination + Vector2(0, 14), CADUITheme.GREEN, 1.0)
		draw_string(font, destination + Vector2(13, -12), "RTS-%s" % String(ship.id).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, CADUITheme.GREEN)

func _draw_target_links() -> void:
	for ship in session.ships:
		if not ship.alive or ship.team != "friendly" or String(ship.last_target).is_empty():
			continue
		var target: Dictionary = session._get_ship(String(ship.last_target))
		if not target.is_empty() and target.alive and session._can_attack_target(ship, target):
			draw_dashed_line(session._world_to_screen(ship.pos), session._world_to_screen(target.pos), CADUITheme.CYAN, 1.25, 7.0)

func _draw_weapon_ranges(ship: Dictionary) -> void:
	if not ship.alive:
		return
	var position: Vector2 = session._world_to_screen(ship.pos)
	var selected: bool = String(ship.id) in session.selected_ship_ids or String(ship.id) in session.selected_enemy_ids or String(ship.id) == session.selected_enemy_id
	var width: float = 2.1 if selected else 0.9
	for weapon_id_variant in ship.get("equipped_weapons", []):
		var spec: Dictionary = WeaponCatalogClass.get_spec(String(weapon_id_variant))
		if spec.is_empty():
			continue
		var range_color := CADUITheme.snap(spec.color) if selected else CADUITheme.GRID
		draw_arc(position, session._weapon_range(ship, spec) * session.map_zoom, 0.0, TAU, 64, range_color, width, true)


func _draw_projectiles() -> void:
	for projectile in session.projectiles:
		var position: Vector2 = session._world_to_screen(Vector2(projectile.pos))
		var previous: Vector2 = session._world_to_screen(Vector2(projectile.previous_pos))
		var color: Color = CADUITheme.snap(projectile.get("color", CADUITheme.WHITE))
		draw_line(previous, position, color, maxf(0.7, float(projectile.get("width", 1.0)) * 0.65))
		draw_circle(position, maxf(1.4, float(projectile.get("width", 1.0))), color)

func _draw_explosions() -> void:
	for explosion in session.explosions:
		var life := clampf(float(explosion.get("time", 0.0)) / 0.22, 0.0, 1.0)
		var position: Vector2 = session._world_to_screen(Vector2(explosion.pos))
		var radius: float = float(explosion.get("radius", 0.0)) * session.map_zoom * (1.15 - life * 0.25)
		var color: Color = CADUITheme.snap(explosion.get("color", CADUITheme.YELLOW))
		color.a = life * 0.65
		draw_circle(position, radius, color, false, 1.5)
		draw_circle(position, radius * 0.35, color)

func _draw_ship(ship: Dictionary) -> void:
	var color := CADUITheme.BLUE if ship.team == "friendly" else CADUITheme.HOSTILE
	var position: Vector2 = session._world_to_screen(ship.pos)
	if not ship.alive:
		draw_circle(position, 11.0, CADUITheme.PANEL)
		draw_line(position - Vector2(9, 9), position + Vector2(9, 9), CADUITheme.RED, 2.0)
		draw_line(position + Vector2(9, -9), position - Vector2(9, 9), CADUITheme.RED, 2.0)
		return
	var forward := Vector2.RIGHT.rotated(float(ship.heading))
	var side := Vector2(-forward.y, forward.x)
	var hull_scale := 1.45 if String(ship.get("ship_class", "cruiser")) == "battleship" else 1.0
	var enemy_kind := String(ship.get("enemy_kind", ""))
	if enemy_kind == "drone_nest":
		draw_circle(position, 29.0, CADUITheme.PANEL)
		draw_arc(position, 29.0, 0.0, TAU, 20, CADUITheme.MAGENTA, 2.0, true)
		draw_arc(position, 20.0, 0.0, TAU, 16, CADUITheme.RED, 1.0, true)
		draw_circle(position, 7.0, CADUITheme.RED)
	elif enemy_kind == "drone":
		draw_colored_polygon(PackedVector2Array([position + forward * 9.0, position + side * 6.0 - forward * 4.0, position - side * 6.0 - forward * 4.0]), CADUITheme.RED)
	if enemy_kind not in ["drone", "drone_nest"]:
		draw_colored_polygon(PackedVector2Array([position + forward * 14.0 * hull_scale, position - forward * 10.0 * hull_scale + side * 8.0 * hull_scale, position - forward * 7.0 * hull_scale, position - forward * 10.0 * hull_scale - side * 8.0 * hull_scale]), color)
	draw_arc(position, 17.0 * hull_scale, float(ship.heading) - 0.4, float(ship.heading) + 0.4, 10, CADUITheme.WHITE, 1.0)
	if session._skill_active(ship, "defense"):
		var shield_facing: float = float(ship.get("defense_facing", ship.heading))
		draw_arc(position, 27.0 * hull_scale, shield_facing - PI * 0.5, shield_facing + PI * 0.5, 18, CADUITheme.CYAN, 2.3, true)
		draw_arc(position, 30.0 * hull_scale, shield_facing - PI * 0.43, shield_facing + PI * 0.43, 14, CADUITheme.BLUE, 1.0, true)
	var hull_ratio: float = float(ship.hull) / float(ship.hull_max)
	var energy_ratio: float = float(ship.energy) / float(ship.energy_max)
	draw_rect(Rect2(position + Vector2(-18, -25), Vector2(36, 4)), CADUITheme.VOID)
	draw_rect(Rect2(position + Vector2(-18, -25), Vector2(36 * hull_ratio, 4)), CADUITheme.GREEN if ship.team == "friendly" else CADUITheme.RED)
	draw_rect(Rect2(position + Vector2(-18, -19), Vector2(36 * energy_ratio, 2)), CADUITheme.CYAN)
	_draw_active_skill_dots(position, ship)
	var label := "%s  %s" % [String(ship.name), String(session.INTENT_NAMES.get(ship.intent, ""))]
	if String(ship.get("enemy_kind", "")) == "swarm":
		label = "%s  B-SWARM" % ship.name
	elif enemy_kind == "drone":
		label = "%s  DRONE" % ship.name
	elif enemy_kind == "drone_nest":
		label = "%s  NEST" % ship.name
	label = "[%s] %s" % ["BB" if String(ship.get("ship_class", "cruiser")) == "battleship" else "CA", label]
	draw_string(font, position + Vector2(-35, 42), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CADUITheme.INK)
	if String(ship.id) in session.selected_ship_ids:
		draw_arc(position, 23.0 * hull_scale, 0.0, TAU, 24, CADUITheme.YELLOW, 1.4)
	if String(ship.id) in session.selected_enemy_ids or String(ship.id) == session.selected_enemy_id:
		draw_arc(position, 25.0 * hull_scale, 0.0, TAU, 24, CADUITheme.YELLOW, 1.8)
		draw_string(font, position + Vector2(-30, -34), "TARGET LOCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, CADUITheme.YELLOW)

func _draw_active_skill_dots(position: Vector2, ship: Dictionary) -> void:
	var active_ids: Array[String] = []
	for skill_id_variant in SkillCatalogClass.ids():
		var skill_id := String(skill_id_variant)
		if session._skill_active(ship, skill_id):
			active_ids.append(skill_id)
	for index in active_ids.size():
		var dot_color: Color = {"defense": CADUITheme.CYAN, "focus": CADUITheme.ORANGE, "precision": CADUITheme.MAGENTA}.get(active_ids[index], CADUITheme.WHITE)
		var offset_x: float = (float(index) - float(active_ids.size() - 1) * 0.5) * 9.0
		var dot_position := position + Vector2(offset_x, 26.0)
		draw_circle(dot_position, 3.5, dot_color)
		draw_arc(dot_position, 4.7, 0.0, TAU, 12, CADUITheme.WHITE, 1.0, true)

func request_redraw() -> void:
	queue_redraw()
