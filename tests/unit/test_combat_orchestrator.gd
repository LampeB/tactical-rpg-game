extends GutTest
## Unit tests for CombatOrchestrator pure-logic helpers.
## Does NOT test the async state machine (that lives in test_combat_orchestrator_flow.gd).
## Covers: _is_magical_action, _letter, _get_targets_for_hover, cleanup_sprites.

const _OrchestratorScript = preload("res://scripts/systems/combat/combat_orchestrator.gd")

var _orch: Node


func before_each() -> void:
	GameManager.new_game()
	_orch = _OrchestratorScript.new()
	add_child(_orch)


func after_each() -> void:
	if is_instance_valid(_orch):
		_orch.queue_free()


# =============================================================
# _is_magical_action
# =============================================================

func test_is_magical_attack_action_is_always_false() -> void:
	var skill := SkillData.new()
	skill.magical_scaling = 99.0
	assert_false(_orch._is_magical_action(Enums.CombatAction.ATTACK, skill),
		"ATTACK action is physical regardless of skill scaling")


func test_is_magical_null_skill_returns_false() -> void:
	assert_false(_orch._is_magical_action(Enums.CombatAction.SKILL, null),
		"null skill should return false")


func test_is_magical_skill_magic_dominant_returns_true() -> void:
	var skill := SkillData.new()
	skill.magical_scaling  = 1.5
	skill.physical_scaling = 0.5
	assert_true(_orch._is_magical_action(Enums.CombatAction.SKILL, skill))


func test_is_magical_skill_physical_dominant_returns_false() -> void:
	var skill := SkillData.new()
	skill.magical_scaling  = 0.5
	skill.physical_scaling = 1.5
	assert_false(_orch._is_magical_action(Enums.CombatAction.SKILL, skill))


func test_is_magical_skill_heal_amount_returns_true() -> void:
	var skill := SkillData.new()
	skill.physical_scaling = 2.0
	skill.heal_amount       = 30
	assert_true(_orch._is_magical_action(Enums.CombatAction.SKILL, skill),
		"Skill with heal_amount > 0 is magical even if physical_scaling is higher")


func test_is_magical_skill_heal_percent_returns_true() -> void:
	var skill := SkillData.new()
	skill.physical_scaling = 1.0
	skill.heal_percent      = 0.3
	assert_true(_orch._is_magical_action(Enums.CombatAction.SKILL, skill))


func test_is_magical_item_with_healing_skill_returns_true() -> void:
	var skill := SkillData.new()
	skill.heal_amount = 50
	assert_true(_orch._is_magical_action(Enums.CombatAction.ITEM, skill))


func test_is_magical_equal_scaling_with_no_heal_returns_false() -> void:
	# equal scaling → magic NOT dominant (requires strict >)
	var skill := SkillData.new()
	skill.magical_scaling  = 1.0
	skill.physical_scaling = 1.0
	assert_false(_orch._is_magical_action(Enums.CombatAction.SKILL, skill))


func test_is_magical_defend_action_is_always_false() -> void:
	# EnemyAI can choose DEFEND; it should never be treated as magical
	var skill := SkillData.new()
	skill.magical_scaling = 99.0
	assert_false(_orch._is_magical_action(Enums.CombatAction.DEFEND, skill),
		"DEFEND action is physical regardless of skill scaling")


func test_is_magical_item_null_skill_returns_false() -> void:
	assert_false(_orch._is_magical_action(Enums.CombatAction.ITEM, null),
		"ITEM action with null skill should return false")


# =============================================================
# _is_melee
# =============================================================

func _is_melee(enemy_id: String, skill_id: String = "") -> bool:
	var enemy: EnemyData = load("res://data/enemies/%s.tres" % enemy_id)
	var skill: SkillData = null
	if not skill_id.is_empty():
		skill = load("res://data/skills/%s.tres" % skill_id)
	var action: int = Enums.CombatAction.SKILL if skill else Enums.CombatAction.ATTACK
	return _orch._is_melee(CombatEntity.from_enemy(enemy), action, skill)


func test_only_blows_that_need_contact_are_melee() -> void:
	assert_true(_is_melee("goblin"))
	assert_true(_is_melee("orc", "power_strike"))
	assert_false(_is_melee("dark_mage"), "a mage strikes from its place")
	assert_false(_is_melee("wraith", "soul_rend"), "it has a projectile")
	assert_false(_is_melee("dark_mage", "ice_shard"))
	assert_false(_is_melee("forest_elemental", "heal_minor"))
	var dual := SkillData.new()
	dual.target_type = Enums.TargetType.SINGLE_ENEMY
	dual.set_meta("multi_strike_count", 2)
	assert_true(_orch._is_melee(CombatEntity.new(), Enums.CombatAction.SKILL, dual))


# =============================================================
# _letter
# =============================================================

func test_letter_index_0_is_A() -> void:
	assert_eq(_orch._letter(0), "A")


func test_letter_index_1_is_B() -> void:
	assert_eq(_orch._letter(1), "B")


