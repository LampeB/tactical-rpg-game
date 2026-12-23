class_name SpellRecipe
extends Resource
## How a spell is made in a backpack: one item, and the gems linked to it.

@export var skill: SkillData
## The item is a weapon or a shield of one of these categories.
@export var item_categories: Array[Enums.EquipmentCategory] = []
## Gem family ("fire_gem", any rarity) -> how many are linked to the item.
@export var gems: Dictionary = {}
## Recipes of the same line are steps of one spell (Fire Bolt I, II, III): only
## the strongest one assembled can be cast. Steps go up in the table's order.
@export var line: String = ""


func get_gem_count() -> int:
	var count: int = 0
	for family in gems:
		count += int(gems[family])
	return count


func accepts_item(item: ItemData) -> bool:
	return item.item_type == Enums.ItemType.ACTIVE_TOOL and item.category in item_categories
