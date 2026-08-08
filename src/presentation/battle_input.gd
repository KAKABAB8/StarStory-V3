class_name BattleInput
extends Node

## Presentation-side event adapter. It owns Godot input callbacks and forwards
## explicit commands/state changes to BattleSession, which remains input-API
## free after this migration step.

signal path_requested(point: Vector2, append: bool)
signal selection_changed(friendly_ids: Array[String], enemy_ids: Array[String])
signal intent_requested(ship_ids: Array[String], intent: String)
signal reset_requested
signal time_scale_requested(index: int)

var session: Node

func bind(bound_session: Node) -> void:
	session = bound_session

func world_to_screen(world_position: Vector2, world_rect: Rect2) -> Vector2:
	if session != null:
		return session._world_to_screen(world_position)
	return world_rect.get_center()

func screen_to_world(screen_position: Vector2, world_rect: Rect2) -> Vector2:
	if session != null:
		return session._screen_to_world(screen_position)
	return world_rect.get_center()

func _unhandled_input(event: InputEvent) -> void:
	if session == null:
		return
	if event is InputEventMouseMotion:
		_handle_motion(event)
		return
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
		return
	if event is InputEventKey and event.pressed:
		_handle_key(event)

func _handle_motion(event: InputEventMouseMotion) -> void:
	if session.is_panning:
		session.camera_center -= event.relative / session.map_zoom
		session._clamp_camera()
		return
	if session.dragging_waypoint_index >= 0:
		session.waypoints[session.dragging_waypoint_index] = session._screen_to_world(event.position)
		return
	if session.is_pointer_down and not Input.is_key_pressed(KEY_SHIFT):
		if event.position.distance_to(session.pending_click_position) > 7.0:
			session.is_box_selecting = true
			session.selection_box = session._normalized_rect(session.pending_click_position, event.position)

func _handle_mouse_button(event: InputEventMouseButton) -> void:
	var mouse: Vector2 = event.position
	if event.button_index == MOUSE_BUTTON_MIDDLE:
		session.is_panning = event.pressed
		return
	if not event.pressed:
		_finish_mouse_button(event)
		return
	if session.WORLD.has_point(mouse) and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		session.map_zoom = clampf(session.map_zoom * (1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.87), 0.28, 1.05)
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_handle_right_click(mouse)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		_handle_left_click(mouse, event.shift_pressed)

func _finish_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if session.dragging_waypoint_index >= 0:
		session.dragging_waypoint_index = -1
		return
	if session.is_pointer_down:
		if session.is_box_selecting:
			session._select_ships_in_rect(session.selection_box)
		session.is_pointer_down = false
		session.is_box_selecting = false
	session.dragging_waypoint_index = -1

func _handle_right_click(mouse: Vector2) -> void:
	if not session.WORLD.has_point(mouse):
		return
	var clicked_ship: Dictionary = session._ship_at_screen(mouse, "friendly")
	if not clicked_ship.is_empty():
		session.menu_ship_id = String(clicked_ship.id)
		if session.menu_ship_id not in session.selected_ship_ids:
			session.commands.set_friendly_selection([session.menu_ship_id])
		session.menu_position = session._clamp_menu_position(mouse + Vector2(14, 10))
		return
	if session.selected_ship_ids.is_empty():
		session.menu_ship_id = ""
		return
	session.menu_ship_id = ""
	session.commands.set_manual_targets(session.selected_ship_ids, session._screen_to_world(mouse))

func _handle_left_click(mouse: Vector2, append_path: bool) -> void:
	var clicked_ship: Dictionary = session._ship_at_screen(mouse, "friendly")
	if not clicked_ship.is_empty():
		session.commands.set_friendly_selection([String(clicked_ship.id)])
		return
	var clicked_enemy: Dictionary = session._ship_at_screen(mouse, "enemy")
	if not clicked_enemy.is_empty():
		session.commands.select_enemy(String(clicked_enemy.id))
		return
	if session.WORLD.has_point(mouse):
		session.pending_click_position = mouse
		session.is_pointer_down = true
		session.is_box_selecting = false

func _handle_key(event: InputEventKey) -> void:
	if event.keycode == KEY_L:
		session.commands.cycle_tactical_layer()
	elif event.keycode == KEY_BACKSPACE:
		session.commands.clear_waypoints()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_4 and not session.menu_ship_id.is_empty():
		session.commands.set_manual_gear(session.menu_ship_id, int(event.keycode - KEY_1))

func _process(delta: float) -> void:
	if session != null:
		session.shift_path_clock = 0.0
