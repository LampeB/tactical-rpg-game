extends GutTest
## Integration tests for SaveManager.
## Save/load corruption is the worst-class bug — silent state mutation
## bites later. These tests verify the round trip preserves party state and
## the basic API contracts.
##
## Tests write in their own folder, never in the saves of the player.

const TEST_SLOT := 4

var _saves_dir: String


func before_each() -> void:
	_saves_dir = SaveManager.saves_dir
	SaveManager.saves_dir = "user://test_save_manager/"
	SaveManager.delete_slot(TEST_SLOT)
	GameManager.is_game_started = false  # Reset before each test
	GameManager.party = null


func after_each() -> void:
	SaveManager.delete_slot(TEST_SLOT)
	SaveManager.saves_dir = _saves_dir


# === has_save / has_any_save contract ===

func test_has_save_false_on_clean_state() -> void:
	# After before_each cleanup, no save in TEST_SLOT
	assert_false(SaveManager.has_save() and _only_test_slot_has_save(),
		"has_save should reflect actual state; if true, other slots may have saves")


func test_has_save_true_after_save() -> void:
	GameManager.new_game()
	var ok: bool = SaveManager.save_to_slot(TEST_SLOT)
	assert_true(ok, "save_to_slot should succeed when game is started")
	var meta: Dictionary = SaveManager.get_slot_meta(TEST_SLOT)
	assert_false(meta.is_empty(), "Saved slot should have metadata")
	assert_gt(meta.get("history_count", 0), 0, "history_count should be > 0 after save")


func test_save_fails_when_no_game_started() -> void:
	# is_game_started=false (cleared in before_each)
	assert_false(GameManager.is_game_started)
	var ok: bool = SaveManager.save_to_slot(TEST_SLOT)
	assert_false(ok, "save_to_slot should fail when no game is started")


# === Round trip ===

func test_round_trip_preserves_gold() -> void:
	GameManager.new_game()
	var original_gold: int = GameManager.gold
	GameManager.gold = original_gold + 250  # Mutate
	SaveManager.save_to_slot(TEST_SLOT)

	# Reset state, then load
	GameManager.gold = 0
	GameManager.is_game_started = false
	var ok: bool = SaveManager.load_from_slot(TEST_SLOT)
	assert_true(ok, "load_from_slot should succeed for a saved slot")
	assert_eq(GameManager.gold, original_gold + 250,
		"Gold should be restored to the saved value")


func test_round_trip_preserves_known_spell_recipes() -> void:
	GameManager.new_game()
	GameManager.party.known_recipes["mage"] = ["soul_rend"]
	SaveManager.save_to_slot(TEST_SLOT)
	GameManager.party = null
	assert_true(SaveManager.load_from_slot(TEST_SLOT))
	assert_true("soul_rend" in GameManager.party.known_recipes["mage"])


func test_a_save_without_recipes_teaches_what_the_backpacks_make() -> void:
	GameManager.new_game()
	var bag: GridInventory = GameManager.party.grid_inventories["rogue"]
	for placed in bag.get_all_placed_items().duplicate():
		bag.remove_item(placed)
	for id in ["dagger_common", "vampiric_gem_common"]:
		var item: ItemData = ItemDatabase.get_item(id)
		var at: Dictionary = ItemPlacer.find_best(bag, item)
		bag.place_item(item, at["pos"], at["rotation"])
	var data: Dictionary = SaveManager._serialize()
	data.erase("known_recipes")
	data["version"] = 12
	var party: Party = SaveManager._build_party(data)
	assert_true("backstab" in party.known_recipes["rogue"])


func test_a_loaded_backpack_keeps_the_weapons_a_plant_arm_helps_to_hold() -> void:
	GameManager.new_game()
	for case in [["warrior", ["claymore_common", "dagger_common"]],
			["rogue", ["sword_common", "dagger_common", "dagger_common"]]]:
		var bag: GridInventory = GameManager.party.grid_inventories[case[0]]
		for placed in bag.get_all_placed_items().duplicate():
			bag.remove_item(placed)
		var arm: GridInventory.PlacedItem = _place(bag, "plant_arm_common")
		for id in case[1]:
			_place(bag, id)
		bag.remove_item(arm)
		assert_not_null(bag.place_item(arm.item_data, arm.grid_position, arm.rotation), "put down again, last")
		var count: int = bag.get_all_placed_items().size()
		var stash: int = GameManager.party.stash.size()
		var party: Party = SaveManager._build_party(SaveManager._serialize())
		assert_eq(party.grid_inventories[case[0]].get_all_placed_items().size(), count, case[0])
		assert_eq(party.stash.size(), stash, "nothing goes to the stash")
		assert_eq(party.grid_inventories[case[0]].get_available_hand_slots(), bag.get_available_hand_slots())
		EventBus.item_database_reloaded.emit()
		assert_eq(bag.get_all_placed_items().size(), count, "kept when the items are reloaded")


func _place(bag: GridInventory, id: String) -> GridInventory.PlacedItem:
	var item: ItemData = ItemDatabase.get_item(id)
	var at: Dictionary = ItemPlacer.find_best(bag, item)
	assert_false(at.is_empty(), "room for %s" % id)
	return null if at.is_empty() else bag.place_item(item, at["pos"], at["rotation"])


