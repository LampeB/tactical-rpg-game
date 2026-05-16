class_name DungeonEventData
extends Resource
## A single event that can fire in a room or hallway.
## Rooms can hold multiple events as a weighted pool; only one fires per entry.
## Only the payload fields relevant to event_type need to be set.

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
@export var loot_table_id: String = ""

@export_group("Payload — NPC_DIALOGUE")
@export var dialogue_npc_id: String = ""

@export_group("Payload — INSPECTION")
@export_multiline var inspection_text: String = ""

@export_group("Payload — TRAP")
@export var trap_damage: int = 0
