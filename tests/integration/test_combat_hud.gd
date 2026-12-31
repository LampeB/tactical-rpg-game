extends GutTest
## The fight as the player drives it: menu, aim, plates and end screens (CombatHud).

const _Orchestrator := preload("res://scripts/systems/combat/combat_orchestrator.gd")
const _ATTACK := 0
const _SPELLS := 1
const _ITEMS := 2
const _FLEE := 4


class _GlowSpy extends Node3D:
	var glows: bool = false

	func set_outline(active: bool) -> void:
		glows = active

	func set_highlight(_active: bool) -> void:
		pass

	func set_stance(_stance: int) -> void:
		pass


var _hud: CombatHud
var _orch: Node
var _hero: CombatEntity
var _enemies: Array


func before_each() -> void:
	GameManager.new_game()
	_hud = CombatHud.new()
	add_child(_hud)
	_orch = _Orchestrator.new()
	add_child(_orch)
	_orch.hud = _hud
	var encounter := EncounterData.new()
	encounter.id = "hud_test"
	encounter.display_name = "Two slimes"
	var slime: EnemyData = load("res://data/enemies/slime.tres")
	encounter.enemies.assign([slime, slime, slime])
	_orch.start(encounter, GameManager.party.grid_inventories, 0.0)
	while TutorialManager.is_showing():
		TutorialManager._dismiss()
	_enemies = _orch._combat_manager.enemy_entities
	_give_turn_to_hero()


func after_each() -> void:
	_orch.free()
	_hud.free()
	DesignTokens.set_act(1)


## Whoever is the fastest, the tests need a hero to play.
func _give_turn_to_hero() -> void:
	_hero = _orch._combat_manager.player_entities[0]
	_orch._combat_manager.current_entity = _hero
	_orch._on_turn_ready(_hero)


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)


func _move_mouse(travel: float = 3.0) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(travel, 0)
	get_viewport().push_input(event)


func _row_names(menu: CommandMenu) -> Array:
	return menu._choices.map(func(choice: CommandMenu.Choice) -> String: return choice.name)


func _highlight_of(entity: CombatEntity) -> FighterPlate.HighlightType:
	return _orch._entity_bars[entity]._highlight


# =============================================================
# Menu
# =============================================================

func test_the_menu_opens_on_the_hero_who_plays() -> void:
	assert_true(_hud.menu.visible)
	assert_eq(_hud.menu._name.text, _hero.entity_name)
	assert_eq(_hud.menu._rows.size(), 5)
	assert_true(_orch._entity_bars[_hero]._is_active)


func test_arrows_and_enter_open_the_aim() -> void:
	_press("ui_accept")
	assert_eq(_orch._state, _orch.BattleState.TARGET_SELECT, "one weapon: straight to the target")
	_press("escape")
	assert_eq(_orch._state, _orch.BattleState.PLAYER_ACTION)
	assert_eq(_hud.menu._rows.size(), 5, "Esc comes back to the first list")
	assert_eq(_hud.menu._rows[_ATTACK]._line.position.x, 0.0, "the fight menu keeps its own lean")


func test_two_weapons_are_a_list() -> void:
	var dagger: ItemData = load("res://data/items/weapons/dagger_common.tres")
	var bag: GridInventory = _hero.grid_inventory
	for cell in bag.grid_template.get_active_cells():
		if _hero.get_equipped_weapons().size() < 2:
			bag.place_item(dagger, cell, 0)
	assert_eq(_hero.get_equipped_weapons().size(), 2)
	watch_signals(_hud.menu)
	_press("ui_accept")
	assert_eq(_hud.menu._choices.size(), 2)
	_press("ui_down")
	_press("ui_accept")
	assert_signal_emitted_with_parameters(_hud.menu, "weapon_attack_chosen", [_hero.get_equipped_weapons()[1]])


func test_esc_leaves_a_list() -> void:
	_hero.recipe_skills.assign([load("res://data/skills/chain_lightning.tres")])
	_hud.menu._activate(_SPELLS)
	watch_signals(_hud.menu)
	_press("escape")
	assert_eq(_hud.menu._rows.size(), 5)
	assert_signal_emitted(_hud.menu, "returned_to_root")