func test_round_trip_preserves_mutated_character_stats() -> void:
	# Permanent stat changes (Deviled Bargain costs) must survive save/load
	# without polluting the shared CharacterDatabase resource.
	GameManager.new_game()
	var char_id: String = GameManager.party.squad[0]
	var roster_char: CharacterData = GameManager.party.roster[char_id]
	var pristine_hp: int = CharacterDatabase.get_character(char_id).max_hp
	roster_char.max_hp -= 15
	roster_char.speed  -= 2
	var expected_hp: int    = roster_char.max_hp
	var expected_speed: int = roster_char.speed
	SaveManager.save_to_slot(TEST_SLOT)

	GameManager.party = null
	GameManager.is_game_started = false
	var ok: bool = SaveManager.load_from_slot(TEST_SLOT)
	assert_true(ok, "load_from_slot should succeed")
	var loaded: CharacterData = GameManager.party.roster[char_id]
	assert_eq(loaded.max_hp, expected_hp, "mutated max_hp must survive the round trip")
	assert_eq(loaded.speed, expected_speed, "mutated speed must survive the round trip")
	assert_eq(CharacterDatabase.get_character(char_id).max_hp, pristine_hp,
		"database resource must stay pristine through save/load")


func test_round_trip_preserves_party_roster() -> void:
	GameManager.new_game()
	var original_ids: Array = GameManager.party.roster.keys()
	original_ids.sort()
	SaveManager.save_to_slot(TEST_SLOT)

	GameManager.party = null
	SaveManager.load_from_slot(TEST_SLOT)

	assert_not_null(GameManager.party, "Party should exist after load")
	var loaded_ids: Array = GameManager.party.roster.keys()
	loaded_ids.sort()
	assert_eq(loaded_ids, original_ids,
		"Loaded roster should contain the same character ids as original")


func test_round_trip_preserves_squad() -> void:
	GameManager.new_game()
	var original_squad: Array = GameManager.party.squad.duplicate()
	SaveManager.save_to_slot(TEST_SLOT)

	GameManager.party = null
	SaveManager.load_from_slot(TEST_SLOT)

	assert_eq(GameManager.party.squad, original_squad,
		"Squad order and members should round-trip exactly")


func test_round_trip_preserves_is_game_started() -> void:
	GameManager.new_game()
	SaveManager.save_to_slot(TEST_SLOT)

	GameManager.is_game_started = false  # Reset
	SaveManager.load_from_slot(TEST_SLOT)

	assert_true(GameManager.is_game_started,
		"is_game_started should be true after loading a real save")


func test_round_trip_preserves_completed_missions() -> void:
	GameManager.new_game()
	GameManager.mark_mission_complete("mission_easy_01")
	GameManager.mark_mission_complete("mission_medium_01")
	SaveManager.save_to_slot(TEST_SLOT)

	# Wipe before load to verify the save actually restores the list
	GameManager.completed_missions.clear()
	SaveManager.load_from_slot(TEST_SLOT)

	assert_true(GameManager.is_mission_complete("mission_easy_01"))
	assert_true(GameManager.is_mission_complete("mission_medium_01"))
	assert_eq(GameManager.completed_missions.size(), 2,
		"completed_missions should round-trip with exactly the saved entries")


func test_round_trip_completed_missions_idempotent_on_double_load() -> void:
	# Loading the same save twice shouldn't duplicate entries.
	GameManager.new_game()
	GameManager.mark_mission_complete("mission_easy_01")
	SaveManager.save_to_slot(TEST_SLOT)

	SaveManager.load_from_slot(TEST_SLOT)
	SaveManager.load_from_slot(TEST_SLOT)
	assert_eq(GameManager.completed_missions.size(), 1,
		"Loading twice should still produce exactly 1 completed mission")


# === Auto-save ===

func test_auto_save_succeeds_when_game_started() -> void:
	GameManager.new_game()
	var ok: bool = SaveManager.auto_save()
	assert_true(ok, "auto_save should succeed when game is started")
	var meta: Dictionary = SaveManager.get_auto_save_meta()
	assert_false(meta.is_empty())


func test_auto_save_fails_without_game() -> void:
	# is_game_started=false from before_each
	var ok: bool = SaveManager.auto_save()
	assert_false(ok, "auto_save should fail when no game is started")


# === delete_slot ===

func test_delete_slot_removes_save() -> void:
	GameManager.new_game()
	SaveManager.save_to_slot(TEST_SLOT)
	var meta_before: Dictionary = SaveManager.get_slot_meta(TEST_SLOT)
	assert_false(meta_before.is_empty(), "Sanity: slot should have data before delete")

	SaveManager.delete_slot(TEST_SLOT)
	var meta_after: Dictionary = SaveManager.get_slot_meta(TEST_SLOT)
	assert_true(meta_after.is_empty() or meta_after.get("history_count", 0) == 0,
		"After delete_slot, the slot should report no save")


# === Helpers ===

func _only_test_slot_has_save() -> bool:
	# True if any save exists ONLY in TEST_SLOT (other slots / auto have nothing).
	for i in range(SaveManager.MAX_SLOTS):
		if i == TEST_SLOT:
			continue
		var meta := SaveManager.get_slot_meta(i)
		if not meta.is_empty() and meta.get("history_count", 0) > 0:
			return false
	var auto: Dictionary = SaveManager.get_auto_save_meta()
	if not auto.is_empty() and auto.get("history_count", 0) > 0:
		return false
	return true
