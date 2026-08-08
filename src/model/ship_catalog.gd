class_name ShipCatalog
extends RefCounted

## Hull definitions only contain class-level modifiers. Individual ships keep
## their existing base hull and speed so changing class does not erase identity.
const CLASSES := {
	"cruiser": {
		"name": "巡洋舰",
		"code": "CA",
		"hull_multiplier": 1.0,
		"speed_multiplier": 1.0,
		"energy_multiplier": 1.0,
		"energy_regen_multiplier": 1.0,
		"weapon_slots": 2,
		"description": "标准航速与生存能力。2 个武器槽。"
	},
	"battleship": {
		"name": "战列舰",
		"code": "BB",
		"hull_multiplier": 1.8,
		"speed_multiplier": 0.62,
		"energy_multiplier": 2.0,
		"energy_regen_multiplier": 1.5,
		"weapon_slots": 4,
		"description": "低速重装舰。生命 ×1.8、能量 ×2、回复 ×1.5，4 个武器槽。"
	}
}


static func ids() -> Array[String]:
	return ["cruiser", "battleship"]


static func get_spec(class_id: String) -> Dictionary:
	return CLASSES.get(class_id, CLASSES.cruiser)

