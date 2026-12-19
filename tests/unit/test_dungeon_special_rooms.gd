extends GutTest
## Unit tests for special-room logic in dungeon_world.gd:
## - CURE room curse removal (remove_curse_modifiers)
## - ITEM_DEAL affordability checks (is_deal_payable)
## Tests only static functions — no scene instantiation or autoload state.

const DungeonWorld   = preload("res://scenes/dungeon_world/dungeon_world.gd")
const DungeonMinimap = preload("res://scenes/dungeon_world/dungeon_minimap.gd")


func _neutral_modifiers() -> Dictionary:
	return {
		"atk_mult":     1.0,
		"def_mult":     1.0,
		"gold_mult":    1.0,
		"hp_regen_pct": 0.0,
		"mp_regen_pct": 0.0,
	}


func _make_deal(cost_type: Enums.DealCostType) -> DungeonDealData:
	var deal := DungeonDealData.new()
	deal.offered_item_id = "test_item"
	deal.cost_type = cost_type
	return deal


func _make_stash_item(item_type: Enums.ItemType) -> ItemData:
	var item := ItemData.new()
	item.item_type = item_type
	return item


# =============================================================
# remove_curse_modifiers (CURE room)
# =============================================================

func test_cure_on_neutral_modifiers_removes_nothing() -> void:
	var mods: Dictionary = _neutral_modifiers()
	var cured: Array = DungeonWorld.remove_curse_modifiers(mods)
	assert_eq(cured.size(), 0)
	assert_eq(float(mods["atk_mult"]), 1.0)


func test_cure_resets_curse_mult_to_neutral() -> void:
	var mods: Dictionary = _neutral_modifiers()
	mods["atk_mult"] = 0.85
	var cured: Array = DungeonWorld.remove_curse_modifiers(mods)
	assert_eq(cured, ["atk_mult"])
	assert_eq(float(mods["atk_mult"]), 1.0)


func test_cure_keeps_blessings_intact() -> void:
	var mods: Dictionary = _neutral_modifiers()
	mods["atk_mult"]     = 1.20   # blessing
	mods["gold_mult"]    = 0.70   # curse
	mods["hp_regen_pct"] = 0.15   # blessing
	var cured: Array = DungeonWorld.remove_curse_modifiers(mods)
	assert_eq(cured, ["gold_mult"])
	assert_eq(float(mods["atk_mult"]), 1.20)
	assert_eq(float(mods["gold_mult"]), 1.0)
	assert_eq(float(mods["hp_regen_pct"]), 0.15)


func test_cure_removes_multiple_curses() -> void:
	var mods: Dictionary = _neutral_modifiers()
	mods["atk_mult"]  = 0.85
	mods["def_mult"]  = 0.85
	mods["gold_mult"] = 0.70
	var cured: Array = DungeonWorld.remove_curse_modifiers(mods)
	assert_eq(cured.size(), 3)
	assert_eq(float(mods["atk_mult"]), 1.0)
	assert_eq(float(mods["def_mult"]), 1.0)
	assert_eq(float(mods["gold_mult"]), 1.0)


func test_cure_resets_negative_regen_to_zero() -> void:
	var mods: Dictionary = _neutral_modifiers()
	mods["hp_regen_pct"] = -0.10
	var cured: Array = DungeonWorld.remove_curse_modifiers(mods)
	assert_eq(cured, ["hp_regen_pct"])
	assert_eq(float(mods["hp_regen_pct"]), 0.0)


func test_cure_on_empty_dict_removes_nothing() -> void:
	var mods: Dictionary = {}
	var cured: Array = DungeonWorld.remove_curse_modifiers(mods)
	assert_eq(cured.size(), 0)


# =============================================================
# is_deal_payable (ITEM_DEAL room)
# =============================================================

