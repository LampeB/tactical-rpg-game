class_name RoomData
extends Resource
## Defines a single room in a dungeon's room graph.

@export_group("Identity")
@export var id: String = ""
@export var display_name: String = ""
@export var room_type: Enums.RoomType = Enums.RoomType.EVENT
## Path to the .tscn file for this room. Must contain a CameraAnchor Marker3D.
@export_file("*.tscn") var scene_path: String = ""
## Shown as a text overlay the first time the party enters this room.
@export_multiline var first_visit_description: String = ""

@export_group("Connections")
## Keys: "N" / "S" / "E" / "W" — values: neighbor room_id String.
@export var connections: Dictionary = {}

@export_group("Content")
## Encounter resource ID (filename without .tres) used when room_type is COMBAT or BOSS.
@export var encounter_id: String = ""
## Events evaluated on room entry. Single entry = fixed event; multiple entries = weighted pool.
@export var events: Array[DungeonEventData] = []

@export_group("Secret")
## Hidden in fog of war until unlock_condition is satisfied.
@export var is_secret: bool = false
## Condition that reveals this room. Null means always visible.
@export var unlock_condition: Resource = null

@export_group("Audio")
## Room-level audio override. Leave empty to use the dungeon's ambient audio.
@export var ambient_audio_key: String = ""

@export_group("Map")
## Grid cell position (column, row) within the dungeon grid.
@export var grid_position: Vector2i = Vector2i.ZERO
