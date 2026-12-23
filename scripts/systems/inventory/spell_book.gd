class_name SpellBook
extends RefCounted
## Reads a backpack as spells: which recipes are assembled in it
## (docs/spell-recipes.md).

const _TABLE_PATH := "res://data/spell_recipes.tres"
const _GEM_MARK := "_gem"
const _EXAMPLES := {
	Enums.EquipmentCategory.SWORD: "sword_common",
	Enums.EquipmentCategory.MACE: "mace_common",
	Enums.EquipmentCategory.BOW: "bow_common",
	Enums.EquipmentCategory.STAFF: "staff_common",
	Enums.EquipmentCategory.DAGGER: "dagger_common",
	Enums.EquipmentCategory.SHIELD: "shield_common",
	Enums.EquipmentCategory.AXE: "axe_common",
}


## A recipe assembled in a backpack: the item and the gems that make it.
class Assembly:
	var recipe: SpellRecipe
	var item: GridInventory.PlacedItem
	var gems: Array[GridInventory.PlacedItem] = []


static var _table: SpellRecipeTable = null


static func get_recipes() -> Array[SpellRecipe]:
	if _table == null:
		_table = load(_TABLE_PATH) as SpellRecipeTable
	return _table.recipes


## "fire_gem" for "fire_gem_rare"; "" for what is not a gem.
static func get_gem_family(item: ItemData) -> String:
	var mark: int = item.id.find(_GEM_MARK)
	if item.item_type != Enums.ItemType.MODIFIER or mark < 0:
		return ""
	return item.id.substr(0, mark + _GEM_MARK.length())


## An item that stands for a whole category or gem family in a picture.
static func get_example_item(category: Enums.EquipmentCategory) -> ItemData:
	return ItemDatabase.get_item(_EXAMPLES.get(category, ""))


static func get_example_gem(family: String) -> ItemData:
	return ItemDatabase.get_item(family + "_common")


## Pictures of a recipe: its item, then each gem.
static func get_ingredients(recipe: SpellRecipe) -> Array[ItemData]:
	var items: Array[ItemData] = [get_example_item(recipe.item_categories[0])]
	for family in recipe.gems:
		for _i in range(int(recipe.gems[family])):
			items.append(get_example_gem(family))
	return items


## "Mace or Axe".
static func describe_item(recipe: SpellRecipe) -> String:
	var names: PackedStringArray = []
	for category in recipe.item_categories:
		names.append(Enums.get_equipment_category_name(category))
	return " or ".join(names)


## Every recipe assembled in the backpack, once each, in the table's order.
static func get_assembled(inventory: GridInventory) -> Array[Assembly]:
	var found: Dictionary = {}  # SpellRecipe -> Assembly
	for placed in inventory.get_all_placed_items():
		if placed.item_data.item_type != Enums.ItemType.ACTIVE_TOOL:
			continue
		for assembly in get_assembled_on(inventory, placed):
			if not found.has(assembly.recipe):
				found[assembly.recipe] = assembly
	var result: Array[Assembly] = []
	for recipe in get_recipes():
		if found.has(recipe):
			result.append(found[recipe])
	return result


## The recipes that one item of the backpack makes with the gems linked to it.
static func get_assembled_on(inventory: GridInventory, item: GridInventory.PlacedItem) -> Array[Assembly]:
	var result: Array[Assembly] = []
	var linked: Dictionary = {}  # family -> Array of PlacedItem
	for gem in inventory.get_modifiers_affecting(item):
		var family: String = get_gem_family(gem.item_data)
		if not linked.has(family):
			linked[family] = []
		linked[family].append(gem)
	if linked.is_empty():
		return result
	for recipe in get_recipes():
		if recipe.accepts_item(item.item_data) and _has_gems(linked, recipe):
			result.append(_make_assembly(recipe, item, linked))
	return result


## How far the backpack is from a recipe: {"item": the PlacedItem closest to it or
## null, "linked": {gem family: how many of the needed gems are linked to it}}.
static func get_progress(inventory: GridInventory, recipe: SpellRecipe) -> Dictionary:
	var best: Dictionary = {"item": null, "linked": {}}
	var best_count: int = -1
	for placed in inventory.get_all_placed_items():
		if not recipe.accepts_item(placed.item_data):
			continue
		var linked: Dictionary = {}
		var count: int = 0
		for gem in inventory.get_modifiers_affecting(placed):
			var family: String = get_gem_family(gem.item_data)
			if linked.get(family, 0) < int(recipe.gems.get(family, 0)):
				linked[family] = linked.get(family, 0) + 1
				count += 1
		if count > best_count:
			best_count = count
			best = {"item": placed, "linked": linked}
	return best


## Without the recipes that a stronger one of the same line replaces.
static func keep_strongest(assemblies: Array[Assembly]) -> Array[Assembly]:
	var by_line: Dictionary = {}  # line -> Assembly; the table goes up in strength
	for assembly in assemblies:
		by_line[assembly.recipe.line] = assembly
	return assemblies.filter(func(a: Assembly) -> bool: return by_line[a.recipe.line] == a)


## The spells a hero can cast in a fight with this backpack.
static func get_castable_skills(inventory: GridInventory) -> Array[SkillData]:
	var skills: Array[SkillData] = []
	for assembly in keep_strongest(get_assembled(inventory)):
		skills.append(assembly.recipe.skill)
	return skills


static func _has_gems(linked: Dictionary, recipe: SpellRecipe) -> bool:
	for family in recipe.gems:
		if not linked.has(family) or linked[family].size() < int(recipe.gems[family]):
			return false
	return true


static func _make_assembly(recipe: SpellRecipe, item: GridInventory.PlacedItem, linked: Dictionary) -> Assembly:
	var assembly := Assembly.new()
	assembly.recipe = recipe
	assembly.item = item
	for family in recipe.gems:
		for i in range(int(recipe.gems[family])):
			assembly.gems.append(linked[family][i])
	return assembly
