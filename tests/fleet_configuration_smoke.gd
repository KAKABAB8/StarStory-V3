extends SceneTree

const DemoScene = preload("res://scenes/battle/battle_demo.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var demo = DemoScene.instantiate()
	root.add_child(demo)
	var session: Node = demo.session
	var hud: BattleHUD = demo.get_node("CanvasLayer/BattleHUD")
	var enemy_panel: EnemyConfigPanel = demo.get_node("CanvasLayer/BattleHUD/EnemyConfigPanel")
	var template: CADUITemplate = demo.get_node("CanvasLayer/BattleHUD/CADUITemplate")
	var battleship: Dictionary = session._get_ship("lin_ce")
	var friendly_classes_ok: bool = String(battleship.ship_class) == "battleship" and int(battleship.weapon_slots) == 4 and battleship.equipped_weapons.size() == 4
	var battleship_stats_ok: bool = absf(float(battleship.hull_max) - 540.0) < 0.01 and absf(float(battleship.top_speed) - 60.76) < 0.01 and absf(float(battleship.energy_max) - session.ENERGY_MAX * 2.0) < 0.01 and absf(float(battleship.energy_regen_multiplier) - 1.5) < 0.01
	var cruiser: Dictionary = session._get_ship("han_lie")
	var cruiser_ok: bool = String(cruiser.ship_class) == "cruiser" and int(cruiser.weapon_slots) == 2 and cruiser.equipped_weapons.size() == 2
	session._set_equipped_weapon("lin_ce", 0, "rail_lance")
	session._set_equipped_weapon("lin_ce", 1, "rail_lance")
	battleship = session._get_ship("lin_ce")
	var duplicate_weapons_ok: bool = String(battleship.equipped_weapons[0]) == "rail_lance" and String(battleship.equipped_weapons[1]) == "rail_lance" and battleship.weapon_cooldowns.has("slot_0") and battleship.weapon_cooldowns.has("slot_1")
	var class_change_ok: bool = session.commands.set_ship_class("han_lie", "battleship")
	cruiser = session._get_ship("han_lie")
	class_change_ok = class_change_ok and int(cruiser.weapon_slots) == 4 and cruiser.equipped_weapons.size() == 4
	class_change_ok = class_change_ok and session.commands.set_ship_class("han_lie", "cruiser")
	cruiser = session._get_ship("han_lie")
	class_change_ok = class_change_ok and int(cruiser.weapon_slots) == 2 and cruiser.equipped_weapons.size() == 2
	session.commands.configure_enemy_fleet(4, 2)
	var enemy_count := 0
	var enemy_battleships := 0
	for ship in session.ships:
		if ship.team == "enemy":
			enemy_count += 1
			if String(ship.ship_class) == "battleship":
				enemy_battleships += 1
	var enemy_config_ok: bool = enemy_count == 6 and enemy_battleships == 2
	var preparation_button := hud.mode_button as Button
	var template_button := hud.find_child("TemplateButton", true, false) as Button
	var return_ui_ok: bool = preparation_button != null and preparation_button.text.contains("BACK TO CAMPAIGN")
	template_button.pressed.emit()
	var template_ui_ok: bool = template.visible and not enemy_panel.visible
	var valid := friendly_classes_ok and battleship_stats_ok and cruiser_ok and duplicate_weapons_ok and class_change_ok and enemy_config_ok and return_ui_ok and template_ui_ok
	print("fleet configuration smoke: %s" % ("PASS" if valid else "FAIL"))
	if not valid:
		print({"friendly_classes": friendly_classes_ok, "battleship_stats": battleship_stats_ok, "cruiser": cruiser_ok, "duplicates": duplicate_weapons_ok, "class_change": class_change_ok, "enemy_config": enemy_config_ok, "return_ui": return_ui_ok, "template_ui": template_ui_ok})
	quit(0 if valid else 1)
