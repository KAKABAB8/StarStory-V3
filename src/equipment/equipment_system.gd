class_name EquipmentSystem
extends RefCounted

const EquipmentCatalogClass = preload("res://src/equipment/equipment_catalog.gd")
const EquipmentEffectsClass = preload("res://src/equipment/equipment_effects.gd")
const MechSkillLibraryClass = preload("res://src/equipment/skill_library.gd")
const LegacySkillCatalogClass = preload("res://src/model/skill_catalog.gd")
const WeaponCatalogClass = preload("res://src/model/weapon_catalog.gd")
const FlameEffectsClass = preload("res://src/equipment/flame_effects.gd")

func initialize_battle(session: Node) -> void:
	for index in session.ships.size():
		var ship: Dictionary = session.ships[index]
		initialize_ship(ship)
		session.ships[index] = ship
		if bool(ship.get("equipment_battle_start_applied", false)):
			continue
		var hull_ratio: float = float(ship.hull) / maxf(1.0, float(ship.hull_max))
		var energy_ratio: float = float(ship.energy) / maxf(1.0, float(ship.energy_max))
		ship.hull_max = float(ship.get("equipment_base_hull_max", ship.hull_max))
		ship.energy_max = float(ship.get("equipment_base_energy_max", ship.energy_max))
		ship.energy_regen_multiplier = float(ship.get("equipment_base_energy_regen_multiplier", ship.energy_regen_multiplier))
		ship.hull = ship.hull_max * hull_ratio
		ship.energy = ship.energy_max * energy_ratio
		for equipment_id in ship.get("equipped_equipment", []):
			var spec: Dictionary = EquipmentCatalogClass.get_spec(String(equipment_id))
			if String(spec.get("category", "")) == "pre_battle":
				EquipmentEffectsClass.apply_battle_start(ship, Dictionary(spec.get("battle_start", {})))
		ship.equipment_battle_start_applied = true
		update_ship(ship)
		session.ships[index] = ship
		if session.has_method("_rebuild_combat_curve"):
			session._rebuild_combat_curve(ship)

func initialize_ship(ship: Dictionary) -> void:
	if not ship.has("equipped_equipment"):
		ship.equipped_equipment = EquipmentCatalogClass.default_loadout(String(ship.get("id", ""))) if String(ship.get("team", "")) == "friendly" else []
	if not ship.has("equipment_states"):
		ship.equipment_states = {}
	if not ship.has("equipment_battle_start_applied"):
		ship.equipment_battle_start_applied = false
	if not ship.has("equipment_base_hull_max"):
		ship.equipment_base_hull_max = float(ship.hull_max)
	if not ship.has("equipment_base_energy_max"):
		ship.equipment_base_energy_max = float(ship.energy_max)
	if not ship.has("equipment_base_energy_regen_multiplier"):
		ship.equipment_base_energy_regen_multiplier = float(ship.get("energy_regen_multiplier", 1.0))
	for equipment_id in ship.get("equipped_equipment", []):
		var spec: Dictionary = EquipmentCatalogClass.get_spec(String(equipment_id))
		var granted_skill: String = String(spec.get("grants_skill", ""))
		if granted_skill.is_empty():
			continue
		var library: Array = ship.get("skill_library", [])
		if not library.has(granted_skill):
			library.append(granted_skill)
		ship.skill_library = library
		var equipped_skills: Array = ship.get("equipped_skills", [])
		if not equipped_skills.has(granted_skill):
			equipped_skills.append(granted_skill)
		ship.equipped_skills = equipped_skills
		var states: Dictionary = ship.get("skill_states", {})
		if not states.has(granted_skill):
			states[granted_skill] = {"cooldown": 0.0, "active_remaining": 0.0}
		ship.skill_states = states

func update_ship(ship: Dictionary) -> void:
	ship.weapon_range_multiplier = 1.0
	ship.energy_drain_multiplier = 1.0
	ship.projectile_damage_multiplier = 1.0
	ship.split_projectiles = false
	for equipment_id in ship.get("equipped_equipment", []):
		var spec: Dictionary = EquipmentCatalogClass.get_spec(String(equipment_id))
		match String(spec.get("category", "")):
			"passive", "modifier":
				EquipmentEffectsClass.apply_multipliers(ship, Dictionary(spec.get("passive", {})))
				var passive: Dictionary = spec.get("passive", {})
				ship.projectile_damage_multiplier *= float(passive.get("projectile_damage_multiplier", 1.0))
				ship.split_projectiles = bool(ship.get("split_projectiles", false)) or bool(passive.get("split_projectiles", false))
			"conditional":
				var condition: Dictionary = spec.get("condition", {})
				if String(condition.get("type", "")) == "hull_below":
					var hull_ratio: float = float(ship.hull) / maxf(1.0, float(ship.hull_max))
					if hull_ratio <= float(condition.get("threshold", 0.0)):
						EquipmentEffectsClass.apply_multipliers(ship, condition)
	for skill_id_variant in ship.get("equipped_skills", []):
		var skill_id: String = String(skill_id_variant)
		var state: Dictionary = ship.get("skill_states", {}).get(skill_id, {})
		if float(state.get("active_remaining", 0.0)) > 0.0:
			var skill_spec: Dictionary = MechSkillLibraryClass.get_spec(skill_id)
			if not skill_spec.is_empty():
				EquipmentEffectsClass.apply_multipliers(ship, Dictionary(skill_spec.get("effect", {})))

