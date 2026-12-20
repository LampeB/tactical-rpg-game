extends Control
## Battle scene — thin wrapper around CombatOrchestrator.
## Owns: SubViewport setup, camera presets, scene navigation (loot / defeat).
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

# --- Camera home position (set in _sync_viewport_size, used by signal handlers) ---
var _cam_home_pos:  Vector3 = Vector3.ZERO
var _cam_home_look: Vector3 = Vector3.ZERO
var _cam_tween:     Tween   = null
var _cam_menu_preset: Resource = null  ## Preset the menu camera rests on (player_turn or the chosen category)
var _cam_last_preset: Resource = null  ## Last preset applied (skip re-applying the same shot)
var _cam_last_entity: CombatEntity = null  ## Anchor entity of the last preset
var _cam_last_mirror: bool = false  ## Whether the last preset was mirrored
var _cam_hover_action: int = -1  ## Top-level action currently hovered (-1 = none)
var _cam_hover_target: CombatEntity = null  ## Single target currently hovered
var _cam_target_select: bool = false  ## Target selection is on screen
var _cam_target_type: int = -1  ## Target type of the action being targeted

# --- Orchestrator ---
var _orchestrator: Node = null


func _ready() -> void:
	if ResourceLoader.exists(_DEFAULT_FORMATION):
		var formation: Resource = load(_DEFAULT_FORMATION)
		if formation and not formation.player_positions.is_empty():
			PLAYER_POSITIONS.assign(formation.player_positions)
		if formation and not formation.enemy_positions.is_empty():
			ENEMY_POSITIONS.assign(formation.enemy_positions)
	_bg.color = UIColors.BG_BATTLE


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

	# Connect camera and navigation signals
	_orchestrator.combat_finished.connect(_on_combat_finished)
	_orchestrator.player_turn_ready.connect(_on_player_turn_ready)
	_orchestrator.enemy_turn_ready.connect(_on_enemy_turn_ready)
	_orchestrator.camera_shake_requested.connect(_shake_camera)
	_orchestrator.action_category_selected.connect(_on_action_category_selected)
	_orchestrator.cinematic_camera_started.connect(_on_cinematic_camera_started)
	_orchestrator.action_category_hovered.connect(_on_action_category_hovered)
	_orchestrator.action_category_unhovered.connect(_on_action_category_unhovered)
	_orchestrator.action_menu_returned.connect(_on_action_menu_returned)
	_orchestrator.target_selection_started.connect(_on_target_selection_started)
	_orchestrator.target_hovered.connect(_on_target_hovered)
	_orchestrator.action_shot_requested.connect(_on_action_shot_requested)
	_orchestrator.camera_config = _cam_config

	# Intro orbit runs in parallel with the walk-in inside orchestrator.start()
	var cam_sweep_duration: float = 2.5
	_orbit_camera_to(_cam_home_pos, _cam_home_look, cam_sweep_duration)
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

	var home_preset: Resource = _cam_config.home if _cam_config and _cam_config.home else null
	if home_preset:
		_cam_home_pos  = _arena_center + home_preset.position_offset.rotated(Vector3.UP, _arena_rotation_y)
		_cam_home_look = _arena_center + home_preset.look_offset.rotated(Vector3.UP, _arena_rotation_y)
		_battle_camera.fov = home_preset.fov
	else:
		var behind_offset: Vector3 = Vector3(-7.0, 4.0, 2.2)
		_cam_home_pos  = _arena_center + behind_offset.rotated(Vector3.UP, _arena_rotation_y)
		var look_ahead: Vector3    = Vector3(2.0, 0.6, -0.3)
		_cam_home_look = _arena_center + look_ahead.rotated(Vector3.UP, _arena_rotation_y)
		_battle_camera.fov = 40.0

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
# Camera
# =============================================================

func _shake_camera(intensity: float = 0.15, duration: float = 0.3) -> void:
	## Shake through the camera's h/v offsets, on top of whatever shot is playing.
	if not _battle_camera:
		return
	var tween: Tween = create_tween()
	var steps: int = int(duration / 0.04)
	for i in range(steps):
		tween.set_parallel(true)
		tween.tween_property(_battle_camera, "h_offset", randf_range(-intensity, intensity), 0.04)
		tween.tween_property(_battle_camera, "v_offset", randf_range(-intensity, intensity), 0.04)
		tween.set_parallel(false)
	tween.set_parallel(true)
	tween.tween_property(_battle_camera, "h_offset", 0.0, 0.04)
	tween.tween_property(_battle_camera, "v_offset", 0.0, 0.04)


func _move_camera_to(target_pos: Vector3, look_at_pos: Vector3, duration: float = 0.5) -> void:
	if not _battle_camera:
		return
	_cam_last_preset = null
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()
	if duration <= 0.0:
		_set_camera_pose(target_pos, look_at_pos)  # Hard cut
		return
	var start_pos:  Vector3 = _battle_camera.position
	var start_look: Vector3 = _battle_camera.global_position + (-_battle_camera.global_transform.basis.z * 5.0)
	_cam_tween = create_tween()
	_cam_tween.set_ease(Tween.EASE_IN_OUT)
	_cam_tween.set_trans(Tween.TRANS_CUBIC)
	var steps: int     = maxi(int(duration / 0.03), 2)
	var step_time: float = duration / steps
	for i in range(steps + 1):
		var t: float    = float(i) / float(steps)
		var pos: Vector3  = start_pos.lerp(target_pos, t)
		var look: Vector3 = start_look.lerp(look_at_pos, t)
		_cam_tween.tween_callback(_set_camera_pose.bind(pos, look))
		if i < steps:
			_cam_tween.tween_interval(step_time)


