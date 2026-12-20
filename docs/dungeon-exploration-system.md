# Dungeon Exploration System (2D grid map)

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.
> This page describes the 2D grid dungeon (`scenes/dungeon/`, phases 1–11, May 2026).
> The later 3D dungeon world (`scenes/dungeon_world/`) is described in
> [Dungeon World System — Design Spec](dungeon-world-system.md).

**Status:** phases 1–11 implemented (grid-based design of 2026-05-22).

## Vision

Dungeons are explorations of a physical place — a house, a cave, a ruined
temple, a forest clearing. The dungeon layer sits between the mission
briefing and any battle. The party enters by starting a quest, navigates a
grid of rooms, and the world persists across visits.

**Design pillars:**

- **Grid-based exploration** — dungeons are 2D grids; each cell is a room
- **Exploration is persistent** — what you've explored stays explored
- **Secret rooms** — some cells are hidden until a story trigger or dialog choice unlocks them
- **Combat reflects the environment** — fight scenes use the dungeon's visual context
- **Quest-driven entry** — dungeons are reached by starting a quest, not by wandering

## Dungeon structure

### The grid

A dungeon is a 2D grid where each cell is a room. Connections between cells
are explicitly authored — walls define which rooms connect. Rooms are
**standard** (visible when adjacent) or **secret** (hidden until an unlock
condition is met).

### Fog of war

- Rooms are hidden until the party reaches an adjacent explored room
- Entering a room reveals all directly adjacent cells (N/S/E/W): the player sees their type and name
- Secret rooms stay hidden even when adjacent, until unlocked

### Room types

| Type | Description |
| --- | --- |
| ENTRANCE | Starting point, always safe |
| EXIT | Returns the party to the hub |
| COMBAT | Enemy encounter — regular mobs respawn on dungeon revisit |
| BOSS | Unique fight — stays permanently cleared after defeat |
| EVENT | Scripted event: loot, NPC dialogue or inspection |
| EMPTY | No content — corridor or filler |

### Secret rooms

- **Unlock triggers:** a story flag set by a prior event, or a dialog choice with an NPC
- On unlock the room appears with a visual indicator; if the party is in the
  dungeon, a toast shows "A new path has been revealed"
