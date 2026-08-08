class_name FlameEffects
extends RefCounted

## Flame has three deliberately independent mechanisms: sources add stacks,
## damage ticks once per second, and decay removes one stack once per two
## seconds. Neither a new stack nor a damage tick resets either timer.
const DAMAGE_INTERVAL := 1.0
const DECAY_INTERVAL := 2.0

static func add_stack(ship: Dictionary) -> void:
	var effects: Dictionary = ship.get("status_effects", {})
	var flame: Dictionary = effects.get("flame", {
		"stacks": 0, "damage_elapsed": 0.0, "decay_elapsed": 0.0
	})
	flame.stacks = int(flame.get("stacks", 0)) + 1
	effects["flame"] = flame
	ship.status_effects = effects

static func update(session: Node, delta: float) -> void:
	for index in session.ships.size():
		var ship: Dictionary = session.ships[index]
		var effects: Dictionary = ship.get("status_effects", {})
		var flame: Dictionary = effects.get("flame", {})
		if flame.is_empty() or int(flame.get("stacks", 0)) <= 0:
			continue
		flame.damage_elapsed = float(flame.get("damage_elapsed", 0.0)) + delta
		flame.decay_elapsed = float(flame.get("decay_elapsed", 0.0)) + delta
		var pending_damage: float = 0.0
		while float(flame.damage_elapsed) >= DAMAGE_INTERVAL:
			flame.damage_elapsed -= DAMAGE_INTERVAL
			pending_damage += float(flame.get("stacks", 0))
		while float(flame.decay_elapsed) >= DECAY_INTERVAL and int(flame.get("stacks", 0)) > 0:
			flame.decay_elapsed -= DECAY_INTERVAL
			flame.stacks = int(flame.stacks) - 1
		if int(flame.get("stacks", 0)) <= 0:
			effects.erase("flame")
		else:
			effects["flame"] = flame
		ship.status_effects = effects
		session.ships[index] = ship
		if pending_damage > 0.0:
			session._apply_status_damage(index, pending_damage)
