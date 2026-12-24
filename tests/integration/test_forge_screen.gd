extends GutTest
## The smith's screen: recipes, the items they melt, and forging.

const ForgeScene := preload("res://scenes/crafting/crafting_ui.tscn")

var _forge: Control
var _page: Control
var _bench: VBoxContainer


func before_each() -> void:
	while TutorialManager.is_showing():  # left by the test of another scene
		TutorialManager._dismiss()
	get_tree().paused = false
	GameManager.new_game()
	_empty_the_bags()
	_forge = ForgeScene.instantiate()
	add_child_autofree(_forge)
	_forge.receive_data({"station_id": "blacksmith"})
	_page = _forge._page
	_bench = _page._counter


func _empty_the_bags() -> void:
	GameManager.party.stash.clear()
	for id in GameManager.party.grid_inventories:
		var inventory: GridInventory = GameManager.party.grid_inventories[id]
		for placed in inventory.get_all_placed_items().duplicate():
			inventory.remove_item(placed)


func _give(ids: Array[String]) -> void:
	for id in ids:
		GameManager.party.stash.append(ItemDatabase.get_item(id))
	EventBus.stash_changed.emit()


func _select(id: String) -> void:
	for i in range(_bench._recipes.size()):
		if _bench._recipes[i].id == id:
			_bench.select(i)


func _list_stash() -> Array:
	return GameManager.party.stash.map(func(item: ItemData) -> String: return item.id)


func test_only_known_recipes_are_listed() -> void:
	var ids: Array = _bench._recipes.map(func(known: CraftingRecipeData) -> String: return known.id)
	assert_has(ids, "venom_dagger")
	assert_does_not_have(ids, "flameblade")
	GameManager.set_flag("recipe_flameblade", true)
	EventBus.stash_changed.emit()
	assert_eq(_bench._recipes.size(), ids.size() + 1)


func test_in_a_dungeon_the_forge_uses_the_ground_and_fills_a_backpack() -> void:
	var ground: Array = []
	GameManager.party.close_stash(ground)
	_select("venom_dagger")
	for id in ["dagger_common", "poison_gem_common"]:
		ground.append(ItemDatabase.get_item(id))
	EventBus.stash_changed.emit()
	var before: int = ground.size()
	assert_true(_bench.can_forge())
	_page.forge()
	assert_lt(ground.size(), before)
	assert_eq(GameManager.party.list_carried().map(func(item: ItemData) -> String: return item.id),
		[_bench.recipe.result_item_id])
	assert_true(GameManager.party.stash.is_empty())


func test_nothing_is_forged_while_something_is_missing() -> void:
	_give(["dagger_common"])
	_select("venom_dagger")
	assert_false(_bench.can_forge())
	_page.forge()
	assert_eq(_list_stash(), ["dagger_common"])
	assert_string_contains(_bench._story.text, "poison gem")


func test_forging_melts_the_ingredients_and_stores_the_result() -> void:
	_give(["potion_common", "dagger_common", "poison_gem_common"])
	_select("venom_dagger")
	_page.forge()
	assert_eq(_list_stash(), ["potion_common", "dagger_snake_fang"])
	assert_eq(_bench.recipe.id, "venom_dagger", "the recipe stays selected")
	assert_false(_bench.can_forge())


func test_an_ingredient_worn_by_another_hero_is_taken_from_them() -> void:
	_give(["poison_gem_common"])
	var other: String = GameManager.party.squad[1]
	var inventory: GridInventory = GameManager.party.grid_inventories[other]
	var dagger: ItemData = ItemDatabase.get_item("dagger_common")
	var place: Dictionary = ItemPlacer.find_best(inventory, dagger)
	inventory.place_item(dagger, place["pos"], place["rotation"])
	EventBus.inventory_changed.emit(other)
	_select("venom_dagger")
	assert_string_contains(_bench._story.text, GameManager.party.roster[other].display_name)
	_page.forge()
	assert_eq(inventory.get_all_placed_items().size(), 0)


func test_a_click_on_an_ingredient_tries_the_next_item() -> void:
	_give(["dagger_common", "dagger_uncommon", "poison_gem_common"])
	_select("venom_dagger")
	assert_eq(_bench.picks[0].item.id, "dagger_common")
	_bench._try_next(0)
	assert_eq(_bench.picks[0].item.id, "dagger_uncommon")
	_page.forge()
	assert_has(_list_stash(), "dagger_common")
	assert_does_not_have(_list_stash(), "dagger_uncommon")


func test_an_item_dropped_on_an_ingredient_is_chosen_and_stays_in_place() -> void:
	_give(["dagger_common", "dagger_uncommon", "poison_gem_common"])
	_select("venom_dagger")
	await wait_process_frames(2)
	var item: ItemData = GameManager.party.stash[1]
	var at: Vector2 = _bench._slots[0].get_global_rect().get_center()
	assert_eq(_bench.find_slot_for(item, at), 0)
	assert_eq(_bench.find_slot_for(ItemDatabase.get_item("sword_common"), at), -1)
	_page._start_drag_from_stash(item, 1)
	_page._on_mouse_released(at)
	assert_eq(_bench.picks[0].item, item)
	assert_eq(GameManager.party.stash.size(), 3)