func record_damage(ship: Dictionary, damage: float) -> void:
	if damage <= 0.0 or not ship.get("equipped_equipment", []).has("counter_missile"):
		return
	var states: Dictionary = ship.get("equipment_states", {})
	var state: Dictionary = states.get("counter_missile", {"elapsed": 0.0, "stored_damage": 0.0})
	state.stored_damage = float(state.get("stored_damage", 0.0)) + damage
	states["counter_missile"] = state
	ship.equipment_states = states

func update(session: Node, delta: float) -> void:
	_update_flames(session, delta)
	for index in session.ships.size():
		var ship: Dictionary = session.ships[index]
		if not bool(ship.get("alive", false)):
			continue
		var states: Dictionary = ship.get("equipment_states", {})
		for equipment_id_variant in ship.get("equipped_equipment", []):
			var equipment_id: String = String(equipment_id_variant)
			if equipment_id == "counter_missile":
				var counter: Dictionary = states.get(equipment_id, {"elapsed": 0.0, "stored_damage": 0.0})
				counter.elapsed = float(counter.get("elapsed", 0.0)) + delta
				if float(counter.elapsed) >= 15.0:
					counter.elapsed = fmod(float(counter.elapsed), 15.0)
					var stored_damage: float = float(counter.get("stored_damage", 0.0))
					var target: Dictionary = session._nearest_enemy(ship)
					if stored_damage > 0.01 and not target.is_empty():
						var missile: Dictionary = WeaponCatalogClass.get_spec("counter_missile")
						session.projectile_system.spawn(session, ship, target, missile, 1.0, stored_damage * 2.0)
						counter.stored_damage = 0.0
				states[equipment_id] = counter
				if equipment_id == "repulsion_ray":
					var ray: Dictionary = states.get(equipment_id, {"cooldown": 0.0})
					ray.cooldown = maxf(0.0, float(ray.get("cooldown", 0.0)) - delta)
					if float(ray.cooldown) <= 0.0 and float(ship.energy) >= 0.55:
						var closest: Dictionary = session._nearest_enemy(ship)
						if not closest.is_empty() and Vector2(ship.pos).distance_to(Vector2(closest.pos)) <= 230.0 and session._has_clear_line(Vector2(ship.pos), Vector2(closest.pos)):
							ship.energy -= 0.55
							ray.cooldown = 0.55
							if session._fire_laser(ship, closest, 0.94, 1.1, Color("9be7ff"), 1.2, 0.08):
								_apply_repulsion_slow(session, String(closest.id))
					states[equipment_id] = ray
		ship.equipment_states = states
		session.ships[index] = ship

func add_flame(ship: Dictionary) -> void:
	FlameEffectsClass.add_stack(ship)

func _apply_repulsion_slow(session: Node, target_id: String) -> void:
	var index: int = session._ship_index(target_id)
	if index < 0:
		return
	var target: Dictionary = session.ships[index]
	var effects: Dictionary = target.get("status_effects", {})
	effects["repulsion_slow"] = {"remaining": 0.90, "speed_multiplier": 0.80}
	target.status_effects = effects
	session.ships[index] = target

func _update_flames(session: Node, delta: float) -> void:
	FlameEffectsClass.update(session, delta)

func get_skill_spec(skill_id: String) -> Dictionary:
	var modular: Dictionary = MechSkillLibraryClass.get_spec(skill_id)
	return modular if not modular.is_empty() else LegacySkillCatalogClass.get_spec(skill_id)

func choose_auto_skill(ship: Dictionary, defense_pressure: float, attack_window: float) -> String:
	var best_id := ""
	var best_score := 0.52
	for skill_id_variant in ship.get("equipped_skills", []):
		var skill_id: String = String(skill_id_variant)
		var spec: Dictionary = MechSkillLibraryClass.get_spec(skill_id)
		if spec.is_empty():
			continue
		var state: Dictionary = ship.get("skill_states", {}).get(skill_id, {})
		if float(state.get("cooldown", 0.0)) > 0.0 or float(state.get("active_remaining", 0.0)) > 0.0:
			continue
		var score := 0.0
		match String(spec.get("ai_role", "")):
			"defense": score = defense_pressure
			"attack": score = attack_window
			"mobility": score = 0.25 + defense_pressure * 0.30
		if score > best_score:
			best_score = score
			best_id = skill_id
	return best_id
