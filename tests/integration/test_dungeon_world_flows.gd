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


func _count_stash_items(item_id: String) -> int:
	var count: int = 0
	for i in range(GameManager.party.stash.size()):
		var item = GameManager.party.stash[i]
		if item and item.id == item_id:
			count += 1
	return count


# =============================================================
# Deviled Bargain (ITEM_DEAL) — real purchase flows
# =============================================================

func test_gold_deal_deducts_gold_and_adds_item_to_stash() -> void:
	GameManager.gold = 200
	var potions_before: int = _count_stash_items("potion_rare")
	_dw._open_item_deal_panel(_dw._find_room("item_deal"))
	_dw._do_deal_buy({"index": 0, "char_idx": 0})
	assert_eq(GameManager.gold, 50, "150 gold deal cost must be deducted")
	assert_eq(_count_stash_items("potion_rare"), potions_before + 1)


func test_gold_deal_refused_when_gold_insufficient() -> void:
	GameManager.gold = 50
	var potions_before: int = _count_stash_items("potion_rare")
	_dw._open_item_deal_panel(_dw._find_room("item_deal"))
	_dw._do_deal_buy({"index": 0, "char_idx": 0})
	assert_eq(GameManager.gold, 50, "gold must not change on refused deal")
	assert_eq(_count_stash_items("potion_rare"), potions_before)


func test_item_type_deal_consumes_stash_item_and_gives_reward() -> void:
	var pot: ItemData = ItemDatabase.get_item("potion_common").duplicate() as ItemData
	GameManager.party.force_add_to_stash(pot)
	var axes_before: int = _count_stash_items("axe_elite")
	var consumables_before: int = 0
	for i in range(GameManager.party.stash.size()):
		var item = GameManager.party.stash[i]
		if item and item.item_type == Enums.ItemType.CONSUMABLE:
			consumables_before += 1
	_dw._open_item_deal_panel(_dw._find_room("item_deal"))
	_dw._do_deal_buy({"index": 1, "char_idx": 0})
	var consumables_after: int = 0
	for i in range(GameManager.party.stash.size()):
		var item = GameManager.party.stash[i]
		if item and item.item_type == Enums.ItemType.CONSUMABLE:
			consumables_after += 1
	assert_eq(consumables_after, consumables_before - 1, "one consumable must be sacrificed")
	assert_eq(_count_stash_items("axe_elite"), axes_before + 1)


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
	assert_eq(_count_stash_items("axe_legendary"), 1)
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
