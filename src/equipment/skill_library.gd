class_name MechSkillLibrary
extends RefCounted

## New active skills live here instead of in BattleSession.  Their common
## modifier-style execution is handled by EquipmentEffects.
const SKILLS := {}

static func has(skill_id: String) -> bool:
	return SKILLS.has(skill_id)

static func get_spec(skill_id: String) -> Dictionary:
	return Dictionary(SKILLS.get(skill_id, {})).duplicate(true)
