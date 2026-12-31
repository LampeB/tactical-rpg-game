extends GutTest
## Integration tests for CombatOrchestrator async state-machine flow.
## Tests the full start() → advance_turn loop → combat_finished signal path.
##
## Strategy: inject no UI refs (all left null — orchestrator guards against them),
## inject no 3D refs (sprites/world left null). This tests the state logic and
## result dict without requiring a scene tree with actual UI nodes.
##
## Timing: VICTORY_DELAY=1.5s, ACTION_DELAY=0.6s → at most ~3s per test.
## await_for_signal timeout is set to 5s for safety.

const _OrchestratorScript = preload("res://scripts/systems/combat/combat_orchestrator.gd")
const SIGNAL_TIMEOUT := 5.0

var _orch: Node
var _encounter: EncounterData
var _slime_data: EnemyData


func before_each() -> void:
	GameManager.new_game()
	_slime_data = load("res://data/enemies/slime.tres")

	_encounter = EncounterData.new()
	_encounter.id           = "int_test"
	_encounter.display_name = "Integration Test Battle"
	_encounter.enemies      = [_slime_data]

	_orch = _OrchestratorScript.new()
	add_child(_orch)
	watch_signals(_orch)


## Returns the Dictionary emitted with the last combat_finished signal.
func _result() -> Dictionary:
	var params: Array = get_signal_parameters(_orch, "combat_finished")
	return params[0] if not params.is_empty() else {}


func after_each() -> void:
	EventBus.combat_ended.emit(false, [])  # for what listens to fights, when a test leaves one open
	if is_instance_valid(_orch):
		_orch.queue_free()


# --- Helpers ---

func _start_minimal(invs: Dictionary = {}, walk_in: float = 0.0) -> void:
	_orch.start(_encounter, invs, walk_in)


func _kill_enemy_and_advance() -> void:
	## Force-kills the first enemy then calls _check_combat_end so the
	## CombatManager emits combat_finished(true).
	## advance_turn() skips dead entities without calling _check_combat_end,
	## so we call it directly.
	if not _orch._combat_manager:
		return
	var enemies: Array = _orch._combat_manager.enemy_entities
	if enemies.is_empty():
		return
	for i in range(enemies.size()):
		enemies[i].current_hp = 0
		enemies[i].is_dead    = true
	_orch._combat_manager._check_combat_end()


## Waits until the CombatManager exists, combat is active, and entities are
## built. A single process_frame is NOT enough: start() can take several
## frames, and _check_combat_end() silently no-ops while is_combat_active is
## false — the force-kill then does nothing and the test times out mid-turn.
func _wait_for_combat_active() -> bool:
	for i in range(240):  # up to ~4s of frames
		if _orch._combat_manager \
				and _orch._combat_manager.is_combat_active \
				and not _orch._combat_manager.enemy_entities.is_empty():
			return true
		await get_tree().process_frame
	return false


# =============================================================
# start() transitions into PLAYER_ACTION
# =============================================================

func test_start_with_no_walk_in_reaches_player_action() -> void:
	_start_minimal({}, 0.0)
	await get_tree().process_frame
	# First turn belongs to whoever has highest speed. If it's a player, we
	# expect PLAYER_ACTION. If it's the enemy, ENEMY_ACTION first.
	assert_true(
		_orch._state == _orch.BattleState.PLAYER_ACTION
		or _orch._state == _orch.BattleState.ENEMY_ACTION
		or _orch._state == _orch.BattleState.ANIMATING,
		"After start(), state must be in one of the active-turn states (got %d)" % _orch._state
	)


func test_start_with_null_encounter_does_not_crash() -> void:
	_orch.start(null, {}, 0.0)
	await get_tree().process_frame
	assert_true(true, "start() with null encounter should push_error and return, not crash")


func test_start_creates_combat_manager() -> void:
	_start_minimal()
	assert_not_null(_orch._combat_manager,
		"start() must create a CombatManager")


func test_start_combat_manager_is_active() -> void:
	_start_minimal()
	assert_true(_orch._combat_manager.is_combat_active,
		"CombatManager should be active immediately after start()")