func test_gold_deal_payable_with_enough_gold() -> void:
	var deal: DungeonDealData = _make_deal(Enums.DealCostType.GOLD)
	deal.gold_cost = 100
	assert_true(DungeonWorld.is_deal_payable(deal, 100, []))
	assert_true(DungeonWorld.is_deal_payable(deal, 500, []))


func test_gold_deal_not_payable_with_insufficient_gold() -> void:
	var deal: DungeonDealData = _make_deal(Enums.DealCostType.GOLD)
	deal.gold_cost = 100
	assert_false(DungeonWorld.is_deal_payable(deal, 99, []))
	assert_false(DungeonWorld.is_deal_payable(deal, 0, []))


func test_item_type_deal_payable_with_matching_stash_item() -> void:
	var deal: DungeonDealData = _make_deal(Enums.DealCostType.ITEM_TYPE)
	deal.required_item_type = Enums.ItemType.CONSUMABLE
	var stash: Array = [_make_stash_item(Enums.ItemType.CONSUMABLE)]
	assert_true(DungeonWorld.is_deal_payable(deal, 0, stash))


func test_item_type_deal_not_payable_without_matching_item() -> void:
	var deal: DungeonDealData = _make_deal(Enums.DealCostType.ITEM_TYPE)
	deal.required_item_type = Enums.ItemType.CONSUMABLE
	assert_false(DungeonWorld.is_deal_payable(deal, 9999, []))
	var stash: Array = [_make_stash_item(Enums.ItemType.ACTIVE_TOOL)]
	assert_false(DungeonWorld.is_deal_payable(deal, 9999, stash))


func test_item_type_deal_ignores_null_stash_entries() -> void:
	var deal: DungeonDealData = _make_deal(Enums.DealCostType.ITEM_TYPE)
	deal.required_item_type = Enums.ItemType.CONSUMABLE
	var stash: Array = [null, _make_stash_item(Enums.ItemType.CONSUMABLE)]
	assert_true(DungeonWorld.is_deal_payable(deal, 0, stash))


func test_stat_deal_always_payable() -> void:
	var deal: DungeonDealData = _make_deal(Enums.DealCostType.STAT)
	deal.stat_to_reduce = Enums.Stat.MAX_HP
	deal.stat_reduction = 10
	assert_true(DungeonWorld.is_deal_payable(deal, 0, []))


# =============================================================
# is_boss_defeated (EXIT room gate)
# =============================================================

func _make_room(id: String, room_type: Enums.RoomType) -> RoomData:
	var rd := RoomData.new()
	rd.id = id
	rd.room_type = room_type
	return rd


func test_exit_open_when_dungeon_has_no_boss() -> void:
	var rooms: Array = [
		_make_room("entrance", Enums.RoomType.ENTRANCE),
		_make_room("combat", Enums.RoomType.COMBAT),
	]
	assert_true(DungeonWorld.is_boss_defeated(rooms, {}))


func test_exit_sealed_while_boss_alive() -> void:
	var rooms: Array = [
		_make_room("entrance", Enums.RoomType.ENTRANCE),
		_make_room("boss", Enums.RoomType.BOSS),
	]
	assert_false(DungeonWorld.is_boss_defeated(rooms, {}))
	assert_false(DungeonWorld.is_boss_defeated(rooms, {"combat": true}))


func test_exit_open_after_boss_cleared() -> void:
	var rooms: Array = [
		_make_room("boss", Enums.RoomType.BOSS),
		_make_room("exit", Enums.RoomType.EXIT),
	]
	assert_true(DungeonWorld.is_boss_defeated(rooms, {"boss": true}))


func test_exit_requires_all_bosses_cleared() -> void:
	var rooms: Array = [
		_make_room("boss_1", Enums.RoomType.BOSS),
		_make_room("boss_2", Enums.RoomType.BOSS),
	]
	assert_false(DungeonWorld.is_boss_defeated(rooms, {"boss_1": true}))
	assert_true(DungeonWorld.is_boss_defeated(rooms, {"boss_1": true, "boss_2": true}))


# =============================================================
# Minimap used-room state (greyed icons)
# =============================================================

