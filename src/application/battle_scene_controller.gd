class_name BattleSceneController
extends Node2D

## Scene composition only: gameplay objects and modal UI are wired here, never
## in BattleSession. Preparation owns all pre-combat choices before this runs.
const BattleSessionScript = preload("res://src/battle/battle_session.gd")
const BattleBSPMapScript = preload("res://src/battle_map/battle_bsp_map.gd")

var session: Node
var bsp_map: BattleBSPMap
@onready var battle_input: BattleInput = get_node_or_null("BattleInput")
@onready var battle_view: BattleView = get_node_or_null("BattleView")
@onready var hud: BattleHUD = get_node_or_null("CanvasLayer/BattleHUD")
@onready var skill_panel: SkillPanel = get_node_or_null("CanvasLayer/BattleHUD/SkillPanel")
@onready var loadout_panel: LoadoutPanel = get_node_or_null("CanvasLayer/BattleHUD/LoadoutPanel")
@onready var enemy_config_panel: EnemyConfigPanel = get_node_or_null("CanvasLayer/BattleHUD/EnemyConfigPanel")
@onready var cad_ui_template: CADUITemplate = get_node_or_null("CanvasLayer/BattleHUD/CADUITemplate")
@onready var behavior_tree_panel: AIBehaviorTreePanel = get_node_or_null("CanvasLayer/BattleHUD/AIBehaviorTreePanel")

func _ready() -> void:
	session = BattleSessionScript.new(); session.name = "BattleSession"; add_child(session)
	bsp_map = BattleBSPMapScript.new(); bsp_map.name = "BSPBattleMap"; add_child(bsp_map)
	bsp_map.bind(session)
	session.bsp_map = bsp_map
	if battle_input != null:
		battle_input.bind(session); battle_input.path_requested.connect(session.commands.add_waypoint); battle_input.reset_requested.connect(session.commands.reset_demo); battle_input.time_scale_requested.connect(session.commands.set_time_scale)
	if battle_view != null: battle_view.bind(session, battle_input)
	if hud != null:
		hud.bind(session); hud.reset_requested.connect(session.commands.reset_demo); hud.preparation_requested.connect(_return_to_preparation); hud.tactical_layer_requested.connect(session.commands.cycle_tactical_layer); hud.time_scale_requested.connect(session.commands.set_time_scale); hud.skill_panel_requested.connect(_toggle_skill_panel); hud.loadout_panel_requested.connect(_toggle_loadout_panel); hud.template_panel_requested.connect(_toggle_cad_ui_template); hud.behavior_tree_requested.connect(_toggle_behavior_tree_panel)
	for panel in [skill_panel, loadout_panel, enemy_config_panel, behavior_tree_panel]:
		if panel != null: panel.bind(session)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_K: _toggle_skill_panel()
		elif event.keycode == KEY_E: _toggle_loadout_panel()
		elif event.keycode == KEY_M: _return_to_preparation()
		elif event.keycode == KEY_U: _toggle_cad_ui_template()
		elif event.keycode == KEY_B: _toggle_behavior_tree_panel()
		else: return
		get_viewport().set_input_as_handled()

func _toggle_skill_panel() -> void: _toggle_panel(skill_panel)
func _toggle_loadout_panel() -> void: _toggle_panel(loadout_panel)
func _toggle_enemy_config_panel() -> void: _toggle_panel(enemy_config_panel)
func _toggle_cad_ui_template() -> void: _toggle_panel(cad_ui_template)
func _toggle_behavior_tree_panel() -> void: _toggle_panel(behavior_tree_panel)

func _return_to_preparation() -> void:
	var preparation_state := get_node_or_null("/root/BattlePreparationState")
	if preparation_state != null:
		preparation_state.capture(session)
	get_tree().change_scene_to_file("res://scenes/preparation/preparation.tscn")

func _toggle_panel(panel: Control) -> void:
	if panel == null: return
	var opening := not panel.visible; _hide_modal_except(panel); panel.visible = opening
	if opening and panel.has_method("refresh"): panel.call("refresh")

func _hide_modal_except(except: Control) -> void:
	for panel in [skill_panel, loadout_panel, enemy_config_panel, cad_ui_template, behavior_tree_panel]:
		if panel != null and panel != except: panel.hide()
