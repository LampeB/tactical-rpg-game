extends GutTest
## Integration tests for dungeon_world special-room INSTANCE flows — the
## scene/autoload boundary layer where 2026-07-02 play-testing found crashes
## that static-helper unit tests cannot catch (GameManager property shapes,
## panel dispatch wiring, RoomData lookups).
##
## Instantiates the real dungeon_world.tscn, which loads test_all_rooms via
## its debug_dungeon_id. Flows that push scenes (vault/cache loot confirm,
## combat start) are avoided — they would swap the test runner's scene.

const DungeonWorldScene = preload("res://scenes/dungeon_world/dungeon_world.tscn")

var _dw: Node3D


func before_each() -> void:
	GameManager.new_game()
	_dw = DungeonWorldScene.instantiate()
	add_child_autofree(_dw)
	await get_tree().process_frame


## In the backpacks and on the ground: the stash is closed in a dungeon.
func _count_items(item_id: String) -> int:
	return GameManager.party.list_reachable().filter(
		func(item: ItemData) -> bool: return item.id == item_id).size()


func _count_carried(type: Enums.ItemType) -> int:
	return GameManager.party.list_carried().filter(
		func(item: ItemData) -> bool: return item.item_type == type).size()


func test_light_effects_are_on_and_the_edge_light_follows_the_camera() -> void:
	assert_true(_dw._environment.ssao_enabled)
	assert_true(_dw._environment.glow_enabled)
	var light := _dw.get_node("BodyRimLight") as DirectionalLight3D
	# an earlier test may have left its own camera as the current one
	_dw._camera.make_current()
	light._process(0.0)
	var before: Basis = light.global_basis
	_dw._camera.global_rotation.y += PI / 2.0
	light._process(0.0)
	assert_false(light.global_basis.is_equal_approx(before), "it turns with the view")


# =============================================================
# Deviled Bargain (ITEM_DEAL) — real purchase flows
# =============================================================

func test_gold_deal_deducts_gold_and_gives_the_item() -> void:
	GameManager.gold = 200
	var potions_before: int = _count_items("potion_rare")
	_dw._open_item_deal_panel(_dw._find_room("item_deal"))
	_dw._do_deal_buy({"index": 0, "char_idx": 0})
	assert_eq(GameManager.gold, 50, "150 gold deal cost must be deducted")
	assert_eq(_count_items("potion_rare"), potions_before + 1)


func test_gold_deal_refused_when_gold_insufficient() -> void:
	GameManager.gold = 50
	var potions_before: int = _count_items("potion_rare")
	_dw._open_item_deal_panel(_dw._find_room("item_deal"))
	_dw._do_deal_buy({"index": 0, "char_idx": 0})
	assert_eq(GameManager.gold, 50, "gold must not change on refused deal")
	assert_eq(_count_items("potion_rare"), potions_before)


func test_item_type_deal_takes_the_cheapest_carried_item() -> void:
	var stash: Array = GameManager.party.stash.duplicate()
	var hero: String = GameManager.party.squad[1]
	for id in GameManager.party.squad:
		var bag: GridInventory = GameManager.party.grid_inventories[id]
		for placed in bag.get_all_placed_items().duplicate():
			bag.remove_item(placed)
	var potion: ItemData = ItemDatabase.get_item("potion_common")
	assert_eq(GameManager.party.receive(ItemDatabase.get_item("potion_rare")),
		"in %s's backpack" % GameManager.party.roster[GameManager.party.squad[0]].display_name)
	GameManager.party.receive(potion, hero)
	_dw._open_item_deal_panel(_dw._find_room("item_deal"))
	assert_string_contains(_dw._deal_cost_label(_dw._active_deals[1]),
		"%s, from %s" % [potion.display_name, GameManager.party.roster[hero].display_name])
	_dw._do_deal_buy({"index": 1, "char_idx": 0})
	assert_eq(_count_carried(Enums.ItemType.CONSUMABLE), 1, "one consumable is sacrificed")
	assert_eq(_count_items("potion_common"), 0, "the cheapest one")
	assert_eq(_count_items("axe_elite"), 1)
	assert_eq(GameManager.party.stash, stash, "the stash stays in the village")


