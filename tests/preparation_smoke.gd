extends SceneTree

const PreparationScene = preload("res://scenes/preparation/preparation.tscn")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var preparation := PreparationScene.instantiate()
	root.add_child(preparation)
	await process_frame
	var session: BattleSession = preparation.session
	var lin: Dictionary = session._get_ship("lin_ce")
	var npc_profile_ok: bool = String(lin.get("ai_profile", "")) == "npc_tactical" and not lin.get("skill_library", []).is_empty()
	var npc_ai_ok: bool = session.commands.set_ship_ai_profile("lin_ce", "npc_guardian") and String(session._get_ship("lin_ce").ai_profile) == "npc_guardian"
	var pressure_bid_ai_ok: bool = session.commands.set_ship_ai_profile("lin_ce", "npc_pressure_bid") and String(session._get_ship("lin_ce").ai_profile) == "npc_pressure_bid"
	var enemy_ai_ok: bool = session.commands.set_enemy_ai_profile("enemy_aggressive") and String(session.enemy_ai_profile) == "enemy_aggressive"
	var preview_ok: bool = preparation.current_tab == "mission_preview" and preparation.tab_buttons.size() == 5
	preparation._select_tab("deployment")
	await process_frame
	var deployment_ok: bool = preparation.node_graph != null and preparation.roster != null and preparation.configuration != null and preparation.enemy_setup != null and not preparation.node_graph.nodes.is_empty()
	preparation._select_tab("driver")
	await process_frame
	var driver_ok: bool = preparation.current_tab == "driver"
	preparation._select_tab("mech")
	await process_frame
	var mech_ok: bool = preparation.current_tab == "mech"
	preparation._select_tab("enemy")
	await process_frame
	var enemy_ok: bool = preparation.current_tab == "enemy"
	var panel_ok: bool = preparation.npc_panel != null and preview_ok and deployment_ok and driver_ok and mech_ok and enemy_ok
	preparation.queue_free()
	var passed: bool = npc_profile_ok and npc_ai_ok and pressure_bid_ai_ok and enemy_ai_ok and panel_ok
	if not passed:
		print("preparation diagnostics: %s" % {
			"npc_profile": npc_profile_ok, "npc_ai": npc_ai_ok, "pressure_bid": pressure_bid_ai_ok,
			"enemy_ai": enemy_ai_ok, "preview": preview_ok, "deployment": deployment_ok,
			"driver": driver_ok, "mech": mech_ok, "enemy": enemy_ok, "panel": panel_ok,
		})
	print("preparation smoke: %s" % ("PASS" if passed else "FAIL"))
	quit(0 if passed else 1)
