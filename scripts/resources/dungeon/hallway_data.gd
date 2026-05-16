class_name HallwayData
extends Resource
## Defines a corridor between two rooms in a dungeon's room graph.
## Hallways are bidirectional: the party traverses the same scene in both directions.

@export_group("Identity")
@export var id: String = ""
## Path to the .tscn file for this hallway. Must contain a CameraAnchor Marker3D.
@export_file("*.tscn") var scene_path: String = ""

@export_group("Connections")
@export var from_room_id: String = ""
@export var to_room_id: String = ""
## Walk duration: SHORT ~2s, MEDIUM ~4s, LONG ~7s.
@export var length: Enums.HallwayLength = Enums.HallwayLength.MEDIUM

@export_group("Content")
## Events that can fire at the midpoint of the walk (traps, patrols, ambient discoveries).
@export var events: Array[DungeonEventData] = []

@export_group("Lock")
## If non-empty, all conditions must be true for this hallway to be passable.
@export var unlock_conditions: Array[UnlockCondition] = []
## Shown to the player when the hallway is locked. E.g. "A locked door." / "Collapsed rubble."
@export_multiline var lock_visual_description: String = ""
