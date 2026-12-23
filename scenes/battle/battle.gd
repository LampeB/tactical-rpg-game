extends Control
## Battle scene — thin wrapper around CombatOrchestrator.
## Owns: SubViewport setup, the camera director, scene navigation (loot / defeat).
## All combat state machine logic lives in CombatOrchestrator.

const _CombatOrchestrator = preload("res://scripts/systems/combat/combat_orchestrator.gd")
const _BattleCameraPreset := preload("res://scripts/resources/battle_camera_preset.gd")
const _BattleCameraConfig := preload("res://scripts/resources/battle_camera_config.gd")
const LootGeneratorScript = preload("res://scripts/systems/loot/loot_generator.gd")

const _DEFAULT_CAMERA_CONFIG := "res://data/battle/default_camera_config.tres"
const _DEFAULT_FORMATION     := "res://data/battle/default_formation.tres"

var PLAYER_POSITIONS: Array[Vector3] = [
	Vector3(-3.0, 0,  0.0), Vector3(-4.0, 0, 1.0),
	Vector3(-3.5, 0, -1.0), Vector3(-5.0, 0, 0.5),
	]
var ENEMY_POSITIONS: Array[Vector3] = [
	Vector3(3.0, 0,  0.0), Vector3(4.0, 0, 1.0),
	Vector3(3.5, 0, -1.0), Vector3(5.0, 0, 0.5),
	]

# --- Child references (UI overlay) ---
@onready var _bg:                ColorRect          = $Background
@onready var _title:             Label              = $MainLayout/TopBar/MarginContainer/HBox/Title
@onready var _round_label:       Label              = $MainLayout/TopBar/MarginContainer/HBox/RoundLabel
@onready var _turn_order_bar:    Control            = $MainLayout/TurnOrderSection/TurnOrderBar
@onready var _enemy_list:        VBoxContainer      = $MainLayout/BattleField/FieldLayout/EnemyPortraits/EnemyList
@onready var _party_list:        HBoxContainer      = $MainLayout/BattleField/FieldLayout/PartyCards/PartyList
@onready var _target_prompt:     HBoxContainer      = $MainLayout/BottomSection/MarginContainer/VBox/TargetPrompt
@onready var _action_menu:       PanelContainer     = $MainLayout/BottomSection/MarginContainer/VBox/BottomRow/ActionMenu
@onready var _log_toggle:        Button             = $MainLayout/BottomSection/MarginContainer/VBox/BottomRow/LogSection/LogToggle
@onready var _battle_log:        PanelContainer     = $MainLayout/BottomSection/MarginContainer/VBox/BottomRow/LogSection/BattleLog
@onready var _popup_layer:       CanvasLayer        = $PopupLayer
@onready var _battle_viewport:   SubViewportContainer = $MainLayout/BattleField/FieldLayout/BattleViewport
@onready var _sub_viewport:      SubViewport        = $MainLayout/BattleField/FieldLayout/BattleViewport/SubViewport
@onready var _battle_world:      Node3D             = $MainLayout/BattleField/FieldLayout/BattleViewport/SubViewport/BattleWorld
@onready var _battle_camera:     Camera3D           = $MainLayout/BattleField/FieldLayout/BattleViewport/SubViewport/BattleWorld/BattleCamera

# --- Scene data ---
var _encounter_data:   EncounterData = null
var _grid_inventories: Dictionary    = {}
var _fight_position:   Vector3       = Vector3.ZERO
var _map_id:           String        = ""

# --- Arena parameters (set in _sync_viewport_size, injected into orchestrator) ---
var _arena_center:    Vector3  = Vector3.ZERO
var _arena_rotation_y: float   = 0.0
var _cam_config:      Resource = null

# --- Camera director (moves _battle_camera between the config presets) ---
var _cam_director: BattleCameraDirector = null

# --- Orchestrator ---
var _orchestrator: Node = null


func _ready() -> void:
	if ResourceLoader.exists(_DEFAULT_FORMATION):
		var formation: Resource = load(_DEFAULT_FORMATION)
		if formation and not formation.player_positions.is_empty():
			PLAYER_POSITIONS.assign(formation.player_positions)
		if formation and not formation.enemy_positions.is_empty():
			ENEMY_POSITIONS.assign(formation.enemy_positions)
	_bg.color = UIColors.BG_SCREEN


