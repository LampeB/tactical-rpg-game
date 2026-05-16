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
## IDs of hallways that connect to this room (populated by DungeonData or the generator).
@export var connection_ids: Array[String] = []

@export_group("Content")
## Events evaluated on room entry. Single entry = fixed event; multiple entries = weighted pool.
@export var events: Array[DungeonEventData] = []
## Interactable objects present in this room.
@export var interactables: Array[InteractableData] = []

@export_group("Audio")
## Room-level audio override. Leave empty to use the dungeon's ambient audio.
@export var ambient_audio_key: String = ""

@export_group("Map")
## Position on the dungeon map UI in pixels. Set by the procedural generator or manually.
@export var map_position: Vector2 = Vector2.ZERO
