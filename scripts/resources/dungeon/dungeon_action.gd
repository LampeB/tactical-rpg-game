class_name DungeonAction
extends Resource
## A single action executed when an interactable is triggered.
## Only the fields relevant to the chosen action_type need to be set.

@export var action_type: Enums.DungeonActionType = Enums.DungeonActionType.SHOW_INSPECTION

@export_group("SET_STORY_FLAG")
@export var story_flag_key: String = ""
## Value to store. Convention: use "true" / "false" strings for boolean flags.
@export var story_flag_value: String = ""

@export_group("GIVE_CLUE")
@export var clue_id: String = ""

@export_group("UNLOCK_PATH")
@export var hallway_id: String = ""

@export_group("SPAWN_ENCOUNTER")
@export var encounter_id: String = ""

@export_group("START_DIALOGUE")
@export var dialogue_npc_id: String = ""

@export_group("GIVE_ITEM / GIVE_GOLD")
@export var item_id: String = ""
@export var gold_amount: int = 0

@export_group("SHOW_INSPECTION")
@export_multiline var inspection_text: String = ""
