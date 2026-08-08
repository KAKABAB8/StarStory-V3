class_name PlayerCommandSystem
extends RefCounted

## Applies temporary player intent overrides and decays their influence over
## time. UI chooses the command; this service only changes battle state.

const COMMAND_DURATION := 24.0

const ACTION_DEFAULTS := {
	"attack": {"intent": "attack", "label": "攻击"},
	"assist": {"intent": "support", "label": "协助"},
	"support": {"intent": "guard", "label": "支援"},
	"retreat": {"intent": "retreat", "label": "撤退"},
	"mission": {"intent": "path", "label": "任务"}
}

const VARIANT_SPECS := {
	"assault": {"action": "attack", "intent": "attack", "label": "攻坚", "gear": 1},
	"charge": {"action": "attack", "intent": "charge", "label": "冲锋", "gear": 2},
	"skirmish": {"action": "attack", "intent": "wander", "label": "游击", "gear": 2},
	"sniper": {"action": "attack", "intent": "attack", "label": "狙击", "gear": 1},
	"auxiliary": {"action": "assist", "intent": "support", "label": "辅助", "gear": 1},
	"wingman": {"action": "assist", "intent": "formation", "label": "僚机", "gear": 1},
	"fire_support": {"action": "support", "intent": "support", "label": "火力", "gear": 1},
	"cover": {"action": "support", "intent": "guard", "label": "援护", "gear": 2},
	"withdraw": {"action": "retreat", "intent": "retreat", "label": "撤退", "gear": 2},
	"evade": {"action": "retreat", "intent": "evade", "label": "闪避", "gear": 3},
	"breakaway": {"action": "retreat", "intent": "evade", "label": "穿插", "gear": 2},
	"hold_ground": {"action": "retreat", "intent": "defense", "label": "坚守", "gear": 1},
	"mission": {"action": "mission", "intent": "path", "label": "路径", "gear": 1},
	"stealth": {"action": "mission", "intent": "path", "label": "潜行", "gear": 0}
}

func update_preferences(session: Node, delta: float) -> void:
	for index in session.ships.size():
		var ship: Dictionary = session.ships[index]
		if ship.team != "friendly":
			continue
		var remaining: float = maxf(0.0, float(ship.get("command_time", 0.0)) - delta)
		ship.command_lock_time = 0.0
		ship.command_time = remaining
		if remaining <= 0.0:
			ship.command_intent = ""
			ship.command_action = ""
			ship.command_variant = ""
			ship.command_bias = 0.0
			ship.command_strength = 1.0
		else:
			var normalized: float = clampf(remaining / COMMAND_DURATION, 0.0, 1.0)
			ship.command_bias = float(ship.get("command_strength", 1.0)) * sin(normalized * PI * 0.5)
		session.ships[index] = ship


func apply_intent(session: Node, ship_id: String, intent: String, cost: float) -> void:
	var action := _action_for_intent(intent)
	_apply(session, ship_id, action, "", intent, session.INTENT_NAMES.get(intent, intent), cost)


func apply_action(session: Node, ship_id: String, action: String, variant: String, cost: float) -> void:
	if action not in ACTION_DEFAULTS:
		return
	var spec: Dictionary = ACTION_DEFAULTS[action]
	if not variant.is_empty():
		if variant not in VARIANT_SPECS or String(VARIANT_SPECS[variant].action) != action:
			return
		spec = VARIANT_SPECS[variant]
	_apply(session, ship_id, action, variant, String(spec.intent), String(spec.label), cost)


func _apply(session: Node, ship_id: String, action: String, variant: String, intent: String, label: String, cost: float) -> void:
	var recipients: Array[String] = []
	recipients.assign(session.selected_ship_ids)
	if recipients.is_empty() or ship_id not in recipients:
		recipients.clear()
		recipients.append(ship_id)
	var applied := 0
	for index in session.ships.size():
		var ship: Dictionary = session.ships[index]
		if String(ship.id) not in recipients:
			continue
		ship.intent = intent
		ship.command_intent = intent
		ship.command_action = action
		ship.command_variant = variant
		ship.command_time = COMMAND_DURATION
		ship.command_lock_time = 0.0
		ship.command_strength = 1.0
		ship.command_bias = float(ship.command_strength)
		ship.tactical_action = action
		if not variant.is_empty():
			ship.tactical_variant = variant
		ship.weapon_silent = variant == "stealth"
		ship.decision = "Player preference: %s (24 sec continuous decay)" % label
		ship.gear = int(VARIANT_SPECS.get(variant, {}).get("gear", session._recommended_gear(intent)))
		var bid_state: Dictionary = ship.get("pressure_bid_state", {})
		if not bid_state.is_empty() and not action.is_empty():
			var inertia: Dictionary = bid_state.get("inertia", {})
			inertia[action] = maxf(0.40, float(inertia.get(action, 0.0)))
			bid_state.inertia = inertia
			bid_state.last_action = action
			ship.pressure_bid_state = bid_state
		session._mark_flash(ship, "intent")
		session._mark_flash(ship, session._factor_for_intent(intent))
		session.ships[index] = ship
		applied += 1
	if applied > 0:
		session.command_points -= cost
		session._add_log("Command issued to %d ship(s): %s." % [applied, label])


func _action_for_intent(intent: String) -> String:
	if intent in ["attack", "charge", "wander", "flank"]:
		return "attack"
	if intent == "formation":
		return "assist"
	if intent in ["support", "guard"]:
		return "support"
	if intent in ["retreat", "evade", "defense"]:
		return "retreat"
	if intent == "path":
		return "mission"
	return ""
