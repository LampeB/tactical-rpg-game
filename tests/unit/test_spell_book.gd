extends GutTest
## Spell recipes: an item and the gems linked to it (docs/spell-recipes.md).

const HERO := "mage"

var _party: Party
var _bag: GridInventory


func before_each() -> void:
	GameManager.new_game()
	_party = GameManager.party
	var template := GridTemplate.new()
	template.width = 9
	template.height = 9
	_bag = GridInventory.new(template)
	_party.grid_inventories[HERO] = _bag
	_party.known_recipes.clear()
	_party.unseen_recipes.clear()


# --- The table --------------------------------------------------------------

func test_every_recipe_names_a_skill_an_item_and_gems_that_exist() -> void:
	for recipe in SpellBook.get_recipes():
		assert_not_null(recipe.skill)
		assert_gt(recipe.get_gem_count(), 0, recipe.skill.id)
		for item in SpellBook.get_ingredients(recipe):
			assert_not_null(item, recipe.skill.id)


func test_every_skill_file_has_exactly_one_recipe() -> void:
	var made: Array = SpellBook.get_recipes().map(func(r: SpellRecipe) -> String: return r.skill.id)
	for file in DirAccess.get_files_at("res://data/skills"):
		assert_eq(made.count(file.get_basename()), 1, file)


func test_a_stronger_step_needs_all_that_the_one_before_needs() -> void:
	var before: Dictionary = {}
	for recipe in SpellBook.get_recipes():
		var weaker: SpellRecipe = before.get(recipe.line)
		before[recipe.line] = recipe
		if weaker == null:
			continue
		assert_eq(recipe.item_categories, weaker.item_categories, recipe.skill.id)
		assert_gt(recipe.get_gem_count(), weaker.get_gem_count(), recipe.skill.id)
		for family in weaker.gems:
			assert_true(recipe.gems.get(family, 0) >= weaker.gems[family], recipe.skill.id)


# --- What a backpack makes --------------------------------------------------

func test_a_gem_linked_to_the_right_item_makes_the_spell() -> void:
	_place("staff_common", Vector2i(5, 3))
	_place("fire_gem_common", Vector2i(5, 7))  # its reach goes up
	assert_eq(_ids(), ["fire_bolt"])


func test_the_same_gem_out_of_reach_makes_nothing() -> void:
	_place("staff_common", Vector2i(5, 3))
	_place("fire_gem_common", Vector2i(4, 7))
	assert_eq(_ids(), [])


func test_the_right_gem_on_another_item_makes_nothing() -> void:
	_place("sword_common", Vector2i(4, 3))
	_place("fire_gem_common", Vector2i(4, 5))
	assert_eq(_ids(), [])


func test_armor_is_not_taken_for_a_sword() -> void:
	_place("leather_chestplate_common", Vector2i(4, 3))
	_link("power_gem_common", 1)
	assert_eq(_ids(), [])


func test_the_rarity_of_the_gem_does_not_matter() -> void:
	_place("staff_common", Vector2i(5, 3))
	_place("fire_gem_rare", Vector2i(5, 7))
	assert_eq(_ids(), ["fire_bolt"])


func test_only_the_strongest_step_can_be_cast() -> void:
	_place("sword_common", Vector2i(4, 3))
	_link("power_gem_common", 2)
	assert_eq(_ids(), ["slash_ii"])
	assert_eq(SpellBook.get_assembled(_bag).size(), 2)


func test_gems_on_two_items_do_not_add_up() -> void:
	_place("sword_common", Vector2i(1, 1))
	_link("power_gem_common", 1)
	_place("sword_common", Vector2i(7, 6))
	_link("power_gem_common", 1)
	assert_eq(_ids(), ["slash"])


func test_progress_counts_only_the_gems_the_recipe_needs() -> void:
	_place("staff_common", Vector2i(5, 3))
	_link("thunder_gem_common", 1)
	_link("ice_gem_common", 1)
	var progress: Dictionary = SpellBook.get_progress(_bag, _recipe("chain_lightning"))
	assert_eq(progress["item"].item_data.id, "staff_common")
	assert_eq(progress["linked"], {"thunder_gem": 1})


