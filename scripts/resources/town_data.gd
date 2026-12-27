class_name TownData
extends MapLocationData
## A town the party can walk in (docs/hub-and-missions.md, "Towns"). It is a
## place of the map too; `dungeon_id` stays blank.

@export_group("Town")
## Told on the departure table.
@export_multiline var summary: String = ""
@export_file("*.tscn") var scene_path: String = ""
## Missions to complete before the first journey there.
@export var required_missions: Array[String] = []
