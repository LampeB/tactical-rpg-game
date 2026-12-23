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
	_bench.choose(0, item, null)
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
