extends SceneTree

const DeathRipple = preload("res://src/battle_map/battle_death_ripple.gd")


func _init() -> void:
	var effect: BattleDeathRipple = DeathRipple.new()
	var map_origin := Vector2(100.0, 200.0)
	effect.configure([{"rect": [10, 20, 4, 6]}], map_origin, 2.0, Vector2(100.0, 80.0), 30.0)
	effect.ship_destroyed(map_origin + Vector2(12.0, 23.0) * 2.0)

	var started := effect.ripples.size() == 1
	var origin_ok := started and Vector2(effect.ripples[0].origin).is_equal_approx(Vector2(12.0, 23.0))
	var distance_ok := started and is_equal_approx(float(effect.ripples[0].maximum_radius), 30.0)
	effect.update(0.1)
	var movement_ok := started and is_equal_approx(float(effect.ripples[0].radius), 16.5)
	effect.update(1.0)
	var cleanup_ok := effect.ripples.is_empty()
	var passed := started and origin_ok and distance_ok and movement_ok and cleanup_ok
	print("battle death ripple smoke: %s" % ("PASS" if passed else "FAIL"))
	quit(0 if passed else 1)