func test_start_builds_player_entities_from_squad() -> void:
	_start_minimal()
	var players: Array = _orch._combat_manager.player_entities
	assert_gte(players.size(), 1,
		"At least one player entity should be built from GameManager.party.squad")


func test_start_builds_enemy_entities_from_encounter() -> void:
	_start_minimal()
	var enemies: Array = _orch._combat_manager.enemy_entities
	assert_eq(enemies.size(), 1,
		"One enemy entity expected (encounter has one slime)")


func test_duplicate_enemy_type_gets_letter_suffix() -> void:
	# Build an encounter with two slimes — the second should get " A" / " B" names
	var slime_data: EnemyData = load("res://data/enemies/slime.tres")
	var two_slimes := EncounterData.new()
	two_slimes.id           = "two_slimes_test"
	two_slimes.display_name = "Two Slimes"
	two_slimes.enemies      = [slime_data, slime_data]

	_orch.start(two_slimes, {}, 0.0)
	await get_tree().process_frame

	var enemies: Array = _orch._combat_manager.enemy_entities
	assert_eq(enemies.size(), 2, "Two enemy entities should be built")
	# First enemy: no suffix. Second enemy of same type: gets a letter suffix (count=1 → "B").
	# _letter(0)="A", _letter(1)="B" — duplicates start at index 1 in the already-built list.
	var first_name: String  = enemies[0].entity_name
	var second_name: String = enemies[1].entity_name
	assert_ne(first_name, second_name,
		"Two enemies of the same type must have distinct names")
	assert_true(
		second_name.ends_with(" B") or second_name.ends_with("B"),
		"Second slime entity name should have letter suffix 'B' (count=1 → _letter(1)), got: '%s'" % second_name
	)


# =============================================================
# combat_finished result dict — victory path
# =============================================================

func test_victory_combat_finished_emitted() -> void:
	_start_minimal()
	await get_tree().process_frame
	_kill_enemy_and_advance()
	var emitted: bool = await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	assert_true(emitted, "combat_finished should be emitted on enemy death")


func test_victory_result_has_victory_true() -> void:
	_start_minimal()
	await get_tree().process_frame
	_kill_enemy_and_advance()
	await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	assert_true(_result().get("victory", false), "result.victory must be true after killing all enemies")


func test_victory_result_has_required_keys() -> void:
	_start_minimal()
	await get_tree().process_frame
	_kill_enemy_and_advance()
	await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	var result: Dictionary = _result()
	for key in ["victory", "player_fled", "gold_earned", "player_entities", "enemy_entities", "encounter_data"]:
		assert_true(result.has(key), "combat_finished result missing key: %s" % key)


func test_victory_result_player_fled_false() -> void:
	_start_minimal()
	await get_tree().process_frame
	_kill_enemy_and_advance()
	await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	assert_false(_result().get("player_fled", true),
		"player_fled should be false when combat ends by killing enemies")


func test_victory_result_gold_earned_non_negative() -> void:
	_start_minimal()
	await get_tree().process_frame
	_kill_enemy_and_advance()
	await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	assert_gte(_result().get("gold_earned", -1), 0,
		"gold_earned must be non-negative")


func test_victory_result_encounter_data_matches_input() -> void:
	_start_minimal()
	await get_tree().process_frame
	_kill_enemy_and_advance()
	await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	assert_eq(_result().get("encounter_data"), _encounter,
		"encounter_data in result must be the same instance passed to start()")


func test_victory_result_enemy_entities_non_empty() -> void:
	_start_minimal()
	await get_tree().process_frame
	_kill_enemy_and_advance()
	await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	var enemies: Array = _result().get("enemy_entities", [])
	assert_gte(enemies.size(), 1,
		"enemy_entities list in result must not be empty")


func test_victory_enemy_entities_all_dead() -> void:
	_start_minimal()
	await get_tree().process_frame
	_kill_enemy_and_advance()
	await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	var enemies: Array = _result().get("enemy_entities", [])
	for i in range(enemies.size()):
		assert_true(enemies[i].is_dead,
			"All enemy entities in result should be dead on victory")


