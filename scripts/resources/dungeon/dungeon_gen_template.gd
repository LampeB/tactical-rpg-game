class_name DungeonGenTemplate
extends Resource
## Full configuration for one procedurally-generated dungeon "flavor" — a
## repeatable Guild Board Task or a one-off side mission. One .tres per
## template under data/dungeon_templates/, looked up by filename (without
## extension) as the QuestData.dungeon_template / MapLocationData.dungeon_id
## value. DungeonGenerator.generate() reads this to build a DungeonData.

@export_group("Identity")
@export var display_name: String = ""
@export var dungeon_type: Enums.DungeonType = Enums.DungeonType.CAVE
@export var description: String = ""
## Names drawn (without replacement) for spine/branch rooms as they're placed.
@export var room_names: Array[String] = []

@export_group("Spine")
## The corridor of junction rooms connecting the entrance to the dungeon's
## far end — length is rolled once per run between these bounds.
@export_range(2, 12, 1) var spine_min: int = 4
@export_range(2, 12, 1) var spine_max: int = 6

@export_group("Quest Content - Combat")
## Number of spine junction rooms converted to guaranteed COMBAT encounters.
@export var quest_combats: int = 0
## Encounter ids cycled across quest_combats rooms and large-room combat cells.
@export var encounters: Array[String] = []
## Non-empty = a BOSS room is appended past the spine's east end.
@export var boss_encounter: String = ""

@export_group("Quest Content - Collect")
@export var collect_item: String = ""
@export var collect_total: int = 0
## EVENT rooms the collect_total is spread across.
@export var collect_rooms: int = 0

@export_group("Branch Rooms")
## Declarative always/never/random room placement off the spine.
@export var room_manifest: Array[DungeonGenRoomEntry] = []
@export_range(0.0, 1.0, 0.05) var large_room_chance: float = 0.0
## A locked VAULT + its key BLESSING event, paired automatically when rolled.
@export_range(0.0, 1.0, 0.05) var vault_chance: float = 0.0
