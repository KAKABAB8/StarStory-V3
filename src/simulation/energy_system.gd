class_name EnergySystem
extends RefCounted

## Maintains the tactical energy mode used by movement, weapons and skills.

func update_mode(ship: Dictionary) -> void:
	var ratio: float = float(ship.energy) / maxf(1.0, float(ship.energy_max))
	var traits: Dictionary = ship.get("personality", {})
	var prudence: float = float(traits.get("prudence", 0.50))
	var aggression: float = float(traits.get("aggression", 0.50))
	var recovery_threshold: float = lerpf(0.18, 0.38, prudence)
	if String(ship.intent) in ["charge", "flank"]:
		recovery_threshold -= aggression * 0.07
	if ratio < recovery_threshold:
		ship.energy_mode = "conserve"
		if ship.team == "friendly" and String(ship.intent) in ["charge", "flank"]:
			ship.intent = "formation"
			ship.decision = "Energy low: stop aggressive push and recover."
			_mark_flash(ship, "intent")
			_mark_flash(ship, "energy")
	elif ratio > lerpf(0.64, 0.48, aggression) and String(ship.intent) in ["charge", "flank"]:
		ship.energy_mode = "commit"
	else:
		ship.energy_mode = "balanced"

func reserve(ship: Dictionary) -> float:
	if ship.team != "friendly":
		return 8.0
	var traits: Dictionary = ship.get("personality", {})
	var prudence: float = float(traits.get("prudence", 0.50))
	var aggression: float = float(traits.get("aggression", 0.50))
	var coordination: float = float(traits.get("coordination", 0.50))
	var value: float = 30.0 + prudence * 20.0 - aggression * 10.0
	if String(ship.intent) in ["formation", "follow"]:
		value += coordination * 8.0
	elif String(ship.intent) in ["evade", "support"]:
		value += 8.0 + prudence * 8.0
	match String(ship.energy_mode):
		"conserve": return value + 18.0
		"commit": return maxf(14.0, value - 15.0)
		_: return value

func _mark_flash(ship: Dictionary, factor: String) -> void:
	var flashes: Dictionary = ship.get("flash_factors", {})
	flashes[factor] = 0.95
	ship.flash_factors = flashes