func _orbit_camera_to(target_pos: Vector3, _look_at_pos: Vector3, duration: float = 1.5) -> void:
	if not _battle_camera:
		return
	_cam_last_preset = null
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()
	var start_offset: Vector3 = _battle_camera.position - _arena_center
	var end_offset:   Vector3 = target_pos - _arena_center
	var start_angle:  float   = atan2(start_offset.x, start_offset.z)
	var start_radius: float   = Vector2(start_offset.x, start_offset.z).length()
	var start_height: float   = start_offset.y
	var end_angle:    float   = atan2(end_offset.x, end_offset.z)
	var end_radius:   float   = Vector2(end_offset.x, end_offset.z).length()
	var end_height:   float   = end_offset.y
	var angle_diff:   float   = end_angle - start_angle
	while angle_diff < 0.0:
		angle_diff += TAU
	if angle_diff < PI * 0.5:
		angle_diff += TAU
	_cam_tween = create_tween()
	var steps:     int   = maxi(int(duration / 0.025), 2)
	var step_time: float = duration / steps
	for i in range(steps + 1):
		var t:      float = float(i) / float(steps)
		var st:     float = t * t * (3.0 - 2.0 * t)
		var angle:  float  = start_angle + angle_diff * st
		var radius: float  = lerpf(start_radius, end_radius, st)
		var height: float  = lerpf(start_height, end_height, st)
		var pos:    Vector3 = Vector3(sin(angle) * radius, height, cos(angle) * radius) + _arena_center
		var look:   Vector3 = _arena_center + Vector3(0, 0.5, 0)
		_cam_tween.tween_callback(_set_camera_pose.bind(pos, look))
		if i < steps:
			_cam_tween.tween_interval(step_time)


func _set_camera_pose(pos: Vector3, look: Vector3) -> void:
	if _battle_camera:
		_battle_camera.position = pos
		_battle_camera.look_at(look)


func _reset_camera(duration: float = 0.3) -> void:
	var home_preset: Resource = _cam_config.home if _cam_config and _cam_config.home else null
	if home_preset:
		_cam_home_pos  = _arena_center + home_preset.position_offset.rotated(Vector3.UP, _arena_rotation_y)
		_cam_home_look = _arena_center + home_preset.look_offset.rotated(Vector3.UP, _arena_rotation_y)
		_battle_camera.fov = home_preset.fov
	if _cam_home_pos != Vector3.ZERO:
		_move_camera_to(_cam_home_pos, _cam_home_look, duration)


func _move_camera_behind_entity(entity: CombatEntity) -> void:
	var preset: Resource = _cam_config.player_turn if _cam_config and _cam_config.player_turn else null
	if preset:
		_apply_camera_preset(preset, entity)
	else:
		var slot_offset: Vector3 = PLAYER_POSITIONS[0]
		var cam_pos:  Vector3 = _arena_center + (slot_offset + Vector3(-3.5, 2.5, 1.5)).rotated(Vector3.UP, _arena_rotation_y)
		var look_pos: Vector3 = _arena_center + Vector3(3.0, 0.5, 0.0).rotated(Vector3.UP, _arena_rotation_y)
		_move_camera_to(cam_pos, look_pos, 0.6)


func _apply_camera_preset(preset: Resource, entity: CombatEntity = null, mirror: bool = false,
		duration_override: float = -1.0) -> void:
	## Move to a preset anchored on an entity (arena center if null). mirror flips a
	## shot written for the player side to the enemy side. duration_override 0 = cut.
	if not preset:
		return
	if preset == _cam_last_preset and entity == _cam_last_entity and mirror == _cam_last_mirror:
		return
	var anchor: Vector3 = _get_entity_anchor(entity)
	var pos_offset: Vector3 = preset.position_offset
	var look_offset: Vector3 = preset.look_offset
	if mirror:
		pos_offset.x = -pos_offset.x
		look_offset.x = -look_offset.x
	var cam_pos:  Vector3 = anchor + pos_offset.rotated(Vector3.UP, _arena_rotation_y)
	var look_pos: Vector3 = anchor + look_offset.rotated(Vector3.UP, _arena_rotation_y)
	if preset.fov > 0:
		_battle_camera.fov = preset.fov
	var duration: float = preset.transition_duration if duration_override < 0.0 else duration_override
	if preset.transition_type == 1 and duration > 0.0:
		_orbit_camera_to(cam_pos, look_pos, duration)
	else:
		_move_camera_to(cam_pos, look_pos, duration)
	_cam_last_preset = preset
	_cam_last_entity = entity
	_cam_last_mirror = mirror


