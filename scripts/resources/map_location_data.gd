class_name MapLocationData
extends Resource
## Defines a pin on the Travel Map.
## Pins are loaded from data/map_locations/*.tres and displayed on the Travel Map scene.

@export_group("Identity")
@export var id: String = ""
@export var display_name: String = ""

@export_group("Map")
## Normalised position on the map canvas (0,0 = top-left, 1,1 = bottom-right).
@export var map_position: Vector2 = Vector2(0.5, 0.5)

@export_group("Destination")
## Authored dungeon ID to launch on click. Blank if this is a town.
@export var dungeon_id: String = ""
## Scene path to push for town destinations. Blank if this is a dungeon.
@export var town_scene_path: String = ""

@export_group("Activation")
## If true the pin is always shown and clickable (permanent towns, etc.).
@export var always_active: bool = false
## Quest ID that controls whether this pin is shown.
@export var activating_quest_id: String = ""
## Phase indices of activating_quest_id during which this pin is hot (clickable).
## Empty = active during all phases of that quest.
@export var activating_phase_indices: Array[int] = []