# =============================================================
# defeat path
# =============================================================

func _kill_all_players() -> void:
	if not _orch._combat_manager:
		return
	var players: Array = _orch._combat_manager.player_entities
	for i in range(players.size()):
		players[i].current_hp = 0
		players[i].is_dead    = true
	_orch._combat_manager._check_combat_end()


func test_defeat_combat_finished_emitted() -> void:
	_start_minimal()
	await get_tree().process_frame
	_kill_all_players()
	var emitted: bool = await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	assert_true(emitted, "combat_finished should be emitted on player wipe")


func test_defeat_result_has_victory_false() -> void:
	_start_minimal()
	await get_tree().process_frame
	_kill_all_players()
	await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	assert_false(_result().get("victory", true),
		"result.victory must be false on defeat")


# =============================================================
# flee path
# =============================================================

func _trigger_flee() -> void:
	## Flee branch emits combat_finished synchronously (no timer).
	## Call this AFTER _start_minimal(); watch_signals captures the immediate emission.
	_orch._combat_manager.player_fled      = true
	_orch._combat_manager.is_combat_active = false
	_orch._combat_manager.combat_finished.emit(false)


func test_flee_combat_finished_emitted() -> void:
	_start_minimal()
	await get_tree().process_frame
	_trigger_flee()
	assert_signal_emitted(_orch, "combat_finished",
		"combat_finished should be emitted on flee")


func test_flee_result_player_fled_true() -> void:
	_start_minimal()
	await get_tree().process_frame
	_trigger_flee()
	assert_true(_result().get("player_fled", false),
		"result.player_fled must be true when player fled")


func test_flee_result_victory_false() -> void:
	_start_minimal()
	await get_tree().process_frame
	_trigger_flee()
	assert_false(_result().get("victory", true),
		"result.victory must be false when player fled")


# =============================================================
# State after combat
# =============================================================

func test_state_is_victory_after_win() -> void:
	_start_minimal()
	assert_true(await _wait_for_combat_active(), "combat must activate before force-kill")
	_kill_enemy_and_advance()
	await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	assert_eq(_orch._state, _orch.BattleState.VICTORY)


func test_state_is_defeat_after_loss() -> void:
	_start_minimal()
	assert_true(await _wait_for_combat_active(), "combat must activate before force-kill")
	_kill_all_players()
	await wait_for_signal(_orch.combat_finished, SIGNAL_TIMEOUT)
	assert_eq(_orch._state, _orch.BattleState.DEFEAT)


# =============================================================
# Melee rush, driven by the orchestrator
# =============================================================

func _start_with_models() -> void:
	var world := Node3D.new()
	add_child_autofree(world)
	_orch.battle_world = world
	var camera := Camera3D.new()
	add_child_autofree(camera)
	_orch.popup_camera = camera
	_start_minimal(GameManager.party.grid_inventories)
	while TutorialManager.is_showing():
		TutorialManager._dismiss()  # it pauses the game
	_orch._combat_manager.is_combat_active = false  # the tests play the turns themselves


func _get_dual_wielder() -> CombatEntity:
	var players: Array = _orch._combat_manager.player_entities
	for i in range(players.size()):
		if (players[i] as CombatEntity).get_equipped_weapons().size() >= 2:
			return players[i]
	return null


func test_a_dual_strike_plays_to_its_end() -> void:
	for i in range(2):
		var dies_at_once: bool = i == 1
		if dies_at_once:
			_orch.queue_free()
			_orch = _OrchestratorScript.new()
			add_child(_orch)
		_start_with_models()
		var hero: CombatEntity = _get_dual_wielder()
		assert_not_null(hero, "a hero starts with two weapons")
		var enemy: CombatEntity = _orch._combat_manager.enemy_entities[0]
		enemy.max_hp = 9999
		enemy.current_hp = 1 if dies_at_once else 9999
		var dual := SkillData.new()
		dual.target_type = Enums.TargetType.SINGLE_ENEMY
		dual.set_meta("multi_strike_count", 2)
		_orch._combat_manager.current_entity = hero
		_orch._pending_action_type = Enums.CombatAction.SKILL
		_orch._pending_skill = dual
		var sprite: Node3D = _orch.get_entity_sprite(hero)
		watch_signals(sprite)
		_orch._execute_player_action([enemy])
		assert_true(sprite.is_rushing())
		await wait_for_signal(_orch._action_played, 8.0)
		assert_signal_emit_count(sprite, "attack_hit", 1 if dies_at_once else 2)
		assert_false(sprite.is_rushing())
		assert_eq(Engine.time_scale, 1.0)


