extends SceneTree

const DemoScene = preload("res://scenes/battle/battle_demo.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var demo = DemoScene.instantiate()
	root.add_child(demo)
	var session: Node = demo.session
	var battle_input: BattleInput = demo.get_node("BattleInput")
	var target_a_screen := Vector2(820, 320)
	var target_b_screen := Vector2(920, 690)
	session.commands.set_friendly_selection(["lin_ce"])
	_send_right_click(battle_input, target_a_screen)
	var ship_a: Dictionary = session._get_ship("lin_ce")
	var ship_b: Dictionary = session._get_ship("han_lie")
	var a_first_ok: bool = bool(ship_a.has_manual_target) and Vector2(ship_a.manual_target).is_equal_approx(session._screen_to_world(target_a_screen)) and not bool(ship_b.has_manual_target)
	session.commands.set_friendly_selection(["han_lie"])
	_send_right_click(battle_input, target_b_screen)
	ship_a = session._get_ship("lin_ce")
	ship_b = session._get_ship("han_lie")
	var independent_ok: bool = bool(ship_a.has_manual_target) and bool(ship_b.has_manual_target) and Vector2(ship_a.manual_target).is_equal_approx(session._screen_to_world(target_a_screen)) and Vector2(ship_b.manual_target).is_equal_approx(session._screen_to_world(target_b_screen)) and not Vector2(ship_a.manual_target).is_equal_approx(Vector2(ship_b.manual_target))
	var selected_goal: Vector2 = session._desired_position(ship_a, {})
	var navigation_ok: bool = selected_goal.distance_to(Vector2(ship_a.manual_target)) < 85.0
	print("RTS independent target smoke: %s" % ("PASS" if a_first_ok and independent_ok and navigation_ok else "FAIL"))
	quit(0 if a_first_ok and independent_ok and navigation_ok else 1)


func _send_right_click(battle_input: BattleInput, position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.position = position
	battle_input._unhandled_input(event)
