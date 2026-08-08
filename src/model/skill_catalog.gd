class_name SkillCatalog
extends RefCounted

const SKILLS := {
	"defense": {"name": "防御屏障", "energy_per_second": 3.5, "duration": 6.0, "cooldown": 15.0, "description": "生成朝向最高威胁的护盾；扇面内来弹伤害降低 80%。"},
	"focus": {"name": "集火指令", "energy_per_second": 2.86, "duration": 7.0, "cooldown": 16.0, "description": "命中施加集火标记，全体友军伤害提高。"},
	"precision": {"name": "精准校正", "energy_per_second": 2.72, "duration": 7.0, "cooldown": 14.0, "description": "提高武器射程与远距离命中。"},
	"blink": {"name": "闪烁", "energy_cost": 32.0, "duration": 0.0, "cooldown": 12.0, "description": "仅在闪避或冲锋时可用；向行动方向瞬移一小段距离。"},
	"repair": {"name": "修复", "energy_cost": 20.0, "duration": 5.0, "cooldown": 30.0, "description": "每秒修复范围内生命最低友军 2% 生命；双方减速。"},
	"taunt": {"name": "吸引火力", "energy_cost": 18.0, "duration": 15.0, "cooldown": 15.0, "description": "提高自身目标优先级，获得 15% 伤害减免。"},
	"barrage": {"name": "齐射", "energy_cost": 0.0, "duration": 0.0, "cooldown": 10.0, "description": "所有武器立即开火；能耗为武器数×4，并附加 0.5 秒冷却。"},
	"dispatch": {"name": "调度攻击", "energy_cost": 20.0, "duration": 10.0, "cooldown": 20.0, "description": "自身射速降低 50%，附近友军射速提高 50%。"},
	"boost": {"name": "加速", "energy_cost": 15.0, "duration": 5.0, "cooldown": 8.0, "description": "自身速度提高 15%。支援、冲锋、撤退时更倾向使用。"}
}


static func ids() -> Array[String]:
	var result: Array[String] = []
	for skill_id in SKILLS: result.append(String(skill_id))
	return result


static func get_spec(skill_id: String) -> Dictionary:
	return Dictionary(SKILLS.get(skill_id, {})).duplicate(true)
