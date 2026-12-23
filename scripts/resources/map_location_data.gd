class_name MapLocationData
extends Resource
## A place of the departure table's map (docs/hub-and-missions.md, "Places").

@export_group("Identity")
@export var id: String = ""
@export var display_name: String = ""

@export_group("Map")
## Position on the map (0,0 = far left corner, 1,1 = near right corner).
@export var map_position: Vector2 = Vector2(0.5, 0.5)
## What stands there: a key of LANDMARKS in scenes/hub/departure/map_model.gd.
@export var landmark: String = ""

@export_group("Destination")
## Dungeon found there: an authored one (data/dungeons/) or a template
## (data/dungeon_templates/). Quests find their place by it. Blank when only
## missions go there (MissionData.map_location_id).
@export var dungeon_id: String = ""
