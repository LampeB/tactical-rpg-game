class_name DungeonDealData
extends Resource
## Defines one item offered in an ITEM_DEAL room.
## Set cost_type and fill in the corresponding cost fields.

@export_group("Offer")
## ID of the ItemData offered in exchange for the cost.
@export var offered_item_id: String = ""

@export_group("Cost")
@export var cost_type: Enums.DealCostType = Enums.DealCostType.GOLD

## GOLD cost: gold deducted on accept.
@export var gold_cost: int = 100

## ITEM_TYPE cost: player must sacrifice one item of this type carried in a backpack.
@export var required_item_type: Enums.ItemType = Enums.ItemType.CONSUMABLE

## STAT cost: which CharacterData stat to reduce permanently on the chosen character.
@export var stat_to_reduce: Enums.Stat = Enums.Stat.MAX_HP
## STAT cost: flat amount to subtract from the chosen stat.
@export var stat_reduction: int = 10
