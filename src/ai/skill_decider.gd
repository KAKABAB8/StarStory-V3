class_name SkillDecider
extends RefCounted

## 技能层只根据上层给出的压力与机会选择“现在是否释放一个技能”。

func choose(ship: Dictionary, target: Dictionary, defense_pressure: float, attack_window: float, current_time: float) -> String:
	if target.is_empty():
		return ""
	var metrics: Dictionary = ship.get("decision_metrics", {})
	var drive: float = float(metrics.get("aggression_drive", ship.personality.get("aggression", 0.50)))
	var best_id: String = ""
	var best_score: float = lerpf(0.66, 0.40, drive)
	var prudence: float = float(ship.personality.get("prudence", 0.50))
	var aggression: float = float(ship.personality.get("aggression", 0.50))
	var coordination: float = float(ship.personality.get("coordination", 0.50))
	var team_organization: float = float(ship.get("received_team_state", {}).get("organization", 0.0))
	var energy_ratio: float = float(ship.energy) / maxf(1.0, float(ship.energy_max))
	var energy_pressure: float = float(metrics.get("energy_pressure", 0.0))
	var subjective_momentum: float = float(ship.get("subjective_momentum", 0.5))
	var skill_use_bias: float = float(ship.get("skill_use_bias", 0.0))
	var intent: String = String(ship.get("intent", "attack"))
	for skill_id_variant in ship.get("equipped_skills", []):
		var skill_id: String = String(skill_id_variant)
		var state: Dictionary = ship.skill_states.get(skill_id, {})
		if float(state.get("cooldown", 0.0)) > 0.0 or float(state.get("active_remaining", 0.0)) > 0.0:
			continue
		var score: float = 0.0
		match String(skill_id):
			"defense":
				score = defense_pressure * (0.76 + prudence * 0.24)
				if intent in ["defense", "guard"]:
					score += 0.18
			"focus":
				var mark_remaining: float = float(target.get("status_effects", {}).get("focus_mark", {}).get("remaining", 0.0))
				var recent_enemy_pressure: float = 1.0 if current_time - float(target.get("last_attacked_friendly_time", -999.0)) < 4.0 else 0.0
				if mark_remaining < 0.45:
					score = attack_window * (0.48 + coordination * 0.20 + aggression * 0.18 + team_organization * 0.12)
					score += recent_enemy_pressure * 0.14 + float(target.get("enemy_value", 0.12)) * 0.08
					if intent in ["support", "guard"]:
						score += 0.24
			"precision":
				var distance: float = ship.pos.distance_to(target.pos)
				var max_range: float = float(ship.get("combat_curve", {}).get("max_range", float(ship.long_range)))
				# Precision may prepare a shot just outside normal range, but
				# never fires without an enemy inside the 40% extension window.
				if distance > max_range * 1.40:
					continue
				var preferred_range: float = float(ship.get("preferred_range", max_range * 0.68))
				var beyond_preferred: float = clampf((distance - preferred_range) / maxf(1.0, preferred_range * 0.60), 0.0, 1.0)
				var beyond_max_range: float = clampf((distance - max_range) / maxf(1.0, max_range * 0.38), 0.0, 1.0)
				var energy_commitment: float = clampf(energy_ratio * (1.0 - energy_pressure * 0.35), 0.0, 1.0)
				# 精准是通用远距投入：越高能量、越激进，越愿在超出偏好距离乃至原始射程时先开技能。
				score = (0.08 + beyond_preferred * 0.54 + beyond_max_range * 0.70) * (0.25 + drive * 0.75) * (0.30 + energy_commitment * 0.70)
				if intent == "charge":
					score += 0.16
				elif intent == "attack":
					score += 0.06
			"blink":
				if intent in ["evade", "charge"]:
					score = 0.42 + defense_pressure * 0.45 + (0.15 if intent == "charge" else 0.0)
			"repair":
				score = (0.22 + defense_pressure * 0.34 + team_organization * 0.20) if intent in ["support", "guard", "formation"] else 0.08
			"taunt":
				score = (0.18 + defense_pressure * 0.38 + coordination * 0.16) if intent in ["support", "guard", "defense"] else 0.05
			"barrage":
				score = attack_window * (0.48 + aggression * 0.26) + (0.16 if intent in ["attack", "charge"] else 0.0)
			"dispatch":
				score = (0.20 + team_organization * 0.28 + coordination * 0.18) if intent in ["support", "guard", "formation"] else 0.04
			"boost":
				score = 0.16 + (0.36 if intent in ["support", "charge", "retreat"] else 0.0) + defense_pressure * 0.12
		# Pressure-bid profiles time skill release with subjective momentum;
		# action variants such as Auxiliary or Stealth then bias that timing.
		if String(ship.get("ai_profile", "")) == "npc_pressure_bid":
			score += subjective_momentum * 0.18 + skill_use_bias
		if score > best_score:
			best_score = score
			best_id = skill_id
	return best_id
