# V2 migration status

This document describes the code that is active in the prototype.

## Runtime composition

```text
BattleDemo
├─ BattleInput                 Godot events -> BattleCommands
├─ BattleView                  tactical world rendering
├─ CanvasLayer
│  └─ BattleHUD                telemetry and command UI
│     ├─ SkillPanel
│     └─ LoadoutPanel
└─ BattleSession               authoritative battle state
   ├─ BattleCommands           public presentation mutation boundary
   ├─ BattleSimulation         frame scheduling
   ├─ TacticalStateSystem      pressure telemetry and team state
   ├─ TacticalPressureSystem   attack/defense pressure equations
   ├─ TacticalNavigationSystem intent -> movement target
   ├─ NavigationSystem         route progress and route direction
   ├─ EnergySystem             energy mode and reserve
   ├─ CombatSystem             curves, targeting, LOS and laser damage
   ├─ BattleQueries            read-only fleet queries
   ├─ EnemySpawner             standard and B-swarm spawning
   └─ FleetTacticalAI / SkillDecider
```

## Completed migration

- `src/main.gd` is a small composition root.
- `BattleSession` is a plain `Node` and contains no input or drawing callback.
- Raw input is isolated in `BattleInput`; presentation mutations enter through
  the `BattleCommands` facade.
- World rendering is owned by `BattleView`; HUD and loadout surfaces are
  standard `Control` nodes.
- Per-frame scheduling is owned by `BattleSimulation`.
- Enemy spawning, combat resolution, energy policy, fleet queries, tactical
  pressure equations, smoothed NPC telemetry, team-state propagation, route
  progress and intent-to-position calculation are independent services.
- `BattleSession` retains authoritative runtime dictionaries, construction,
  reset, skill execution and compatibility wrappers used by tests and panels.

## Regression coverage

`tests/smoke.gd` instantiates the real battle scene and checks:

- command facade binding and keyboard/mouse input paths;
- standard/B-swarm mode transitions;
- fleet queries and weapon target selection;
- attack/defense pressure bounds and low-energy policy;
- route progress and tactical movement targets;
- pressure/team telemetry service availability;
- loadout weapon and NPC assignment;
- command-menu intent application;
- laser damage and trace creation;
- simulation stepping and tactical layer cycling.

Run:

```powershell
& 'C:\Users\KABONG\Desktop\Godot_v4.7-stable_win64.exe' --headless --path 'C:\Users\KABONG\Documents\星海物语V2' --script res://tests/smoke.gd
```

## Verification record

- Godot 4.7 editor reparse: zero errors after the second-stage extraction.
- Real `F6` scene launch: `星海物语 V2：舰队意图 Demo (DEBUG)` window created.
- Headless smoke suite: exit code 0.
- Timed project startup: exit code 0.
