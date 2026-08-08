class_name NPCCatalog
extends RefCounted

## Persistent NPC definitions. A ship only references an NPC by id; loadout,
## learned skills and the selected AI remain data that can be inspected before
## combat and consumed by any future AI implementation.

const PROFILES := {
	"lin_ce": {
		"name": "林策", "callsign": "BASTION", "rank": "舰队统筹",
		"summary": "沉稳的主力舰指挥官，擅长把阵线维持在可控范围内。",
		"attributes": {"firepower": 54, "defense": 91, "command": 86, "analysis": 78},
		"learned_skills": ["defense", "precision", "repair", "dispatch"], "default_equipped_skills": ["defense", "repair", "dispatch"],
		"tactical_plan": ["assault", "hold_ground"],
		"ai_profile": "npc_tactical"
	},
	"han_lie": {
		"name": "韩烈", "callsign": "LANCER", "rank": "突击领航",
		"summary": "倾向主动压迫目标，适合突破与短时间抢占阵位。",
		"attributes": {"firepower": 93, "defense": 38, "command": 42, "analysis": 58},
		"learned_skills": ["focus", "precision", "blink", "barrage", "boost"], "default_equipped_skills": ["focus", "blink", "barrage"],
		"tactical_plan": ["charge", "skirmish"],
		"ai_profile": "npc_tactical"
	},
	"su_lan": {
		"name": "苏岚", "callsign": "AEGIS", "rank": "护卫战术官",
		"summary": "重视友军位置和火力协同，优先修复编队秩序。",
		"attributes": {"firepower": 68, "defense": 64, "command": 88, "analysis": 84},
		"learned_skills": ["defense", "focus", "repair", "taunt", "dispatch"], "default_equipped_skills": ["defense", "repair", "taunt"],
		"tactical_plan": ["cover", "wingman"],
		"ai_profile": "npc_tactical"
	},
	"mei_yan": {
		"name": "梅燕", "callsign": "CITADEL", "rank": "重炮舰长",
		"summary": "以稳定火力与耐久为核心，善于在友军阵线后方建立压制区。",
		"attributes": {"firepower": 82, "defense": 82, "command": 71, "analysis": 64},
		"learned_skills": ["defense", "focus", "taunt", "barrage"], "default_equipped_skills": ["defense", "taunt", "barrage"],
		"tactical_plan": ["assault", "fire_support"],
		"ai_profile": "npc_pressure_bid"
	},
	"qiao_ning": {
		"name": "乔宁", "callsign": "WISP", "rank": "机动侦察员",
		"summary": "偏好高机动侧击与远距骚扰，会优先保持可撤离的攻击角度。",
		"attributes": {"firepower": 76, "defense": 45, "command": 57, "analysis": 89},
		"learned_skills": ["focus", "precision", "blink", "boost"], "default_equipped_skills": ["focus", "blink", "boost"],
		"tactical_plan": ["skirmish", "sniper"],
		"ai_profile": "npc_pressure_bid"
	}
}

static func ids() -> Array[String]:
	var result: Array[String] = []
	for id in PROFILES:
		result.append(String(id))
	return result


static func get_profile(npc_id: String) -> Dictionary:
	return Dictionary(PROFILES.get(npc_id, {})).duplicate(true)


static func ai_profiles() -> Array[String]:
	return ["npc_tactical", "npc_pressure_bid", "npc_aggressive", "npc_guardian"]
