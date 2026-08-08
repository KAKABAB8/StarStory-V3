extends Node

## Carries an approved preparation setup into the next battle scene.
var friendly_configuration: Dictionary = {}
var enemy_configuration := {"cruiser": 2, "battleship": 1, "drone_nest": 0}
var enemy_ai_profile := "enemy_standard"
var deployment_pairs: Array[Dictionary] = []
var heightmap_path := ""

func capture(session: BattleSession) -> void:
	friendly_configuration = session._capture_npc_configuration()
	deployment_pairs = session.deployment_pairs.duplicate(true)
	enemy_configuration = session.enemy_configuration.duplicate(true)
	enemy_ai_profile = session.enemy_ai_profile


func apply_to(session: BattleSession) -> void:
	if not friendly_configuration.is_empty():
		session._restore_npc_configuration(friendly_configuration)
	# A fresh autoload has no deployment graph yet. Applying that empty list with
	# `require_pairs` would remove every friendly ship before the preparation UI
	# can build its default roster.
	if not deployment_pairs.is_empty():
		session.set_deployment_pairs(deployment_pairs)
		session.apply_deployment_pairs(true)
	session.enemy_ai_profile = enemy_ai_profile
	session.configure_enemy_fleet(int(enemy_configuration.get("cruiser", 2)), int(enemy_configuration.get("battleship", 1)), int(enemy_configuration.get("drone_nest", 0)))