func test_letter_index_25_is_Z() -> void:
	assert_eq(_orch._letter(25), "Z")


func test_letter_returns_single_character() -> void:
	for i in range(5):
		assert_eq(_orch._letter(i).length(), 1,
			"_letter(%d) should return a single character" % i)


# =============================================================
# _get_targets_for_hover  (requires a live CombatManager)
# =============================================================

func _setup_1v1_combat() -> Array:
	## Returns [player_entity, enemy_entity] with _orch._combat_manager running
	## and advance_turn() called so current_entity is set.
	var char_data: CharacterData = GameManager.party.roster["warrior"]
	var inv: GridInventory       = GameManager.party.grid_inventories["warrior"]
	var player_ent: CombatEntity = CombatEntity.from_character(char_data, inv, {})

	var slime: EnemyData         = load("res://data/enemies/slime.tres")
	var enemy_ent: CombatEntity  = CombatEntity.from_enemy(slime)

	var encounter := EncounterData.new()
	encounter.id           = "unit_test"
	encounter.display_name = "Unit Test Battle"
	encounter.enemies      = [slime]

	_orch._combat_manager = CombatManager.new()
	# Signals not connected — turn_ready fires into the void, which is intentional.
	# advance_turn() sets current_entity so SELF target tests are meaningful.
	_orch._combat_manager.start_combat(encounter, [player_ent], [enemy_ent])
	_orch._combat_manager.advance_turn()
	return [player_ent, enemy_ent]


func test_single_enemy_hover_returns_enemy() -> void:
	var ents: Array          = _setup_1v1_combat()
	var enemy_ent: CombatEntity = ents[1]
	_orch._pending_target_type  = Enums.TargetType.SINGLE_ENEMY

	var targets: Array = _orch._get_targets_for_hover(enemy_ent)
	assert_eq(targets.size(), 1)
	assert_eq(targets[0], enemy_ent)


func test_single_enemy_hover_rejects_player() -> void:
	var ents: Array            = _setup_1v1_combat()
	var player_ent: CombatEntity = ents[0]
	_orch._pending_target_type   = Enums.TargetType.SINGLE_ENEMY

	var targets: Array = _orch._get_targets_for_hover(player_ent)
	assert_eq(targets.size(), 0)


func test_single_ally_hover_returns_player() -> void:
	var ents: Array            = _setup_1v1_combat()
	var player_ent: CombatEntity = ents[0]
	_orch._pending_target_type   = Enums.TargetType.SINGLE_ALLY

	var targets: Array = _orch._get_targets_for_hover(player_ent)
	assert_eq(targets.size(), 1)
	assert_eq(targets[0], player_ent)


func test_single_ally_hover_rejects_enemy() -> void:
	var ents: Array          = _setup_1v1_combat()
	var enemy_ent: CombatEntity = ents[1]
	_orch._pending_target_type  = Enums.TargetType.SINGLE_ALLY

	var targets: Array = _orch._get_targets_for_hover(enemy_ent)
	assert_eq(targets.size(), 0)


func test_self_target_returns_current_entity() -> void:
	var ents: Array = _setup_1v1_combat()
	_orch._pending_target_type = Enums.TargetType.SELF

	var current: CombatEntity = _orch._combat_manager.current_entity
	var targets: Array        = _orch._get_targets_for_hover(ents[0])
	assert_eq(targets.size(), 1)
	assert_eq(targets[0], current)


func test_all_enemies_returns_all_alive_enemies() -> void:
	var ents: Array          = _setup_1v1_combat()
	var enemy_ent: CombatEntity = ents[1]
	_orch._pending_target_type  = Enums.TargetType.ALL_ENEMIES

	var targets: Array = _orch._get_targets_for_hover(enemy_ent)
	assert_gte(targets.size(), 1)
	for i in range(targets.size()):
		assert_false(targets[i].is_dead, "ALL_ENEMIES should only include alive entities")


func test_all_allies_returns_all_alive_players() -> void:
	var ents: Array            = _setup_1v1_combat()
	var player_ent: CombatEntity = ents[0]
	_orch._pending_target_type   = Enums.TargetType.ALL_ALLIES

	var targets: Array = _orch._get_targets_for_hover(player_ent)
	assert_gte(targets.size(), 1)
	for i in range(targets.size()):
		assert_true(targets[i].is_player, "ALL_ALLIES should only include players")


func test_dead_entity_always_returns_empty() -> void:
	var ents: Array          = _setup_1v1_combat()
	var enemy_ent: CombatEntity = ents[1]
	enemy_ent.is_dead           = true
	_orch._pending_target_type  = Enums.TargetType.SINGLE_ENEMY

	var targets: Array = _orch._get_targets_for_hover(enemy_ent)
	assert_eq(targets.size(), 0, "Dead entity should never be a valid target")


