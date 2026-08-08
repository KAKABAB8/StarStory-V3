class_name EnemyTacticalAI
extends RefCounted

## Enemy-only action selection boundary. New enemy families can branch here
## without coupling their tuning to the friendly tactical scorer.

func choose(ship: Dictionary, target: Dictionary) -> String:
	var kind := String(ship.get("enemy_kind", "standard"))
	if kind == "drone":
		return _choose_drone(ship, target)
	if kind == "drone_nest":
		return "defense"
	if kind == "swarm":
		return _choose_swarm(ship, target)
	return _choose_standard(ship, target)


func _choose_standard(ship: Dictionary, target: Dictionary) -> String:
	var distance: float = ship.pos.distance_to(target.pos)
	var hull_ratio: float = float(ship.hull) / maxf(1.0, float(ship.hull_max))
	if hull_ratio < 0.18 and distance < 220.0:
		return "evade"
	return "charge" if distance > 360.0 else "wander"


func _choose_swarm(ship: Dictionary, target: Dictionary) -> String:
	var distance: float = ship.pos.distance_to(target.pos)
	var hull_ratio: float = float(ship.hull) / maxf(1.0, float(ship.hull_max))
	if hull_ratio < 0.14 and distance < 170.0:
		return "evade"
	return "charge" if distance > 270.0 else "attack"


func _choose_drone(ship: Dictionary, target: Dictionary) -> String:
	var distance: float = ship.pos.distance_to(target.pos)
	if distance > 245.0:
		return "charge"
	return "attack"