func test_the_mouse_does_the_same() -> void:
	_orch._on_entity_bar_mouse_entered(_enemies[1])
	_hud.menu._rows[_ATTACK].pointed.emit()
	assert_eq(_orch._state, _orch.BattleState.TARGET_SELECT)
	_hud.turn_strip._tiles[0].mouse_entered.emit()
	assert_eq(_orch._aimed, _hud.turn_strip._tiles[0].entity)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_orch._entity_bars[_enemies[2]].gui_input.emit(click)
	assert_ne(_orch._state, _orch.BattleState.TARGET_SELECT)


func test_a_spell_without_mana_says_so_and_stays_shut() -> void:
	var spell: SkillData = load("res://data/skills/chain_lightning.tres")
	_hero.recipe_skills.assign([spell])
	_hero.current_mp = 0
	_hud.menu._activate(_SPELLS)
	var last: int = _hud.menu._choices.size() - 1
	_hud.menu._select(last)
	assert_string_contains(_hud.menu._detail.text, "Not enough mana")
	_hud.menu._activate(last)
	assert_eq(_orch._state, _orch.BattleState.PLAYER_ACTION)


func test_a_resting_spell_says_when_it_is_ready() -> void:
	var spell: SkillData = load("res://data/skills/chain_lightning.tres")
	_hero.recipe_skills.assign([spell])
	_hero.current_mp = _hero.max_mp
	_hero.cooldowns[spell.id] = 2
	_hud.menu._activate(_SPELLS)
	assert_string_contains(_hud.menu._choices[-1].about, "Ready in 2 turns")


func test_an_action_with_nothing_behind_it_does_not_open() -> void:
	_hud.menu._activate(_ITEMS)
	assert_eq(_hud.menu._rows.size(), 5)


func test_the_same_potion_is_one_line() -> void:
	var potion: ItemData = load("res://data/items/consumables/potion_common.tres")
	var bag: GridInventory = _hero.grid_inventory
	var placed: int = 0
	for y in range(20):
		for x in range(20):
			if placed < 2 and bag.place_item(potion, Vector2i(x, y), 0):
				placed += 1
	assert_eq(placed, 2)
	_hud.menu.show_for_entity(_hero, true)
	_hud.menu._activate(_ITEMS)
	assert_eq(_row_names(_hud.menu), [potion.display_name])
	assert_eq(_hud.menu._choices[0].note, "30 HP  x2")
	_hud.menu._activate(0)
	assert_eq(_orch._pending_item, potion)
	assert_eq(_hud.menu._name.text, potion.display_name)


func test_flee_asks_first() -> void:
	watch_signals(_hud.menu)
	_hud.menu._activate(_FLEE)
	assert_signal_not_emitted(_hud.menu, "action_chosen")
	assert_eq(_hud.menu._detail.text, CommandMenu._FLEE_ASK)
	_hud.menu._activate(_FLEE)
	assert_signal_not_emitted(_hud.menu, "action_chosen", "a double click has not read the question")
	_hud.menu._flee_asked_at -= CommandMenu._READING_MSEC
	_hud.menu._activate(_FLEE)
	assert_signal_emitted(_hud.menu, "action_chosen")


func test_flee_forgets_when_another_action_is_looked_at() -> void:
	_hud.menu._activate(_FLEE)
	_press("ui_up")
	assert_eq(_hud.menu._flee_asked_at, -1)
	assert_eq(_hud.menu._detail.text, "")


func test_no_fleeing_from_a_boss() -> void:
	watch_signals(_hud.menu)
	_hud.menu.show_for_entity(_hero, false)
	_hud.menu._activate(_FLEE)
	assert_eq(_hud.menu._flee_asked_at, -1)


# =============================================================
# Aim
# =============================================================

func test_the_arrows_go_round_the_enemies() -> void:
	_hud.menu._activate(_ATTACK)
	assert_null(_orch._aimed)
	_press("ui_right")
	assert_eq(_orch._aimed, _enemies[0])
	assert_eq(_highlight_of(_enemies[0]), FighterPlate.HighlightType.PRIMARY)
	_press("ui_right")
	assert_eq(_orch._aimed, _enemies[1])
	assert_eq(_highlight_of(_enemies[0]), FighterPlate.HighlightType.NONE)
	_press("ui_right")
	_press("ui_right")
	assert_eq(_orch._aimed, _enemies[0])
	_press("ui_left")
	assert_eq(_orch._aimed, _enemies[2])


