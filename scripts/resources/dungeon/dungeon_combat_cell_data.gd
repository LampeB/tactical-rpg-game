class_name DungeonCombatCellData
extends Resource
## One embedded combat cell inside a multi-cell room.
## The player sees the room fully revealed; stepping onto this cell's tile
## triggers the encounter via DungeonCombatBridge, arena-centred on the cell.

## Local cell coordinates within the room's footprint (0,0 = the room's
## grid_position cell; +x east, +y south).
@export var cell: Vector2i = Vector2i.ZERO

## Encounter started when the player steps onto the cell. Empty = inert cell.
@export var encounter_id: String = ""

## Reserved for the future roaming/patrol system: local cells the enemy
## group walks between while unaggroed. Read by no system yet — authoring
## data here is forward-compatible by design.
@export var patrol_waypoints: Array[Vector2i] = []
