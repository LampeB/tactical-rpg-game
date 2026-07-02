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