func test_the_dead_are_not_aimed_at() -> void:
	_enemies[0].is_dead = true
	_hud.menu._activate(_ATTACK)
	_press("ui_right")
	assert_eq(_orch._aimed, _enemies[1])


func test_enter_strikes_only_what_is_aimed() -> void:
	_hud.menu._activate(_ATTACK)
	_press("ui_accept")
	assert_eq(_orch._state, _orch.BattleState.TARGET_SELECT, "the first Enter aims")
	_press("ui_accept")
	assert_ne(_orch._state, _orch.BattleState.TARGET_SELECT)
	assert_null(_orch._aimed)
	assert_false(_hud.menu.visible and _hud.menu._page == CommandMenu.Page.AIM)


func test_the_cursor_takes_over_from_the_arrows() -> void:
	_hud.menu._activate(_ATTACK)
	_press("ui_right")
	_move_mouse()
	_orch._on_entity_bar_mouse_entered(_enemies[1])
	assert_eq(_orch._aimed, _enemies[1])
	assert_eq(_highlight_of(_enemies[0]), FighterPlate.HighlightType.NONE)


func test_leaving_another_fighter_keeps_the_aim() -> void:
	_hud.menu._activate(_ATTACK)
	_orch._on_entity_bar_mouse_entered(_enemies[0])
	_press("ui_right")
	_orch._on_entity_bar_mouse_exited(_enemies[0])
	_move_mouse()
	assert_eq(_orch._aimed, _enemies[1])
	assert_eq(_highlight_of(_enemies[1]), FighterPlate.HighlightType.PRIMARY)


func test_a_model_sliding_under_a_still_cursor_does_not_take_the_aim() -> void:
	_hud.menu._activate(_ATTACK)
	_press("ui_right")
	_orch._on_entity_bar_mouse_entered(_hero)
	assert_eq(_orch._aimed, _enemies[0])
	_move_mouse()
	assert_eq(_orch._aimed, _hero, "the mouse takes over where it is")


func test_the_name_of_a_target_reads_on_the_brush_of_each_act() -> void:
	var plate: FighterPlate = _orch._entity_bars[_enemies[0]]
	DesignTokens.set_act(4)
	plate.set_highlight(FighterPlate.HighlightType.PRIMARY)
	assert_eq(plate._brush.color, DesignTokens.act_brush)
	assert_eq(plate._title.get_theme_color("font_color"), DesignTokens.INK)
	assert_eq(plate._title.get_theme_color("font_outline_color"), DesignTokens.act_brush)
	plate.set_highlight(FighterPlate.HighlightType.NONE)
	assert_eq(plate._title.get_theme_color("font_color"), DesignTokens.BONE)


func test_what_was_lit_before_the_aim_goes_out() -> void:
	_orch._on_entity_bar_mouse_entered(_enemies[1])
	_hud.menu._activate(_ATTACK)
	_press("ui_right")
	for tile in _hud.turn_strip._tiles:
		assert_eq(tile.rim.a > 0.0, tile.entity == _enemies[0])


func test_the_aim_stays_when_the_model_slides_from_under_the_cursor() -> void:
	_hud.menu._activate(_ATTACK)
	_orch._on_entity_bar_mouse_entered(_enemies[0])
	_orch._on_entity_bar_mouse_exited(_enemies[0])
	assert_eq(_orch._aimed, _enemies[0])
	assert_eq(_highlight_of(_enemies[0]), FighterPlate.HighlightType.PRIMARY)
	_orch._on_entity_bar_mouse_entered(_enemies[1])
	_move_mouse()
	assert_eq(_orch._aimed, _enemies[0], "another one slid under a cursor that hardly moved")


func test_the_aim_follows_a_mouse_that_really_moves() -> void:
	_hud.menu._activate(_ATTACK)
	_orch._on_entity_bar_mouse_entered(_enemies[0])
	_orch._on_entity_bar_mouse_exited(_enemies[0])
	_orch._on_entity_bar_mouse_entered(_enemies[1])
	_move_mouse(_orch.AIM_SLACK)
	assert_eq(_orch._aimed, _enemies[1])


