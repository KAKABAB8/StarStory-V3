class_name BattleCommands
extends RefCounted

## Public mutation boundary used by input and HUD presentation code.
## Compatibility methods remain on BattleSession for existing tests and tools,
## but new presentation code should enter the domain through this facade.

var session: Node


func bind(bound_session: Node) -> void:
	session = bound_session


func add_waypoint(point: Vector2) -> void:
	session._add_waypoint(point)


func issue_path_point(point: Vector2, append: bool) -> void:
	session._issue_path_point(point, append)


func set_manual_targets(ship_ids: Array[String], point: Vector2) -> void:
	session.set_manual_targets(ship_ids, point)


func remove_waypoint(index: int) -> void:
	session._remove_waypoint(index)


func clear_waypoints() -> void:
	session.waypoints.clear()
	for index in session.ships.size():
		var ship: Dictionary = session.ships[index]
		ship.route_index = 0
		session.ships[index] = ship
	session._add_log("Route cleared; fleet returned to autonomous combat.")


func set_friendly_selection(ship_ids: Array) -> void:
	var typed_ids: Array[String] = []
	for ship_id in ship_ids:
		typed_ids.append(String(ship_id))
	session._set_selection(typed_ids)


func select_enemy(ship_id: String) -> void:
	session.selected_enemy_id = ship_id
	session.selected_enemy_ids.clear()
	if not ship_id.is_empty():
		session.selected_enemy_ids.append(ship_id)
	session.selected_ship_ids.clear()
	session.selected_ship_id = ""


func apply_intent(ship_id: String, intent: String, cost: float) -> void:
	session._apply_player_intent(ship_id, intent, cost)


func apply_action(ship_id: String, action: String, variant: String, cost: float) -> void:
	session._apply_player_action(ship_id, action, variant, cost)


func set_manual_gear(ship_id: String, gear: int) -> void:
	session._set_manual_gear(ship_id, gear)


func toggle_enemy_mode() -> void:
	session._toggle_enemy_mode()


func configure_enemy_fleet(cruisers: int, battleships: int, drone_nests: int = -1) -> void:
	session.configure_enemy_fleet(cruisers, battleships, drone_nests)


func set_ship_class(ship_id: String, class_id: String) -> bool:
	return session.set_ship_class(ship_id, class_id)


func set_ship_ai_profile(ship_id: String, profile: String) -> bool:
	return session.set_ship_ai_profile(ship_id, profile)


func set_enemy_ai_profile(profile: String) -> bool:
	return session.set_enemy_ai_profile(profile)


func cycle_tactical_layer() -> void:
	session._cycle_tactical_layer()


func reset_demo() -> void:
	session._reset_demo()


func set_time_scale(index: int) -> void:
	if index >= 0 and index < session.TIME_SCALES.size():
		session.time_scale_index = index