func test_item_type_deal_ignores_the_stash_and_the_ground() -> void:
	for id in GameManager.party.squad:
		var bag: GridInventory = GameManager.party.grid_inventories[id]
		for placed in bag.get_all_placed_items().duplicate():
			bag.remove_item(placed)
	GameManager.party.stash.append(ItemDatabase.get_item("potion_common"))
	GameManager.party.add_to_store(ItemDatabase.get_item("potion_common"))
	_dw._open_item_deal_panel(_dw._find_room("item_deal"))
	_dw._do_deal_buy({"index": 1, "char_idx": 0})
	assert_eq(_count_items("axe_elite"), 0)


func test_stat_deal_reduces_chosen_member_stat_only() -> void:
	var id_0: String = GameManager.party.squad[0]
	var id_1: String = GameManager.party.squad[1]
	var cd_0: CharacterData = GameManager.party.roster[id_0]
	var cd_1: CharacterData = GameManager.party.roster[id_1]
	var hp_0_before: int = cd_0.max_hp
	var hp_1_before: int = cd_1.max_hp
	_dw._open_item_deal_panel(_dw._find_room("item_deal"))
	_dw._do_deal_buy({"index": 2, "char_idx": 1})
	assert_eq(cd_1.max_hp, hp_1_before - 5, "chosen member pays the stat cost")
	assert_eq(cd_0.max_hp, hp_0_before, "member 0 must be untouched")
	assert_eq(_count_items("axe_legendary"), 1)
	# Restore: CharacterData is currently the SHARED database resource — a
	# reduction would leak into every later test (and new game). See the
	# "new_game roster uses shared CharacterData" task.
	cd_1.max_hp = hp_1_before


# =============================================================
# REST / CURE / SHRINE
# =============================================================

func test_rest_heals_half_max_hp_from_room_data() -> void:
	var char_id: String = GameManager.party.squad[0]
	var cd: CharacterData = GameManager.party.roster[char_id]
	GameManager.party.set_current_hp(char_id, 1)
	_dw._current_room_id = "rest"
	_dw._do_rest()
	assert_eq(GameManager.party.get_current_hp(char_id), 1 + int(cd.max_hp * 0.5))
	assert_true(_dw._cleared_rooms.has("rest"), "rest is one-use per visit")
	assert_true(_dw._minimap.is_room_used("rest"))


func test_cure_lifts_curse_and_consumes_room() -> void:
	_dw._dungeon_modifiers["atk_mult"] = 0.85
	_dw._current_room_id = "cure"
	_dw._do_cure()
	assert_eq(float(_dw._dungeon_modifiers["atk_mult"]), 1.0)
	assert_true(_dw._cleared_rooms.has("cure"))
	assert_true(_dw._minimap.is_room_used("cure"))


func test_cure_without_curse_is_not_consumed() -> void:
	_dw._current_room_id = "cure"
	_dw._do_cure()
	assert_false(_dw._cleared_rooms.has("cure"),
		"a fruitless cleanse must not spend the room's one use")


func test_shrine_applies_a_modifier_and_is_consumed() -> void:
	_dw._current_room_id = "shrine"
	_dw._do_shrine()
	assert_true(_dw._cleared_rooms.has("shrine"))
	assert_true(_dw._minimap.is_room_used("shrine"))
	# One of the modifier keys must have left its neutral value.
	var changed: bool = false
	var keys: Array = _dw._dungeon_modifiers.keys()
	for i in range(keys.size()):
		var key: String = keys[i]
		var neutral: float = 1.0 if key.ends_with("_mult") else 0.0
		if not is_equal_approx(float(_dw._dungeon_modifiers[key]), neutral):
			changed = true
	assert_true(changed, "praying must apply a blessing or curse")


# =============================================================
# VAULT loot caching + combat victory marking
# =============================================================

