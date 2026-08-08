class_name WeaponCatalog
extends RefCounted

const WEAPONS := {
	"pulse_laser": {"name": "重型机枪", "range": 180.0, "damage": 2.2, "cooldown": 0.08, "energy": 0.45, "projectile_speed": 900.0, "accuracy_near": 0.82, "accuracy_far": 0.58, "color": Color("00ffff"), "width": 1.0, "description": "极近距、高射速、高弹速、低伤害、极低能耗。"},
	"scatter_cannon": {"name": "自动炮", "range": 360.0, "damage": 5.2, "cooldown": 0.52, "energy": 3.0, "projectile_speed": 610.0, "accuracy_near": 0.82, "accuracy_far": 0.60, "color": Color("ffff00"), "width": 1.6, "description": "中距、均衡射速与伤害、能耗中等。"},
	"beam_array": {"name": "榴弹炮", "range": 465.0, "damage": 19.0, "cooldown": 2.60, "energy": 4.5, "projectile_speed": 340.0, "blast_radius": 92.0, "proximity_radius": 34.0, "high_threat": true, "accuracy_near": 0.78, "accuracy_far": 0.58, "color": Color("ff9933"), "width": 2.8, "description": "中远距、慢射速、慢弹速、高伤害；靠近敌人会爆炸。"},
	"rail_lance": {"name": "反装甲狙击炮", "range": 820.0, "damage": 17.0, "cooldown": 2.25, "energy": 10.0, "projectile_speed": 1080.0, "high_threat": true, "accuracy_near": 0.95, "accuracy_far": 0.84, "color": Color("ff00ff"), "width": 2.7, "description": "超远射程、慢射速、高弹速、高伤害、高能耗。"},
	"siege_cannon": {"name": "加特林", "range": 335.0, "damage": 3.7, "cooldown": 0.10, "energy": 1.2, "projectile_speed": 820.0, "spread_multiplier": 2.4, "accuracy_near": 0.72, "accuracy_far": 0.34, "color": Color("ffff00"), "width": 1.3, "description": "中距、高射速、高弹速、中低伤害、精度较差、平均能耗中等。"},
	"rocket_pod": {"name": "火箭弹巢", "range": 390.0, "damage": 4.8, "cooldown": 1.8, "energy": 4.0, "projectile_speed": 360.0, "burst_count": 4, "burst_spread": 0.12, "accuracy_near": 0.70, "accuracy_far": 0.48, "color": Color("ff8844"), "width": 1.5, "description": "中距、低射速、慢弹速；一次齐射四枚火箭，精度略低。"},
	"glide_missile": {"name": "滑翔飞弹", "range": 650.0, "damage": 18.0, "cooldown": 3.6, "energy": 5.0, "projectile_speed": 280.0, "blast_radius": 86.0, "proximity_radius": 36.0, "high_threat": true, "accuracy_near": 0.86, "accuracy_far": 0.68, "color": Color("ffcc66"), "width": 2.4, "description": "远距离、极慢射速与弹速、高伤害；接近目标引爆。"},
	"light_missile": {"name": "轻型导弹", "range": 610.0, "damage": 5.2, "cooldown": 0.9, "energy": 3.8, "projectile_speed": 390.0, "homing_turn_rate": 2.8, "target_priority": "low_hull", "accuracy_near": 0.88, "accuracy_far": 0.72, "color": Color("77ddff"), "width": 1.7, "description": "远距离、中射速、慢弹速、低伤害的追踪导弹；优先攻击低生命目标。"},
	"heavy_missile": {"name": "重型导弹", "range": 900.0, "damage": 22.0, "cooldown": 3.8, "energy": 12.0, "projectile_speed": 620.0, "homing_turn_rate": 1.65, "target_priority": "high_value", "blast_radius": 112.0, "proximity_radius": 42.0, "high_threat": true, "accuracy_near": 0.92, "accuracy_far": 0.76, "color": Color("ff5577"), "width": 3.0, "description": "超远距离、极慢射速、中弹速、高伤害追踪飞弹；近敌爆炸并优先高价值目标。"},
	"drone_blaster": {"name": "无人机脉冲炮", "range": 285.0, "damage": 2.4, "cooldown": 0.46, "energy": 0.8, "projectile_speed": 680.0, "accuracy_near": 0.74, "accuracy_far": 0.60, "color": Color("ff6d5a"), "width": 1.0, "description": "敌方无人机专用：中近射程、中射速、低伤害。"}
,	"ember_laser": {"name": "余烬激光器", "range": 430.0, "damage": 0.0, "cooldown": 0.25, "energy": 0.70, "laser_weapon": true, "accuracy_near": 1.0, "accuracy_far": 1.0, "color": Color("ff6b35"), "width": 1.65, "flame_interval": 1.5, "description": "中等射程、中等能耗的持续激光。本体不造成直伤；对同一目标连续照射 1.5 秒后附加一层火焰，停射或切换目标会重新计时。"},
	"counter_missile": {"name": "反击飞弹", "range": 520.0, "damage": 1.0, "cooldown": 0.0, "energy": 0.0, "projectile_speed": 470.0, "homing_turn_rate": 2.3, "blast_radius": 46.0, "proximity_radius": 28.0, "accuracy_near": 1.0, "accuracy_far": 1.0, "color": Color("ff4d78"), "width": 2.2, "description": "装备系统专用反击飞弹。"}
}

static func ids() -> Array[String]:
	return ["pulse_laser", "scatter_cannon", "beam_array", "rail_lance", "siege_cannon", "rocket_pod", "glide_missile", "light_missile", "heavy_missile", "ember_laser"]
static func get_spec(weapon_id: String) -> Dictionary: return Dictionary(WEAPONS.get(weapon_id, {})).duplicate(true)
