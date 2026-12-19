extends Node
## DungeonCombatBridge — wires a dungeon room into CombatOrchestrator.
## Created and owned by dungeon_world.gd on COMBAT/BOSS room entry.
## Handles: encounter loading, HUD lifecycle, ortho camera zoom,
##          player input disable/restore, minimap hide/show.

const _CombatOrchestrator = preload("res://scripts/systems/combat/combat_orchestrator.gd")
const _DungeonCombatHUD   = preload("res://scenes/dungeon_world/dungeon_combat_hud.tscn")

const COMBAT_CAM_SIZE:    float = 14.0
const NAV_CAM_SIZE:       float = 24.0
const ZOOM_DURATION:      float = 0.6
## Camera orbit duration for the combat zoom-in.
const WALK_IN_DURATION:   float = 1.5
## Character walk-in duration — slightly longer so characters finish after the camera settles.
const CHAR_WALK_DURATION: float = 2.0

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
var _cam_tween:          Tween       = null
var _saved_cam_rotation: Vector3     = Vector3.ZERO

# Orbit-arc state — written by _zoom_to_battle, read by _orbit_camera_pos.
var _orbit_start_pos:    Vector3 = Vector3.ZERO
var _orbit_target_pos:   Vector3 = Vector3.ZERO
var _orbit_room_center:  Vector3 = Vector3.ZERO
var _orbit_start_rot_x:  float   = -35.264  # camera X tilt at start of transition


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
	# as the door they came through.  Camera is chosen to match (see _zoom_to_battle).
	_orchestrator.arena_rotation_y      = -entry_rotation_y
	_orchestrator.player_positions.assign(_PLAYER_POSITIONS)
	_orchestrator.enemy_positions.assign(_ENEMY_POSITIONS)
	_orchestrator.party_start_world_positions.assign(party_start_positions)

	# Connect signals.
	_orchestrator.combat_finished.connect(_on_combat_finished)
	_orchestrator.camera_shake_requested.connect(_on_camera_shake)

	# Grid inventories come from GameManager.party directly.
	var grid_invs: Dictionary = {}
	if GameManager.party:
		grid_invs = GameManager.party.grid_inventories

	# Start camera tween and walk-in simultaneously — seamless transition.
	# Camera settles at WALK_IN_DURATION; characters keep walking until CHAR_WALK_DURATION.
	_zoom_to_battle(WALK_IN_DURATION)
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

	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()

	if dungeon_camera and is_instance_valid(dungeon_camera):
		dungeon_camera.get_viewport().physics_object_picking = false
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


func _on_camera_shake(_intensity: float, _duration: float) -> void:
	pass  # Fixed orthographic camera — screen shake not applied


# =============================================================
# Camera
# =============================================================

func _zoom_to_battle(duration: float) -> void:
	if not dungeon_camera:
		return
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()

	# Pick camera corner based on how the player entered the room.
	# arena_rotation_y = -entry_rotation_y ensures party combat slots are on the entry
	# side. The corner is chosen so the party always appears bottom-left and enemies
	# appear top-right. Rotation is derived live in _orbit_camera_pos via look-at.
	#
	#  entry_rotation_y  | walked   | party side | camera corner
	#  0                 | east     | west  (−X) | SW (−X, +Z)
	#  PI/2              | south    | north (−Z) | NW (−X, −Z)
	#  PI                | west     | east  (+X) | NE (+X, −Z)
	# −PI/2              | north    | south (+Z) | SE (+X, +Z)
	var D: float = 14.0
	var H: float = 13.5
	var cam_offset: Vector3
	if abs(entry_rotation_y - PI) < 0.1:
		cam_offset = Vector3( D, H, -D)
	elif entry_rotation_y > 0.1:
		cam_offset = Vector3(-D, H, -D)
	elif entry_rotation_y < -0.1:
		cam_offset = Vector3( D, H,  D)
	else:
		cam_offset = Vector3(-D, H,  D)

	var room_center: Vector3 = room_node.global_position + arena_offset if room_node else Vector3.ZERO

	# Store arc state — read by _orbit_camera_pos during the tween.
	_orbit_room_center  = room_center
	_orbit_start_pos    = dungeon_camera.position
	_orbit_target_pos   = room_center + cam_offset
	_orbit_start_rot_x  = dungeon_camera.rotation_degrees.x

	_cam_tween = create_tween()
	_cam_tween.set_ease(Tween.EASE_IN_OUT)
	_cam_tween.set_trans(Tween.TRANS_CUBIC)
	_cam_tween.set_parallel(true)
	# Position sweeps an arc; rotation is computed live inside _orbit_camera_pos.
	# Only the orthographic size is tweened independently.
	_cam_tween.tween_method(Callable(self, "_orbit_camera_pos"), 0.0, 1.0, duration)
	_cam_tween.tween_property(dungeon_camera, "size", COMBAT_CAM_SIZE, duration)


## Called each frame by tween_method with t in [0, 1] (already eased by the tween).
## Moves the camera along a polar arc around _orbit_room_center and continuously
## recomputes the Y rotation via look-at so the camera always faces the room center.
## X tilt is interpolated from the captured exploration angle to −31°.
func _orbit_camera_pos(t: float) -> void:
	if not dungeon_camera:
		return
	var center: Vector3 = _orbit_room_center
	# Polar coordinates of start and target in the XZ plane.
	var sf: Vector2 = Vector2(_orbit_start_pos.x  - center.x, _orbit_start_pos.z  - center.z)
	var tf: Vector2 = Vector2(_orbit_target_pos.x - center.x, _orbit_target_pos.z - center.z)
	var a0: float = atan2(sf.x, sf.y)
	var a1: float = atan2(tf.x, tf.y)
	var angle:  float = lerp_angle(a0, a1, t)
	var radius: float = lerp(sf.length(), tf.length(), t)
	var height: float = lerp(_orbit_start_pos.y, _orbit_target_pos.y, t)
	var new_pos: Vector3 = center + Vector3(sin(angle) * radius, height, cos(angle) * radius)
	dungeon_camera.position = new_pos
	# Y rotation derived from position so the camera always faces the room center.
	# atan2(cam.x − cx, cam.z − cz) gives the angle whose forward (−sin,0,−cos) points
	# from the camera toward the center, matching the camera forward convention.
	var rot_y: float = rad_to_deg(atan2(new_pos.x - center.x, new_pos.z - center.z))
	var rot_x: float = lerp(_orbit_start_rot_x, -31.0, t)
	dungeon_camera.rotation_degrees = Vector3(rot_x, rot_y, 0.0)


func _zoom_from_battle(duration: float) -> void:
	if not dungeon_camera:
		return
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()
	_cam_tween = create_tween()
	_cam_tween.set_ease(Tween.EASE_IN_OUT)
	_cam_tween.set_trans(Tween.TRANS_CUBIC)
	_cam_tween.set_parallel(true)
	_cam_tween.tween_property(dungeon_camera, "size", NAV_CAM_SIZE, duration)
	_cam_tween.tween_property(dungeon_camera, "rotation_degrees", _saved_cam_rotation, duration)
	# Position is not tweened back — dungeon_world._process lerps the camera
	# back to the player once _combat_bridge is cleared.