func test_an_enemy_goes_to_the_hero_it_strikes() -> void:
	_start_with_models()
	var enemy: CombatEntity = _orch._combat_manager.enemy_entities[0]
	var sprite: Node3D = _orch.get_entity_sprite(enemy)
	_orch._combat_manager.current_entity = enemy
	_orch._execute_enemy_turn(enemy)
	assert_true(sprite.is_rushing())
	await wait_for_signal(_orch._action_played, 8.0)
	assert_signal_emitted(_orch, "_action_played")
	assert_false(sprite.is_rushing())


func test_the_blow_of_an_enemy_is_heard() -> void:
	_start_with_models()
	for i in range(BlowSounds.POOL_SIZE):  # of the tests before
		if AudioManager._blows._envelopes[i]:
			AudioManager._blows._envelopes[i].kill()
		AudioManager._blows._players[i].stream = null
	var enemy: CombatEntity = _orch._combat_manager.enemy_entities[0]
	_orch._combat_manager.current_entity = enemy
	_orch._execute_enemy_turn(enemy)
	await wait_for_signal(_orch._action_played, 8.0)
	var heard: Array[String] = []
	for player in AudioManager._blows._players:
		if player.stream:
			heard.append(player.stream.resource_path.get_file().get_slice("_", 0))
	for layer in ["swing", "edge", "body"]:
		assert_has(heard, layer)
	assert_eq(heard.size(), 4, "and the voice of the hero: %s" % str(heard))


func test_a_cancelled_attack_leaves_no_weapon_to_the_next_skill() -> void:
	_start_with_models()
	var hero: CombatEntity = _orch._combat_manager.player_entities[0]
	_orch._combat_manager.current_entity = hero
	_orch._pending_weapon = ItemDatabase.get_item("mace_common")  # attack chosen, then cancelled
	_orch._pending_action_type = Enums.CombatAction.SKILL
	var skill := SkillData.new()
	skill.target_type = Enums.TargetType.SINGLE_ENEMY
	skill.physical_scaling = 1.0
	_orch._pending_skill = skill
	_orch._execute_player_action([_orch._combat_manager.enemy_entities[0]])
	assert_eq(_orch._strike_weapons, [])
	await wait_for_signal(_orch._action_played, 8.0)


func test_only_fighters_with_feet_are_heard_running() -> void:
	_start_with_models()
	var feet: int = AudioManager._footsteps._next
	_orch._on_fighter_stepped(_orch._combat_manager.enemy_entities[0])  # a slime
	assert_eq(AudioManager._footsteps._next, feet)
	_orch._on_fighter_stepped(_orch._combat_manager.player_entities[0])
	assert_ne(AudioManager._footsteps._next, feet)


func _forget_blows() -> void:
	for i in range(BlowSounds.POOL_SIZE):
		if AudioManager._blows._envelopes[i]:
			AudioManager._blows._envelopes[i].kill()
		AudioManager._blows._players[i].stream = null


func _get_blows() -> Array[String]:
	var used: Array[String] = []
	for player in AudioManager._blows._players:
		if player.stream:
			used.append(player.stream.resource_path.get_file())
	return used


