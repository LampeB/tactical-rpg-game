extends GutTest
## Unit tests for EnemyAI action selection.
## Covers deterministic paths (no targets, all-dead) and structural invariants
## of the returned action dictionary. Randomised paths are tested for structure
## only — we assert the result is always a valid shape, not a specific outcome.


func _make_enemy() -> CombatEntity:
	return CombatEntity.from_enemy(load("res://data/enemies/goblin.tres"))


func _make_alive_player() -> CombatEntity:
	var e := CombatEntity.new()
	e.is_player = true
	e.max_hp = 50
	e.current_hp = 50
	e.is_dead = false
	return e


func _make_dead_player() -> CombatEntity:
	var e := CombatEntity.new()
	e.is_player = true
	e.max_hp = 50
	e.current_hp = 0
	e.is_dead = true
	return e


# === choose_action: no / dead targets ===

func test_empty_targets_returns_defend() -> void:
	var enemy := _make_enemy()
	var result: Dictionary = EnemyAI.choose_action(enemy, [])
	assert_eq(result.get("action"), Enums.CombatAction.DEFEND,
		"No targets → must always return DEFEND")


func test_all_dead_targets_returns_defend() -> void:
	var enemy := _make_enemy()
	var result: Dictionary = EnemyAI.choose_action(enemy, [_make_dead_player(), _make_dead_player()])
	assert_eq(result.get("action"), Enums.CombatAction.DEFEND,
		"All-dead targets → must always return DEFEND")


func test_all_dead_targets_returns_empty_targets_list() -> void:
	var enemy := _make_enemy()
	var result: Dictionary = EnemyAI.choose_action(enemy, [_make_dead_player()])
	var targets: Array = result.get("targets", [])
	assert_eq(targets.size(), 0,
		"All-dead → targets array must be empty")


# === choose_action: structural invariants ===

func test_result_always_has_action_key() -> void:
	var enemy := _make_enemy()
	var result: Dictionary = EnemyAI.choose_action(enemy, [_make_alive_player()])
	assert_true(result.has("action"), "Result must always contain 'action' key")


func test_result_always_has_skill_key() -> void:
	var enemy := _make_enemy()
	var result: Dictionary = EnemyAI.choose_action(enemy, [_make_alive_player()])
	assert_true(result.has("skill"), "Result must always contain 'skill' key")


func test_result_always_has_targets_key() -> void:
	var enemy := _make_enemy()
	var result: Dictionary = EnemyAI.choose_action(enemy, [_make_alive_player()])
	assert_true(result.has("targets"), "Result must always contain 'targets' key")


func test_targets_is_always_an_array() -> void:
	var enemy := _make_enemy()
	var result: Dictionary = EnemyAI.choose_action(enemy, [_make_alive_player()])
	assert_true(result.get("targets") is Array, "targets value must be an Array")


func test_action_is_valid_combat_action_value() -> void:
	var enemy := _make_enemy()
	var result: Dictionary = EnemyAI.choose_action(enemy, [_make_alive_player()])
	var action: int = result.get("action", -1)
	var valid: Array = [
		Enums.CombatAction.ATTACK,
		Enums.CombatAction.DEFEND,
		Enums.CombatAction.SKILL,
	]
	assert_true(action in valid,
		"Action must be ATTACK, DEFEND, or SKILL — got %d" % action)


func test_attack_action_always_has_exactly_one_target() -> void:
	# Zero MP ensures skills are unavailable, leaving only ATTACK or DEFEND.
	# Run 10 times to encounter at least one ATTACK result in practice.
	var enemy := _make_enemy()
	enemy.current_mp = 0
	var players := [_make_alive_player(), _make_alive_player()]
	for i in range(10):
		var result: Dictionary = EnemyAI.choose_action(enemy, players)
		if result.get("action") == Enums.CombatAction.ATTACK:
			var targets: Array = result.get("targets", [])
			assert_eq(targets.size(), 1,
				"ATTACK must target exactly one player")


func test_dead_players_never_appear_in_attack_targets() -> void:
	var enemy := _make_enemy()
	enemy.current_mp = 0
	var alive := _make_alive_player()
	var dead := _make_dead_player()
	for i in range(10):
		var result: Dictionary = EnemyAI.choose_action(enemy, [alive, dead])
		if result.get("action") == Enums.CombatAction.ATTACK:
			var targets: Array = result.get("targets", [])
			for j in range(targets.size()):
				var t: CombatEntity = targets[j]
				assert_false(t.is_dead, "Dead entity must never appear in ATTACK targets")


# === _select_targets ===

func test_select_targets_single_enemy_returns_one_player() -> void:
	var source := _make_enemy()
	var players := [_make_alive_player(), _make_alive_player()]
	var result: Array = EnemyAI._select_targets(Enums.TargetType.SINGLE_ENEMY, source, players)
	assert_eq(result.size(), 1,
		"SINGLE_ENEMY should return exactly one target")
	assert_true(result[0] in players,
		"SINGLE_ENEMY target must come from the alive_players list")


func test_select_targets_all_enemies_returns_every_player() -> void:
	var source := _make_enemy()
	var players := [_make_alive_player(), _make_alive_player(), _make_alive_player()]
	var result: Array = EnemyAI._select_targets(Enums.TargetType.ALL_ENEMIES, source, players)
	assert_eq(result.size(), 3,
		"ALL_ENEMIES should return all alive players")


func test_select_targets_self_returns_source() -> void:
	var source := _make_enemy()
	var result: Array = EnemyAI._select_targets(Enums.TargetType.SELF, source, [_make_alive_player()])
	assert_eq(result.size(), 1)
	assert_eq(result[0], source, "SELF target must be the source entity")


func test_select_targets_single_ally_returns_source() -> void:
	var source := _make_enemy()
	var result: Array = EnemyAI._select_targets(Enums.TargetType.SINGLE_ALLY, source, [_make_alive_player()])
	assert_eq(result.size(), 1)
	assert_eq(result[0], source, "SINGLE_ALLY target must be the source entity")
