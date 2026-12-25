class_name MissionData
extends Resource
## Defines a mission shown on the departure table.
## A mission is a procedural dungeon run (dungeon_template) that ends in a
## boss fight (encounter_path). The mission is complete when the party leaves
## the dungeon after defeating that boss. See docs/hub-and-missions.md.

@export_group("Identity")
@export var id: String = ""
@export var display_name: String = ""
@export_multiline var summary: String = ""

@export_group("Difficulty")
## Difficulty hint shown as "Difficulty N" (there are no hero levels).
## Does not affect generation.
@export_range(1, 20) var recommended_level: int = 1
## Boss encounter: an EncounterData .tres under res://data/encounters/. It
## becomes the BOSS room of the mission's dungeon; beating it opens the exit.
@export_file("*.tres") var encounter_path: String = ""
## Enemy-count range shown as a difficulty hint, and the random
## fallback range of MissionLauncher.resolve_encounter(). Inclusive.
@export_range(1, 10) var enemy_count_min: int = 1
@export_range(1, 10) var enemy_count_max: int = 5

@export_group("Dungeon")
## DungeonGenTemplate id (file name under res://data/dungeon_templates/,
## without .tres). Each run generates a fresh dungeon from it.
@export var dungeon_template: String = ""
## Where the mission takes place on the departure map: a MapLocationData id
## (data/map_locations/).
@export var map_location_id: String = ""

@export_group("Unlock")
## Missions that must be completed before this one shows as available on the
## departure table. Empty = available from the start. See docs/hub-and-missions.md.
@export var required_missions: Array[String] = []
## Extra gates (story flags, clues), all required. Checked with
## DungeonManager.check_condition, like dungeon events. Use STORY_FLAG or
## HAS_CLUE: ROOM_VISITED needs an open dungeon, so it never passes in the hub.
@export var unlock_conditions: Array[UnlockCondition] = []

@export_group("Rewards")
## Gold given once, when the mission is first completed (on top of the gold
## the dungeon's fights drop). There is no XP: progression is bought with
## gold (docs/decisions/2026-12-21-no-xp-progression-by-gold.md).
@export var gold_reward: int = 0
## Items given once with the gold. Every mission gives a Spatial Rune, which opens the
## next bag of a hero (docs/decisions/2026-12-25-bag-rune-from-mission-bosses.md).
@export var reward_items: Array[ItemData] = []
