class_name DungeonEventData
extends Resource
## A single event that can fire in a room or hallway.
## Rooms can hold multiple events as a weighted pool; only one fires per entry.
## Only the payload fields relevant to event_type need to be set.

const _ChoiceOption := preload("res://scripts/resources/dungeon/dungeon_choice_option.gd")

@export_group("Identity")
@export var id: String = ""
@export var event_type: Enums.DungeonEventType = Enums.DungeonEventType.NONE

@export_group("Pool")
## Relative weight when this event is part of a random pool. Higher = more likely.
@export var weight: float = 1.0
## If true, this event fires at most once and is then recorded as triggered.
@export var one_shot: bool = true

@export_group("Conditions")
## All conditions must be true for this event to be eligible.
@export var conditions: Array[UnlockCondition] = []

@export_group("Payload — ENCOUNTER / UNIQUE_ENCOUNTER")
@export var encounter_id: String = ""

@export_group("Payload — CLUE")
@export var clue_id: String = ""

@export_group("Payload — LOOT")
@export var loot_table: LootTable = null

@export_group("Payload — NPC_DIALOGUE")
@export var dialogue_npc_id: String = ""

@export_group("Payload — INSPECTION")
@export_multiline var inspection_text: String = ""

@export_group("Payload — TRAP")
@export var trap_damage: int = 0

@export_group("Payload — ADD_ITEM")
## Item ID to give to the party (Party.receive).
@export var add_item_id: String = ""
## How many copies to add (default 1).
@export var add_item_quantity: int = 1

@export_group("Payload — UNLOCK_RECIPE")
## Story flag key to set true — must match the unlock_flag on the CraftingRecipeData.
@export var unlock_recipe_flag: String = ""
## Display name of the recipe shown in the discovery panel.
@export var unlock_recipe_name: String = ""

@export_group("Payload — CHOICE")
## Prompt shown above the choice buttons.
@export_multiline var choice_prompt: String = ""
## Up to 3 options; each has a label and a list of DungeonActions to execute.
@export var choice_options: Array[_ChoiceOption] = []

@export_group("Payload — BLESSING")
## Flavour text shown when the party touches the shrine/font.
@export_multiline var blessing_text: String = ""
## Optional story flag set when the blessing is received.
@export var blessing_flag: String = ""

@export_group("Payload — HIDDEN_PASSAGE")
## Description shown when the passage is discovered.
@export_multiline var passage_text: String = ""
## Story flag set to record the discovery (can gate doors/shortcuts elsewhere).
@export var passage_flag: String = ""
