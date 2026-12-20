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
## Encounter resource ID (filename without .tres) used when room_type is COMBAT, BOSS, or CHALLENGE.
@export var encounter_id: String = ""
## Events evaluated on room entry. Single entry = fixed event; multiple entries = weighted pool.
@export var events: Array[DungeonEventData] = []

@export_group("Special Room — REST / CURE")
## REST: fraction of max HP restored on use (1.0 = full heal). Ignored by CURE rooms.
@export_range(0.0, 1.0, 0.05) var heal_percent: float = 0.5

@export_group("Special Room — VAULT")
## Story flag (GameManager) that acts as the vault key. Empty = always locked.
@export var vault_key_flag: String = ""

@export_group("Special Room — ITEM_DEAL")
## Deals offered in this room. If empty, deals are generated randomly on entry.
@export var deal_entries: Array[DungeonDealData] = []

@export_group("Special Room — PASSAGE")
## Room ID this passage teleports the party to. Must be a room in the same dungeon.
@export var passage_target_room_id: String = ""

@export_group("Special Room — NPC")
## IDs of NPCs present in this room (from NpcDatabase).
@export var npc_ids: Array[String] = []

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
## For multi-cell rooms this is the room's north-west (top-left) cell.
@export var grid_position: Vector2i = Vector2i.ZERO
## Grid cells this room occupies, extending east (+x) and south (+y) from
## grid_position. (1,1) = standard single-cell room.
@export var footprint: Vector2i = Vector2i(1, 1)

@export_group("Embedded Combat Cells")
## Combat encounters bound to specific cells inside a multi-cell room.
## The player sees the room revealed; stepping onto an uncleared cell's tile
## triggers its encounter. Room-level encounter_id is unaffected.
@export var combat_cells: Array[DungeonCombatCellData] = []