func receive_data(data: Dictionary) -> void:
	DebugLogger.log_info("receive_data keys: %s" % str(data.keys()), "Battle")
	if data.has("encounter"):
		_encounter_data = data["encounter"]
	if data.has("grid_inventories"):
		_grid_inventories = data["grid_inventories"]
	if data.has("fight_position"):
		_fight_position = data["fight_position"]
	if data.has("map_id"):
		_map_id = data["map_id"]
	_start_battle.call_deferred()


func _start_battle() -> void:
	if not _encounter_data:
		push_error("[Battle] No encounter data!")
		return

	_sync_viewport_size()

	_orchestrator = _CombatOrchestrator.new()
	add_child(_orchestrator)

	# Inject UI refs
	_orchestrator.title_label    = _title
	_orchestrator.round_label    = _round_label
	_orchestrator.turn_order_bar = _turn_order_bar
	_orchestrator.enemy_list     = _enemy_list
	_orchestrator.party_list     = _party_list
	_orchestrator.target_prompt  = _target_prompt
	_orchestrator.action_menu    = _action_menu
	_orchestrator.log_toggle     = _log_toggle
	_orchestrator.battle_log     = _battle_log
	_orchestrator.popup_layer    = _popup_layer

	# Inject 3D refs
	_orchestrator.battle_world          = _battle_world
	_orchestrator.popup_camera          = _battle_camera
	_orchestrator.popup_viewport_offset = _battle_viewport.global_position
	_orchestrator.arena_center          = _arena_center
	_orchestrator.arena_rotation_y      = _arena_rotation_y
	_orchestrator.player_positions.assign(PLAYER_POSITIONS)
	_orchestrator.enemy_positions.assign(ENEMY_POSITIONS)

	# Navigation signal; the camera director handles the camera signals
	_orchestrator.combat_finished.connect(_on_combat_finished)
	_cam_director.bind(_orchestrator)

	# Intro orbit runs in parallel with the walk-in inside orchestrator.start()
	var cam_sweep_duration: float = 2.5
	_cam_director.intro_orbit(cam_sweep_duration)
	_orchestrator.start(_encounter_data, _grid_inventories, cam_sweep_duration)


# =============================================================
# Viewport / environment setup  (unchanged from original)
# =============================================================

func _sync_viewport_size() -> void:
	_sub_viewport.physics_object_picking = true

	if not _battle_world.has_node("BattleBackground") and not _map_id.is_empty():
		var preloaded_bg: Node3D = GameManager.preloaded_battle_bg
		if preloaded_bg:
			_arena_center     = GameManager.preloaded_battle_arena_center
			_arena_rotation_y = GameManager.preloaded_battle_arena_rotation
			_battle_world.add_child(preloaded_bg)
			GameManager.preloaded_battle_bg = null
			DebugLogger.log_info("Using preloaded battle background at y=%.1f" % _arena_center.y, "BattleView")
		else:
			_arena_center     = _fight_position
			_arena_rotation_y = 0.0
			DebugLogger.log_warn("No preloaded_battle_bg; background will be empty", "BattleView")

	if ResourceLoader.exists(_DEFAULT_CAMERA_CONFIG):
		_cam_config = load(_DEFAULT_CAMERA_CONFIG)

	var default_offset:  Vector3 = Vector3(0, 3.5, 8)
	var rotated_default: Vector3 = default_offset.rotated(Vector3.UP, _arena_rotation_y)
	_battle_camera.position = _arena_center + rotated_default
	_battle_camera.look_at(_arena_center + Vector3(0, 0.5, 0))

	_cam_director = BattleCameraDirector.new()
	_cam_director.name = "CameraDirector"
	_cam_director.camera = _battle_camera
	_cam_director.config = _cam_config
	_cam_director.arena_center = _arena_center
	_cam_director.arena_rotation_y = _arena_rotation_y
	_cam_director.fallback_player_slot = PLAYER_POSITIONS[0]
	add_child(_cam_director)
	_cam_director.compute_home()

	var dn_state:   Dictionary = DayNightCycle.get_lighting_state()
	var dn_sun:     float      = dn_state.get("sun_energy", 1.2)
	var sun_ratio:  float      = dn_sun / 1.2
	DayNightCycle.paused = true

	if not _battle_world.has_node("BattleLight"):
		var light := DirectionalLight3D.new()
		light.name             = "BattleLight"
		light.rotation_degrees = Vector3(dn_state.get("sun_pitch", -45.0), dn_state.get("sun_yaw", 30.0), 0)
		light.light_energy     = maxf(dn_state.get("sun_energy", 1.0), 0.15)
		light.light_color      = dn_state.get("sun_color", Color(1.0, 0.96, 0.88))
		light.shadow_enabled   = false
		_battle_world.add_child(light)

	if not _battle_world.has_node("BattleMoon"):
		var moon_energy: float = dn_state.get("moon_energy", 0.0)
		if moon_energy > 0.01:
			var moon := DirectionalLight3D.new()
			moon.name             = "BattleMoon"
			moon.rotation_degrees = Vector3(dn_state.get("moon_pitch", -45.0), dn_state.get("moon_yaw", 90.0), 0)
			moon.light_energy     = moon_energy
			moon.light_color      = Color(0.7, 0.75, 0.9)
			moon.shadow_enabled   = false
			_battle_world.add_child(moon)

	if not _battle_world.has_node("BattleEnv"):
		var base_bg:   Color = Color(0.15, 0.12, 0.2)
		var night_bg:  Color = Color(0.03, 0.02, 0.06)
		var bg_color:  Color = night_bg.lerp(base_bg, sun_ratio)
		var base_fog:  Color = Color(0.2, 0.18, 0.25)
		var night_fog: Color = Color(0.05, 0.04, 0.08)
		var fog_color: Color = night_fog.lerp(base_fog, sun_ratio)

		var env := Environment.new()
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color  = dn_state.get("ambient_color", Color(0.4, 0.4, 0.5))
		env.ambient_light_energy = maxf(dn_state.get("ambient_energy", 0.4) * 2.0, 0.3)
		env.background_mode      = Environment.BG_COLOR
		env.background_color     = bg_color
		env.fog_enabled          = true
		env.fog_light_color      = fog_color
		env.fog_density          = 0.03
		var world_env := WorldEnvironment.new()
		world_env.name        = "BattleEnv"
		world_env.environment = env
		_battle_world.add_child(world_env)


