class_name QuestPhaseData
extends Resource
## One phase of a multi-phase quest.
## When QuestData.phases is non-empty, objectives/rewards/dungeon_template
## on the parent QuestData are ignored — each phase supplies its own.

@export_group("Identity")
@export var phase_id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""

@export_group("Objectives")
@export var objectives: Array[QuestObjective] = []

@export_group("Rewards")
@export var reward_gold: int = 0
@export var reward_items: Array[ItemData] = []
@export var reward_xp: int = 0

@export_group("World")
## Authored dungeon ID (.tres filename without extension) or procedural template key.
@export var dungeon_template: String = ""
## ID of the MapLocationData pin that becomes active during this phase.
@export var map_destination_id: String = ""
