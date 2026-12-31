extends GutTest
## Integration tests for DungeonCombatBridge.
## These tests verify the bridge's wiring: encounter loading, player
## input disable/restore, combat_ended signal, and graceful error paths.
##
## Because start() builds a CanvasLayer HUD (added to get_tree().root) and an
## async CombatOrchestrator, we force-finish combat by killing enemies through
## the internal orchestrator's CombatManager after a frame delay.
##
## DungeonCombatBridge does NOT have class_name so it's preloaded directly.

const _BridgeScript = preload("res://scenes/dungeon_world/dungeon_combat_bridge.gd")

const SIGNAL_TIMEOUT := 8.0

var _bridge:  Node
var _player:  CharacterBody3D
var _camera:  Camera3D
var _room:    Node3D
var _minimap: CanvasLayer


func before_each() -> void:
	GameManager.new_game()

	# Minimal scene proxies — no real dungeon needed.
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 20.0
	add_child(_camera)
	_camera.make_current()

	_player = CharacterBody3D.new()
	add_child(_player)

	_room = Node3D.new()
	add_child(_room)

	_minimap = CanvasLayer.new()
	add_child(_minimap)

	# Simulate an active player (CharacterBody3D.new() has physics/input disabled by default).
	_player.set_physics_process(true)
	_player.set_process_input(true)

	_bridge = _BridgeScript.new()
	add_child(_bridge)
	_bridge.room_node      = _room
	_bridge.dungeon_camera = _camera
	_bridge.dungeon_player = _player
	_bridge.minimap_layer  = _minimap
	watch_signals(_bridge)


## Returns the Dictionary emitted with the last combat_ended signal.
func _bridge_result() -> Dictionary:
	var params: Array = get_signal_parameters(_bridge, "combat_ended")
	return params[0] if not params.is_empty() else {}


## Waits for start()'s async zoom timer to expire so orchestrator/HUD are ready.
func _wait_for_bridge_start() -> void:
	# Walk-in camera orbit is under way and the HUD/orchestrator are built.
	await get_tree().create_timer(_BridgeScript.WALK_IN_DURATION * 0.5).timeout
	await get_tree().process_frame


func after_each() -> void:
	if is_instance_valid(_bridge):
		if is_instance_valid(_bridge._lens):
			_bridge._lens.queue_free()
		_bridge.queue_free()
	if is_instance_valid(_camera):
		_camera.queue_free()
	if is_instance_valid(_player):
		_player.queue_free()
	if is_instance_valid(_room):
		_room.queue_free()
	if is_instance_valid(_minimap):
		_minimap.queue_free()


# --- Helpers ---

func _force_victory() -> void:
	## Kill all enemies via _check_combat_end so combat_finished(true) fires.
	## advance_turn() skips dead entities without triggering _check_combat_end,
	## so we call it directly after marking enemies dead.
	if not is_instance_valid(_bridge):
		return
	var orch: Node = _bridge._orchestrator
	if not orch or not is_instance_valid(orch):
		return
	var cm: CombatManager = orch._combat_manager
	if not cm:
		return
	var enemies: Array = cm.enemy_entities
	for i in range(enemies.size()):
		enemies[i].current_hp = 0
		enemies[i].is_dead    = true
	cm._check_combat_end()


# =============================================================
# Error paths
# =============================================================

func test_invalid_encounter_id_does_not_crash() -> void:
	_bridge.start("definitely_nonexistent_encounter_xyz")
	await get_tree().process_frame
	# Bridge should silently push_error and do nothing — not crash
	assert_true(true, "start() with bad encounter_id should not crash")


func test_invalid_encounter_id_does_not_disable_player() -> void:
	_bridge.start("definitely_nonexistent_encounter_xyz")
	await get_tree().process_frame
	assert_true(_player.is_physics_processing(),
		"Player physics should remain active after a bad encounter_id (bridge aborted early)")


func test_invalid_encounter_id_does_not_hide_minimap() -> void:
	_bridge.start("definitely_nonexistent_encounter_xyz")
	await get_tree().process_frame
	assert_true(_minimap.visible,
		"Minimap should remain visible after a bad encounter_id (bridge aborted early)")