# =============================================================
# Combat end
# =============================================================

func _on_combat_finished(result: Dictionary) -> void:
	var victory:    bool = result.get("victory", false)
	var fled:       bool = result.get("player_fled", false)

	if victory:
		if _cam_config and _cam_config.victory:
			_cam_director.apply_preset(_cam_config.victory)
		var loot: Array = LootGeneratorScript.generate_loot(
			result.encounter_data,
			result.enemy_entities
		)
		if not loot.is_empty():
			var loot_data: Dictionary = {
				"loot":              loot,
				"gold":              result.get("gold_earned", 0),
				"source":            "battle",
				"loot_grid_template": result.encounter_data.loot_grid_template,
			}
			SceneManager.replace_scene("res://scenes/loot/loot.tscn", loot_data)
		else:
			SceneManager.pop_scene({"from_battle": true, "victory": true})
	elif fled:
		SceneManager.pop_scene({"from_battle": true, "victory": false})
	else:
		if _cam_config and _cam_config.defeat:
			_cam_director.apply_preset(_cam_config.defeat)
		_show_defeat_screen()


# =============================================================
# Defeat screen
# =============================================================

func _show_defeat_screen() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 20
	add_child(canvas)

	var blocker := ColorRect.new()
	blocker.color        = Color(0.0, 0.0, 0.0, 0.75)
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(blocker)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(center)

	var panel := PanelContainer.new()
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left",   48)
	margin.add_theme_constant_override("margin_right",  48)
	margin.add_theme_constant_override("margin_top",    36)
	margin.add_theme_constant_override("margin_bottom", 36)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	vbox.custom_minimum_size = Vector2(280, 0)
	margin.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text                   = "Defeat"
	title_lbl.horizontal_alignment   = HORIZONTAL_ALIGNMENT_CENTER
	UIThemes.set_font_size(title_lbl, 28)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))
	vbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text                = "Your party has fallen."
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
	vbox.add_child(sub_lbl)

	vbox.add_child(HSeparator.new())

	var main_btn := Button.new()
	main_btn.text = "Main Menu"
	main_btn.pressed.connect(func() -> void:
		SceneManager.clear_stack()
		SceneManager.replace_scene("res://scenes/main_menu/main_menu.tscn")
	)
	vbox.add_child(main_btn)

	var load_btn := Button.new()
	load_btn.text     = "Load Save"
	load_btn.disabled = not SaveManager.has_any_save()
	load_btn.pressed.connect(func() -> void:
		SceneManager.clear_stack()
		SceneManager.replace_scene("res://scenes/menus/save_load_menu.tscn", {"mode": "load"})
	)
	vbox.add_child(load_btn)

	var quit_btn := Button.new()
	quit_btn.text = "Quit Game"
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	vbox.add_child(quit_btn)
