extends SceneTree

const DemoScene = preload("res://scenes/battle/battle_demo.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var demo = DemoScene.instantiate()
	root.add_child(demo)
	var session: Node = demo.session
	session.commands.configure_enemy_fleet(0, 0, 1)
	var nest_count := 0
	for ship in session.ships:
		if String(ship.get("enemy_kind", "")) == "drone_nest":
			nest_count += 1
	session.enemy_spawner.update(session, 3.0)
	var drone_count := 0
	var drone_weapon_ok := true
	for ship in session.ships:
		if String(ship.get("enemy_kind", "")) == "drone":
			drone_count += 1
			drone_weapon_ok = drone_weapon_ok and String(ship.get("equipped_weapons", [""])[0]) == "drone_blaster" and float(ship.hull_max) < 100.0
	var valid: bool = nest_count == 1 and drone_count >= 3 and drone_count <= 6 and drone_weapon_ok
	print("drone spawn smoke: %s" % ("PASS" if valid else "FAIL"))
	if not valid:
		print({"nests": nest_count, "drones": drone_count, "drone_weapon": drone_weapon_ok})
	quit(0 if valid else 1)
