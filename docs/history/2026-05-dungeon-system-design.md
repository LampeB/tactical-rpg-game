# Dungeon Exploration System — Design Document

> **Historical** (moved here on 2026-12-19). Context only, not authoritative:
> see [docs/README.md](../README.md) for the current documentation.

> **Status:** Design phase — not yet implemented
> **Created:** 2026-05-16
> **Author:** Design session with Claude

---

## Table of Contents

1. [Vision & Concept](#1-vision--concept)
2. [Visual Design](#2-visual-design)
3. [Player Experience](#3-player-experience)
4. [Dungeon Structure](#4-dungeon-structure)
5. [Navigation & Movement](#5-navigation--movement)
6. [Event System](#6-event-system)
7. [Investigation & Clue System](#7-investigation--clue-system)
8. [Combat Integration](#8-combat-integration)
9. [Persistence Model](#9-persistence-model)
10. [Data Architecture](#10-data-architecture)
11. [Systems Architecture](#11-systems-architecture)
12. [UI & HUD](#12-ui--hud)
13. [Integration with Existing Systems](#13-integration-with-existing-systems)
14. [Content Authoring](#14-content-authoring)
15. [Implementation Phases](#15-implementation-phases)
16. [Procedural Layout Generator](#16-procedural-layout-generator)

---

## 1. Vision & Concept

### 1.1 Core Idea

Missions are not simply "go fight enemies". They are **explorations of a physical place** — a house, a cave, a ruined temple, a forest clearing. The player walks through that place, discovers it room by room, and encounters its contents: enemies to fight, clues to find, objects to interact with, events to resolve.

The dungeon layer sits between the mission briefing and any given battle. It is the connective tissue of the game's narrative: the place where investigation, discovery, and tension live.

### 1.2 Key Design Pillars

- **Place matters.** Each dungeon is a specific, authored location with a visual identity, not a generic procedural level. A house feels like a house. A cave feels like a cave.
- **Exploration is persistent.** What you have seen and done in a dungeon stays done. You can leave, do something else, and come back exactly where you left off.
- **Dungeons talk to each other.** A clue found in one dungeon unlocks something in another. The investigation spans the world, not just one location.
- **Combat is a consequence of exploration, not the goal.** Some rooms have enemies. Most have something else. The player never knows in advance.
- **Discovery is the reward.** Finding a new room, a new clue, a new path — these feel significant. The dungeon map grows as you explore it.

### 1.3 Inspirations

- **Darkest Dungeon** — party walking through corridors, room-by-room discovery, atmospheric dread, event rooms at nodes
- **Bravely Default 2** — 2.5D diorama visual style, fixed camera per area, 3D environments that feel like painted stages
- **Mystery/investigation games** — clues that reference other places, objects that only make sense after you find the key, cross-location deduction

---

## 2. Visual Design

### 2.1 Rendering Approach: 2.5D Diorama

Each dungeon section (room or hallway) is a **3D scene with a fixed, pre-set camera**. The camera is positioned and angled to create the Bravely Default 2 diorama effect: the environment looks like a painted stage, the party moves through it as small figures.

Key camera properties per section:
- Fixed position and rotation — no player camera control within a section
- Perspective projection (not orthographic) to preserve depth
- Camera is placed slightly above and to the side, looking inward
- Near-plane cropping cuts off the foreground "fourth wall"
- Each room/hallway has its own authored camera position in its scene file

Transitions between sections: **smooth interpolation**. When the party moves from a hallway into a room, the camera glides from the hallway's position to the room's position over ~0.5 seconds. Not a hard cut.

### 2.2 Dungeon Types & Visual Identity

Each dungeon type has a distinct visual palette and asset set:

| Type | Setting | Palette | Atmosphere |
|---|---|---|---|
| `house` | Interior rooms, wooden floors, furniture | Warm amber, deep shadow | Domestic unease, hidden secrets |
| `cave` | Stone walls, stalactites, underground water | Cold blue-grey, torch orange | Claustrophobia, ancient danger |
| `forest` | Trees, roots, clearings, overgrown ruins | Green, muted gold, fog | Wilderness, overgrown mystery |
| `ruins` | Crumbling stone, collapsed arches, exposed sky | Dusty beige, deep purple shadow | Grandeur decayed, lost civilization |
| `mine` | Wooden supports, ore veins, cart tracks | Dull ochre, deep black | Industry abandoned, dark work |
| `sewer` | Brick channels, grates, murky water | Sick green, brown, dim lantern | Filth, hidden passage |

### 2.3 Lighting

- Each dungeon type has a base `WorldEnvironment` and `DirectionalLight3D` preset
- Rooms can override the base with their own lighting nodes (a room with a fireplace has warm point lights; a cave has no ambient, only placed torches)
- Hallways use the dungeon's ambient lighting only
- Light baking is not used (runtime only, given dynamic state)

### 2.4 Party Representation

In the dungeon, the party is represented by a **compact group of 3D character models** that move together as a unit. They walk in a loose formation (not a strict line). The lead character is whoever is first in the squad order.

In rooms, the party stops at the room entrance and waits while the player interacts with the room contents. Party members react via idle animations.

---

## 3. Player Experience

### 3.1 Complete Investigation Example: "The Blackwood Inheritance"

This is the design's reference scenario. It spans two dungeons.

**Mission selected:** "Blackwood Inheritance" — investigate the death of a wealthy merchant.

**Dungeon A: Blackwood House**
- Player enters at the front door (entrance room).
- Explores the ground floor: living room, kitchen, study, servant's quarters.
- In the study: finds a **clue** — a letter referencing a meeting at "the old cave by the mill".
- In the servant's quarters: a **combat room** — a hired thug left to discourage investigators.
- After clearing the thug: finds a **key** on his body.
- Upstairs: master bedroom (locked — requires key found downstairs). Now accessible.
- In the master bedroom: finds the **body**, and a **journal entry** mentioning a hidden compartment in the parlour behind the green painting.
- Player notes this but the parlour has been explored. They remember there was a painting there.
- Player navigates back to the parlour. They can now **interact with the green painting** (previously it was just scenery — the condition to unlock the interaction was finding the journal entry, tracked via story flag).
- Painting moved → **new path unlocked** (secret passage to the cellar).
- Cellar: **event room** — a locked chest with the merchant's financial records. Another clue: large sums paid to someone named "V".

**Dungeon B: Mill Cave** (unlocked by the study letter)
- Player travels to the cave. New dungeon appears on the mission board / world map.
- Cave exploration: bat colony (avoidable patrol), a natural chamber with a camp (abandoned fire, recent).
- In the deepest chamber: **unique encounter** (the real killer — a boss fight). 
- After the fight: finds correspondence that names "V" fully, and a map back to the house cellar with a marked crate.
- Player returns to Blackwood House.
- In the cellar (already explored, fight cleared permanently since unique): interacts with the **marked crate** (previously just scenery — now unlocked by the cave correspondence).
- Crate contains the final evidence. Mission objective complete.

**Result:** A two-dungeon investigation where clues from each dungeon unlock new paths and interactions in the other. Combat happens 2-3 times as a consequence of the investigation, not as the main point.

### 3.2 Simple Combat Mission Example

**Mission:** "Bandit Toll" — bandits have set up camp in an old mine and are taxing traders.

- Enter the mine dungeon.
- Short hallway → junction room (no event — just a fork in the path).
- Left path → bandit patrol (combat room).
- Right path → storage room (loot event — stolen goods crate).
- Deeper: leader's chamber (boss room — unique encounter).
- After clearing: exit becomes available.

A combat-focused dungeon with minimal investigation. The same system supports both.

---

## 4. Dungeon Structure

### 4.1 The Room Graph

A dungeon is a **directed graph** of rooms connected by hallways.

```
Room A ── hallway_1 ──► Room B ── hallway_2 ──► Room C
  │                                               │
  └─── hallway_3 ──► Room D ── hallway_4 ──► Room E
```

Rules:
- Every dungeon has exactly one **entrance room** (where the player starts).
- Every dungeon has one or more **exit rooms** (return to hub) or **completion triggers**.
- Hallways are one-way by default (you traverse them in one direction). Backtracking uses the same hallway in reverse — both directions share the same scene and state.
- Rooms can have any number of connections (exits to hallways leading to other rooms).
- A connection can be **locked** (requires a condition to become visible/passable).

### 4.2 Room Types

| Type | Code | Description |
|---|---|---|
| `entrance` | `ENTRANCE` | The dungeon's starting point. Usually safe. |
| `exit` | `EXIT` | Returns the party to the hub. Can be conditional. |
| `combat` | `COMBAT` | Contains an enemy encounter. Enemies respawn on re-entry (except unique). |
| `event` | `EVENT` | Contains one or more scripted events: clues, interactables, traps, loot, NPC. |
| `boss` | `BOSS` | A unique encounter. Fight does not respawn once cleared. |
| `junction` | `JUNCTION` | A path split with no content — purely structural. |
| `shop` | `SHOP` | An in-dungeon merchant or supply cache (optional — not all dungeons have one). |
| `rest` | `REST` | A safe room. Party can heal or recover here. |

### 4.3 Hallways

A hallway is the corridor between two rooms. It is:
- A 3D scene with its own fixed camera
- Walkable (the party traverses it to move between rooms)
- Capable of containing **hallway events** (see §6.2): traps, ambushes, ambient discoveries

Hallway length is authored per hallway (short, medium, long), which affects walk duration and the likelihood of encountering hallway events.

### 4.4 Dungeon Templates

Dungeons are hand-authored, not procedurally generated. Each dungeon is a single `DungeonData` resource file that defines its complete room graph, all room contents, all interactables, all events, and all unlock conditions.

Procedural dungeons are explicitly out of scope for V1. Authored dungeons allow investigation design (clue placement, cross-dungeon links) that procedural generation cannot reliably produce.

---

## 5. Navigation & Movement

### 5.1 Dungeon Map Overview

When entering a dungeon (or pressing the map key), the player sees the **dungeon map overlay**: a schematic view of the room graph, showing:
- Explored rooms (labelled, with room type icon)
- Unexplored connections (visible as dotted lines from explored rooms)
- Locked connections (shown with a lock icon)
- Current party position
- Fog of war over entirely unexplored areas

The player can **click a room on the map** to navigate there directly if a path of explored hallways connects their current position to it. This triggers a fast-travel walk animation rather than requiring manual room-by-room navigation. This QoL feature avoids tedious backtracking across fully-explored dungeons.

### 5.2 Section-by-Section Navigation

When not using the map, the player navigates manually:
1. In the current room, **exits are visible** as doors, paths, openings — 3D props that the player can click.
2. Clicking an exit enters the hallway leading to the next room.
3. The party walks the hallway (animated, with camera tracking).
4. At the end of the hallway, the next room loads and the room event triggers.

### 5.3 Hallway Walking

Walking through a hallway is not instant. The party moves through the 3D corridor over 2–8 seconds depending on hallway length. During this time:
- The party walk animation plays
- The ambient audio crossfades to the next room's audio
- If a hallway event is present and hasn't triggered yet, it fires at the midpoint of the walk
- The player cannot interact with anything during the walk (input blocked except for the pause map)

### 5.4 Locked Paths

A locked path (connection between rooms) is:
- **Invisible** if the player has not explored either of its endpoint rooms
- **Visible but blocked** (with a lock or barrier visual) if explored but condition not met
- **Passable** once the unlock condition is satisfied

Unlock conditions are evaluated dynamically. The moment a condition becomes true (e.g. a story flag is set by collecting a clue), any locked paths that require it become passable immediately — even if the player is currently in a different room.

---

## 6. Event System

### 6.1 Room Events

When the party enters a room, its **event** fires (if one hasn't fired before, or if it resets on re-entry). A room can have:
- **One fixed event** — always the same event every time (for authored investigation rooms)
- **A weighted event pool** — one event chosen at random from a pool (for repeatable combat/loot rooms)

Events are resolved before the player can interact with the room's interactables.

### 6.2 Event Types

| Event Type | Code | Description |
|---|---|---|
| Nothing | `NONE` | Room is empty. No event fires. Common in explored areas on re-entry. |
| Clue discovery | `CLUE` | A clue is automatically discovered and added to the notebook (ambient/scripted find). |
| Trap | `TRAP` | The party triggers a trap on entry. Damage or debuff applied. Can be mitigated by a Perception check (future mechanic). |
| Loot cache | `LOOT` | A supply cache or chest is found. Can be opened for items/gold. |
| Ambush | `AMBUSH` | Enemies were hiding. Combat starts immediately without the room's interactables being visible first. |
| Encounter | `ENCOUNTER` | Standard combat — enemies are visible in the room before combat starts. Player initiates by clicking the "Fight" prompt or approaching. |
| Unique encounter | `UNIQUE_ENCOUNTER` | Boss or story fight. Does not respawn. |
| NPC dialogue | `NPC_DIALOGUE` | A character is present in the room. Triggers dialogue on entry. |
| Rest point | `REST_POINT` | A safe spot (campfire, shrine). Party can heal or take a short rest. |
| Inspection | `INSPECTION` | The room itself is the clue — a description panel opens explaining what the party observes. |

### 6.3 Hallway Events

Hallways can contain lightweight events that fire during the walk:

| Type | Description |
|---|---|
| Trap | Same as room trap but in the corridor |
| Patrol encounter | A roaming enemy that can be fought or potentially avoided |
| Ambient discovery | The party notices something minor (flavour text, small item) |
| Nothing | Most hallways most of the time |

Hallway events fire at most once per hallway visit, then reset on the same re-entry schedule as combat rooms.

### 6.4 Event Conditions

Any event can be gated by a condition:
- Story flag required (`GameManager.story_flags`)
- Clue collected (`DungeonManager.has_clue(id)`)
- Room visit count (`RoomState.visit_count >= N`)
- Time of day (future mechanic)
- Negation of any condition

If an event's condition is not met, it is skipped (and the next event in the pool is evaluated, if any).

---

## 7. Investigation & Clue System

### 7.1 Clues

A **clue** is a discovered piece of information. It has:
- A title and description (what the party learned)
- An icon (visual representation in the notebook)
- Optional: a reference to another dungeon and/or room (a directional hint)
- Optional: the ID of a story flag it sets upon collection (used for cross-dungeon unlocks)
- Optional: the ID of an interactable it unlocks (enables a specific action elsewhere)

Clues are collected via:
- Automatic event (`CLUE` event type) — just entering the room gives it
- Interactable objects — examining a specific item reveals the clue
- Post-combat search — after clearing a unique encounter, a clue is automatically found

Collected clues are stored in `DungeonManager.collected_clue_ids` and persist across sessions.

### 7.2 Interactable Objects

An **interactable** is a 3D object in a room scene that the player can click on and perform an action. Examples: a painting on a wall, a locked chest, a bookshelf, a body, a door, a lever, a crate.

Each interactable has:
- A display name and tooltip
- An **availability condition** (always available, or requires a clue/story flag)
- An **interaction type**: examine, take, move, use item, force, pick lock
- An **action list** — what happens when interacted with:
  - Set a story flag
  - Give a clue
  - Unlock a path (connection between rooms)
  - Start a dialogue
  - Spawn an encounter
  - Give an item
  - Play a cutscene/animation
  - Open a locked connection to a new room

Interactables have **three visual states**:
- **Hidden** — not rendered, player doesn't know it exists (used when a clue hasn't directed them there yet — the object exists in the scene but has `visible = false`)
- **Present, unavailable** — rendered, highlighted as scenery, but interaction prompt shows "Nothing to do here yet" or is suppressed entirely
- **Active** — highlighted with an interaction glyph, prompts the player to click

### 7.3 Cross-Dungeon Links

The investigation system's most powerful feature. A clue found in Dungeon A can:
- Set a story flag (`GameManager.story_flags["found_letter_cave"] = true`)
- That story flag is checked by an interactable in Dungeon B
- When the flag is true, the interactable in Dungeon B becomes active

This is implemented entirely via the existing `GameManager.story_flags` dictionary, which is already saved and loaded by `SaveManager`. No new persistence mechanism is needed for cross-dungeon state — only the clue list and room states need new storage.

### 7.4 Conditional Path Unlocks

A connection between two rooms can be locked behind a condition. When that condition becomes true:
- The path becomes visually passable (barrier is removed, door opens, etc.)
- The dungeon map updates to show the new connection
- A subtle notification appears ("A new path has opened in [dungeon name]")

This can happen in real time during play (if the player is currently in that dungeon) or is simply applied on next entry.

### 7.5 The Clue Notebook

A persistent in-game notebook accessible from the dungeon HUD. Contains:
- All collected clues, organized by dungeon
- Each clue shows: title, description, and (if applicable) "Referenced location: [Dungeon Name] — [Room Hint]"
- An "Active investigations" section listing dungeons with progress
- No automatic deduction — the player reads the clues and decides where to go next

---

## 8. Combat Integration

### 8.1 How Combat Starts

When a combat or boss room event fires (or when the player manually initiates a fight via the "Fight" prompt):

1. `DungeonManager` records the current dungeon ID and room ID
2. `SceneManager.push_scene("res://scenes/battle/battle.tscn", { "encounter": encounter_data, "dungeon_id": dungeon_id, "room_id": room_id })`
3. The battle scene takes over
4. After victory/defeat, `battle.gd` calls `SceneManager.pop_scene()` with result data: `{ "victory": true/false, "unique": false }`
5. The dungeon scene's `receive_data()` receives the result
6. `DungeonManager.resolve_combat(dungeon_id, room_id, result)` is called, updating the room state

### 8.2 Post-Combat State

On **victory**:
- Room's `combat_cleared` flag is set to `true` (for standard encounters — respawnable)
- Room's `unique_encounter_cleared` flag is set to `true` (for boss/unique encounters — permanent)
- If the encounter had a post-combat clue, it is collected automatically
- The loot screen is pushed, then popped back to the dungeon

On **defeat**:
- The party is returned to the dungeon entrance (not to the hub)
- All respawnable enemies remain cleared for the current session
- Unique encounters remain cleared permanently
- Investigation progress (clues, interactables, explored rooms) is fully preserved
- Gold/items lost follow the standard battle defeat rules

### 8.3 Enemy Respawn

On re-entering a dungeon (from the hub):
- Standard combat rooms: `combat_cleared` is **reset to false** — enemies are back
- Boss/unique rooms: `unique_encounter_cleared` is **permanent** — enemies stay gone
- If a room's event was `AMBUSH`, it resets to `ENCOUNTER` after the first clear (the ambush is spent)

This creates a rhythm: dungeons feel more dangerous on first entry, more manageable on return, but never fully safe.

---

## 9. Persistence Model

### 9.1 What Persists Across Sessions

| Data | Persists? | Where |
|---|---|---|
| Explored room IDs | Yes | `DungeonState` → `SaveManager` |
| Explored hallway IDs | Yes | `DungeonState` → `SaveManager` |
| Triggered one-shot event IDs | Yes | `DungeonState` → `SaveManager` |
| Collected clue IDs | Yes | `DungeonManager` → `SaveManager` |
| Triggered interactable IDs | Yes | `RoomState` → `SaveManager` |
| Unlocked path IDs | Yes | `DungeonState` → `SaveManager` |
| Unique encounter cleared | Yes | `RoomState` → `SaveManager` |
| Standard combat cleared | No — resets on dungeon re-entry | Not saved |
| Cross-dungeon story flags | Yes | `GameManager.story_flags` (already saved) |

### 9.2 Multiple Active Dungeons

`DungeonManager` holds a dictionary of `DungeonState` objects keyed by `dungeon_id`. All are saved simultaneously. There is no limit to how many dungeons can be in progress at once.

### 9.3 Dungeon Availability

A dungeon becomes available when:
- It is the starting dungeon of a mission
- OR a clue, story flag, or NPC dialogue references it and the player has collected/triggered that event

Available dungeons appear on the mission board (or world hub) as selectable destinations.

### 9.4 Dungeon Completion

A dungeon is **complete** when its completion condition is met. Completion conditions are authored per dungeon and can be:
- A specific room reached (the exit room)
- A specific unique encounter cleared
- A specific story flag set
- All of the above

Completing a dungeon marks it done on the mission board. Completed dungeons remain explorable for backtracking/lore but mark as "Complete" on the map.

---

## 10. Data Architecture

All data types extend `Resource` and are stored as `.tres` files in `data/dungeons/`.

### 10.1 DungeonData

```gdscript
class_name DungeonData extends Resource

@export var id: String
@export var display_name: String
@export var dungeon_type: Enums.DungeonType
@export var description: String          # flavour, shown on mission board
@export var entry_room_id: String
@export var completion_conditions: Array[DungeonCompletionCondition]
@export var rooms: Array[RoomData]
@export var hallways: Array[HallwayData]
@export var ambient_music_key: String    # AudioManager key
@export var unlock_conditions: Array[UnlockCondition]  # what makes this dungeon available
```

### 10.2 RoomData

```gdscript
class_name RoomData extends Resource

@export var id: String
@export var display_name: String
@export var room_type: Enums.RoomType
@export var scene_path: String           # res://scenes/dungeon/rooms/house_study.tscn
@export var camera_offset: Vector3       # per-room camera position override (optional)
@export var connection_ids: Array[String] # hallway IDs connecting to this room
@export var events: Array[DungeonEventData]
@export var interactables: Array[InteractableData]
@export var ambient_audio_key: String    # room-level audio override
@export var first_visit_description: String  # shown as inspect text on first entry
```

### 10.3 HallwayData

```gdscript
class_name HallwayData extends Resource

@export var id: String
@export var from_room_id: String
@export var to_room_id: String
@export var scene_path: String           # res://scenes/dungeon/hallways/house_corridor.tscn
@export var length: Enums.HallwayLength  # SHORT / MEDIUM / LONG
@export var events: Array[DungeonEventData]  # hallway events
@export var unlock_conditions: Array[UnlockCondition]  # locked path
@export var lock_visual_description: String  # "A locked door." / "A collapsed section."
```

### 10.4 InteractableData

```gdscript
class_name InteractableData extends Resource

@export var id: String
@export var display_name: String
@export var examine_text: String         # shown when examined without full interaction
@export var scene_node_name: String      # name of the Node3D in the room scene
@export var interaction_type: Enums.InteractionType
@export var availability_conditions: Array[UnlockCondition]
@export var actions: Array[DungeonAction]
@export var one_shot: bool = true        # if true, can only be triggered once
```

### 10.5 DungeonEventData

```gdscript
class_name DungeonEventData extends Resource

@export var id: String
@export var event_type: Enums.DungeonEventType
@export var weight: float = 1.0          # for weighted random pool
@export var one_shot: bool = true        # fires once; does not repeat on re-entry
@export var conditions: Array[UnlockCondition]
# Payload — only the relevant one is set depending on event_type:
@export var encounter_id: String         # for ENCOUNTER / UNIQUE_ENCOUNTER
@export var clue_id: String              # for CLUE
@export var loot_table_id: String        # for LOOT
@export var dialogue_npc_id: String      # for NPC_DIALOGUE
@export var inspection_text: String      # for INSPECTION
@export var trap_damage: int             # for TRAP
```

### 10.6 ClueData

```gdscript
class_name ClueData extends Resource

@export var id: String
@export var title: String
@export var description: String          # what the party discovered
@export var icon: Texture2D
@export var source_dungeon_id: String    # where it was found (for notebook organization)
@export var referenced_dungeon_id: String  # another dungeon this clue hints at (optional)
@export var referenced_room_hint: String   # vague hint text, not the exact room ID
@export var sets_story_flag: String      # flag set in GameManager when collected (optional)
@export var unlocks_interactable_id: String  # specific interactable made active (optional)
```

### 10.7 DungeonAction

```gdscript
class_name DungeonAction extends Resource

@export var action_type: Enums.DungeonActionType
# Depending on action_type, one of these is set:
@export var story_flag_key: String       # SET_STORY_FLAG
@export var story_flag_value: String     # SET_STORY_FLAG value
@export var clue_id: String              # GIVE_CLUE
@export var hallway_id: String           # UNLOCK_PATH
@export var encounter_id: String         # SPAWN_ENCOUNTER
@export var dialogue_npc_id: String      # START_DIALOGUE
@export var item_id: String              # GIVE_ITEM
@export var gold_amount: int             # GIVE_GOLD
@export var inspection_text: String      # SHOW_INSPECTION
```

### 10.8 UnlockCondition

```gdscript
class_name UnlockCondition extends Resource

@export var condition_type: Enums.ConditionType  # STORY_FLAG / HAS_CLUE / ROOM_VISITED / NEGATION
@export var story_flag_key: String
@export var story_flag_value: String     # empty = just requires flag to exist / be truthy
@export var clue_id: String
@export var room_id: String
@export var min_visit_count: int = 1
@export var negated: bool = false        # true = condition must NOT be met
```

### 10.9 Runtime State (not .tres files — held in memory and serialized by SaveManager)

```gdscript
# DungeonState — one per active dungeon
class DungeonState:
    var dungeon_id: String
    var explored_room_ids: Array[String]
    var explored_hallway_ids: Array[String]
    var unlocked_hallway_ids: Array[String]  # paths that were locked and are now open
    var triggered_event_ids: Array[String]   # one-shot events that have fired
    var room_states: Dictionary              # room_id (String) -> RoomState
    var is_complete: bool

# RoomState — one per room that has been visited
class RoomState:
    var room_id: String
    var visit_count: int
    var combat_cleared: bool              # resets on dungeon re-entry
    var unique_encounter_cleared: bool    # permanent
    var triggered_interactable_ids: Array[String]
    var triggered_event_ids: Array[String]
```

---

## 11. Systems Architecture

### 11.1 DungeonManager Autoload

`DungeonManager` (`scripts/autoload/dungeon_manager.gd`) manages all active dungeon states and serves as the bridge between dungeon data and the dungeon scene.

```gdscript
# Key responsibilities:
# - Holds all DungeonState instances (keyed by dungeon_id)
# - Provides the current dungeon data + state to the active dungeon scene
# - Evaluates unlock conditions
# - Tracks collected clues globally
# - Provides serializable state for SaveManager
# - Signals when paths unlock or clues are collected (for UI updates)

signal clue_collected(clue: ClueData)
signal path_unlocked(dungeon_id: String, hallway_id: String)
signal dungeon_completed(dungeon_id: String)

var active_states: Dictionary           # dungeon_id -> DungeonState
var collected_clue_ids: Array[String]   # global across all dungeons

func enter_dungeon(dungeon_id: String) -> void
func exit_dungeon() -> void
func get_or_create_state(dungeon_id: String) -> DungeonState
func get_room_state(dungeon_id: String, room_id: String) -> RoomState
func mark_room_visited(dungeon_id: String, room_id: String) -> void
func mark_hallway_traversed(dungeon_id: String, hallway_id: String) -> void
func trigger_event(dungeon_id: String, event_id: String) -> void
func collect_clue(clue_id: String) -> void
func has_clue(clue_id: String) -> bool
func trigger_interactable(dungeon_id: String, room_id: String, interactable_id: String) -> void
func resolve_combat(dungeon_id: String, room_id: String, victory: bool, is_unique: bool) -> void
func unlock_path(dungeon_id: String, hallway_id: String) -> void
func check_condition(condition: UnlockCondition) -> bool
func check_all_conditions(conditions: Array[UnlockCondition]) -> bool
func check_dungeon_completion(dungeon_id: String) -> void
func get_available_exits(dungeon_id: String, room_id: String) -> Array[HallwayData]
func serialize() -> Dictionary          # for SaveManager
func deserialize(data: Dictionary) -> void
```

### 11.2 Scene Structure

```
scenes/dungeon/
├── dungeon.tscn                    # Root dungeon scene (persistent container)
│   ├── DungeonCamera               # Camera controller — holds current camera pos/target
│   ├── DungeonHUD                  # UI overlay
│   │   ├── DungeonMap              # Schematic room graph overlay
│   │   ├── ClueNotebook            # Clue list panel
│   │   └── RoomInfoPanel           # Current room name + description
│   ├── PartyGroup                  # Party 3D models
│   └── SectionContainer            # Holds the current room or hallway scene (swapped)
│
├── rooms/
│   ├── generic/
│   │   ├── entrance_room.tscn
│   │   └── exit_room.tscn
│   ├── house/
│   │   ├── house_study.tscn
│   │   ├── house_bedroom.tscn
│   │   ├── house_kitchen.tscn
│   │   └── house_cellar.tscn
│   └── cave/
│       ├── cave_entrance.tscn
│       └── cave_chamber.tscn
│
├── hallways/
│   ├── house_corridor.tscn
│   ├── cave_tunnel.tscn
│   └── cave_descent.tscn
│
└── ui/
    ├── dungeon_map.tscn
    ├── clue_notebook.tscn
    └── interactable_prompt.tscn

scripts/systems/dungeon/
├── dungeon_scene.gd                # Attached to dungeon.tscn root
├── dungeon_camera.gd               # Camera position interpolation
├── party_group.gd                  # Party movement + animation
├── room_section.gd                 # Attached to each room scene (base class)
├── hallway_section.gd              # Attached to each hallway scene
├── interactable_node.gd            # Attached to interactable 3D objects
└── dungeon_map_ui.gd               # Map overlay logic
```

### 11.3 Scene Flow

```
HubScene
  └─ push_scene(dungeon.tscn, { dungeon_id: "blackwood_house" })
       └─ dungeon_scene._ready():
            - Loads DungeonData from disk
            - Gets/creates DungeonState from DungeonManager
            - Loads entry room (or last visited room) into SectionContainer
            - Sets up DungeonCamera at room's camera position
       
       Player walks to hallway exit →
       └─ dungeon_scene.traverse_hallway(hallway_id):
            - Loads hallway scene into SectionContainer
            - Animates party walking
            - Fires hallway event if applicable
            - Loads destination room
            - Calls DungeonManager.mark_room_visited()
            - Fires room event

       Room event = ENCOUNTER →
       └─ push_scene(battle.tscn, { encounter_id, dungeon_id, room_id })
            └─ battle resolves
            └─ pop_scene() returns { victory, is_unique }
            └─ dungeon_scene.receive_data() calls DungeonManager.resolve_combat()

       Player presses Map button →
       └─ DungeonHUD.toggle_map()
            └─ Map shows explored graph, player clicks a room
            └─ dungeon_scene.fast_travel_to(room_id)

       Player presses Exit (hub door / exit room) →
       └─ pop_scene() back to HubScene
```

### 11.4 Camera System

`dungeon_camera.gd` manages smooth transitions between authored camera positions:

- Each room and hallway scene has a `CameraAnchor` node (a `Marker3D`) positioned and rotated by the content author
- When a new section loads, `DungeonCamera` reads the anchor's position + rotation and interpolates the `Camera3D` node from its current transform to the anchor's transform over 0.5s using a tweened ease-in-out
- During the hallway walk, the camera follows the party's X position along a pre-authored rail (a `Path3D` in the hallway scene)
- The camera never moves outside authored positions — no free camera

### 11.5 Party Representation

`party_group.gd` manages the party's 3D models in the dungeon:

- The group always contains the squad members in squad order
- They move as a unit using a loose V-formation offset
- Walk/idle animations driven by their existing 3D character models
- When entering a room, they stop at the room threshold and play idle
- Click-to-move is not used — the party moves automatically when the player navigates via exits or the map

---

## 12. UI & HUD

### 12.1 Dungeon Map

The dungeon map is a `CanvasLayer` overlay accessible at all times (keyboard shortcut or HUD button). It renders the room graph as a schematic:

- **Explored rooms**: solid boxes with room name + type icon
- **Current room**: highlighted with a pulsing border
- **Unexplored connected rooms**: dashed outline (player knows they're there but hasn't visited)
- **Fog of war**: rooms not connected to any explored room are completely hidden
- **Locked connections**: shown with a small lock icon on the connector line
- **Unlocked connections**: solid connector lines
- **Room type icons**: sword (combat), magnifying glass (event), skull (boss), star (rest), door (exit)
- **Click a room** → navigate there (if path is explored and unblocked)

### 12.2 Clue Notebook

A tabbed panel accessible from the HUD. Organized by dungeon:

```
[ Blackwood House ] [ Mill Cave ]

▶ Letter from the Study
  "A meeting was arranged at the old cave by the mill.
   The nature of the business is not mentioned."
   → Referenced location: somewhere near the mill

▶ Servant's Journal
  "The man paid Harwick in gold not to speak of it."

▶ Hidden Compartment Map
  "Behind the green painting in the parlour — a passage."
   → Referenced location: Blackwood House — Parlour
```

Clues collected most recently appear first within each dungeon. Cross-dungeon references show the dungeon name in the reference line.

### 12.3 Room Info Panel

A small panel in the corner showing:
- Current dungeon name
- Current room name
- Room status: "Explored" / "New area" / "Cleared" (for combat rooms)

### 12.4 Interactable Prompts

When the player hovers over an interactable object (2D raycast from camera):
- A floating label appears above the object: "[Object Name] — Click to interact"
- If the interactable is present but not yet available (condition not met): no prompt is shown (the object exists in the scene but is not highlighted)
- If the interaction is a one-shot that has been triggered: the label shows "Already examined"

---

## 13. Integration with Existing Systems

### 13.1 Mission Board → Dungeon

`MissionData` gains a `dungeon_id: String` field. When a mission is started from the briefing, `SceneManager.push_scene(dungeon.tscn, { dungeon_id })` is called instead of (or before) launching a battle directly.

### 13.2 Battle System

No changes to the battle system itself. The integration is entirely via `SceneManager`:
- Dungeon scene pushes battle scene with encounter data
- Battle scene pops back to dungeon scene with result data
- Dungeon scene reads result and calls `DungeonManager.resolve_combat()`

### 13.3 Quest System

`QuestObjective` types gain new options:
- `visit_room` — objective satisfied when a specific room in a specific dungeon is visited
- `collect_clue` — objective satisfied when a specific clue is collected
- `trigger_interactable` — objective satisfied when a specific interactable is triggered

`QuestManager` connects to `DungeonManager.clue_collected` and `EventBus` dungeon signals to auto-progress these objectives.

### 13.4 Save System

`SaveManager` gains a `dungeon_states` key in its save format. `DungeonManager.serialize()` produces a `Dictionary` that `SaveManager` includes in the save. On load, `DungeonManager.deserialize()` is called to restore all active dungeon states.

`collected_clue_ids` is also serialized. `GameManager.story_flags` (already saved) handles all cross-dungeon unlock state automatically — no additional persistence required.

### 13.5 EventBus Signals (new signals to add)

```gdscript
# In event_bus.gd:
signal dungeon_entered(dungeon_id: String)
signal dungeon_exited(dungeon_id: String)
signal dungeon_completed(dungeon_id: String)
signal room_entered(dungeon_id: String, room_id: String)
signal clue_collected(clue_id: String)
signal path_unlocked(dungeon_id: String, hallway_id: String)
```

---

## 14. Content Authoring

### 14.1 Workflow

Dungeons are authored as:
1. **Room and hallway scenes** (`.tscn`) — 3D environments with `CameraAnchor` markers, interactable node hooks, and area triggers
2. **DungeonData resource** (`.tres`) — the room graph wiring all scenes together with their events, interactables, and unlock conditions

The authoring workflow for V1 is manual `.tres` editing in the Godot inspector. A visual dungeon editor (node graph UI) is desirable but is a V2 feature.

### 14.2 Interactable Node Convention

A room scene that contains interactables must have those interactable 3D objects as nodes named exactly as specified in `InteractableData.scene_node_name`. The `interactable_node.gd` script is attached to each such node and reads its configuration from the room's `RoomData` at load time.

### 14.3 Camera Anchor Convention

Each room and hallway scene must contain a `Marker3D` node named `CameraAnchor` at the authored camera position and rotation. `DungeonCamera` reads this node when the section loads.

### 14.4 First Dungeon: Blackwood House

The first authored dungeon implements the investigation example from §3.1. Room list:

| Room ID | Type | Scene | Notes |
|---|---|---|---|
| `entrance` | ENTRANCE | `house_entrance.tscn` | Front door, safe |
| `living_room` | EVENT | `house_living_room.tscn` | Inspection event (no useful clues) |
| `kitchen` | EVENT | `house_kitchen.tscn` | Loot event (supplies) |
| `study` | EVENT | `house_study.tscn` | Key clue: letter → cave |
| `servants_quarters` | COMBAT | `house_servants.tscn` | Thug fight; drops cellar key |
| `upstairs_landing` | JUNCTION | `house_landing.tscn` | Path split |
| `master_bedroom` | EVENT | `house_bedroom.tscn` | Key clue: journal → painting; body |
| `parlour` | EVENT | `house_parlour.tscn` | Contains green painting (conditional interactable) |
| `cellar` | EVENT | `house_cellar.tscn` | Financial records clue; marked crate (conditional) |
| `exit` | EXIT | `house_exit.tscn` | Return to hub |

---

## 15. Implementation Phases

### Phase 1 — Data Foundation
Define all resource types and enums. No gameplay yet.
- `DungeonData`, `RoomData`, `HallwayData`, `InteractableData`, `DungeonEventData`, `ClueData`, `DungeonAction`, `UnlockCondition`
- New `Enums`: `DungeonType`, `RoomType`, `DungeonEventType`, `InteractionType`, `DungeonActionType`, `ConditionType`, `HallwayLength`

### Phase 2 — DungeonManager Autoload
State management, persistence, condition evaluation, clue tracking.
- `DungeonManager` autoload with full state machine
- `SaveManager` integration (serialize/deserialize dungeon states + clues)
- `EventBus` new dungeon signals

### Phase 3 — Dungeon Scene & Camera
The 2.5D visual shell and camera system. Placeholder room scenes.
- `dungeon.tscn` root scene structure
- `dungeon_scene.gd` — section loading and swapping
- `dungeon_camera.gd` — anchor-based position + smooth transitions
- `party_group.gd` — formation movement + animations
- Two placeholder room scenes + one placeholder hallway scene for testing

### Phase 4 — Hallway Walking & Room Entry
Navigation mechanics.
- `hallway_section.gd` — party walk animation, event midpoint trigger
- Room entry trigger (Area3D at hallway end → loads next section)
- `room_section.gd` — base class for room scripts, fires entry event
- Exit clicks (3D interactable doors → trigger hallway traversal)

### Phase 5 — Combat Room Integration
Wiring the existing battle system into the dungeon.
- Combat room entry triggers battle push_scene
- Battle result returns to dungeon scene via receive_data
- DungeonManager.resolve_combat updates room state
- Respawn logic on dungeon re-entry

### Phase 6 — Event Room System
All non-combat room events.
- `DungeonEventData` processing in `room_section.gd`
- Clue discovery event (auto-collect clue on room entry)
- Loot event (open a chest, push loot screen, return)
- Trap event (apply damage/debuff on entry)
- Inspection event (display text panel)
- NPC dialogue event (push dialogue scene, return)

### Phase 7 — Interactable Object System
Clickable objects in rooms.
- `interactable_node.gd` — hover highlight, click detection, condition check
- `DungeonAction` resolution (set flag, give clue, unlock path, spawn encounter, give item)
- Conditional interactable visibility (hidden / present / active states)
- Interactable prompt HUD element

### Phase 8 — Investigation System
Cross-dungeon clue and unlock logic.
- Clue notebook UI
- Cross-dungeon path unlock notifications
- Conditional room connections (locked → passable on condition)
- DungeonManager.check_all_conditions() fully implemented and battle-tested

### Phase 9 — Dungeon Map UI
In-game navigable map.
- Room graph renderer (procedural 2D lines + boxes on CanvasLayer)
- Fog of war
- Click-to-navigate (fast travel via explored path)
- Current position indicator

### Phase 10 — First Content
The Blackwood House + Mill Cave investigation dungeons. Validates the full system end-to-end with authored content.

---

## 16. Procedural Layout Generator

### 16.1 Concept

The generator is a **layout tool, not a content tool**. It solves the structural problem — how many rooms, how they connect, where they sit on the map — and outputs a stub `DungeonData` resource with all rooms and hallways wired together. The author then opens that resource in the Godot inspector and fills in the semantics.

**What the generator decides:**
- Number of rooms (within a configured range)
- Room-to-room connections (the hallway graph)
- Room depth (distance from entrance)
- Map position for each room (feeds directly into the dungeon map UI)

**What the author decides after generation:**
- Which room is the entrance, exit, boss, event room, etc.
- What events fire in each room and what interactables it contains
- Which scene file each room uses
- Which hallways are locked and what their unlock conditions are

This split means investigation dungeons (Blackwood House, Mill Cave) are fully hand-authored, while combat/side missions can be generated and quickly annotated.

### 16.2 Generator Config

```gdscript
class_name DungeonGeneratorConfig extends Resource

@export var seed: int = 0
@export var min_rooms: int = 6
@export var max_rooms: int = 14
@export var min_depth: int = 3
@export var max_depth: int = 6
@export var min_children: int = 1        # min branches per node
@export var max_children: int = 3        # max branches per node
@export var extra_connections: int = 1   # shortcut edges added after tree is built
@export var map_spacing: Vector2 = Vector2(120.0, 100.0)  # pixels between rooms on map
```

### 16.3 Algorithm

**Step 1 — Seed the RNG**

```gdscript
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
rng.seed = config.seed
```

Same seed always produces the same layout. Changing any config value produces a different layout even with the same seed.

**Step 2 — BFS tree growth**

Starting from the entrance node at depth 0, expand outward:

```
Create entrance (id="room_0", depth=0, position=(0,0))
frontier = [entrance]

while frontier is not empty and total_rooms < config.max_rooms:
    node = frontier.pop_front()
    if node.depth >= config.max_depth:
        continue
    child_count = clamp(
        rng.randi_range(config.min_children, config.max_children),
        0,
        config.max_rooms - total_rooms
    )
    for i in range(child_count):
        child = new room (id="room_N", depth=node.depth+1, parent=node, sibling_index=i)
        add hallway (node → child)
        frontier.append(child)
```

**Step 3 — Extra connections (shortcuts / loops)**

After the spanning tree is built, add up to `config.extra_connections` extra hallways:
- Pick two rooms from different branches at similar depth (±1)
- Skip if a hallway between them already exists
- Add the hallway

This creates loops and shortcuts, preventing the dungeon from feeling like a pure linear tree.

**Step 4 — Compute map positions**

For each room, position it based on depth and sibling index:

```
for each depth d from 0 to max_depth:
    rooms_at_d = all rooms where depth == d
    count = rooms_at_d.size()
    for i in range(count):
        x = (i - count / 2.0 + 0.5) * config.map_spacing.x
        y = d * config.map_spacing.y
        rooms_at_d[i].map_position = Vector2(x, y)
```

The entrance is always at (0, 0). Rooms fan out downward as depth increases.

### 16.4 Output Format

The generator returns a partially-filled `DungeonData`:

**Rooms** — one `RoomData` per generated room:
- `id`: `"room_0"`, `"room_1"`, ... (entrance is always `"room_0"`)
- `map_position`: set by the algorithm
- `connection_ids`: hallway IDs connected to this room
- `room_type`: `RoomType.EVENT` (default — author overrides each room)
- `display_name`: `"Room 0"`, `"Room 1"`, ... (author renames)
- `scene_path`, `events`, `interactables`, `ambient_audio_key`: all empty

**Hallways** — one `HallwayData` per connection:
- `id`: `"hallway_0"`, `"hallway_1"`, ...
- `from_room_id`, `to_room_id`: set by algorithm
- `length`: `HallwayLength.MEDIUM` (default — author overrides)
- `events`, `unlock_conditions`, `lock_visual_description`: all empty

**DungeonData header fields left blank** for the author: `id`, `display_name`, `dungeon_type`, `entry_room_id` (always `"room_0"` by convention), `completion_conditions`, `ambient_music_key`, `unlock_conditions`.

### 16.5 Guaranteed Invariants

The generator enforces these regardless of seed or config:
- Exactly one entrance node (`"room_0"`, depth 0)
- Every generated room is reachable from the entrance (no isolated nodes)
- No duplicate hallways between the same room pair
- No self-referencing hallways
- At least one leaf node (author designates it as exit or boss)
- `max_rooms` is never exceeded

### 16.6 Tool Implementation

The generator ships as a `@tool` GDScript scene in `tools/dungeon_generator/`:

```
tools/dungeon_generator/
├── dungeon_generator_tool.tscn     # @tool scene, opened in the Godot editor
├── dungeon_generator_tool.gd       # @tool script: UI + ResourceSaver.save()
└── dungeon_layout_generator.gd     # Pure algorithm — no scene dependencies
```

`dungeon_layout_generator.gd` is a standalone script (no `@tool`, no scene) that takes a `DungeonGeneratorConfig` and returns a `DungeonData`. It can be called from the tool scene or from code.

**Tool scene UI:**
- `GraphEdit` node displaying the room graph (rooms as `GraphNode`, hallways as connections)
- Room nodes show ID, depth, and a dropdown to set `room_type` directly in the graph
- Room type color coding: ENTRANCE=green, EXIT=yellow, BOSS=dark red, COMBAT=red, EVENT=blue, JUNCTION=grey, REST=teal
- Config panel: SpinBoxes for seed, min/max rooms, min/max depth, min/max children, extra connections
- **"Generate"** button: runs the algorithm and redraws the `GraphEdit`
- **"Randomize Seed"** button: picks a new random seed and regenerates
- **"Save .tres"** button: opens a file dialog and calls `ResourceSaver.save(dungeon_data, path)`

The `GraphEdit` preview matches what the in-game dungeon map UI will render, giving authors an accurate picture of the player's navigation experience before filling in content.

### 16.7 Authoring Workflow

1. Open `tools/dungeon_generator/dungeon_generator_tool.tscn` in the Godot editor
2. Set config: seed, room count range, depth, branching
3. Click **Generate** — preview the graph
4. Adjust seed or config until the layout feels right for the dungeon's narrative pacing
5. Click **Save .tres** → save to `data/dungeons/my_dungeon.tres`
6. Open the `.tres` in the Godot inspector
7. For each room: set `display_name`, `room_type`, `scene_path`, `events`, `interactables`
8. For each hallway: set `length`, optionally add `unlock_conditions`
9. Fill in `DungeonData` header: `id`, `display_name`, `dungeon_type`, `completion_conditions`

---

*Document version 1.1 — 2026-05-16*
*Added: Section 16 — Procedural Layout Generator*
*Next step: implement Phase 1 (data foundation)*