func test_vault_loot_rolled_once_and_cached() -> void:
	var rd: RoomData = _dw._find_room("vault")
	_dw._open_vault_panel(rd)
	var first: Array = _dw._room_loot[rd.id]
	assert_gt(first.size(), 0, "vault must roll loot on first open")
	_dw._open_vault_panel(rd)
	assert_same(_dw._room_loot[rd.id], first, "re-opening must not re-roll loot")


func test_combat_defeat_does_not_clear_room() -> void:
	_dw._on_combat_ended({"victory": false}, "boss")
	assert_false(_dw._cleared_rooms.has("boss"))
	assert_false(_dw._minimap.is_room_used("boss"))


func test_teleport_party_places_leader_and_followers_behind() -> void:
	var target: Vector3 = _dw._room_world_pos("garden") + Vector3.UP
	var facing := Vector3(1, 0, 0)
	_dw._player.teleport_party(target, facing)
	assert_almost_eq(_dw._player.global_position.x, target.x, 0.01)
	assert_almost_eq(_dw._player.global_position.z, target.z, 0.01)
	var positions: Array = _dw._player.get_party_world_positions()
	for i in range(1, positions.size()):
		var p: Vector3 = positions[i]
		assert_lt(p.x, target.x, "follower %d must be BEHIND the leader (facing +x)" % i)
		assert_almost_eq(p.z, target.z, 0.01)


# =============================================================
# EVENT room dispatch (ported event system)
# =============================================================

func test_add_item_event_gives_the_items() -> void:
	var ev := DungeonEventData.new()
	ev.event_type = Enums.DungeonEventType.ADD_ITEM
	ev.add_item_id = "potion_common"
	ev.add_item_quantity = 2
	var before: int = _count_items("potion_common")
	_dw._handle_event_add_item(ev, "Test Room")
	assert_eq(_count_items("potion_common"), before + 2)


func test_trap_event_damages_squad_but_never_kills() -> void:
	var char_id: String = GameManager.party.squad[0]
	GameManager.party.set_current_hp(char_id, 5)
	_dw._apply_trap_damage(3, "Test Room")
	assert_eq(GameManager.party.get_current_hp(char_id), 2)
	_dw._apply_trap_damage(999, "Test Room")
	assert_eq(GameManager.party.get_current_hp(char_id), 1,
		"trap damage must floor at 1 HP, never kill")


func test_choice_event_executes_selected_option_actions() -> void:
	var act := DungeonAction.new()
	act.action_type = Enums.DungeonActionType.GIVE_GOLD
	act.gold_amount = 77
	var opt := DungeonChoiceOption.new()
	opt.label = "Take the gold"
	opt.actions.append(act)
	var ev := DungeonEventData.new()
	ev.event_type = Enums.DungeonEventType.CHOICE
	ev.choice_options.append(opt)

	var gold_before: int = GameManager.gold
	_dw._handle_event_choice(ev, "Test Room")
	_dw._do_choice_selected(0)
	assert_eq(GameManager.gold, gold_before + 77)
	assert_eq(_dw._pending_choice_options.size(), 0, "pending options must clear after pick")


func test_blessing_event_sets_story_flag() -> void:
	var ev := DungeonEventData.new()
	ev.event_type = Enums.DungeonEventType.BLESSING
	ev.blessing_flag = "test_blessing_flag_flows"
	_dw._dispatch_event(ev, _dw._find_room("event"))
	assert_true(GameManager.get_flag("test_blessing_flag_flows", false))


func test_quest_tracker_exists_and_hides_without_quest() -> void:
	assert_not_null(_dw._quest_tracker, "tracker must be created at _ready")
	assert_false(_dw._quest_tracker.visible,
		"tracker must stay hidden when no quest_id was passed (F6 debug runs)")


func test_quest_tracker_shows_real_quest_title_and_objectives() -> void:
	# Exercises the full refresh path against real QuestData — catches
	# property-name drift (quest.title crash found in play-testing 2026-07-03).
	var quests: Array = QuestManager.get_all_quests()
	assert_gt(quests.size(), 0, "QuestManager must have quests loaded")
	var quest: QuestData = quests[0]
	_dw._quest_tracker.setup(quest.id)
	assert_true(_dw._quest_tracker.visible)
	assert_eq(_dw._quest_tracker._title.text, quest.display_name)


