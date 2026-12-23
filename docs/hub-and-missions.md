# Hub & Missions

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

Out of battle, the player walks a single hub scene and opens its services.
Missions and quests launch battles or dungeons, then return to the hub. The
hub fronts the existing systems (combat, grid inventory, shops, crafting,
passive tree, save/load). Since 2026-12-22 it is a walkable third-person
3D hub, a town's market square since 2026-12-23
([decision](decisions/2026-12-21-3d-hub-in-alpha.md),
[village](decisions/2026-12-22-hub-outdoor-village.md)).

**Key files:**

- `scenes/hub/hub.gd` / `hub.tscn` — the village hub: layout (stations, scenery, ground), station use, party auto-init, doctor heal
- `assets/voxelgen/village/` — the village assets, built by VoxelGen (`library/village.py`)
- `scenes/hub/mission_board.gd` / `.tscn` — lists the missions, briefs the selected one; Start generates and enters its dungeon
- `scenes/hub/guild_board.gd` / `.tscn` — Quests/Tasks board (story quests + repeatable task dungeons)
- `scenes/hub/travel_map.gd` / `.tscn` — map pin UI driven by MapLocationData resources
- `scenes/hub/journal.gd` / `.tscn` — old quest log, unused since the 3D hub (dead code; the quest log is the Esc menu's Quests tab)
- `scripts/utils/mission_launcher.gd` — mission dungeon building, outcome rules and rewards
- `scripts/resources/mission_data.gd` — MissionData
- `scripts/resources/quest_data.gd` — QuestData (multi-phase story/task quests)
- `scripts/resources/quest_phase_data.gd` — QuestPhaseData (one phase of a multi-phase quest)
- `scripts/resources/map_location_data.gd` — MapLocationData (travel map pin)
- `scripts/autoload/quest_manager.gd` — phase-aware quest tracking and objective completion
- `data/missions/*.tres`, `data/quests/*.tres`, `data/map_locations/*.tres`, `data/encounters/*.tres`

## 3D hub

`res://scenes/hub/hub.tscn` is a town's market square (Thomas, 2026-12-23),
walked in third person exactly like the dungeon: the same player body
(`dungeon_player.gd`, leader and followers) and the same follow camera
(`scenes/dungeon_world/follow_camera.gd`). Only the party walks on it; each
service stall has its keeper standing behind it. Everything is laid out in
`hub.gd` constants:

- The square: 24 × 24 m of cobbles (`PLAZA_HALF`), closed by a ring of 20
  houses 6 m deep (`RING_DEPTH`). A 4 m street (`STREET_HALF`) leaves from the
  middle of each side, runs between two more houses to a house closing its
  end (`STREET_END`), and is blocked by carts and crates with an invisible
  wall at `BLOCK_AT`. `house_specs()` lists the 32 houses.
- Houses are assembled by `scenes/hub/house_builder.gd` from the VoxelGen
  house kit (`hk_*` pieces, VoxelGen `library/house_kit.py`) on a 2 m grid,
  the way `RoomInstance` assembles a dungeon room: half-timbered walls with
  windows, an open doorway in the middle of the front, 1 or 2 storeys of 3 m,
  a thatched gable roof (every house is 6 m deep: `DEPTH_CELLS`, asserted by the builder), plank floor, two or three dungeon kit
  props inside (with collision). The 16 ring houses whose front opens on the
  square have an open doorway and can be entered; the four corner houses
  (their front is against the next house) and the 12 street houses (beyond
  the blockers) are closed facades. Houses stay whole while the leader is inside (Thomas,
  2026-12-23: the roof does not vanish): the follow camera comes in to
  `INDOOR_CAMERA_DISTANCE` (2.5 m) and an open house's ceiling collides, so
  the camera is pulled in under it and stays in the room (`_update_houses()`).
- `STATIONS`: one per service, each a VoxelGen asset facing the square (the
  asset's front is +Z, turned by `yaw`) with a collision box. The merchant,
  weaver, doctor and blacksmith have a keeper (`keeper_*`, VoxelGen
  `library/keepers.py`) `KEEPER_BACK` metres behind the stall.
- `SCENERY`: the well, a cart, crates, barrels and a tree (kept clear of the
  doors), and the street blockers. The only stalls on the square are the
  service stalls, so every stall has a keeper and a prompt. No prompt is
  offered while the leader is inside a house (no station through a wall).
- Ground: 2 m tiles in one MultiMesh per kind over one flat collision slab;
  `ground_kind(x, z)` puts cobbles on the square and dirt in the streets
  (the spawn, `SPAWN`, is in the west street); houses have their own floor.
- Daylight: a warm sun with shadows and a sky-blue background.

Walk up to a station: within `INTERACT_RADIUS` (2.6 m, ground plane) the
prompt `[E] <label>` shows, and E calls `use_station(id)`. Esc opens the game
menu (inventory, skills, passives, stats, quests, glossary, options: save,
load, settings, quit).

| Station | Asset | Target |
| --- | --- | --- |
| `mission_board` | `notice_board` | `push` mission_board.tscn |
| `guild_board` | `guild_board` | `push` guild_board.tscn (story quests and repeatable tasks) |
| `travel_map` | `signpost` | `push` travel_map.tscn |
| `merchant` | `market_stall` | `push` shop_ui.tscn with `{shop_id: "merchant_general"}` |
| `weaver` | `tailor_stall` | `push` dialogue_ui.tscn with `{npc_id: "weaver"}` (backpack upgrades) |
| `doctor` | `herb_stall` | In place: heals the active squad to full, shows a toast |
| `blacksmith` | `forge` | `push` crafting_ui.tscn with `{station_id: "blacksmith"}` |
| `party` | `campfire` (dungeon kit) | opens the [game menu](scene-management-and-ui.md#game-menu-esc-the-camp) |

Tests drive the hub through `use_station(id)`; `nearest_station(pos)`,
`station_world_position(id)` and `station_label(id)` expose the layout
(`tests/integration/test_hub_village.gd`).

On `_ready()` the hub calls `_ensure_party_initialized()`: if
`GameManager.party` is null (scene launched directly with F6), it calls
`GameManager.new_game()` so the hub remains testable in isolation. A pending
dungeon run from a loaded save is reopened at once
([decision](decisions/2026-12-22-load-resumes-dungeon.md)). Every fight comes
from a dungeon room: mission dungeons (board) or quest and task
dungeons (guild board → travel map).

## Guild board

`scenes/hub/guild_board.gd` — dual-section board listing story quests and repeatable tasks.

### Quests vs tasks

- **Quests** (`[M]` badge for main quests): non-repeatable story quests.
  Accepted here; the dungeon is entered via the Travel Map.
- **Tasks** (`[T]` badge): repeatable procedural dungeons. Accepted here too;
  their dungeon is also entered via the Travel Map.

Quest data comes from `QuestManager.get_available_quests()`, split by `is_repeatable`.

### Accept flow

Story quests and tasks alike: `_on_accept_pressed()` in
`scenes/hub/guild_board.gd` only calls `QuestManager.accept_quest(quest_id)`
(a task shows "Task accepted — travel to the site via the Map"). Nothing is
launched from the board.

The dungeon starts from the Travel Map, `_enter_dungeon(loc)` in
`scenes/hub/travel_map.gd`:

- if `data/dungeons/<dungeon_id>.tres` exists → authored dungeon, use its id;
- otherwise, if `DungeonGenerator.has_template(dungeon_id)` →
  `DungeonGenerator.generate(template, run_id)` with
  `run_id = "<quest_id>_<ticks>"`, then
  `DungeonManager.register_generated_dungeon(dungeon_data)`;
- then `push_scene("res://scenes/dungeon_world/dungeon_world.tscn",
  {dungeon_id, quest_id})`.

### Current task templates

| Quest id | Template | Type |
| --- | --- | --- |
| task_clean_basement | basement | procedural |
| gather_moonberries | forest | procedural |
| task_kill_mr_cuddles | garden | procedural |

## Travel map

`scenes/hub/travel_map.gd` — map canvas with clickable location pins driven by `MapLocationData` resources.

### MapLocationData resource

| Field | Type | Description |
| --- | --- | --- |
| id | String | Unique identifier |
| display_name | String | Pin label |
| map_position | Vector2 | Normalized 0–1 position on the map canvas |
| dungeon_id | String | If set, travel pushes dungeon_world.tscn |
| town_scene_path | String | If set, travel pushes this scene |
| activating_quest_id | String | Quest that gates this pin |
| activating_phase_indices | Array[int] | Phase indices during which the pin is active (empty = all phases) |
| always_active | bool | Pin always visible and enabled regardless of quest state |

### Pin visibility rules

- `always_active = true` → always visible and clickable
- Otherwise: visible when `activating_quest_id` is active or completed;
  clickable only when active AND the current phase is in `activating_phase_indices`

### Current map locations (`data/map_locations/`)

| id | Quest | Active phases | Destination |
| --- | --- | --- | --- |
| atalake_manor | atalake_investigation | 0, 2 | atalake_manor dungeon |
| collapsed_tenement | atalake_investigation | 1 | collapsed_building dungeon |

### Confirm dialog

Clicking an active pin opens a modal overlay (full-screen `MOUSE_FILTER_STOP`
Control → `CenterContainer` → `PanelContainer`) with the location name and the
current quest phase description. Travel / Cancel buttons; ESC closes it. On
confirm: `_enter_dungeon(loc)` pushes `dungeon_world.tscn` with
`{dungeon_id, quest_id}` (see Accept flow), or the `town_scene_path`.

## Journal (quest log)

`scenes/hub/journal.gd` — read-only quest log. No entry point since the 3D hub (dead code, listed in PROJECT_STATUS).

- **Left panel**: scrollable list of quests grouped by status (Active / Completed). `[M]` badge for main quests, `[T]` for tasks.
- **Right panel**: detail view — quest name, description and objectives. For
  multi-phase quests, only the current phase's objectives. Completed objectives
  are marked `[DONE]`.

No actions — quests are accepted via the Guild Board.

## Quest system

### QuestData (`scripts/resources/quest_data.gd`)

| Field | Type | Description |
| --- | --- | --- |
| id | String | Unique identifier |
| display_name | String | |
| description | String | Shown when there are no phases (or as fallback) |
| phases | Array[QuestPhaseData] | Non-empty = multi-phase quest |
| objectives | Array[QuestObjective] | Used only when phases is empty |
| prerequisite_quest_ids | Array[String] | Must all be completed before the quest is available |
| reward_gold | int | |
| reward_items | Array[ItemData] | |
| is_main_quest | bool | Shows the `[M]` badge |
| is_repeatable | bool | Shows the `[T]` badge (repeatable task) |
| dungeon_template | String | Template id for procedural task dungeons |

### QuestPhaseData (`scripts/resources/quest_phase_data.gd`)

| Field | Type | Description |
| --- | --- | --- |
| description | String | Shown as the quest description while in this phase |
| completion_type | enum | DEFEAT_BOSS or SET_FLAG |
| completion_target | String | Boss id or flag name |
| completion_flag | String | Story flag set on phase completion |

### QuestManager (autoload)

Phase-aware quest tracking. The phase index is stored as story flag
`quest_{id}_phase` (persisted via SaveManager).

| Method | Description |
| --- | --- |
| `accept_quest(id)` | Marks accepted (`quest_{id}_accepted` story flag) |
| `is_quest_active(id)` | Accepted AND NOT completed |
| `is_quest_completed(id)` | Completion flag is set |
| `is_quest_available(id)` | Not accepted + all prerequisites completed |
| `get_available_quests()` | All quests eligible for guild board display |
| `get_quest_phase_index(id)` | Current phase index (int) from the story flag |
| `_on_story_flag_set(flag, value)` | Checks SET_FLAG phases/objectives across active quests |
| `_on_combat_ended(victory, defeated_ids)` | Checks DEFEAT_BOSS phases/objectives |
| `_advance_phase(quest_id)` | Increments the phase, emits `quest_phase_advanced`, or completes the quest on the last phase |

EventBus signals: `quest_accepted(quest_id: String)`,
`quest_phase_advanced(quest_id: String, new_phase_idx: int)`,
`quest_completed(quest_id: String)`.

### Current quests (`data/quests/`)

| id | Type | Phases | Notes |
| --- | --- | --- | --- |
| atalake_investigation | Main quest | 3 | Part I: manor questioning → Part II: tenement → Part III: manor boss |
| task_clean_basement | Task | 1 | KILL_ALL procedural basement |
| gather_moonberries | Task | 1 | Collect 5 moonberries, procedural forest |
| task_kill_mr_cuddles | Task | 1 | Defeat the minotaur, procedural garden |
| doctors_supplies | Task | 1 | |
| act1_investigation | Quest | 1 | |

## Mission loop

A mission is a procedural dungeon run that ends with a boss:

```text
mission board → Start mission → mission dungeon → boss room → exit → rewards → mission board
```

1. The mission board (`scenes/hub/mission_board.gd`) lists every
   `MissionData` from `MissionDatabase` (indexed from `data/missions/`), sorted by `recommended_level` (shown as difficulty squares), with
   "Done" on completed ones. Completed missions stay listed and can be
   replayed. Locked missions stay listed, disabled, as "Locked" with what
   unlocks them (see [Unlock conditions](#unlock-conditions)).
2. Selecting a mission (click or arrow keys) shows its
   [briefing](#mission-briefing) beside the list.
3. Start mission (disabled when `MissionLauncher.can_launch(mission)` is
   false):
   - `MissionLauncher.make_run_id(mission)` → `"<mission_id>_<ticks>"`;
   - `MissionLauncher.build_dungeon(mission, run_id)` →
     `DungeonGenerator.generate(mission.dungeon_template, run_id, -1, boss)`,
     where `boss` is the mission's encounter id
     (`MissionLauncher.boss_encounter_id`); it replaces the template's own
     `boss_encounter`, so every mission dungeon ends in exactly one BOSS room
     fighting the mission's encounter;
   - `DungeonManager.register_generated_dungeon(dungeon)`;
   - `SceneManager.push_scene(dungeon_world.tscn, {dungeon_id: run_id,
     quest_id: "", mission_id})`. The board is stashed, so leaving the
     dungeon returns to it. A run reopened from a save
     ([save system](save-system.md#dungeon-run)) returns to the hub instead;
     the mission still pays.
4. In the dungeon, the exit stays sealed until the boss room is cleared
   (`DungeonWorld.is_boss_defeated`).
5. Leave at the exit → `_do_exit_leave()` calls
   `MissionLauncher.finish_mission(mission_id, boss_beaten)` (true only when
   the dungeon has a BOSS room and it is cleared) before popping
   back to the board, which refreshes in `receive_data` and selects the
   next mission to do.

Leaving any other way (game menu, party wipe) pays nothing.

### Rewards

`MissionLauncher.compute_outcome(mission, boss_defeated, already_completed)`
(pure) returns `{complete, gold_awarded}`. `finish_mission` applies it:
`GameManager.mark_mission_complete(id)` and
`GameManager.add_gold(gold_reward)`. There is no XP
([decision](decisions/2026-12-21-no-xp-progression-by-gold.md)). Rewards are
paid once: replaying a completed mission pays nothing beyond the gold its fights
drop.

## Unlock conditions

A mission is unlocked when both hold (`MissionDatabase.is_unlocked`):

- every id in `MissionData.required_missions` is in
  `GameManager.completed_missions`;
- every `UnlockCondition` in `MissionData.unlock_conditions` passes
  (`DungeonManager.check_all_conditions`, the same story-flag / clue checks
  as dungeon events). Use `STORY_FLAG` or `HAS_CLUE`; `ROOM_VISITED` needs an
  open dungeon and never passes in the hub.

A completed mission always counts as unlocked, so it stays replayable (and
older saves where a later mission was done first keep it open).

The board shows a locked mission greyed with "Complete first: <names>" or
"Not available yet"; it cannot be selected, and Start stays disabled for a
locked mission. `MissionDatabase.get_available(completed)` returns the unlocked,
not yet completed missions. Unlocks are derived from `completed_missions`
and story flags, so the save format does not change.

Alpha data (placeholder chain, 2026-12-22): Wolves at the Edge is open from
the start, Bandit Camp Raid needs it, The Beast in the Woods needs Bandit
Camp Raid.

## Mission briefing

The right side of the mission board (`select_mission`). Shows the mission
name, summary, the first enemy of the boss fight as a 3D model, the boss roster
(from `encounter_path`), the difficulty (`recommended_level`, out of 5), the
reward (gold, or "Already claimed"), the party, Back and Start mission. A
mission with no boss shows "Unknown" and cannot start.

## MissionData resource

```gdscript
@export var id: String
@export var display_name: String
@export var summary: String            # briefing text
@export var recommended_level: int     # difficulty hint ("Difficulty N"), no hero levels
@export_file("*.tres") var encounter_path: String  # boss encounter
@export var enemy_count_min: int = 1   # board hint; random fallback range of resolve_encounter()
@export var enemy_count_max: int = 5
@export var dungeon_template: String   # DungeonGenTemplate id in data/dungeon_templates/
@export var gold_reward: int           # paid once, on first completion
```

**Current missions:**

| id | display_name | Level | Dungeon template | Boss |
| --- | --- | --- | --- | --- |
| mission_easy_01 | Wolves at the Edge | 1 | basement | encounter_wolves |
| mission_medium_01 | Bandit Camp Raid | 3 | bandit_toll | encounter_bandits |
| mission_hard_01 | The Beast in the Woods | 5 | garden | encounter_minotaur |

These are placeholders until the 5 alpha missions are written (Phase 4).

## MissionLauncher

`scripts/utils/mission_launcher.gd` — `class_name MissionLauncher`
(RefCounted, never instantiated).

| Function | Purpose |
| --- | --- |
| `boss_encounter_id(mission)` | Encounter file name of `encounter_path`, without `.tres` |
| `can_launch(mission)` | The dungeon template and the boss encounter exist |
| `make_run_id(mission)` | Unique dungeon id for one run |
| `build_dungeon(mission, run_id, rng_seed = -1)` | Generated `DungeonData` with the mission's boss, or null |
| `build_dungeon_scene_data(mission, run_id)` | `{dungeon_id, quest_id: "", mission_id}` for `dungeon_world.tscn` |
| `compute_outcome(mission, boss_defeated, already_completed)` | Pure reward rule, idempotent |
| `finish_mission(mission_id, boss_defeated)` | Applies the outcome to `GameManager` |
| `build_battle_data(...)`, `resolve_encounter(mission)` | Single battle with no dungeon: only the VoxelGen combat test scene and the battle capture tool use them |

Constants: `DUNGEON_WORLD_SCENE`, `BATTLE_MAP_ID = "forest_clearing"`,
`BATTLE_ARENA_CENTER = Vector3(128, 3, 145)`.

## Mission completion tracking

`GameManager.completed_missions: Array[String]` — mutated by
`mark_mission_complete(id)` (idempotent). Serialized in the save file under
`completed_missions`; older saves load with an empty list. When a mission
completes, the mission's `gold_reward` is added. Older saves may still carry
`mission_<id>_xp_awarded` / `quest_<id>_xp_*` story flags from before XP was
dropped; nothing reads them.

## Save & quit

```gdscript
SaveManager.auto_save()
SceneManager.replace_scene("res://scenes/main_menu/main_menu.tscn")
```

`replace` (not `push`) because the main menu is the root of the navigation
tree. Continue / Load Game always land back at the hub via
`SceneManager.replace_scene("res://scenes/hub/hub.tscn")`.

## What was removed

Deleted between 2026-04-27 and 2026-05-01: the 3D voxel overworld (GridMap
terrain, decorations, day/night sun arc), player movement / sprint / orbit
camera / fast travel, roaming enemies, location and connection markers,
MapData and its family of resources, MapDatabase / MapLoader / MapCache,
LocationData, the map editor, and the heightmap painting workflow.

The forest clearing battle background and the whole terrain pipeline
(`scripts/terrain/`, `assets/terrain_textures/`) were removed on 2026-12-20
([decision](decisions/2026-12-20-voxelgen-only.md)); battles use the VoxelGen
hall.

## Related pages

- [Combat System](combat-system.md) — battles in dungeon rooms
- [Save System](save-system.md) — `completed_missions` persistence
- [NPC & Dialogue System](npc-and-dialogue-system.md) — hub interactions
- [Scene Management & UI](scene-management-and-ui.md) — push/pop/replace patterns
- [Loot & Economy](loot-and-economy.md) — post-battle rewards
- [Dungeon World System](dungeon-world-system.md) — the 3D dungeon the Travel Map and missions launch

### Changelog

- **2026-12-19** — Accept flow corrected: the guild board only accepts; the Travel Map generates the run and pushes `dungeon_world.tscn`.
- **2026-12-20** — Battle background: VoxelGen hall instead of the forest clearing.
- **2026-12-21** — Mission loop: a mission generates its own dungeon (`dungeon_template`) with its encounter as the boss, and pays gold and XP once when the party leaves after the boss. No mission board button in the menu hub: the walkable 3D hub will open it ([decision](decisions/2026-12-21-3d-hub-in-alpha.md)).
- **2026-12-21** — No XP: `reward_xp` / `xp_reward` removed from quests, quest phases and missions; rewards are gold and items ([decision](decisions/2026-12-21-no-xp-progression-by-gold.md)). The mission board reads `MissionDatabase`.
- **2026-12-22** — Mission unlock conditions: `required_missions`, `unlock_conditions`; the 3 missions form a chain.
- **2026-12-22** — The hub is a walkable outdoor village of VoxelGen assets; each service is a station, opened with E ([decision](decisions/2026-12-22-hub-outdoor-village.md)). The mission board is reachable from the hub again.
- **2026-12-23** — The hub becomes a market square closed by 32 houses (16 can be entered) built from a VoxelGen house kit; streets blocked by carts; a keeper behind each service stall ([decision](decisions/2026-12-22-hub-outdoor-village.md)).
- **2026-12-23** — Inside a house the roof stays; the camera comes closer (2.5 m) and stays under the ceiling instead (Thomas's editor test). The camera jumps once at the doorway (no smoothing).
- **2026-12-23** — The briefing is part of the mission board; `mission_briefing.tscn` is deleted ([decision](decisions/2026-12-23-dark-oak-ui.md)).
- **2026-12-23** — The "Party camp" station opens the game menu ([decision](decisions/2026-12-23-camp-ui.md)).