func test_minimap_room_not_used_by_default() -> void:
	var minimap: Control = DungeonMinimap.new()
	add_child_autofree(minimap)
	assert_false(minimap.is_room_used("boss"))


func test_minimap_set_room_used_marks_room() -> void:
	var minimap: Control = DungeonMinimap.new()
	add_child_autofree(minimap)
	minimap.set_room_used("shrine")
	assert_true(minimap.is_room_used("shrine"))
	assert_false(minimap.is_room_used("rest"))


func test_minimap_setup_resets_used_state() -> void:
	var minimap: Control = DungeonMinimap.new()
	add_child_autofree(minimap)
	minimap.set_room_used("vault")
	var dd: DungeonData = load("res://data/dungeons/test_all_rooms.tres")
	minimap.setup(dd)
	assert_false(minimap.is_room_used("vault"))


# =============================================================
# pick_event (EVENT room weighted pools)
# =============================================================

func _make_event(id: String, one_shot: bool = true, weight: float = 1.0) -> DungeonEventData:
	var ev := DungeonEventData.new()
	ev.id = id
	ev.event_type = Enums.DungeonEventType.INSPECTION
	ev.one_shot = one_shot
	ev.weight = weight
	return ev


func test_pick_event_empty_pool_returns_null() -> void:
	assert_null(DungeonWorld.pick_event([], []))


func test_pick_event_returns_the_only_eligible_event() -> void:
	var ev: DungeonEventData = _make_event("only")
	assert_eq(DungeonWorld.pick_event([ev], []), ev)


func test_pick_event_skips_triggered_one_shots() -> void:
	var fired: DungeonEventData = _make_event("fired")
	var fresh: DungeonEventData = _make_event("fresh")
	assert_eq(DungeonWorld.pick_event([fired, fresh], ["fired"]), fresh)


func test_pick_event_all_one_shots_triggered_returns_null() -> void:
	var ev: DungeonEventData = _make_event("done")
	assert_null(DungeonWorld.pick_event([ev], ["done"]))


func test_pick_event_repeatable_events_stay_eligible() -> void:
	var repeatable: DungeonEventData = _make_event("loop", false)
	assert_eq(DungeonWorld.pick_event([repeatable], ["loop"]), repeatable,
		"non-one-shot events must remain eligible even when their id is in triggered_ids")


func test_pick_event_tolerates_null_entries() -> void:
	var ev: DungeonEventData = _make_event("real")
	assert_eq(DungeonWorld.pick_event([null, ev, null], []), ev)


# =============================================================
# room_cell_at (multi-cell room traversal)
# =============================================================

const RS := 24.0  # mirrors DungeonWorld.ROOM_SIZE


func test_cell_at_centre_of_single_cell_room() -> void:
	assert_eq(DungeonWorld.room_cell_at(Vector2i(2, 1), Vector2i(1, 1), 2 * RS, 1 * RS),
		Vector2i(0, 0))


func test_cell_at_outside_room_returns_minus_one() -> void:
	assert_eq(DungeonWorld.room_cell_at(Vector2i(2, 1), Vector2i(1, 1), 4 * RS, 1 * RS),
		Vector2i(-1, -1))


func test_cell_at_second_cell_of_wide_room() -> void:
	# 2x2 room at grid (1,3): world x for the second column is 2*RS.
	assert_eq(DungeonWorld.room_cell_at(Vector2i(1, 3), Vector2i(2, 2), 2 * RS, 4 * RS),
		Vector2i(1, 1))
	assert_eq(DungeonWorld.room_cell_at(Vector2i(1, 3), Vector2i(2, 2), 1 * RS, 3 * RS),
		Vector2i(0, 0))