func _get_entity_anchor(entity: CombatEntity = null) -> Vector3:
	## The entity's model position, or the arena center.
	if entity and _orchestrator:
		var sprite: Node3D = _orchestrator.get_entity_sprite(entity)
		if sprite and is_instance_valid(sprite):
			return sprite.position
	return _arena_center


# =============================================================
# Orchestrator signal handlers
# =============================================================

func _on_player_turn_ready(entity: CombatEntity) -> void:
	_cam_hover_action = -1
	_cam_hover_target = null
	_cam_target_select = false
	_cam_menu_preset = _cam_config.player_turn if _cam_config else null
	_move_camera_behind_entity(entity)


func _on_enemy_turn_ready(_entity: CombatEntity) -> void:
	_cam_target_select = false
	# With the action sequence the enemy's side shot takes over; skip the home shot
	if _cam_config and _cam_config.action_sequence_enabled and _cam_config.enemy_turns_use_sequence:
		return
	_reset_camera(0.5)


func _get_category_preset(action_type: int) -> Resource:
	if not _cam_config:
		return null
	match action_type:
		Enums.CombatAction.ATTACK:
			return _cam_config.attack
		Enums.CombatAction.SKILL:
			return _cam_config.skill
		Enums.CombatAction.ITEM:
			return _cam_config.item
		Enums.CombatAction.DEFEND:
			return _cam_config.defend
		Enums.CombatAction.FLEE:
			return _cam_config.flee
	return null


func _on_action_category_selected(action_type: int, entity: CombatEntity) -> void:
	var preset: Resource = _get_category_preset(action_type)
	if not preset:
		return
	_cam_hover_action = -1
	_cam_menu_preset = preset
	_apply_camera_preset(preset, entity)


func _on_action_category_hovered(action_type: int, entity: CombatEntity) -> void:
	## Preview the camera angle of the hovered top-level action.
	if not _cam_config or not _cam_config.preview_on_hover:
		return
	var preset: Resource = _get_category_preset(action_type)
	if not preset:
		return
	_cam_hover_action = action_type
	_apply_camera_preset(preset, entity)


func _on_action_category_unhovered(action_type: int) -> void:
	if action_type != _cam_hover_action:
		return
	_cam_hover_action = -1
	# Deferred: moving straight to the next button hovers it in the same frame
	_return_to_menu_camera.call_deferred()


func _return_to_menu_camera() -> void:
	if _cam_hover_action != -1 or _cam_target_select or not _orchestrator:
		return
	if _cam_menu_preset:
		_apply_camera_preset(_cam_menu_preset, _orchestrator.get_active_entity())


func _on_action_menu_returned(_entity: CombatEntity) -> void:
	_cam_target_select = false
	_cam_menu_preset = _cam_config.player_turn if _cam_config else null
	_return_to_menu_camera()


func _on_target_selection_started(entity: CombatEntity, target_type: int) -> void:
	_cam_hover_action = -1
	_cam_hover_target = null
	_cam_target_select = true
	_cam_target_type = target_type
	_apply_target_base_camera(entity)


func _apply_target_base_camera(entity: CombatEntity) -> void:
	## Over-the-shoulder framing while choosing a target.
	if not _cam_config or not _cam_config.target_select:
		return
	if _cam_target_type == Enums.TargetType.SELF:
		return
	_apply_camera_preset(_cam_config.target_select, entity)


func _on_target_hovered(target: CombatEntity) -> void:
	## Frame a single hovered target; leaving it returns to the wide shot.
	if not _cam_config or not _cam_target_select:
		return
	if target == null:
		_cam_hover_target = null
		_return_to_target_base_camera.call_deferred()
		return
	var preset: Resource = _cam_config.ally_focus if target.is_player else _cam_config.target_focus
	if not preset:
		return
	_cam_hover_target = target
	_apply_camera_preset(preset, target)


func _return_to_target_base_camera() -> void:
	if not _cam_target_select or _cam_hover_target != null or not _orchestrator:
		return
	_apply_target_base_camera(_orchestrator.get_active_entity())


func _on_action_shot_requested(kind: String, anchor: CombatEntity, mirror: bool, cut: bool) -> void:
	## Shots of the action sequence (attacker, projectile flight, impact).
	_cam_target_select = false
	_cam_hover_target = null
	if not _cam_config:
		return
	var preset: Resource = null
	match kind:
		"windup":
			preset = _cam_config.action_windup
		"travel":
			preset = _cam_config.action_travel
		"impact":
			preset = _cam_config.action_impact
		"impact_area":
			preset = _cam_config.action_impact_area
	if preset:
		_apply_camera_preset(preset, anchor, mirror, 0.0 if cut else -1.0)


func _on_cinematic_camera_started() -> void:
	_cam_target_select = false
	_cam_last_preset = null
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()


func _on_combat_finished(result: Dictionary) -> void:
	var victory:    bool = result.get("victory", false)
	var fled:       bool = result.get("player_fled", false)

	if victory:
		if _cam_config and _cam_config.victory:
			_apply_camera_preset(_cam_config.victory)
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
			_apply_camera_preset(_cam_config.defeat)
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