# =============================================================
# Valid encounter — wiring
# =============================================================

func test_valid_encounter_disables_player_input() -> void:
	_bridge.start("encounter_slimes")
	# Wait two frames for start() await process_frame to settle
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(_player.is_processing_input(),
		"Player input should be disabled once bridge starts a valid combat")


func test_valid_encounter_hides_minimap() -> void:
	_bridge.start("encounter_slimes")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(_minimap.visible,
		"Minimap should be hidden during combat")


func test_valid_encounter_moves_camera_with_director() -> void:
	# The first-combat tutorial pauses the tree (and the camera tween): mark it seen.
	var ids: Array = TutorialManager.TUTORIALS.keys()
	for i in range(ids.size()):
		var tutorial_id: String = ids[i]
		GameManager.set_flag(TutorialManager.FLAG_PREFIX + tutorial_id)
	while TutorialManager._is_showing:
		TutorialManager._dismiss()
	var start_pos: Vector3 = _camera.global_position
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	await get_tree().create_timer(0.3).timeout
	assert_not_null(_bridge._cam_director, "Bridge must create a camera director")
	assert_eq(_bridge._cam_director.camera, _camera, "The director drives the dungeon camera")
	assert_not_null(_bridge._orchestrator.camera_config,
		"The orchestrator gets the camera config (action shots)")
	assert_ne(_camera.global_position, start_pos, "The intro orbit moves the camera")


func test_the_fight_is_seen_through_the_long_lens() -> void:
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	var lens: BattleLens = _bridge._lens
	assert_true(lens.current)
	assert_eq(_bridge._orchestrator.view_camera, lens, "damage numbers follow the lens")
	assert_signal_emitted(_bridge, "view_moved", "the walls in front of the lens can be hidden")
	var foe: CombatEntity = _bridge._orchestrator._combat_manager.enemy_entities[0]
	var model: Node3D = _bridge._orchestrator.get_entity_sprite(foe)
	assert_has(_bridge._orchestrator.get_fighter_models(), model)
	foe.is_dead = true
	assert_does_not_have(_bridge._orchestrator.get_fighter_models(), model, "it fades away")
	foe.is_dead = false
	_bridge._orchestrator.popup_camera = _camera
	_bridge._orchestrator._spawn_popup_at_entity(foe, 5, Enums.PopupType.DAMAGE)
	var popups: Node = _bridge._orchestrator.hud.popup_layer
	assert_eq(popups.get_child(popups.get_child_count() - 1)._camera, lens)
	_force_victory()
	await wait_for_signal(_bridge.combat_ended, SIGNAL_TIMEOUT)
	assert_true(lens.current, "the last picture stays until the loot screen")
	EventBus.loot_screen_shown.emit()
	assert_true(_camera.current)
	await get_tree().process_frame
	assert_false(is_instance_valid(lens))


func test_a_fled_fight_gives_the_picture_back_at_once() -> void:
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	var lens: BattleLens = _bridge._lens
	_bridge._on_combat_finished({"victory": false, "player_fled": true})
	assert_true(_camera.current)
	assert_true(lens.is_queued_for_deletion())


func test_combat_end_restores_camera_lens() -> void:
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 75.0
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	_camera.fov = 40.0
	_camera.h_offset = 0.1
	_force_victory()
	await wait_for_signal(_bridge.combat_ended, SIGNAL_TIMEOUT)
	assert_eq(_camera.fov, 75.0, "fov handed back to exploration")
	assert_eq(_camera.h_offset, 0.0, "shake offset cleared")


func test_valid_encounter_creates_orchestrator() -> void:
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	assert_not_null(_bridge._orchestrator,
		"Bridge must create an orchestrator for a valid encounter")


func test_valid_encounter_creates_hud() -> void:
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	assert_not_null(_bridge._hud,
		"Bridge must create a HUD CanvasLayer for a valid encounter")


# =============================================================
# combat_ended signal
# =============================================================

