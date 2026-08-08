extends SceneTree

const ProjectileSystemScript = preload("res://src/simulation/projectile_system.gd")


func _init() -> void:
	var system := ProjectileSystemScript.new()
	var source := {"pos": Vector2(0, 0), "heading": 0.0, "speed": 0.0}
	var moving_target := {"pos": Vector2(480, 0), "heading": PI * 0.5, "speed": 80.0}
	var lead: Dictionary = system.predict_intercept(source, moving_target, 520.0)
	var point: Vector2 = lead.point
	var moving_ok := float(lead.time) > 0.0 and point.y > 0.0
	var escaping_target := {"pos": Vector2(480, 0), "heading": 0.0, "speed": 900.0}
	var fallback: Dictionary = system.predict_intercept(source, escaping_target, 520.0)
	var fallback_ok := float(fallback.time) == 0.0 and Vector2(fallback.point).is_equal_approx(Vector2(480, 0))
	print("projectile lead smoke: %s" % ("PASS" if moving_ok and fallback_ok else "FAIL"))
	quit(0 if moving_ok and fallback_ok else 1)
