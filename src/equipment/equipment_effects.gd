class_name EquipmentEffects
extends RefCounted

static func apply_battle_start(ship: Dictionary, effect: Dictionary) -> void:
	var hull_multiplier: float = float(effect.get("hull_max_multiplier", 1.0))
	if hull_multiplier != 1.0:
		ship.hull_max = float(ship.hull_max) * hull_multiplier
		ship.hull = float(ship.hull) * hull_multiplier
	var energy_multiplier: float = float(effect.get("energy_max_multiplier", 1.0))
	if energy_multiplier != 1.0:
		ship.energy_max = float(ship.energy_max) * energy_multiplier
		ship.energy = float(ship.energy) * energy_multiplier
	ship.energy_regen_multiplier = float(ship.get("energy_regen_multiplier", 1.0)) * float(effect.get("energy_regen_multiplier", 1.0))

static func apply_multipliers(ship: Dictionary, effect: Dictionary) -> void:
	ship.weapon_range_multiplier = float(ship.get("weapon_range_multiplier", 1.0)) * float(effect.get("weapon_range_multiplier", 1.0))
	ship.fire_rate_multiplier = float(ship.get("fire_rate_multiplier", 1.0)) * float(effect.get("fire_rate_multiplier", 1.0))
	ship.speed_multiplier = float(ship.get("speed_multiplier", 1.0)) * float(effect.get("speed_multiplier", 1.0))
	ship.damage_reduction = maxf(float(ship.get("damage_reduction", 0.0)), float(effect.get("damage_reduction", 0.0)))
	ship.energy_drain_multiplier = float(ship.get("energy_drain_multiplier", 1.0)) * float(effect.get("energy_drain_multiplier", 1.0))
