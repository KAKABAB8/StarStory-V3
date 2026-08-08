extends SceneTree

const DemoScene = preload("res://scenes/battle/battle_demo.tscn")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var demo = DemoScene.instantiate()
	root.add_child(demo)
	var session: Node = demo.session
	session.tactical_layer = "friendly_weapon"
	var lin: Dictionary = session._get_ship("lin_ce")
	var point: Vector2 = Vector2(lin.pos) + Vector2.RIGHT * 260.0
	var unit: float = session._tactical_weapon_brightness_unit("friendly")
	var stacked: Dictionary = session._tactical_field_sample(point, unit)
	var index: int = session._ship_index("lin_ce")
	lin.equipped_weapons = [String(lin.equipped_weapons[0]), "", "", ""]
	session._rebuild_combat_curve(lin)
	var isolated_fleet: Array[Dictionary] = [lin]
	session.ships = isolated_fleet
	var single: Dictionary = session._tactical_field_sample(point, unit)
	var stacked_output: float = float(stacked.get("intensity", 0.0))
	var single_output: float = float(single.get("intensity", 0.0))
	var stacking_ok: bool = stacked_output > single_output * 1.35
	var headroom_ok: bool = log(1.0 + stacked_output / unit) / log(13.0) > log(1.0 + single_output / unit) / log(13.0)
	print("tactical field smoke: %s" % ("PASS" if stacking_ok and headroom_ok and index >= 0 else "FAIL"))
	quit(0 if stacking_ok and headroom_ok and index >= 0 else 1)