func test_a_hero_casts_what_the_backpack_makes() -> void:
	_place("staff_common", Vector2i(5, 3))
	_place("fire_gem_common", Vector2i(5, 7))
	var skills: Array = HeroStats.entity_of(HERO).get_available_skills()
	assert_true(_recipe("fire_bolt").skill in skills)


# --- What a hero knows ------------------------------------------------------

func test_assembling_teaches_the_recipe_once_and_says_so() -> void:
	watch_signals(EventBus)
	_place("staff_common", Vector2i(5, 3))
	_place("fire_gem_common", Vector2i(5, 7))
	EventBus.inventory_changed.emit(HERO)
	EventBus.inventory_changed.emit(HERO)
	assert_signal_emit_count(EventBus, "spells_discovered", 1)
	assert_true(_party.knows_recipe(HERO, _recipe("fire_bolt")))
	assert_false(_party.knows_recipe("warrior", _recipe("fire_bolt")))
	assert_eq(_party.unseen_recipes[HERO], ["fire_bolt"])


func test_a_change_of_nobody_in_particular_reaches_every_hero() -> void:
	_place("staff_common", Vector2i(5, 3))
	_place("fire_gem_common", Vector2i(5, 7))
	EventBus.inventory_changed.emit("")
	assert_true(_party.knows_recipe(HERO, _recipe("fire_bolt")))


func test_a_recipe_taken_apart_stays_known_but_cannot_be_cast() -> void:
	_place("staff_common", Vector2i(5, 3))
	var gem: GridInventory.PlacedItem = _place("fire_gem_common", Vector2i(5, 7))
	EventBus.inventory_changed.emit(HERO)
	_bag.remove_item(gem)
	assert_eq(_ids(), [])
	assert_true(_party.knows_recipe(HERO, _recipe("fire_bolt")))


func test_a_new_game_starts_with_the_recipes_of_the_starting_gear() -> void:
	GameManager.new_game()
	for id in GameManager.party.roster:
		for assembly in SpellBook.get_assembled(GameManager.party.grid_inventories[id]):
			assert_true(GameManager.party.knows_recipe(id, assembly.recipe))
	assert_true(GameManager.party.knows_recipe(HERO, _recipe("heal_minor")), "the mage starts with a spell")
	assert_true(GameManager.party.unseen_recipes.is_empty())


# --- Helpers ----------------------------------------------------------------

func _place(id: String, at: Vector2i) -> GridInventory.PlacedItem:
	var placed: GridInventory.PlacedItem = _bag.place_item(ItemDatabase.get_item(id), at, 0)
	assert_not_null(placed, "%s fits" % id)
	return placed


## Puts gems where they reach the item placed last that is not a gem.
func _link(id: String, count: int) -> void:
	var gem: ItemData = ItemDatabase.get_item(id)
	var target: GridInventory.PlacedItem = null
	for placed in _bag.get_all_placed_items():
		if placed.item_data.item_type != Enums.ItemType.MODIFIER:
			target = placed
	for _i in range(count):
		assert_true(_link_one(gem, target), "%s linked" % id)


func _link_one(gem: ItemData, target: GridInventory.PlacedItem) -> bool:
	for cell in _bag.grid_template.get_active_cells():
		for rotation in range(4):
			var placed: GridInventory.PlacedItem = _bag.place_item(gem, cell, rotation)
			if placed and placed in _bag.get_modifiers_affecting(target):
				return true
			if placed:
				_bag.remove_item(placed)
	return false


func _ids() -> Array:
	return SpellBook.get_castable_skills(_bag).map(func(s: SkillData) -> String: return s.id)


func _recipe(skill_id: String) -> SpellRecipe:
	for recipe in SpellBook.get_recipes():
		if recipe.skill.id == skill_id:
			return recipe
	return null
