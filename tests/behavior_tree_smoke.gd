extends SceneTree

const DemoScene = preload("res://scenes/battle/battle_demo.tscn")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var demo = DemoScene.instantiate()
	root.add_child(demo)
	await process_frame
	var session: BattleSession = demo.session
	session.commands.set_ship_ai_profile("lin_ce", "npc_pressure_bid")
	session._refresh_autonomous_intents()
	var snapshot: Dictionary = session.behavior_tree_system.get_snapshot("lin_ce")
	var selected_branch := false
	for node in snapshot.get("nodes", []):
		if String(node.get("state", "")) == "selected":
			selected_branch = true
	var hud: BattleHUD = demo.get_node("CanvasLayer/BattleHUD")
	var panel: AIBehaviorTreePanel = demo.get_node("CanvasLayer/BattleHUD/AIBehaviorTreePanel")
	panel.show()
	panel.refresh()
	await process_frame
	var tree_button := hud.find_child("BehaviorTreeButton", true, false) as Button
	var valid: bool = String(snapshot.get("profile", "")) == "PRESSURE BID" and snapshot.get("nodes", []).size() >= 12 and selected_branch and panel.visible and panel.tree_body.get_child_count() >= 12 and tree_button != null
	print("behavior tree smoke: %s" % ("PASS" if valid else "FAIL"))
	quit(0 if valid else 1)