- Supports quest revisits (the passage was always there, now it's accessible)

## Navigation

- The party has a **current position** on the grid
- The player can click any unexplored room **adjacent** to an explored room, or any explored room **anywhere**
- The party **animates along the shortest path** through explored rooms (auto-pathfinding)
- No pathing through unexplored territory

### Room entry

First visit: adjacent cells become visible; a COMBAT room triggers battle; an EVENT room fires its event.

Revisit: COMBAT rooms have respawned; BOSS rooms stay cleared; one-shot
events don't repeat, repeatable events may fire again.

## Persistence

| Data | Persists? | Where |
| --- | --- | --- |
| Explored rooms | Yes | DungeonState → SaveManager |
| Current party position | Yes | DungeonState → SaveManager |
| One-shot events triggered | Yes | RoomState → SaveManager |
| Boss cleared | Yes | RoomState → SaveManager |
| Secret rooms unlocked | Yes | Story flags → GameManager |
| Standard combat cleared | No — resets on revisit | Not saved |

Multiple dungeons can be in progress at once, no cap.

## Combat integration

1. A room event fires → `SceneManager.push_scene(battle.tscn, { encounter_id, dungeon_id, room_id, environment_type })`
2. The battle should load visuals from `environment_type` (matches `DungeonType`) — not implemented yet, see [Combat System](combat-system.md#planned-contextual-combat-environments)
3. The battle resolves → `SceneManager.pop_scene({ victory, is_unique })`
4. `dungeon_scene.receive_data()` → `DungeonManager.resolve_combat()`

Respawn: COMBAT `combat_cleared` resets on dungeon re-entry; BOSS
`unique_encounter_cleared` is permanent. `dungeon_scene` stores
`_last_combat_room_id` + `_last_combat_is_unique` across push/pop; battle and
loot both return `victory: bool`.

## Data architecture

All data resources extend `Resource`, stored as `.tres` in `data/dungeons/`.
Runtime state is held in memory and serialized by SaveManager.

### DungeonData

```text
id: String
display_name: String
dungeon_type: Enums.DungeonType
description: String
grid_width: int
grid_height: int
rooms: Array[RoomData]
ambient_music_key: String
unlock_conditions: Array[UnlockCondition]
```

### RoomData

```text
id: String
display_name: String
room_type: Enums.RoomType
encounter_id: String        # COMBAT / BOSS rooms — EncounterData filename (no .tres)
grid_position: Vector2i
connections: Dictionary     # "N" / "S" / "E" / "W" → neighbor room_id
is_secret: bool
unlock_condition: UnlockCondition
events: Array[DungeonEventData]
first_visit_description: String
```

### DungeonState (runtime, serialized)

```text
dungeon_id: String
current_room_id: String
explored_room_ids: Array[String]
room_states: Dictionary     # room_id → RoomState
is_complete: bool
```

### RoomState (runtime, serialized)

```text
visit_count: int
combat_cleared: bool            # resets on dungeon re-entry
unique_encounter_cleared: bool  # permanent
triggered_event_ids: Array[String]
```

## Systems architecture

### DungeonManager autoload

`scripts/autoload/dungeon_manager.gd` — manages all active dungeon states.

Signals: `dungeon_entered(dungeon_id)`, `dungeon_exited(dungeon_id)`,
`dungeon_completed(dungeon_id)`, `room_entered(dungeon_id, room_id)`.

Key methods:

- `enter_dungeon(dungeon_id)` / `exit_dungeon()`
- `get_or_create_state(dungeon_id) -> DungeonState`
- `mark_room_visited(dungeon_id, room_id)`
- `resolve_combat(dungeon_id, room_id, victory: bool, is_unique: bool)`
- `check_condition(condition: UnlockCondition) -> bool`
- `get_neighbors(dungeon_id, room_id)`, `get_visible_rooms(dungeon_id)`, `find_path(dungeon_id, from_id, to_id)` (A* through explored rooms)
- `serialize() -> Dictionary` / `deserialize(data: Dictionary)`

### Scene structure

```text
scenes/dungeon/
├── dungeon.tscn
│   ├── DungeonHUD
│   │   ├── DungeonMapUI      # Grid display with fog of war (manages the ★ party marker)
│   │   └── RoomPanel         # Interaction panel: title + description + action buttons

scripts/systems/dungeon/
├── dungeon_scene.gd
├── dungeon_map_ui.gd
└── party_marker.gd
```

### Scene flow

```text
Hub → push_scene(dungeon.tscn, { dungeon_id })
  dungeon_scene._ready(): load DungeonData, get/create DungeonState, show grid, place party

  Player clicks a room →
    pathfind through explored rooms → animate party along path → arrive → fire room entry event

  COMBAT event fires →
    push_scene(battle.tscn, { encounter_id, dungeon_id, room_id, environment_type })
    battle resolves → pop_scene({ victory, is_unique })
    receive_data() → DungeonManager.resolve_combat()

  Player clicks EXIT room → Leave/Stay confirmation → pop_scene() → back to Hub
```

EVENT rooms pick a weighted `DungeonEventData` with one-shot tracking;
INSPECTION/CLUE/TRAP and the other handlers are listed in
[Constants & Enums](constants-and-enums.md#dungeoneventtype). Without events,
the room shows `first_visit_description` on the first visit only.
`GameManager.set_flag` emits `story_flag_set`; the dungeon diffs visible rooms
and shows a toast when a secret room is revealed.

## Dungeon types

| Dungeon type | Setting | Palette | Atmosphere |
| --- | --- | --- | --- |
| HOUSE | Interior, wooden floors, furniture | Warm amber, deep shadow | Domestic unease |
| CAVE | Stone walls, stalactites, underground water | Cold blue-grey, torch orange | Claustrophobia |
| FOREST | Trees, roots, clearings | Green, muted gold, fog | Wilderness mystery |
| RUINS | Crumbling stone, collapsed arches | Dusty beige, deep purple | Grandeur decayed |
| MINE | Wooden supports, ore veins, cart tracks | Dull ochre, deep black | Industry abandoned |
| SEWER | Brick channels, grates, murky water | Sick green, brown | Filth, hidden passages |

Enums: `DungeonType` (HOUSE, CAVE, FOREST, RUINS, MINE, SEWER), `RoomType`,
`ConditionType` (STORY_FLAG, DIALOG_CHOICE).

## Integration with other systems

- **MissionData**: gains `dungeon_id: String` — a mission launch pushes `dungeon.tscn` instead of `battle.tscn` (alpha Phase 3)
- **SaveManager**: `dungeon_states` key; `DungeonManager.serialize()` / `deserialize()` on save/load
- **QuestObjective**: new types `visit_room`, `trigger_event`
- **EventBus**: `dungeon_entered`, `dungeon_exited`, `dungeon_completed`, `room_entered`

## Implementation phases

| Phase | Description | Status |
| --- | --- | --- |
| 1–3 | Data foundation, DungeonManager + SaveManager, scene shell | Done (`1607a30c`) |
| 4 | Remove the hallway model | Done (`c57af1be`) |
| 5 | Grid data model (grid size, N/S/E/W connections, secret rooms) | Done (`c8e20891`) |
| 6 | DungeonManager grid refactor (neighbors, visible rooms, A* path) | Done (`6bf683c8`) |
| 7 | Grid map UI (fog of war, icons, click to navigate) | Done (`6bf683c8`) |
| 8 | Party navigation + room entry | Done (`f4686670`) |
| 9 | Combat integration | Done (`ae97ab6c`) |
| 10 | Event rooms + secret rooms | Done |
| 11 | Persistence finalization (save v10) | Done |