func test_the_choice_does_not_outlive_the_item() -> void:
	_give(["dagger_common", "dagger_uncommon", "poison_gem_common"])
	_select("venom_dagger")
	_bench._try_next(0)
	GameManager.party.stash.remove_at(1)
	EventBus.stash_changed.emit()
	assert_eq(_bench.picks[0].item.id, "dagger_common")


func test_what_the_recipe_gives_is_told_when_nothing_is_pointed() -> void:
	_select("venom_dagger")
	assert_eq(_page._item_tooltip._current_item, _bench.get_result())


func test_the_search_opens_the_stash() -> void:
	_page._focus_search()
	assert_false(_page.is_counter_shown())


func test_every_result_exists() -> void:
	var station: CraftingStationData = load("res://data/crafting/blacksmith.tres")
	for known in station.recipes:
		assert_not_null(ItemDatabase.get_item(known.result_item_id), known.id)


func test_the_search_ends_when_the_workbench_comes_back() -> void:
	_page._focus_search()
	_page._stash_panel._on_search_changed("sword")
	_page.show_counter(true)
	assert_false(_page.handle_back(), "nothing left to undo")
	assert_false(_page._grid_panel._filter.is_valid())


func test_the_keys_choose_and_forge() -> void:
	_give(["dagger_common", "poison_gem_common"])
	_bench.select(0)
	var down := InputEventAction.new()
	down.action = "ui_down"
	down.pressed = true
	_page._unhandled_key_input(down)
	assert_eq(_bench.recipe, _bench._recipes[1])
	_select("venom_dagger")
	var enter := InputEventAction.new()
	enter.action = "ui_accept"
	enter.pressed = true
	_page._unhandled_key_input(enter)
	assert_eq(_list_stash(), ["dagger_snake_fang"])


func test_a_slot_of_the_hero_lists_then_shows_everything_again() -> void:
	var slots: Control = _page._hero_slots
	var categories: Array = [Enums.EquipmentCategory.HELMET]
	slots._on_tile_clicked(categories)
	assert_false(_page.is_counter_shown())
	assert_true(_page._stash_panel.is_showing_fitting())
	assert_eq(slots._listed, categories, "the slot stays lit")
	slots._on_tile_clicked(categories)
	assert_false(_page._stash_panel.is_showing_fitting())


func test_a_click_on_an_ingredient_keeps_it_under_the_cursor() -> void:
	_give(["dagger_common", "dagger_uncommon", "poison_gem_common"])
	_select("venom_dagger")
	var slot: Control = _bench._slots[0]
	slot.clicked.emit()
	assert_same(_bench._slots[0], slot)
	assert_eq(_page._item_tooltip._current_item, _bench.picks[0].item)
	slot.mouse_entered.emit()
	assert_eq(_page._item_tooltip._current_item.id, "dagger_uncommon")


func test_an_item_chosen_for_another_slot_swaps_with_it() -> void:
	_give(["dagger_common", "dagger_uncommon", "dagger_rare"])
	var twin := CraftingRecipeData.new()
	var ingredient := CraftingIngredient.new()
	ingredient.item_family = "dagger"
	ingredient.quantity = 2
	twin.ingredients = [ingredient]
	twin.result_item_id = "dagger_rare"
	_bench._recipes.append(twin)
	_bench._add_row(_bench._recipes.size() - 1)
	_bench.select(_bench._recipes.size() - 1)
	_bench.choose(0, GameManager.party.stash[1], null)
	assert_eq(_bench.picks.map(func(pick: CraftingSystem.Pick) -> String: return pick.item.id),
		["dagger_uncommon", "dagger_common"])


func test_the_free_copy_is_taken_rather_than_swapped() -> void:
	_give(["dagger_rare", "dagger_rare", "dagger_elite"])
	var twin := CraftingRecipeData.new()
	var ingredient := CraftingIngredient.new()
	ingredient.item_family = "dagger"
	ingredient.quantity = 2
	twin.ingredients = [ingredient]
	twin.result_item_id = "dagger_rare"
	_bench._recipes.append(twin)
	_bench._add_row(_bench._recipes.size() - 1)
	_bench.select(_bench._recipes.size() - 1)
	_bench.choose(0, GameManager.party.stash[2], null)
	assert_eq(_bench.picks[0].item.id, "dagger_elite")
	_bench.choose(0, GameManager.party.stash[0], null)
	assert_eq(_bench.picks.map(func(pick: CraftingSystem.Pick) -> String: return pick.item.id),
		["dagger_rare", "dagger_rare"])
