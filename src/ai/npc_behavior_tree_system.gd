class_name NPCBehaviorTreeSystem
extends RefCounted

## Runtime inspection/control boundary for friendly NPC decisions.  The
## pressure-bid AI remains a utility auction; this tree exposes its real gates,
## inputs and chosen branch in a behavior-tree shaped snapshot for debugging.

var snapshots: Dictionary = {}


func record_pressure_bid(session: BattleSession, ship: Dictionary, data: Dictionary) -> void:
	var personality: Dictionary = ship.get("personality", {})
	var aggression: float = float(personality.get("aggression", 0.5))
	var bids: Dictionary = data.get("action_bids", {})
	var selected_action: String = String(data.get("selected_action", ship.get("tactical_action", "mission")))
	var selected_variant: String = String(data.get("selected_variant", ship.get("tactical_variant", "mission")))
	var command_bias: float = float(ship.get("command_bias", 0.0))
	var pressure: Dictionary = data.get("pressures", {})
	var signals: Dictionary = data.get("signals", {})
	var variant_bids: Dictionary = data.get("variant_bids", {})
	var nodes: Array[Dictionary] = [
		_node(0, "ROOT / PRESSURE BID", "active", "0.85s tactical evaluation"),
		_node(1, "人格：攻击性 %.0f%%" % (aggression * 100.0), "active", "Static trait; it does not change during combat."),
		_node(2, "攻击行动 +%.2f" % (aggression * 0.10), "idle", "attack bid contribution"),
		_node(2, "撤退抵消 -%.2f" % (float(pressure.get("attack", 0.0)) * aggression * 0.12), "idle", "attack pressure × aggression × 0.12"),
		_node(2, "冲锋偏好 +%.2f" % (aggression * 0.38), "idle", "charge variant contribution"),
		_node(2, "动能气质 %.2f" % (aggression * 0.55), "idle", "combined with discipline before momentum growth"),
		_node(1, "感知 / 压力", "active", "self state + target + team state"),
		_node(2, "进攻 %.0f%%" % (float(pressure.get("attack", 0.0)) * 100.0), "active", "own weapon window, skill, friendly attacks, hull edge, mood"),
		_node(2, "防御 %.0f%%" % (float(pressure.get("defense", 0.0)) * 100.0), "active", "enemy threat, damage, hull loss, defense skill gap"),
		_node(2, "能量 %.0f%%" % (float(pressure.get("energy", 0.0)) * 100.0), "active", "remaining energy + projected drain"),
		_node(2, "组织 %.0f%%" % (float(pressure.get("organization", 0.0)) * 100.0), "active", "distance, team state, ally threat and command effect"),
		_node(1, "团队信号", "active", "range-decayed assist fields"),
		_node(2, "进攻协助 %.0f%%" % (float(signals.get("attack_assist", 0.0)) * 100.0), "idle", "held signal field"),
		_node(2, "撤退协助 %.0f%%" % (float(signals.get("retreat_assist", 0.0)) * 100.0), "idle", "held signal field"),
		_node(1, "玩家偏好 %.0f%%" % (command_bias * 100.0), "active" if command_bias > 0.001 else "idle", "high bid bonus with continuous decay; never a lock"),
		_node(1, "行动竞标", "active", "action score + inertia; selected branch is highlighted")
	]
	for action_variant in ["attack", "assist", "support", "retreat", "mission"]:
		var action: String = String(action_variant)
		nodes.append(_node(2, "%s  %.0f%%" % [action.to_upper(), float(bids.get(action, 0.0)) * 100.0], "selected" if action == selected_action else "idle", "utility bid"))
	nodes.append(_node(1, "动作投票 / %s" % selected_action.to_upper(), "active", "only the selected action's variants are evaluated"))
	for variant_variant in variant_bids.keys():
		var variant: String = String(variant_variant)
		nodes.append(_node(2, "%s  %.0f%%" % [variant.to_upper(), float(variant_bids[variant]) * 100.0], "selected" if variant == selected_variant else "idle", "variant bid"))
	nodes.append(_node(1, "执行 / %s → %s" % [selected_action.to_upper(), selected_variant.to_upper()], "selected", "intent: %s" % String(ship.get("intent", ""))))
	_snapshots_set(session, ship, "PRESSURE BID", nodes)


func record_legacy(session: BattleSession, ship: Dictionary, decision: Dictionary) -> void:
	var personality: Dictionary = ship.get("personality", {})
	var aggression: float = float(personality.get("aggression", 0.5))
	var nodes: Array[Dictionary] = [
		_node(0, "ROOT / TACTICAL", "active", "legacy utility selector"),
		_node(1, "人格：攻击性 %.0f%%" % (aggression * 100.0), "active", "raises charge and evade preference"),
		_node(1, "压力与距离评估", "active", "shared tactical telemetry"),
		_node(1, "意图竞标", "active", String(decision.get("reason", ""))),
		_node(1, "执行 / %s" % String(decision.get("intent", ship.get("intent", "formation"))).to_upper(), "selected", "current legacy branch")
	]
	_snapshots_set(session, ship, "TACTICAL", nodes)


func get_snapshot(ship_id: String) -> Dictionary:
	return Dictionary(snapshots.get(ship_id, {})).duplicate(true)


func clear() -> void:
	snapshots.clear()


func _snapshots_set(session: BattleSession, ship: Dictionary, profile_label: String, nodes: Array[Dictionary]) -> void:
	snapshots[String(ship.id)] = {
		"ship_id": String(ship.id),
		"ship_name": String(ship.name),
		"profile": profile_label,
		"updated_at": float(session.sim_time),
		"nodes": nodes
	}


func _node(depth: int, title: String, state: String, detail: String) -> Dictionary:
	return {"depth": depth, "title": title, "state": state, "detail": detail}
