extends GutTest
## Unit tests for CraftingSystem logic.
## CraftingSystem is stateless — tests construct ItemData, CraftingIngredient,
## CraftingRecipeData, and Party objects inline without GameManager.
##
## can_craft tests use a bare Party.new() (empty stash, no grid inventories)
## so there is no autoload dependency.


func _make_item(id: String, rarity: Enums.Rarity = Enums.Rarity.COMMON) -> ItemData:
	var item := ItemData.new()
	item.id = id
	item.rarity = rarity
	return item


func _make_ingredient(
	family: String,
	min_rarity: Enums.Rarity = Enums.Rarity.COMMON,
	qty: int = 1
) -> CraftingIngredient:
	var ing := CraftingIngredient.new()
	ing.item_family = family
	ing.min_rarity = min_rarity
	ing.quantity = qty
	return ing


func _make_recipe(ingredients: Array) -> CraftingRecipeData:
	var r := CraftingRecipeData.new()
	r.id = "test_recipe"
	r.result_item_id = "test_result"
	r.ingredients.assign(ingredients)
	return r


# === item_matches ===

func test_item_matches_when_id_equals_family() -> void:
	var item := _make_item("sword")
	var ing := _make_ingredient("sword")
	assert_true(CraftingSystem.item_matches(item, ing),
		"Exact id 'sword' must match family 'sword'")


func test_item_matches_when_id_starts_with_family() -> void:
	var item := _make_item("sword_common")
	var ing := _make_ingredient("sword")
	assert_true(CraftingSystem.item_matches(item, ing),
		"'sword_common' must match ingredient family 'sword'")


func test_item_does_not_match_wrong_family() -> void:
	var item := _make_item("bow_common")
	var ing := _make_ingredient("sword")
	assert_false(CraftingSystem.item_matches(item, ing),
		"'bow_common' must not match ingredient family 'sword'")


func test_item_does_not_match_when_family_appears_later_in_id() -> void:
	# "fire_sword" does not begin with "sword"
	var item := _make_item("fire_sword")
	var ing := _make_ingredient("sword")
	assert_false(CraftingSystem.item_matches(item, ing),
		"'fire_sword' must not match family 'sword' (id must start with family)")


func test_item_matches_when_rarity_equals_min() -> void:
	var item := _make_item("sword", Enums.Rarity.UNCOMMON)
	var ing := _make_ingredient("sword", Enums.Rarity.UNCOMMON)
	assert_true(CraftingSystem.item_matches(item, ing),
		"Rarity equal to min_rarity should satisfy the ingredient")


func test_item_matches_when_rarity_above_min() -> void:
	var item := _make_item("sword", Enums.Rarity.RARE)
	var ing := _make_ingredient("sword", Enums.Rarity.UNCOMMON)
	assert_true(CraftingSystem.item_matches(item, ing),
		"Rarity above min_rarity should satisfy the ingredient")


func test_item_does_not_match_when_rarity_below_min() -> void:
	var item := _make_item("sword", Enums.Rarity.COMMON)
	var ing := _make_ingredient("sword", Enums.Rarity.UNCOMMON)
	assert_false(CraftingSystem.item_matches(item, ing),
		"Common item must not satisfy an Uncommon min_rarity requirement")


# === is_recipe_unlocked ===

func test_recipe_always_unlocked_when_unlock_flag_is_empty() -> void:
	var r := _make_recipe([])
	r.unlock_flag = ""
	assert_true(CraftingSystem.is_recipe_unlocked(r, {}),
		"Empty unlock_flag → always unlocked regardless of story_flags")


func test_recipe_unlocked_when_flag_present_and_true() -> void:
	var r := _make_recipe([])
	r.unlock_flag = "found_smithing_manual"
	assert_true(
		CraftingSystem.is_recipe_unlocked(r, {"found_smithing_manual": true}))


func test_recipe_locked_when_flag_absent_from_story_flags() -> void:
	var r := _make_recipe([])
	r.unlock_flag = "found_smithing_manual"
	assert_false(CraftingSystem.is_recipe_unlocked(r, {}),
		"Flag not present in story_flags → recipe is locked")


func test_recipe_locked_when_flag_present_but_false() -> void:
	var r := _make_recipe([])
	r.unlock_flag = "found_smithing_manual"
	assert_false(
		CraftingSystem.is_recipe_unlocked(r, {"found_smithing_manual": false}),
		"Flag explicitly false → recipe is locked")


# === can_craft ===

func test_can_craft_true_when_stash_has_one_matching_item() -> void:
	var party := Party.new()
	party.stash.append(_make_item("sword_common", Enums.Rarity.COMMON))
	var r := _make_recipe([_make_ingredient("sword", Enums.Rarity.COMMON, 1)])
	assert_true(CraftingSystem.can_craft(r, party))


func test_can_craft_false_when_stash_is_empty() -> void:
	var party := Party.new()
	var r := _make_recipe([_make_ingredient("sword", Enums.Rarity.COMMON, 1)])
	assert_false(CraftingSystem.can_craft(r, party),
		"Empty stash → cannot craft")