func test_a_click_strikes_the_aimed_one() -> void:
	_hud.menu._activate(_ATTACK)
	_orch._on_entity_bar_mouse_entered(_enemies[0])
	_orch._on_entity_bar_mouse_exited(_enemies[0])
	_enemies[0].current_hp = 1
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	await _orch._unhandled_input(click)
	assert_ne(_orch._state, _orch.BattleState.TARGET_SELECT)
	assert_true(_enemies[0].is_dead)


func test_the_models_glow_only_as_valid_targets() -> void:
	var model := _GlowSpy.new()
	add_child_autofree(model)
	_orch._entity_sprites[_hero] = model
	_orch._entity_sprites[_enemies[0]] = model
	_orch._on_entity_bar_mouse_entered(_hero)
	assert_false(model.glows, "no target is being chosen")
	_hud.menu._activate(_ATTACK)
	_orch._on_entity_bar_mouse_entered(_hero)
	assert_false(model.glows, "a hero is not a target for an attack")
	_orch._on_entity_bar_mouse_entered(_enemies[0])
	assert_true(model.glows)
	_press("escape")
	assert_false(model.glows)
	_orch._entity_sprites.clear()


func test_enter_on_a_wrong_target_aims_at_a_right_one() -> void:
	_hud.menu._activate(_ATTACK)
	_orch._on_entity_bar_mouse_entered(_hero)
	assert_eq(_highlight_of(_hero), FighterPlate.HighlightType.INVALID)
	_press("ui_accept")
	assert_eq(_orch._aimed, _enemies[0])


func test_what_each_action_can_be_aimed_at() -> void:
	var party: Array = _orch._combat_manager.player_entities
	party[1].is_dead = true
	_orch._pending_target_type = Enums.TargetType.SINGLE_ALLY
	assert_eq(_orch._list_aimable(), party, "a heal raises the fallen")
	_orch._pending_target_type = Enums.TargetType.SELF
	assert_eq(_orch._list_aimable(), [_hero])
	_orch._pending_target_type = Enums.TargetType.ALL_ENEMIES
	assert_eq(_orch._list_aimable(), [_enemies[0]], "one press reaches them all")


func test_leaving_the_aim_puts_the_light_out() -> void:
	_hud.menu._activate(_ATTACK)
	_press("ui_right")
	_press("escape")
	assert_null(_orch._aimed)
	assert_eq(_highlight_of(_enemies[0]), FighterPlate.HighlightType.NONE)


# =============================================================
# Where the menu stands
# =============================================================

func test_the_dead_do_not_stand_before_the_camera() -> void:
	var world := Node3D.new()
	add_child_autofree(world)
	for i in range(2):
		var model := Node3D.new()
		world.add_child(model)
		model.position = Vector3(i, 0, 0)
		_orch._entity_sprites[_enemies[i]] = model
	_enemies[0].is_dead = true
	assert_eq(_orch.get_other_positions(_hero), [Vector3(1, 0, 0)] as Array[Vector3])
	_orch._entity_sprites.clear()


func test_the_menu_stands_on_the_left_of_the_hero() -> void:
	var menu: CommandMenu = _hud.menu
	menu.show_for_entity(_hero, true)
	var hero_x: float = menu.size.x * menu.hero_at.x
	for row in menu._rows:
		assert_between(row.get_global_rect().end.x, hero_x - 400.0, hero_x - 100.0)
	menu._activate(_SPELLS)
	assert_between(menu._rows[0].get_global_rect().end.x, hero_x - 400.0, hero_x - 100.0)
	assert_lt(menu._detail.global_position.x + CommandMenu._DETAIL_WIDTH, hero_x - 100.0)


func test_the_menu_stands_where_the_camera_shows_the_hero() -> void:
	var orch: Node = _Orchestrator.new()
	autofree(orch)
	orch.hud = CombatHud.new()
	add_child_autofree(orch.hud)
	orch._encounter_data = _orch._encounter_data
	orch.camera_config = BattleCameraConfig.new()
	orch.camera_config.menu_hero_at = Vector2(0.7, 0.4)
	orch._connect_hud()
	assert_eq(orch.hud.menu.hero_at, Vector2(0.7, 0.4))