func test_dungeon_theme_applied_from_dungeon_type() -> void:
	# test_all_rooms has no explicit type (default HOUSE) — ambient must match its theme.
	var theme_cfg: Dictionary = _dw.DUNGEON_THEMES.get(_dw._dungeon_data.dungeon_type, {})
	if theme_cfg.is_empty():
		pass_test("dungeon type has no theme entry — default ambience kept")
		return
	assert_eq(_dw._environment.ambient_light_color, theme_cfg["ambient"])


func test_garden_room_loads_with_footprint_and_combat_cell() -> void:
	var rd: RoomData = _dw._find_room("garden")
	assert_not_null(rd, "test_all_rooms must contain the multi-cell garden room")
	assert_eq(rd.footprint, Vector2i(2, 2))
	assert_eq(rd.combat_cells.size(), 1)
	assert_eq((rd.combat_cells[0] as DungeonCombatCellData).cell, Vector2i(1, 1))


func test_cleared_combat_cell_does_not_retrigger() -> void:
	var rd: RoomData = _dw._find_room("garden")
	var key: String = _dw.combat_cell_key("garden", Vector2i(1, 1))
	_dw._cleared_rooms[key] = true
	_dw._check_combat_cell(rd, Vector2i(1, 1))
	assert_null(_dw._combat_bridge, "cleared cells must not restart combat")


func test_all_combat_cells_cleared_gates_minimap_greying() -> void:
	var rd: RoomData = _dw._find_room("garden")
	assert_false(_dw._all_combat_cells_cleared(rd))
	_dw._begin_combat_view("garden")
	_dw._on_combat_ended({"victory": true,
		"encounter_data": load("res://data/encounters/encounter_bats.tres")}, _dw.combat_cell_key("garden", Vector2i(1, 1)))
	assert_true(_dw._all_combat_cells_cleared(rd))
	assert_true(_dw._minimap.is_room_used("garden"),
		"room greys once its last combat cell is cleared")
	assert_false(_dw._shown_before_combat.is_empty(), "the walls stay cut until the loot screen shows")
	await _close_loot_screen()
	assert_true(_dw._shown_before_combat.is_empty())


## A victory opens the loot screen: left open, it would take the keys of the next tests.
func _close_loot_screen() -> void:
	GameManager.set_flag("tutorial_first_loot", true)
	while TutorialManager.is_showing():  # it holds the change of screen
		TutorialManager._dismiss()
	get_tree().paused = false
	var opened: Callable = func() -> bool:
		return get_tree().current_scene is CounterScreen and not SceneManager.is_transitioning()
	assert_true(await wait_until(opened, 3.0), "the loot screen opens")
	assert_eq(get_tree().current_scene._sign.text, "Victory!")
	get_tree().current_scene.queue_free()
	get_tree().current_scene = null
	SceneManager.clear_stack()


func test_the_cursor_stays_free_while_another_screen_opens() -> void:
	SceneManager._is_transitioning = false  # an earlier test may still be fading
	assert_true(_dw._is_walking(), "walking holds the cursor")
	SceneManager._is_transitioning = true
	assert_false(_dw._is_walking())
	SceneManager._is_transitioning = false


func test_esc_during_a_screen_change_does_not_open_the_menu() -> void:
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	SceneManager._is_transitioning = true
	_dw._unhandled_input(esc)
	SceneManager._is_transitioning = false
	assert_false(_dw._game_menu.is_open())


func test_game_menu_toggle_opens_and_closes_without_scene_push() -> void:
	assert_not_null(_dw._game_menu, "game menu must be instantiated as a persistent child")
	assert_false(_dw._game_menu._is_open)
	_dw._game_menu.toggle()
	assert_true(_dw._game_menu._is_open)
	assert_true(get_tree().paused, "opening the menu must pause the dungeon")
	_dw._game_menu.toggle()
	assert_false(_dw._game_menu._is_open)
	assert_false(get_tree().paused, "closing the menu must unpause the dungeon")


