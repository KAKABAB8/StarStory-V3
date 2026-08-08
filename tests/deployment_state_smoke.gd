extends SceneTree

const BattleSessionScript = preload("res://src/battle/battle_session.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var session: BattleSession = BattleSessionScript.new()
	root.add_child(session)
	var initial_count := _friendly_count(session)
	var pairs: Array = [
		{"ship_id": "lin_ce", "npc_id": "lin_ce"},
		{"ship_id": "han_lie", "npc_id": "han_lie"}
	]
	session.set_deployment_pairs(pairs)
	session.apply_deployment_pairs(true)
	var deployed_count := _friendly_count(session)
	session._reset_demo()
	var reset_count := _friendly_count(session)
	var valid := initial_count == 5 and deployed_count == 2 and reset_count == 2
	print("deployment state smoke: %s" % ("PASS" if valid else "FAIL"))
	quit(0 if valid else 1)

func _friendly_count(session: BattleSession) -> int:
	var count := 0
	for ship in session.ships:
		if ship.team == "friendly":
			count += 1
	return count
