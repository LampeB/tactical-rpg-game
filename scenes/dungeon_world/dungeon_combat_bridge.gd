extends Node
## DungeonCombatBridge — wires a dungeon room into CombatOrchestrator.
## Created and owned by dungeon_world.gd on COMBAT/BOSS room entry.
## Handles: encounter loading, HUD lifecycle, ortho camera zoom,
##          player input disable/restore, minimap hide/show.

const _CombatOrchestrator = preload("res://scripts/systems/combat/combat_orchestrator.gd")
const _DungeonCombatHUD   = preload("res://scenes/dungeon_world/dungeon_combat_hud.tscn")

const COMBAT_CAM_SIZE:  float = 14.0
const NAV_CAM_SIZE:     float = 20.0
const ZOOM_DURATION:    float = 0.6

## Emitted once combat resolves (victory, flee, or defeat). Caller destroys the bridge.
signal combat_ended(result: Dictionary)

# --- Injected by dungeon_world (set before start()) ---
## The room node whose world space is used as the arena.
var room_node:       Node3D       = null
## The dungeon orthographic camera (size-tweened during combat).
var dungeon_camera:  Camera3D     = null
## The DungeonPlayer CharacterBody3D — input disabled during combat.
var dungeon_player:  CharacterBody3D = null
## CanvasLayer containing the minimap — hidden during combat.
var minimap_layer:   CanvasLayer  = null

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

var _hud:          CanvasLayer = null
var _orchestrator: Node        = null
var _cam_tween:    Tween       = null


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

	# Disable player movement
	if dungeon_player:
		dungeon_player.set_process_input(false)
		dungeon_player.set_physics_process(false)

	# Hide minimap
	if minimap_layer:
		minimap_layer.visible = false

	# Zoom camera in
	_zoom_camera(COMBAT_CAM_SIZE, ZOOM_DURATION)

	# Build HUD (added to scene tree root so the CanvasLayer renders above 3D)
	_hud = _DungeonCombatHUD.instantiate()
	get_tree().root.add_child(_hud)

	# Wait one frame for _hud._ready() to populate node refs
	await get_tree().process_frame

	# Build orchestrator
	_orchestrator = _CombatOrchestrator.new()
	add_child(_orchestrator)

	# Inject UI refs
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

	# Inject 3D refs
	var room_center: Vector3 = room_node.global_position + Vector3(0, 1.5, 0) if room_node else Vector3.ZERO
	_orchestrator.battle_world          = room_node
	_orchestrator.popup_camera          = dungeon_camera
	_orchestrator.popup_viewport_offset = Vector2.ZERO
	_orchestrator.arena_center          = room_center
	_orchestrator.arena_rotation_y      = 0.0
	_orchestrator.player_positions.assign(_PLAYER_POSITIONS)
	_orchestrator.enemy_positions.assign(_ENEMY_POSITIONS)

	# Connect signals
	_orchestrator.combat_finished.connect(_on_combat_finished)
	_orchestrator.camera_shake_requested.connect(_on_camera_shake)
	# player_turn_ready / enemy_turn_ready: dungeon camera is fixed-axis, no orbit needed

	# Grid inventories come from GameManager.party directly
	var grid_invs: Dictionary = {}
	if GameManager.party:
		grid_invs = GameManager.party.grid_inventories

	# walk_in_duration=0: players are already in the room, no walk-in sequence
	_orchestrator.start(encounter_data, grid_invs, 0.0)


# =============================================================
# Orchestrator signal handlers
# =============================================================

func _on_combat_finished(result: Dictionary) -> void:
	# Remove battle sprites from the room before zooming out
	if _orchestrator and is_instance_valid(_orchestrator):
		_orchestrator.cleanup_sprites()

	# Zoom camera back to navigation size
	_zoom_camera(NAV_CAM_SIZE, ZOOM_DURATION)
	await get_tree().create_timer(ZOOM_DURATION).timeout

	# Restore HUD
	if _hud and is_instance_valid(_hud):
		_hud.queue_free()
		_hud = null

	# Restore minimap
	if minimap_layer:
		minimap_layer.visible = true

	# Restore player movement
	if dungeon_player:
		dungeon_player.set_process_input(true)
		dungeon_player.set_physics_process(true)

	combat_ended.emit(result)


func _on_camera_shake(_intensity: float, _duration: float) -> void:
	pass  # Fixed orthographic camera — screen shake not applied


# =============================================================
# Camera
# =============================================================

func _zoom_camera(target_size: float, duration: float) -> void:
	if not dungeon_camera:
		return
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()
	_cam_tween = create_tween()
	_cam_tween.set_ease(Tween.EASE_IN_OUT)
	_cam_tween.set_trans(Tween.TRANS_CUBIC)
	_cam_tween.tween_property(dungeon_camera, "size", target_size, duration)