func test_secret_room_locks_and_unlocks_on_condition_change() -> void:
	var rd: RoomData = _dw._find_room("event")
	rd.is_secret = true
	var cond := UnlockCondition.new()
	cond.condition_type = Enums.ConditionType.STORY_FLAG
	cond.story_flag_key = "test_secret_unlock_flag"
	rd.unlock_condition = cond
	_dw._secret_rooms[rd.id] = rd
	_dw._refresh_secret_room_locks()

	var room_node = _dw._room_nodes[rd.id]
	assert_gt(room_node._door_barriers.size(), 0, "room must be locked while the flag is unset")

	GameManager.set_flag("test_secret_unlock_flag", true)
	assert_eq(room_node._door_barriers.size(), 0,
		"story_flag_set must immediately unlock the room")


# =============================================================
# Atalake Manor — authored dungeon, real is_secret/unlock_condition data
# =============================================================

func test_atalake_east_wing_locked_before_phase_2_and_opens_after() -> void:
	_dw.receive_data({"dungeon_id": "atalake_manor", "quest_id": "atalake_investigation"})
	assert_true(_dw._secret_rooms.has("room_east_wing"),
		"the East Wing Corridor's is_secret + unlock_condition must be registered")
	var room_node = _dw._room_nodes["room_east_wing"]
	assert_gt(room_node._door_barriers.size(), 0,
		"East Wing must start sealed — phase 2 is not complete on a fresh run")

	GameManager.set_flag("atalake_p2_complete", true)
	assert_eq(room_node._door_barriers.size(), 0,
		"East Wing must open the instant atalake_p2_complete is set")


func test_empty_event_room_shows_flavour_on_first_visit_only() -> void:
	_dw._dungeon_id = "test_evt_isolated_%d" % randi()
	var rd := RoomData.new()
	rd.id = "empty_evt"
	rd.room_type = Enums.RoomType.EVENT
	rd.display_name = "Empty Hall"
	rd.first_visit_description = "Cobwebs everywhere."
	DungeonManager.mark_room_visited(_dw._dungeon_id, rd.id)
	_dw._fire_room_events(rd)
	assert_not_null(_dw._room_panel, "first visit must show the flavour panel")
	_dw._room_panel.queue_free()
	_dw._room_panel = null
	DungeonManager.mark_room_visited(_dw._dungeon_id, rd.id)
	_dw._fire_room_events(rd)
	assert_null(_dw._room_panel, "revisits must not re-show flavour text")


func test_the_prompt_names_the_room() -> void:
	_dw._current_room_id = "shrine"
	_dw._set_prompt_visible(true)
	assert_string_ends_with(_dw._world_hud.get_prompt(), _dw._find_room("shrine").display_name)
	_dw._set_prompt_visible(false)
	assert_false(_dw._world_hud.is_prompting())
	_dw._current_room_id = ""
	_dw._set_prompt_visible(true)
	assert_string_ends_with(_dw._world_hud.get_prompt(), "Interact")


func test_the_dungeon_tells_what_the_party_hears() -> void:
	var study: RoomData = null
	for room: RoomData in _dw._dungeon_data.rooms:
		if RoomDressing.theme_of(room) == "study" and room.room_type != Enums.RoomType.NPC:
			study = room
	assert_not_null(study, "a room with books and a rug")
	_dw._current_room_id = study.id
	assert_eq(AudioManager._surroundings, "study")
	var footprint: Vector2i = study.footprint
	var middle := Vector3((footprint.x - 1) * 8.0, 0.0, (footprint.y - 1) * 8.0)
	_dw._player.global_position = _dw._room_world_pos(study.id) + middle + Vector3(0.0, 1.0, 0.0)
	_dw.set("_room_panel", Node.new())  # no event starts
	_dw._process(0.0)
	assert_eq(_dw._player.floor_kind, Footsteps.RUG)
	_dw._player.global_position += Vector3(5.0, 0.0, 5.0)
	_dw._process(0.0)
	assert_eq(_dw._player.floor_kind, Footsteps.STONE)
	(_dw.get("_room_panel") as Node).free()
	_dw.set("_room_panel", null)
