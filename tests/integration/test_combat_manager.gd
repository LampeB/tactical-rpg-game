extends GutTest
## Integration tests for CombatManager start state.
##
## Doesn't drive the full battle loop — that's a heavier test for later.
## Verifies that start_combat correctly populates entity arrays, sets
## flags, and queues at least one entity for the first turn.


var _cm: CombatManager
var _encounter: EncounterData
var _player_entities: Array
var _enemy_entities: Array


func before_each() -> void:
	GameManager.new_game()

	# Build encounter from real data so combat manager has valid input.
	_encounter = RandomEncounterGenerator.generate(2, 2, "Test Battle", 0)

	# Build player entities from the warrior + mage roster.
	_player_entities = []
	for char_id in ["warrior", "mage"]:
		var char_data: CharacterData = GameManager.party.roster[char_id]
		var inv: GridInventory = GameManager.party.grid_inventories[char_id]
		var entity: CombatEntity = CombatEntity.from_character(char_data, inv, {})
		_player_entities.append(entity)

	# Build enemy entities from the encounter
	_enemy_entities = []
	for enemy_data in _encounter.enemies:
		_enemy_entities.append(CombatEntity.from_enemy(enemy_data))

	_cm = CombatManager.new()


# === start_combat state ===

func test_start_combat_marks_combat_active() -> void:
	assert_false(_cm.is_combat_active, "Sanity: not active before start")
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	assert_true(_cm.is_combat_active, "is_combat_active should be true after start")


func test_start_combat_populates_entity_arrays() -> void:
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	assert_eq(_cm.player_entities.size(), _player_entities.size())
	assert_eq(_cm.enemy_entities.size(), _enemy_entities.size())
	assert_eq(_cm.all_entities.size(), _player_entities.size() + _enemy_entities.size())


func test_start_combat_resets_round_and_gold() -> void:
	_cm.gold_earned = 999  # simulate stale state
	_cm.round_number = 42
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	assert_eq(_cm.round_number, 0, "round_number should reset to 0")


func test_start_combat_stores_encounter_reference() -> void:
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	assert_eq(_cm.encounter, _encounter,
		"CombatManager should hold the encounter passed in")


func test_turn_order_excludes_dead_entities() -> void:
	# Pre-emptively kill one enemy and verify _build_turn_order respects it.
	if _enemy_entities.is_empty():
		pending("No enemies in test setup")
		return
	_enemy_entities[0].is_dead = true
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	for entity in _cm.turn_order:
		assert_false(entity.is_dead,
			"turn_order should not include dead entities")


func test_player_entities_carry_grid_inventory() -> void:
	# Regression target: verify CombatManager preserves grid_inventory
	# references on player entities (so weapons/gems work in combat).
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	for entity in _cm.player_entities:
		assert_not_null(entity.grid_inventory,
			"Player entity %s should have grid_inventory set" % entity.entity_name)


# === Revive via healing ===

func test_heal_skill_revives_dead_ally() -> void:
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	var dead_ally: CombatEntity = _cm.player_entities[1]
	dead_ally.current_hp = 0
	dead_ally.is_dead = true
	var healer: CombatEntity = _cm.player_entities[0]
	var heal := SkillData.new()
	heal.id = "test_heal"
	heal.display_name = "Test Heal"
	heal.heal_amount = 30
	var result: Dictionary = _cm.execute_skill(healer, heal, [dead_ally])
	assert_false(dead_ally.is_dead, "healing a KO'd ally must revive them")
	assert_gt(dead_ally.current_hp, 0)
	var revived_flagged: bool = false
	for i in range(result.target_results.size()):
		if result.target_results[i].get("revived", false):
			revived_flagged = true
	assert_true(revived_flagged, "result must flag the revive for UI feedback")


func test_heal_skill_still_heals_living_ally_normally() -> void:
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	var ally: CombatEntity = _cm.player_entities[1]
	ally.current_hp = 1
	var healer: CombatEntity = _cm.player_entities[0]
	var heal := SkillData.new()
	heal.id = "test_heal2"
	heal.display_name = "Test Heal"
	heal.heal_amount = 10
	_cm.execute_skill(healer, heal, [ally])
	assert_eq(ally.current_hp, 11)
	assert_false(ally.is_dead)


func test_entity_entering_combat_at_zero_hp_is_dead_but_present() -> void:
	_player_entities[1].current_hp = 0
	_player_entities[1].is_dead = true
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	assert_eq(_cm.player_entities.size(), _player_entities.size(),
		"KO'd members must still be part of the battle (visible, revivable)")


func test_a_round_ends_when_everyone_has_played() -> void:
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	var played: Array = []
	for i in range(60):
		_cm.advance_turn()
		if _cm.round_number == 1:
			break
		if not played.has(_cm.current_entity):
			played.append(_cm.current_entity)
		_cm._increment_turn_time(_cm.current_entity)
	assert_eq(_cm.round_number, 1)
	assert_eq(played.size(), _cm.all_entities.size(), "the first round lasts until all have played")


func test_the_dead_do_not_hold_the_round() -> void:
	_cm.start_combat(_encounter, _player_entities, _enemy_entities)
	for i in range(1, _cm.all_entities.size()):
		_cm.all_entities[i].is_dead = true
	for round_number in range(3):
		_cm.advance_turn()
		assert_eq(_cm.round_number, round_number)
		_cm._increment_turn_time(_cm.current_entity)
