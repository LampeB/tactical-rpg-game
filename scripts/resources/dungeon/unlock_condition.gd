class_name UnlockCondition
extends Resource
## A single condition gate used on events, interactables, hallways, and dungeon availability.
## Set negated = true to require the condition to NOT be met.

@export var condition_type: Enums.ConditionType = Enums.ConditionType.STORY_FLAG
@export var negated: bool = false

@export_group("STORY_FLAG")
## Key to look up in GameManager.story_flags.
@export var story_flag_key: String = ""
## Required value. Leave empty to just require the key to exist (truthy check).
@export var story_flag_value: String = ""

@export_group("HAS_CLUE")
@export var clue_id: String = ""

@export_group("ROOM_VISITED")
@export var room_id: String = ""
@export var min_visit_count: int = 1