func test_a_counter_attack_is_heard_then_the_fall_of_the_attacker() -> void:
	_start_with_models()
	var hero: CombatEntity = _orch._combat_manager.player_entities[0]
	var slime: CombatEntity = _orch._combat_manager.enemy_entities[0]
	hero.passive_special_effects.append(PassiveEffects.COUNTER_ATTACK)
	hero.max_hp = 99999
	hero.current_hp = 99999
	slime.current_hp = 1
	watch_signals(_orch._combat_manager)
	for i in range(500):  # it answers one blow in seven
		_forget_blows()
		_orch._combat_manager.execute_attack(slime, hero)
		if slime.is_dead:
			break
	assert_signal_emit_count(_orch._combat_manager, "counter_attacked", 1)
	assert_false(_get_blows().has("slime_death.ogg"), "not before the counter-attack")
	await wait_seconds(_orch.COUNTER_DELAY + 0.1)
	var heard: Array[String] = _get_blows()
	for layer in ["swing_", "edge_", "body_slime_", "slime_death"]:
		assert_true(heard.any(func(file: String) -> bool: return file.begins_with(layer)), "%s in %s" % [layer, heard])
	assert_null(_orch._countered)


func test_a_war_cry_swings_no_weapon() -> void:
	_start_with_models()
	var sprite: Node3D = _orch.get_entity_sprite(_orch._combat_manager.player_entities[0])
	watch_signals(sprite)
	var warcry: SkillData = load("res://data/skills/warcry.tres")
	var hero: CombatEntity = _orch._combat_manager.player_entities[0]
	await _orch._play_from_place(hero, [hero], Enums.CombatAction.SKILL, warcry)
	await get_tree().process_frame  # out of the signal of the sprite, which the end of the test frees
	assert_signal_emitted(sprite, "animation_finished")
	assert_signal_not_emitted(sprite, "strike_started")
	assert_true(_orch._is_weapon_swung(Enums.CombatAction.ATTACK, null))
	var blow := SkillData.new()
	blow.physical_scaling = 1.0
	assert_true(_orch._is_weapon_swung(Enums.CombatAction.SKILL, blow))


func test_a_blow_in_place_swings_its_weapon() -> void:
	_start_with_models()
	var sprite: Node3D = _orch.get_entity_sprite(_orch._combat_manager.player_entities[0])
	watch_signals(sprite)
	sprite.play_attack_animation()
	await wait_for_signal(sprite.animation_finished, 4.0)
	assert_signal_emitted(sprite, "strike_started")


func test_an_attacker_that_survives_a_counter_attack_is_hurt() -> void:
	_start_with_models()
	_forget_blows()
	var hero: CombatEntity = _orch._combat_manager.player_entities[0]
	var slime: CombatEntity = _orch._combat_manager.enemy_entities[0]
	_orch._on_counter_attacked(hero, slime, {"actual_damage": 3})
	await wait_seconds(_orch.COUNTER_DELAY + 0.1)
	var heard: Array[String] = _get_blows()
	assert_true(heard.any(func(file: String) -> bool: return file.begins_with("slime_hurt")), str(heard))
	assert_false(heard.has("slime_death.ogg"))


func test_a_splash_that_does_not_hurt_draws_no_cry() -> void:
	_start_with_models()
	var hero: CombatEntity = _orch._combat_manager.player_entities[0]
	var splash := ToolModifierState.new()
	splash.force_aoe = true
	hero.tool_modifier_states["test"] = splash
	var slime: CombatEntity = _orch._combat_manager.enemy_entities[0]
	var goblin: CombatEntity = CombatEntity.from_enemy(load("res://data/enemies/goblin.tres"))
	_orch._combat_manager.enemy_entities.append(goblin)
	for enemy: CombatEntity in [slime, goblin] as Array[CombatEntity]:
		enemy.max_hp = 9999
		enemy.current_hp = 9999
	for shield: int in [9999, 0] as Array[int]:
		goblin.shield_hp = shield
		_forget_blows()
		_orch._combat_manager.current_entity = hero
		_orch._pending_action_type = Enums.CombatAction.ATTACK
		_orch._execute_player_action([slime])
		await wait_for_signal(_orch._action_played, 8.0)
		var is_heard: bool = _get_blows().any(func(file: String) -> bool: return file.begins_with("goblin_hurt"))
		assert_eq(is_heard, shield == 0, str(_get_blows()))