func test_all_enemies_excludes_dead() -> void:
	var ents: Array          = _setup_1v1_combat()
	var enemy_ent: CombatEntity = ents[1]
	enemy_ent.is_dead           = true
	_orch._pending_target_type  = Enums.TargetType.ALL_ENEMIES

	var targets: Array = _orch._get_targets_for_hover(enemy_ent)
	assert_eq(targets.size(), 0,
		"ALL_ENEMIES hovered on a dead entity should return empty (dead entity guard fires first)")


# =============================================================
# cleanup_sprites
# =============================================================

func test_cleanup_sprites_clears_entity_sprites_dict() -> void:
	var world := Node3D.new()
	add_child(world)
	_orch.battle_world = world

	var fake_sprite := Node3D.new()
	world.add_child(fake_sprite)
	var dummy_enemy: EnemyData    = load("res://data/enemies/slime.tres")
	var dummy_entity: CombatEntity = CombatEntity.from_enemy(dummy_enemy)
	_orch._entity_sprites[dummy_entity] = fake_sprite

	_orch.cleanup_sprites()

	assert_eq(_orch._entity_sprites.size(), 0,
		"_entity_sprites should be empty after cleanup")
	world.queue_free()


func test_cleanup_sprites_clears_entity_slots_dict() -> void:
	_orch._entity_slots["orphan_key"] = 3
	_orch.cleanup_sprites()
	assert_eq(_orch._entity_slots.size(), 0,
		"_entity_slots should be empty after cleanup")


func test_cleanup_sprites_queues_free_on_sprite_nodes() -> void:
	var world := Node3D.new()
	add_child(world)
	_orch.battle_world = world

	var fake_sprite := Node3D.new()
	world.add_child(fake_sprite)
	var dummy_entity: CombatEntity = CombatEntity.from_enemy(load("res://data/enemies/slime.tres"))
	_orch._entity_sprites[dummy_entity] = fake_sprite

	_orch.cleanup_sprites()

	# Node should be freed (is_queued_for_deletion or already invalid)
	assert_true(
		not is_instance_valid(fake_sprite) or fake_sprite.is_queued_for_deletion(),
		"Sprite node should be queued for deletion after cleanup"
	)
	world.queue_free()


func test_cleanup_sprites_tolerates_already_freed_sprite() -> void:
	var world := Node3D.new()
	add_child(world)
	_orch.battle_world = world

	var fake_sprite := Node3D.new()
	world.add_child(fake_sprite)
	var dummy_entity: CombatEntity = CombatEntity.from_enemy(load("res://data/enemies/slime.tres"))
	_orch._entity_sprites[dummy_entity] = fake_sprite

	# Free the sprite first — cleanup should not crash
	fake_sprite.free()
	_orch.cleanup_sprites()

	assert_eq(_orch._entity_sprites.size(), 0)
	world.queue_free()


# --- Ready stances and menu return (dynamic camera) ---

const _Stance = preload("res://scenes/battle/ui/battle_sprite.gd").Stance


func test_stance_for_category_skill_is_spell() -> void:
	assert_eq(_orch._stance_for_category(Enums.CombatAction.SKILL), _Stance.SPELL)


func test_stance_for_category_defend_is_guard() -> void:
	assert_eq(_orch._stance_for_category(Enums.CombatAction.DEFEND), _Stance.GUARD)


func test_stance_for_category_flee_is_neutral() -> void:
	assert_eq(_orch._stance_for_category(Enums.CombatAction.FLEE), _Stance.NEUTRAL)


func test_stance_for_weapon_by_category() -> void:
	var bow := ItemData.new()
	bow.category = Enums.EquipmentCategory.BOW
	var staff := ItemData.new()
	staff.category = Enums.EquipmentCategory.STAFF
	assert_eq(_orch._stance_for_weapon(bow), _Stance.BOW)
	assert_eq(_orch._stance_for_weapon(staff), _Stance.SPELL)
	assert_eq(_orch._stance_for_weapon(null), _Stance.MELEE, "No weapon: fists, melee stance")


func test_stance_for_skill_physical_keeps_weapon_stance() -> void:
	var skill := SkillData.new()
	skill.physical_scaling = 1.5
	skill.magical_scaling = 0.0
	assert_eq(_orch._stance_for_skill(skill), _Stance.MELEE)


func test_stance_for_skill_magical_is_spell() -> void:
	var skill := SkillData.new()
	skill.physical_scaling = 0.0
	skill.magical_scaling = 1.5
	assert_eq(_orch._stance_for_skill(skill), _Stance.SPELL)


func test_back_during_target_select_returns_to_menu() -> void:
	_orch._state = _orch.BattleState.TARGET_SELECT
	_orch._pending_action_type = Enums.CombatAction.ATTACK
	watch_signals(_orch)
	_orch._on_menu_returned_to_root()
	assert_eq(_orch._state, _orch.BattleState.PLAYER_ACTION, "Back leaves target selection")
	assert_eq(_orch._pending_action_type, -1, "Pending action cleared")
	assert_signal_emitted(_orch, "action_menu_returned")