func test_can_craft_false_when_item_rarity_too_low() -> void:
	var party := Party.new()
	party.stash.append(_make_item("sword_common", Enums.Rarity.COMMON))
	var r := _make_recipe([_make_ingredient("sword", Enums.Rarity.UNCOMMON, 1)])
	assert_false(CraftingSystem.can_craft(r, party),
		"Common sword must not satisfy an Uncommon ingredient requirement")


func test_can_craft_false_when_quantity_insufficient() -> void:
	var party := Party.new()
	party.stash.append(_make_item("sword_common", Enums.Rarity.COMMON))
	var r := _make_recipe([_make_ingredient("sword", Enums.Rarity.COMMON, 2)])
	assert_false(CraftingSystem.can_craft(r, party),
		"1 item in stash cannot satisfy quantity 2")


func test_can_craft_true_when_quantity_exactly_met() -> void:
	var party := Party.new()
	party.stash.append(_make_item("sword_a", Enums.Rarity.COMMON))
	party.stash.append(_make_item("sword_b", Enums.Rarity.COMMON))
	var r := _make_recipe([_make_ingredient("sword", Enums.Rarity.COMMON, 2)])
	assert_true(CraftingSystem.can_craft(r, party),
		"2 matching items in stash should satisfy quantity 2")


func test_can_craft_true_with_multiple_different_ingredients() -> void:
	var party := Party.new()
	party.stash.append(_make_item("sword_common", Enums.Rarity.COMMON))
	party.stash.append(_make_item("fire_gem_common", Enums.Rarity.COMMON))
	var r := _make_recipe([
		_make_ingredient("sword", Enums.Rarity.COMMON, 1),
		_make_ingredient("fire_gem", Enums.Rarity.COMMON, 1),
	])
	assert_true(CraftingSystem.can_craft(r, party))


func test_can_craft_false_when_one_of_multiple_ingredients_missing() -> void:
	var party := Party.new()
	party.stash.append(_make_item("sword_common", Enums.Rarity.COMMON))
	# No fire_gem in stash
	var r := _make_recipe([
		_make_ingredient("sword", Enums.Rarity.COMMON, 1),
		_make_ingredient("fire_gem", Enums.Rarity.COMMON, 1),
	])
	assert_false(CraftingSystem.can_craft(r, party),
		"Missing one ingredient → cannot craft")


func test_can_craft_does_not_reuse_same_item_for_two_ingredient_slots() -> void:
	# One sword in stash must not satisfy two separate sword ingredient slots.
	var party := Party.new()
	party.stash.append(_make_item("sword_common", Enums.Rarity.COMMON))
	var r := _make_recipe([
		_make_ingredient("sword", Enums.Rarity.COMMON, 1),
		_make_ingredient("sword", Enums.Rarity.COMMON, 1),
	])
	assert_false(CraftingSystem.can_craft(r, party),
		"One sword must not be consumed twice for two separate ingredient slots")


# === pick_ingredients and consume ===

func test_the_lowest_rarity_goes_first() -> void:
	var party := Party.new()
	party.stash.assign([_make_item("sword_b", Enums.Rarity.RARE), _make_item("sword_a")])
	var r := _make_recipe([_make_ingredient("sword", Enums.Rarity.COMMON, 2)])
	var picks: Array[CraftingSystem.Pick] = CraftingSystem.pick_ingredients(r, party)
	assert_eq(picks[0].item.id, "sword_a")
	assert_eq(picks[1].item.id, "sword_b")


func test_two_equal_items_that_share_their_data_count_twice() -> void:
	var party := Party.new()
	var sword := _make_item("sword_common")
	party.stash.assign([sword, sword])
	var r := _make_recipe([_make_ingredient("sword", Enums.Rarity.COMMON, 2)])
	assert_true(CraftingSystem.can_craft(r, party))
	CraftingSystem.consume(CraftingSystem.pick_ingredients(r, party), party)
	assert_eq(party.stash.size(), 0)


func test_the_wanted_item_is_taken_and_the_other_slot_finds_another() -> void:
	var party := Party.new()
	party.stash.assign([_make_item("sword_a"), _make_item("sword_b")])
	var r := _make_recipe([_make_ingredient("sword", Enums.Rarity.COMMON, 2)])
	var first: CraftingSystem.Pick = CraftingSystem.pick_ingredients(r, party)[0]
	var picks: Array[CraftingSystem.Pick] = CraftingSystem.pick_ingredients(r, party, "", {1: first})
	assert_eq(picks[1].item.id, "sword_a")
	assert_eq(picks[0].item.id, "sword_b")


func test_the_stash_goes_first_then_the_hero_shown_then_the_others() -> void:
	var party := Party.new()
	party.stash.assign([_make_item("sword_spare", Enums.Rarity.RARE)])
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	for id in ["one", "two"]:
		var template := GridTemplate.new()
		template.width = 4
		template.height = 4
		party.grid_inventories[id] = GridInventory.new(template)
		assert_not_null(party.grid_inventories[id].place_item(sword, Vector2i.ZERO, 0))
	var order: Array = CraftingSystem.list_picks(_make_ingredient("sword"), party, "two").map(
		func(pick: CraftingSystem.Pick) -> String: return pick.character_id)
	assert_eq(order, ["", "two", "one"])
