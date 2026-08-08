class_name EquipmentCatalog
extends RefCounted

## Equipment is data-only. Runtime behaviour is interpreted by EquipmentSystem
## and EquipmentEffects, keeping loadouts independent from the battle scene.
const EQUIPMENT := {
	"reactor_bank": {
		"name": "增容反应堆组", "category": "pre_battle", "slot": "core",
		"description": "开战时提高能量上限与回能效率。",
		"battle_start": {"energy_max_multiplier": 1.18, "energy_regen_multiplier": 1.12}
	},
	"reinforced_frame": {
		"name": "加固骨架", "category": "pre_battle", "slot": "frame",
		"description": "开战时提高结构完整度。",
		"battle_start": {"hull_max_multiplier": 1.14}
	},
	"targeting_link": {
		"name": "火控链路", "category": "passive", "slot": "utility",
		"description": "持续扩大所有已装武器的有效射程。",
		"passive": {"weapon_range_multiplier": 1.12}
	},
	"overclock_bus": {
		"name": "超频总线", "category": "modifier", "slot": "utility",
		"description": "改变其他武器模块的行为：提升射速，略微增加能耗。",
		"passive": {"fire_rate_multiplier": 1.12, "energy_drain_multiplier": 1.08}
	},
	"adaptive_plating": {
		"name": "自适应装甲", "category": "conditional", "slot": "frame",
		"description": "耐久低于 42% 时自动提高减伤。",
		"condition": {"type": "hull_below", "threshold": 0.42, "damage_reduction": 0.20}
	},
	"explosive_rounds": {
		"name": "爆裂子弹", "category": "modifier", "slot": "weapon",
		"description": "投射物伤害提高 30%；飞行至半程后分裂为两颗伤害各为原弹 50% 的子弹。",
		"passive": {"projectile_damage_multiplier": 1.30, "split_projectiles": true}
	},
	"counter_missile": {
		"name": "反击飞弹", "category": "conditional", "slot": "utility",
		"description": "累计受到的伤害；每 15 秒向最近敌人发射一枚伤害为累计伤害 200% 的飞弹。",
		"condition": {"type": "damage_counter", "interval": 15.0, "damage_multiplier": 2.0}
	},
	"repulsion_ray": {
		"name": "斥力射线", "category": "passive", "slot": "utility",
		"description": "自动攻击近距离最近敌人，命中后使其速度降低 20%，消耗少量能量。",
		"passive": {"repulsion_ray": true}
	}
}

const DEFAULT_LOADOUTS := {
	"lin_ce": ["reinforced_frame", "reactor_bank", "counter_missile"],
	"han_lie": ["explosive_rounds", "overclock_bus", "targeting_link"],
	"su_lan": ["reactor_bank", "adaptive_plating", "repulsion_ray"],
	"mei_yan": ["reinforced_frame", "explosive_rounds", "targeting_link"],
	"qiao_ning": ["repulsion_ray", "targeting_link", "overclock_bus"]
}

static func ids() -> Array[String]:
	var result: Array[String] = []
	for equipment_id in EQUIPMENT:
		result.append(String(equipment_id))
	return result

static func get_spec(equipment_id: String) -> Dictionary:
	return Dictionary(EQUIPMENT.get(equipment_id, {})).duplicate(true)

static func default_loadout(mech_id: String) -> Array[String]:
	var result: Array[String] = []
	for equipment_id in Array(DEFAULT_LOADOUTS.get(mech_id, [])):
		result.append(String(equipment_id))
	return result
