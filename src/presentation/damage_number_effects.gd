class_name DamageNumberEffects
extends RefCounted

## One active number per ship. A new hit replaces the previous value so rapid
## fire stays readable instead of filling the tactical map with text nodes.
const LIFETIME := 0.72
var entries: Dictionary = {}

func record(ship_id: String, damage: float, color: Color = Color.WHITE) -> void:
	if damage <= 0.0:
		return
	entries[ship_id] = {"damage": damage, "age": 0.0, "color": color}

func update(delta: float) -> void:
	for ship_id_variant in entries.keys():
		var ship_id: String = String(ship_id_variant)
		var entry: Dictionary = entries[ship_id]
		entry.age = float(entry.get("age", 0.0)) + delta
		if float(entry.age) >= LIFETIME:
			entries.erase(ship_id)
		else:
			entries[ship_id] = entry

func clear() -> void:
	entries.clear()

func get_entry(ship_id: String) -> Dictionary:
	return Dictionary(entries.get(ship_id, {}))
