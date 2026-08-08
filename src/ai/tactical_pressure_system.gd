class_name TacticalPressureSystem
extends RefCounted

## Aggregates combat pressure without double-counting enemy count and output.

func smooth(previous: float, target: float, delta: float) -> float:
	var rate: float = 3.2 if target > previous else 0.85
	return lerpf(previous, target, 1.0 - exp(-rate * delta))

func combat_pressure(session: Node, ship: Dictionary, target: Dictionary) -> Dictionary:
	var hull_loss: float = 1.0 - float(ship.hull) / maxf(1.0, float(ship.hull_max))
	var incoming_sum := 0.0
	var threatening_enemies := 0
	for enemy in session.ships:
		if not enemy.alive or enemy.team == ship.team or not session._has_clear_line(enemy.pos, ship.pos):
			continue
		var distance: float = enemy.pos.distance_to(ship.pos)
		var enemy_peak: float = maxf(0.01, float(enemy.get("combat_curve", {}).get("peak_value", 1.0)))
		var normalized_output: float = clampf(session._curve_value(enemy, distance) / enemy_peak, 0.0, 1.0)
		if normalized_output <= 0.01:
			continue
		incoming_sum += normalized_output
		threatening_enemies += 1
	var combined_enemy_threat: float = 1.0 - exp(-incoming_sum * 0.45)
	var defense_pressure: float = minf(0.96, hull_loss * 0.38 + combined_enemy_threat * 0.62)
	var attack_pressure := 0.0
	if not target.is_empty() and session._has_clear_line(ship.pos, target.pos):
		var target_distance: float = ship.pos.distance_to(target.pos)
		var own_peak: float = maxf(0.01, float(ship.get("combat_curve", {}).get("peak_value", 1.0)))
		var output_window: float = clampf(session._curve_value(ship, target_distance) / own_peak, 0.0, 1.0)
		var target_damage: float = 1.0 - float(target.hull) / maxf(1.0, float(target.hull_max))
		var superiority: float = clampf(float(session._nearby_count(ship, ship.team, 520.0) - session._nearby_count(ship, target.team, 520.0)) / 4.0, 0.0, 1.0)
		attack_pressure = minf(0.96, output_window * 0.70 + target_damage * 0.20 + superiority * 0.10)
	return {"defense": defense_pressure, "attack": attack_pressure, "threatening_enemies": threatening_enemies}
