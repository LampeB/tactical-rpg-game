extends Node
## DungeonCombatBridge — wires a dungeon room into CombatOrchestrator.
## Created and owned by dungeon_world.gd on COMBAT/BOSS room entry.
## Handles: encounter loading, HUD lifecycle, the combat camera (a
##          BattleCameraDirector driving the dungeon camera), player input
##          disable/restore, minimap hide/show.

const _CombatOrchestrator = preload("res://scripts/systems/combat/combat_orchestrator.gd")
const _DungeonCombatHUD   = preload("res://scenes/dungeon_world/dungeon_combat_hud.tscn")
const _DEFAULT_CAMERA_CONFIG: String = "res://data/battle/default_camera_config.tres"
## Shots retuned for the dungeon slots, which stand further back and wider
## (x -5 to -7.5) than the classic arena's (x -3 to -5).
## Home: higher and looking down on the party so every hero is in frame.
const DUNGEON_HOME_OFFSET: Vector3 = Vector3(-11.2, 6.5, 2.5)
const DUNGEON_HOME_LOOK:   Vector3 = Vector3(0.5, 0.3, 0.0)
const DUNGEON_HOME_FOV:    float   = 68.0
## Player turn: above the heads, so the heroes behind the active one don't block it.
const DUNGEON_TURN_OFFSET: Vector3 = Vector3(-4.0, 3.6, 2.0)
const DUNGEON_TURN_LOOK:   Vector3 = Vector3(3.0, 0.4, 0.0)
## Menu shots over the active hero's shoulder are raised by this much, for the
## same reason (the slots behind stand closer to the camera).
const DUNGEON_MENU_LIFT:   float   = 1.0

## Exploration camera size handed back to dungeon_world in the combat result.
const NAV_CAM_SIZE:       float = 24.0
## Camera orbit duration from the follow camera to the combat home shot.
const WALK_IN_DURATION:   float = 2.2
## Character walk-in duration — slightly longer so characters finish after the camera settles.
const CHAR_WALK_DURATION: float = 2.4

## Emitted once combat resolves (victory, flee, or defeat). Caller destroys the bridge.
signal combat_ended(result: Dictionary)

# --- Injected by dungeon_world (set before start()) ---
## The room node whose world space is used as the arena.
var room_node:       Node3D       = null
## The dungeon camera: moved by the combat camera director during combat,
## handed back to dungeon_world (fov and offsets restored) when combat ends.
var dungeon_camera:  Camera3D     = null
## The DungeonPlayer CharacterBody3D — input disabled during combat.
var dungeon_player:  CharacterBody3D = null
## CanvasLayer containing the minimap — hidden during combat.
var minimap_layer:   CanvasLayer  = null
## Local offset from room_node origin to the arena centre — used by embedded
## combat cells in multi-cell rooms (Vector3.ZERO for whole-room fights).
var arena_offset:    Vector3      = Vector3.ZERO

# --- Player positions relative to room center (scaled for ROOM_SIZE=24) ---
const _PLAYER_POSITIONS: Array = [
	Vector3(-5.0, 0,  1.5),
	Vector3(-6.5, 0,  3.5),
	Vector3(-5.5, 0, -1.0),
	Vector3(-7.5, 0,  0.5),
	]
const _ENEMY_POSITIONS: Array = [
	Vector3( 5.0, 0, -1.5),
	Vector3( 6.5, 0, -3.5),
	Vector3( 5.5, 0,  1.0),
	Vector3( 7.5, 0, -0.5),
	]

## Entry direction from the previous room — set by dungeon_world before start().
## Rotates the arena and battle camera so walk-in comes from that direction.
var entry_rotation_y:    float      = 0.0

## Shrine buff/curse modifiers active for this dungeon run.
## Set by dungeon_world before start(). Passed through to the orchestrator.
var dungeon_modifiers:   Dictionary = {}

var _hud:                CanvasLayer = null
var _orchestrator:       Node        = null
var _saved_cam_rotation: Vector3     = Vector3.ZERO
var _saved_cam_fov:      float       = 75.0
var _cam_director:       BattleCameraDirector = null


