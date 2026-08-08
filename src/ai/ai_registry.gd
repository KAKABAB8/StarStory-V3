class_name AIRegistry
extends RefCounted

const PressureBidAIClass = preload("res://src/ai/pressure_bid_ai.gd")
const EnemyAIClass = preload("res://src/ai/enemies/enemy_tactical_ai.gd")

var pressure_bid := PressureBidAIClass.new()
var enemy_tactical := EnemyAIClass.new()

func choose_npc(session: BattleSession, ship: Dictionary) -> Dictionary:
	# All friendly NPCs now use the pressure-bid brain. Legacy profile names are
	# retained only as personality presets so existing preparations stay valid.
	var profile := String(ship.get("ai_profile", "npc_pressure_bid"))
	match profile:
		"npc_aggressive":
			ship.personality.aggression = maxf(float(ship.personality.get("aggression", 0.5)), 0.90)
			ship.personality.prudence = minf(float(ship.personality.get("prudence", 0.5)), 0.28)
		"npc_guardian":
			ship.personality.coordination = maxf(float(ship.personality.get("coordination", 0.5)), 0.90)
			ship.personality.prudence = maxf(float(ship.personality.get("prudence", 0.5)), 0.78)
	return pressure_bid.choose(session, ship)


func choose_enemy(ship: Dictionary, target: Dictionary) -> String:
	var profile := String(ship.get("ai_profile", "enemy_standard"))
	if profile == "enemy_aggressive":
		return "charge" if ship.pos.distance_to(target.pos) > 190.0 else "attack"
	if profile == "enemy_defensive":
		var hull_ratio := float(ship.hull) / maxf(1.0, float(ship.hull_max))
		return "evade" if hull_ratio < 0.42 else "wander"
	return enemy_tactical.choose(ship, target)


static func enemy_profiles() -> Array[String]:
	return ["enemy_standard", "enemy_aggressive", "enemy_defensive"]