func test_cell_at_covers_full_footprint_area() -> void:
	# A point just inside the 2x2 room's far corner is still cell (1,1).
	var px: float = 2 * RS + RS * 0.49
	var pz: float = 4 * RS + RS * 0.49
	assert_eq(DungeonWorld.room_cell_at(Vector2i(1, 3), Vector2i(2, 2), px, pz),
		Vector2i(1, 1))
	# And just beyond it is outside.
	assert_eq(DungeonWorld.room_cell_at(Vector2i(1, 3), Vector2i(2, 2), px + RS, pz),
		Vector2i(-1, -1))


func test_combat_cell_key_format() -> void:
	assert_eq(DungeonWorld.combat_cell_key("garden", Vector2i(1, 1)), "garden#1_1")


# =============================================================
# Quest tracker formatting
# =============================================================

const QuestTracker = preload("res://scenes/dungeon_world/dungeon_quest_tracker.gd")


func test_format_objective_shows_progress_counter() -> void:
	assert_eq(QuestTracker.format_objective("Collect moonberries", 2, 5),
		"Collect moonberries — 2/5")


func test_format_objective_complete_shows_checkmark() -> void:
	assert_eq(QuestTracker.format_objective("Kill the troll", 1, 1), "✓ Kill the troll")


func test_format_objective_single_target_has_no_counter() -> void:
	assert_eq(QuestTracker.format_objective("Find the key", 0, 1), "Find the key")


# =============================================================
# Secret room locking (is_secret + unlock_condition)
# =============================================================

func test_non_secret_room_is_never_locked() -> void:
	assert_false(DungeonWorld.is_room_locked(false, true, false))
	assert_false(DungeonWorld.is_room_locked(false, false, false))


func test_secret_room_without_condition_is_unlocked() -> void:
	# unlock_condition == null means "always visible" per RoomData's own doc comment.
	assert_false(DungeonWorld.is_room_locked(true, false, false))


func test_secret_room_locked_until_condition_met() -> void:
	assert_true(DungeonWorld.is_room_locked(true, true, false))
	assert_false(DungeonWorld.is_room_locked(true, true, true))


# =============================================================
# Dungeon full-clear (KILL_ALL / EventBus.dungeon_completed)
# =============================================================

func test_dungeon_with_no_combat_is_trivially_cleared() -> void:
	var rooms: Array = [_make_room("entrance", Enums.RoomType.ENTRANCE)]
	assert_true(DungeonWorld.is_dungeon_fully_cleared(rooms, {}))


func test_dungeon_not_cleared_until_every_combat_room_wins() -> void:
	var rooms: Array = [
		_make_room("c1", Enums.RoomType.COMBAT),
		_make_room("c2", Enums.RoomType.COMBAT),
	]
	assert_false(DungeonWorld.is_dungeon_fully_cleared(rooms, {}))
	assert_false(DungeonWorld.is_dungeon_fully_cleared(rooms, {"c1": true}))
	assert_true(DungeonWorld.is_dungeon_fully_cleared(rooms, {"c1": true, "c2": true}))


func test_dungeon_not_cleared_until_embedded_combat_cells_win() -> void:
	var room := RoomData.new()
	room.id = "garden"
	room.room_type = Enums.RoomType.JUNCTION
	room.footprint = Vector2i(2, 2)
	var cc := DungeonCombatCellData.new()
	cc.cell = Vector2i(1, 1)
	cc.encounter_id = "encounter_goblins"
	room.combat_cells.append(cc)
	assert_false(DungeonWorld.is_dungeon_fully_cleared([room], {}))
	assert_true(DungeonWorld.is_dungeon_fully_cleared([room],
		{DungeonWorld.combat_cell_key("garden", Vector2i(1, 1)): true}))


func test_inert_combat_cell_without_encounter_does_not_block_clear() -> void:
	var room := RoomData.new()
	room.id = "empty_room"
	room.footprint = Vector2i(2, 1)
	var cc := DungeonCombatCellData.new()
	cc.cell = Vector2i(1, 0)
	cc.encounter_id = ""
	room.combat_cells.append(cc)
	assert_true(DungeonWorld.is_dungeon_fully_cleared([room], {}))