func test_what_is_aimed_goes_to_the_corner_and_the_menu_comes_back() -> void:
	var menu: CommandMenu = _hud.menu
	var beside: Vector2 = menu._sheet.position
	menu._activate(_ATTACK)
	assert_eq(menu._sheet.position.x, CommandMenu._CORNER.x)
	assert_gt(menu._sheet.position.y, menu.size.y * 0.8)
	assert_false(menu._shade.visible, "the battlefield is not in the dark")
	_press("escape")
	assert_eq(menu._sheet.position, beside)
	assert_true(menu._shade.visible)


# =============================================================
# Plates, turns, words
# =============================================================

func test_a_plate_shows_health_blocks_and_ailments() -> void:
	var plate: FighterPlate = _orch._entity_bars[_hero]
	_hero.current_hp = 7
	_hero.physical_armor = 12
	var burn := StatusEffect.new()
	burn.effect_type = Enums.StatusEffectType.BURN
	burn.duration_turns = 3
	_hero.active_gem_status_effects.append(burn)
	plate.refresh()
	assert_eq(plate._hp_text.text, "7")
	assert_eq(plate._hp.color, DesignTokens.FLAME, "low health")
	assert_eq((plate._blocks.get_child(0) as Label).text, "Armor 12")
	assert_eq((plate._marks.get_child(0) as Label).text, "Burn 3")


func test_every_fighter_has_a_plate() -> void:
	assert_eq(_hud.enemy_list.get_child_count(), 3)
	assert_eq(_hud.party_list.get_child_count(), GameManager.party.squad.size())


func test_the_turn_strip_lights_every_turn_of_a_fighter() -> void:
	_hud.turn_strip.highlight_entity(_hero, true)
	var lit: Array = _hud.turn_strip._tiles.filter(
		func(tile: FighterTile) -> bool: return tile.rim.a > 0.0)
	assert_gt(lit.size(), 0)
	for i in range(lit.size()):
		assert_eq((lit[i] as FighterTile).entity, _hero)


func test_the_menu_makes_room_for_an_enemy() -> void:
	_orch._on_turn_ready(_enemies[0])
	assert_false(_hud.menu.visible)
	assert_not_null(_hud._deed)
	_give_turn_to_hero()
	assert_null(_hud._deed)


func test_the_menu_closes_with_the_fight() -> void:
	_orch._on_combat_finished(true)
	assert_false(_hud.menu.visible)


func test_victory_waits_for_the_last_number() -> void:
	var word_before: Control = _hud._word
	_orch._on_combat_finished(true)
	await wait_seconds(_orch.LAST_BLOW_TIME - 0.3)
	assert_eq(_hud._word, word_before)
	await wait_seconds(0.8)
	assert_ne(_hud._word, word_before)


func test_the_log_hides_the_notes_for_the_file() -> void:
	_hud.fight_log.add_message("[TURN] slime (t=3)")
	assert_false(_hud.fight_log.get_parsed_text().contains("[TURN]"))
	_hud.fight_log.add_message("Kael hits")
	assert_string_contains(_hud.fight_log.get_parsed_text(), "Kael hits")


func test_l_opens_the_log() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_L
	key.pressed = true
	get_viewport().push_input(key)
	assert_true(_hud.fight_log.visible)


func test_the_defeat_offers_a_save_only_when_there_is_one() -> void:
	for can_load: bool in [true, false]:
		var screen := DefeatScreen.new(can_load)
		add_child(screen)
		assert_eq(screen._list.answers[0].text == DefeatScreen._LOAD, can_load)
		assert_eq(screen._list.answers.size(), 3 if can_load else 2)
		_press("ui_up")
		assert_eq(screen._list.selected, screen._list.answers.size() - 1)
		screen.free()


func test_the_mana_gauge_opens_without_a_loss() -> void:
	_hero.current_mp = 1
	var plate := FighterPlate.new()
	add_child_autofree(plate)
	plate.setup(_hero, null)
	assert_eq(plate._mp._ghost, plate._mp._share)


func test_the_battle_scene_shows_the_defeat() -> void:
	var battle: Control = load("res://scenes/battle/battle.tscn").instantiate()
	add_child_autofree(battle)
	battle._hud = CombatHud.new()
	battle.add_child(battle._hud)
	battle._on_combat_finished({"victory": false})
	assert_false(battle._hud.visible)
	assert_eq(battle.get_children().filter(func(node: Node) -> bool: return node is DefeatScreen).size(), 1)
