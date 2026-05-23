class_name DungeonData
extends Resource
## Defines a complete dungeon: its room graph, all content, and availability conditions.
## Stored as a .tres file in data/dungeons/. Hand-authored or generated via the layout tool.

@export_group("Identity")
@export var id: String = ""
@export var display_name: String = ""
@export var dungeon_type: Enums.DungeonType = Enums.DungeonType.HOUSE
@export_multiline var description: String = ""

@export_group("Structure")
## ID of the room where the party starts. Always "room_0" for generated dungeons.
@export var entry_room_id: String = ""
@export var grid_width: int = 0
@export var grid_height: int = 0
@export var rooms: Array[RoomData] = []

@export_group("Completion")
## All conditions must be true for the dungeon to be marked complete.
@export var completion_conditions: Array[UnlockCondition] = []

@export_group("Availability")
## All conditions must be true for this dungeon to appear as a destination.
## Leave empty for dungeons that are always available (e.g. starting mission dungeons).
@export var unlock_conditions: Array[UnlockCondition] = []

@export_group("Audio")
## AudioManager key for the dungeon's ambient music track.
@export var ambient_music_key: String = ""