# =============================================================
# Public API
# =============================================================

func start(encounter_id: String) -> void:
	var path: String = "res://data/encounters/%s.tres" % encounter_id
	if not ResourceLoader.exists(path):
		push_error("[DungeonCombatBridge] Encounter not found: %s" % path)
		return
	var encounter_data: EncounterData = load(path) as EncounterData
	if not encounter_data:
		push_error("[DungeonCombatBridge] Could not cast encounter: %s" % path)
		return

	# Capture party world positions NOW, before anything moves or hides.
	# get_party_world_positions() is defined on DungeonPlayer but the bridge holds
	# a CharacterBody3D ref, so we call via the generic call() method.
	var party_start_positions: Array[Vector3] = []
	if dungeon_player and dungeon_player.has_method("get_party_world_positions"):
		var raw: Variant = dungeon_player.call("get_party_world_positions")
		if raw is Array:
			party_start_positions.assign(raw as Array)

	# Enable 3D physics picking so Area3D click areas on battle sprites fire input_event signals.
	if dungeon_camera:
		dungeon_camera.get_viewport().physics_object_picking = true

	# Disable player input — keep visible until BattleSprites are spawned at same positions.
	if dungeon_player:
		dungeon_player.set_process_input(false)
		dungeon_player.set_physics_process(false)

	# Hide minimap.
	if minimap_layer:
		minimap_layer.visible = false

	# Build HUD immediately so it's present when walk-in starts.
	_saved_cam_rotation = dungeon_camera.rotation_degrees if dungeon_camera else Vector3.ZERO
	_saved_cam_fov      = dungeon_camera.fov if dungeon_camera else 75.0
	_hud = _DungeonCombatHUD.instantiate()
	get_tree().root.add_child(_hud)

	# One frame for _hud._ready() to populate node refs.
	await get_tree().process_frame

	# Build orchestrator.
	_orchestrator = _CombatOrchestrator.new()
	add_child(_orchestrator)

	# Inject UI refs.
	_orchestrator.title_label    = _hud.title_label
	_orchestrator.round_label    = _hud.round_label
	_orchestrator.turn_order_bar = _hud.turn_order_bar
	_orchestrator.enemy_list     = _hud.enemy_list
	_orchestrator.party_list     = _hud.party_list
	_orchestrator.target_prompt  = _hud.target_prompt
	_orchestrator.action_menu    = _hud.action_menu
	_orchestrator.log_toggle     = _hud.log_toggle
	_orchestrator.battle_log     = _hud.battle_log
	_orchestrator.popup_layer    = _hud.popup_layer

	# Inject 3D refs.
	var room_center: Vector3 = room_node.global_position + arena_offset + Vector3(0, 1.5, 0) \
		if room_node else Vector3.ZERO
	_orchestrator.battle_world          = room_node
	_orchestrator.popup_camera          = dungeon_camera
	_orchestrator.popup_viewport_offset = Vector2.ZERO
	_orchestrator.arena_center          = room_center
	# Negate entry_rotation_y so the party combat slots are on the SAME SIDE of the room
	# as the door they came through. The camera presets are rotated the same way.
	_orchestrator.arena_rotation_y      = -entry_rotation_y
	_orchestrator.player_positions.assign(_PLAYER_POSITIONS)
	_orchestrator.enemy_positions.assign(_ENEMY_POSITIONS)
	_orchestrator.party_start_world_positions.assign(party_start_positions)

	# Connect signals. The camera director handles every camera signal.
	_orchestrator.combat_finished.connect(_on_combat_finished)
	_cam_director = BattleCameraDirector.new()
	_cam_director.name             = "CameraDirector"
	_cam_director.camera           = dungeon_camera
	_cam_director.config           = _make_camera_config()
	_cam_director.arena_center     = room_center
	_cam_director.arena_rotation_y = -entry_rotation_y
	_cam_director.fallback_player_slot = _PLAYER_POSITIONS[0]
	add_child(_cam_director)
	_cam_director.bind(_orchestrator)

	# Grid inventories come from GameManager.party directly.
	var grid_invs: Dictionary = {}
	if GameManager.party:
		grid_invs = GameManager.party.grid_inventories

	# Camera orbit from the follow camera and walk-in run together.
	# Camera settles at WALK_IN_DURATION; characters keep walking until CHAR_WALK_DURATION.
	_cam_director.intro_orbit(WALK_IN_DURATION, true)
	_orchestrator.start(encounter_data, grid_invs, CHAR_WALK_DURATION, dungeon_modifiers)

	# BattleSprites are now spawned at the party's dungeon positions.
	# Hide DungeonPlayer so there is no visual overlap.
	if dungeon_player:
		dungeon_player.visible = false


