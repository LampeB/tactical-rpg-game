class_name DungeonGenRoomEntry
extends Resource
## One row in a DungeonGenTemplate's room_manifest: declares whether a given
## special-room type is placed in a procedurally generated dungeon, and how.
##
## ALWAYS places every copy (best-effort — skipped only if no free branch
## slot exists). NEVER never places it, regardless of count — lets a template
## disable a room type without deleting the entry. RANDOM rolls `chance`
## independently for each of `count` copies.

@export var room_type: Enums.RoomType = Enums.RoomType.REST
@export var generation_mode: Enums.GenerationMode = Enums.GenerationMode.RANDOM

## How many copies to attempt. ALWAYS and RANDOM both respect this; NEVER ignores it.
@export_range(1, 6, 1) var count: int = 1

## Probability [0,1] each copy is placed. Only used when generation_mode == RANDOM.
@export_range(0.0, 1.0, 0.05) var chance: float = 0.5

## NpcDatabase id to populate onto a placed room's npc_ids. Only used when
## room_type == NPC — ignored otherwise.
@export var npc_id: String = ""
