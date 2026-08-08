# Modular equipment and skill system

Mechs keep only `equipped_equipment` (equipment IDs).  The battle session does
not contain equipment-specific rules: it delegates setup and runtime updates to
`EquipmentSystem`.

## Extension points

- `src/equipment/equipment_catalog.gd`: equipment data, default mech loadouts
  and the trigger category.
- `src/equipment/skill_library.gd`: self-contained definitions of skills
  provided by equipment.
- `src/equipment/equipment_effects.gd`: reusable stat-effect primitives.
- `src/equipment/equipment_system.gd`: grants skills, performs the one-time
  battle-start calculation and evaluates passive/conditional effects.

## Categories

| Category | Timing | Typical use |
| --- | --- | --- |
| `pre_battle` | Once at battle start | hull, energy capacity, base reactor changes |
| `passive` | Every simulation update | always-on sensors and weapon links |
| `conditional` | Every simulation update when its condition is true | emergency armour, low-energy fallback |
| `active_skill` | granted to the mech skill loadout | player/AI activated modules |
| `modifier` | Every simulation update | modifies another equipment or weapon behaviour |

## Add a skill without editing BattleSession

1. Add the skill data to `MechSkillLibrary.SKILLS`. The current reusable effect
   keys are `speed_multiplier`, `fire_rate_multiplier`,
   `weapon_range_multiplier` and `damage_reduction`.
2. Add an `active_skill` equipment item in `EquipmentCatalog.EQUIPMENT` whose
   `grants_skill` is that ID.
3. Add its ID to any mech's default loadout, or call
   `BattleSession.set_equipped_equipment(mech_id, equipment_ids)` from a hangar,
   reward or mission script.

For a genuinely new behaviour (spawn drones, alter projectiles, apply an area
effect), add one small handler in `equipment_effects.gd` and reference it from
the skill data. This keeps the battle loop stable while allowing the library to
grow.

## Current direct combat modules

- `explosive_rounds`: all normal projectiles gain 30% damage, then split at
  half of their lifetime into two 50%-damage projectiles with opposite random
  deviations no larger than 30 degrees.
- `counter_missile`: accumulates received damage and fires a 200%-damage
  homing missile at the nearest enemy every 15 seconds.
- `repulsion_ray`: a short-range, low-energy automatic laser; a hit applies a
  20% movement slow for 0.9 seconds.

`ember_laser` is a regular medium-range weapon, not equipment. It applies a
flame stack after 1.5 seconds of uninterrupted fire on the same target. Flame
deals damage equal to its stack count every second and loses one stack every two
seconds.