# =============================================================
# Orchestrator signal handlers
# =============================================================

func _on_combat_finished(result: Dictionary) -> void:
	# Reposition the party BEFORE sprites are cleaned up: the leader stays at
	# his final battle position; followers fall in behind (toward the door).
	if dungeon_player and dungeon_player.has_method("teleport_party") \
			and _orchestrator and is_instance_valid(_orchestrator):
		var players: Array = result.get("player_entities", [])
		for i in range(players.size()):
			var entity: CombatEntity = players[i]
			if entity.is_dead:
				continue
			var lead_sprite: Node3D = _orchestrator.get_entity_sprite(entity)
			if lead_sprite:
				var facing: Vector3 = Vector3(1, 0, 0).rotated(Vector3.UP, -entry_rotation_y)
				dungeon_player.call("teleport_party", lead_sprite.global_position, facing)
			break

	if _orchestrator and is_instance_valid(_orchestrator):
		_orchestrator.cleanup_sprites()

	if _cam_director and is_instance_valid(_cam_director):
		_cam_director.stop()

	if dungeon_camera and is_instance_valid(dungeon_camera):
		dungeon_camera.get_viewport().physics_object_picking = false
		# Hand the exploration lens back (the director changes fov and shakes offsets).
		dungeon_camera.fov      = _saved_cam_fov
		dungeon_camera.h_offset = 0.0
		dungeon_camera.v_offset = 0.0
		# On defeat/flee restore the camera immediately so the player sees the dungeon.
		# On victory the loot screen covers everything — dungeon_world will restore the
		# camera once EventBus.loot_screen_shown fires, hidden behind the overlay.
		if not result.get("victory", false):
			dungeon_camera.size             = NAV_CAM_SIZE
			dungeon_camera.rotation_degrees = _saved_cam_rotation

	# Always pass the target nav values so dungeon_world can restore them later.
	result["_nav_cam_size"]     = NAV_CAM_SIZE
	result["_nav_cam_rotation"] = _saved_cam_rotation

	if _hud and is_instance_valid(_hud):
		_hud.queue_free()
		_hud = null

	if minimap_layer:
		minimap_layer.visible = true

	if dungeon_player:
		dungeon_player.visible = true
		dungeon_player.set_process_input(true)
		dungeon_player.set_physics_process(true)

	combat_ended.emit(result)


# =============================================================
# Camera
# =============================================================

func _make_camera_config() -> Resource:
	## The battle camera config with the home and player-turn shots retuned for
	## the dungeon slots (a deep copy: the classic battle keeps its own values).
	if not ResourceLoader.exists(_DEFAULT_CAMERA_CONFIG):
		return null
	var config: Resource = (load(_DEFAULT_CAMERA_CONFIG) as Resource).duplicate(true)
	if config.home:
		config.home.position_offset = DUNGEON_HOME_OFFSET
		config.home.look_offset = DUNGEON_HOME_LOOK
		config.home.fov = DUNGEON_HOME_FOV
	if config.player_turn:
		config.player_turn.position_offset = DUNGEON_TURN_OFFSET
		config.player_turn.look_offset = DUNGEON_TURN_LOOK
	var menu_shots: Array = [config.attack, config.skill, config.item, config.defend,
		config.flee, config.target_select]
	for i in range(menu_shots.size()):
		var preset: Resource = menu_shots[i]
		if preset:
			preset.position_offset.y += DUNGEON_MENU_LIFT
	return config