func test_combat_ended_emitted_on_victory() -> void:
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	_force_victory()
	var emitted: bool = await wait_for_signal(_bridge.combat_ended, SIGNAL_TIMEOUT)
	assert_true(emitted, "combat_ended should be emitted after all enemies are defeated")


func test_combat_ended_result_victory_true() -> void:
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	_force_victory()
	await wait_for_signal(_bridge.combat_ended, SIGNAL_TIMEOUT)
	assert_true(_bridge_result().get("victory", false),
		"combat_ended result.victory must be true when all enemies are killed")


func test_player_input_restored_after_combat() -> void:
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	_force_victory()
	await wait_for_signal(_bridge.combat_ended, SIGNAL_TIMEOUT)
	assert_true(_player.is_processing_input(),
		"Player input must be restored after combat_ended is emitted")


func test_player_physics_restored_after_combat() -> void:
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	_force_victory()
	await wait_for_signal(_bridge.combat_ended, SIGNAL_TIMEOUT)
	assert_true(_player.is_physics_processing(),
		"Player physics must be restored after combat_ended is emitted")


func test_minimap_visible_after_combat() -> void:
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	_force_victory()
	await wait_for_signal(_bridge.combat_ended, SIGNAL_TIMEOUT)
	assert_true(_minimap.visible,
		"Minimap must be visible again after combat ends")


func test_hud_freed_after_combat() -> void:
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	var hud_ref: CanvasLayer = _bridge._hud
	_force_victory()
	await wait_for_signal(_bridge.combat_ended, SIGNAL_TIMEOUT)
	# After combat_ended, _hud should be null and the node freed
	assert_null(_bridge._hud, "_bridge._hud must be null after combat ends")
	assert_true(
		not is_instance_valid(hud_ref) or hud_ref.is_queued_for_deletion(),
		"HUD node must be freed after combat ends"
	)


func test_result_contains_nav_cam_values_for_deferred_restore() -> void:
	# On VICTORY the bridge does NOT zoom the camera back immediately —
	# the loot screen covers the scene, and dungeon_world restores the
	# camera after EventBus.loot_screen_shown fires. Instead the bridge
	# passes the restoration targets in the result dict.
	_bridge.start("encounter_slimes")
	await _wait_for_bridge_start()
	_force_victory()
	await wait_for_signal(_bridge.combat_ended, SIGNAL_TIMEOUT)
	var result: Dictionary = _bridge_result()
	assert_eq(result.get("_nav_cam_size", 0.0), _BridgeScript.NAV_CAM_SIZE,
		"On victory, result must carry _nav_cam_size = NAV_CAM_SIZE for dungeon_world to restore")


func test_dungeon_camera_config_is_a_retuned_copy() -> void:
	var config: Resource = _bridge._make_camera_config()
	assert_eq(config.home.position_offset, _BridgeScript.DUNGEON_HOME_OFFSET,
		"Dungeon home shot is retuned for the dungeon slots")
	var shared: Resource = load(_BridgeScript._DEFAULT_CAMERA_CONFIG)
	assert_ne(shared.home.position_offset, _BridgeScript.DUNGEON_HOME_OFFSET,
		"The classic battle config keeps its own home shot")


# =============================================================
# Arena
# =============================================================

func test_the_fighters_stand_on_the_room_floor() -> void:
	var floor_body := StaticBody3D.new()
	add_child_autofree(floor_body)
	var room: Node3D = load("res://scenes/dungeon_world/room_instance.gd").new()
	room._body = floor_body
	room._build_floor()
	var floor_shape: CollisionShape3D = floor_body.get_child(0)
	var floor_top: float = floor_shape.position.y + (floor_shape.shape as BoxShape3D).size.y / 2.0
	room.free()
	_bridge.start("encounter_wolves")
	await _wait_for_bridge_start()
	var sprites: Array = _bridge._orchestrator._entity_sprites.values()
	assert_gt(sprites.size(), 0)
	for i in range(sprites.size()):
		assert_almost_eq((sprites[i] as Node3D).global_position.y, _room.global_position.y + floor_top, 0.01)
