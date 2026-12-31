# Hub & Missions

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

Out of battle, the player walks a town and opens its services.
Missions and quests launch battles or dungeons, then return to the hub. The
hub fronts the existing systems (combat, grid inventory, shops, crafting,
passive tree, save/load). Since 2026-12-22 it is a walkable third-person
3D hub, a town's market square since 2026-12-23
([decision](decisions/2026-12-21-3d-hub-in-alpha.md),
[village](decisions/2026-12-22-hub-outdoor-village.md)).

**Key files:**

- `scenes/hub/hub.gd` / `hub.tscn` — the village hub: layout (stations, scenery, ground), station use, party auto-init, doctor heal
- `scenes/hub/tarvil.gd` / `tarvil.tscn` — the second town, on the same script
- `scripts/systems/missions/towns.gd` — `Towns`: the current town, the visited ones, travelling; `data/towns/*.tres`, `scripts/resources/town_data.gd`
- `assets/voxelgen/village/` — the village assets, built by VoxelGen (`library/village.py`)
- `scenes/hub/departure/departure_table.gd` / `.tscn` — the one place to leave from: missions, story, contracts, towns, on a relief map
- `scripts/systems/missions/departures.gd` — `Departures`: missions, quests and towns in one form, their place, their dungeon
- `scenes/hub/departure/map_model.gd` — the relief map; `map_table.gd` shows it on the square, `map_stage.gd` on the screen
- `scripts/utils/mission_launcher.gd` — mission dungeon building, outcome rules and rewards
- `scripts/resources/mission_data.gd` — MissionData
- `scripts/resources/quest_data.gd` — QuestData (multi-phase story/task quests)
- `scripts/resources/quest_phase_data.gd` — QuestPhaseData (one phase of a multi-phase quest)
- `scripts/resources/map_location_data.gd` — MapLocationData (a place on the relief map)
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
  `library/keepers.py`) `KEEPER_BACK` metres behind the stall. Their faces are alive, and they
  smile and speak when the leader comes to the stall (`_greet()`) and when their counter opens (the doctor has no counter).
  See [characters-and-party.md](characters-and-party.md).
- `SCENERY`: a fountain in the middle; a great tree, taller than the roofs, in the north-east, with a
  tavern's terrace under it (`TERRACE_TABLES`, turned into tables, benches and chairs by `terrace()`) and
  the tavern's sign on the house behind; lamps, flower boxes, the notice board and the signpost, the well, a cart, crates, barrels
  and a small tree (kept clear of the doors), and the street blockers. `FOLIAGE_BOX` keeps the follow
  camera under the leaves. `great_tree.glb` is bare: `GreatTreeLeaves` grows about
  16,000 separate leaves at the ends of its twigs, in one MultiMesh, with holes along the sun's rays.
  The wind moves them in `tree_leaves.gdshader`, the shadow with them, and a few fall.
  `FountainWater` replaces the still `water` of `fountain.glb`: basins in voxel columns, jets and
  splashes, all in shaders, and a `ReflectionProbe` that takes one picture of the square for the
  fountain alone. The lamps and the campfire burn (`VoxelFlame`, see
  [dungeon-world-system.md](dungeon-world-system.md#lighting)). The only stalls on the square are the
  service stalls, so every stall has a keeper and a prompt. No prompt is
  offered while the leader is inside a house (no station through a wall).
- Ground: 2 m tiles in one MultiMesh per file over one flat collision slab (the cobbles are
  nine files cut from one pattern, placed by `StonePattern`);
  `ground_kind(x, z)` puts cobbles on the square and dirt in the streets
  (the spawn, `SPAWN`, is in the west street); houses have their own floor.
- Daylight: a warm sun with shadows and a sky-blue background. It comes from behind the great tree
  (`SUN_ANGLES`): the shade and the spots of light fall on the square, and the holes between the
  leaves follow its rays (`GreatTreeLeaves.SUN_SLANT`: change both together).

Walk up to a station: within `INTERACT_RADIUS` (2.6 m, ground plane) the
prompt `[key] <label>` shows, and the Interact key (E) calls `use_station(id)`. Esc opens the game
menu (inventory, spells, passives, stats, quests, glossary, options: save,
load, settings, leave). The key of the prompt is the one set for Interact.

| Station | Asset | Target |
| --- | --- | --- |
| `departure` | the relief map on a table (`map_table.tscn`, `OWN_SCENES`) | `push` departure_table.tscn |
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
from a dungeon room, and every dungeon is entered from the departure table.

## Towns

There are two towns ([decision](decisions/2026-12-27-second-town-and-teleport.md)). The first
is the [market square](#3d-hub). **Tarvil** (`tarvil.gd` extends `hub.gd` and
overrides the functions of its "The town" section) is a fishing village: the
same square with low houses on three sides, and on the south side a quay 4 m
deep on the sea, closed by a low invisible wall. It has a departure table, a
merchant, a doctor and the camp, but no weaver and no blacksmith.

The **Towns** list of the departure table takes the party to another town:

- the first journey is made by road, once the missions in
  `TownData.required_missions` are completed ("Wolves at the Edge" for Tarvil);
- a town already visited is reached by teleportation, at no cost;
- the town the party is in says "You are here". There is no way to travel from
  a dungeon.

`Towns.travel_to(town)` frees the town left behind and opens the other scene
with `{first_visit}`. A town's `_ready()` calls `Towns.arrive(id)`, which
writes the story flags `current_town` and `town_<id>_visited`: a save, a new
game and a defeat handle them like any flag. Loading opens
`Towns.get_current().scene_path`, and a dungeon is left for the town it was
entered from. On the map all roads start at the first town, so a road from
Tarvil goes through it (`map_model.gd` `get_route()`).

To add a town: a scene whose script extends `hub.gd`, and a `TownData` in
`data/towns/`. `TownData` is a `MapLocationData`, with `summary`, `scene_path`
and `required_missions`.

## Departure table

`scenes/hub/departure/departure_table.gd`. It replaces the mission board, the
guild board and the travel map
([decision](decisions/2026-12-23-departure-table.md)): choosing what to do,
seeing where it is and leaving are one gesture.

- **Left**: the lines of a group. **Missions**; **Story**, the quests done
  once; **Contracts**, the repeatable ones (`is_repeatable`); **[Towns](#towns)**. In progress comes
  first. The screen opens on the first group with something left to do.
- **Middle**: the relief map, made of cubes (`map_model.gd`). The camera goes to
  the selected place, a road of glowing cubes leads there and the enemies of the fight
  drop in as pawns. A name on the map selects its line.
- **Right** (`departure_brief.gd`): the text, the goals with their count and a box
  painted once reached, who to go back to, the enemies, the difficulty and the pay. A locked mission says what it needs.
- The Quests page of the game menu (`scenes/menus/camp/quests_page.gd`) lists the
  quests with the same lines and text; a quest is accepted from there too.
- **Set out**: the squad's pawn runs down the road, then the dungeon opens.
  Every dungeon (mission, story, contract) is left for the town it was entered from
  ([decision](decisions/2026-12-24-home-rarity-and-size.md)).

| Input | Does |
| --- | --- |
| Up, Down, or the cursor | chooses a line |
| Q, E (by position) | goes to the other groups |
| Enter, double click, or "Set out" | leaves |
| Esc | back to the town |

A quest is accepted when the squad sets out for it; there is no separate step.
The two quests with nowhere to go (`doctors_supplies`, `act1_investigation`)
offer "Accept" instead. A story quest never shows its monsters in advance.

`Departures.prepare(departure)` returns the data for `dungeon_world.tscn`:

- a mission → its own dungeon ([mission loop](#mission-loop));
- a quest whose `data/dungeons/<dungeon_id>.tres` exists → that dungeon;
- else `DungeonGenerator.generate(template, "<quest_id>_<ticks>")`. The id
  starts with the quest's: that is how its end is tied to it.

If the dungeon cannot be built, the quest is not accepted.

### Places (`data/map_locations/`)

| Field | Description |
| --- | --- |
| `id`, `display_name` | the name shows on the map |
| `map_position` | 0–1 on the map |
| `landmark` | its model, a key of `map_model.gd` `LANDMARKS` |
| `dungeon_id` | authored dungeon or template whose quests happen there |

A quest finds its place through its dungeon. A mission names its own
(`MissionData.map_location_id`), since several missions may share a template.
To add a place, add its `.tres`; `tests/unit/test_departures.gd` checks that
every mission and contract has one.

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
| is_main_quest | bool | Not read by any script for now |
| is_repeatable | bool | Listed under Contracts, can be done again |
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
| `get_available_quests()` | All quests that can be accepted |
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
departure table → Set out → mission dungeon → boss room → exit → rewards → town
```

1. The [departure table](#departure-table) lists every
   `MissionData` from `MissionDatabase` (indexed from `data/missions/`), sorted by `recommended_level`, with
   the completed ones marked. Completed missions stay listed and can be
   replayed. Locked missions stay listed with what
   unlocks them (see [Unlock conditions](#unlock-conditions)).
2. Selecting a mission shows its place, its boss fight and its pay.
3. Set out (disabled when `MissionLauncher.can_launch(mission)` is
   false):
   - `MissionLauncher.make_run_id(mission)` → `"<mission_id>_<ticks>"`;
   - `MissionLauncher.build_dungeon(mission, run_id)` →
     `DungeonGenerator.generate(mission.dungeon_template, run_id, -1, boss)`,
     where `boss` is the mission's encounter id
     (`MissionLauncher.boss_encounter_id`); it replaces the template's own
     `boss_encounter`, so every mission dungeon ends in exactly one BOSS room
     fighting the mission's encounter;
   - `DungeonManager.register_generated_dungeon(dungeon)`;
   - `SceneManager.replace_scene(dungeon_world.tscn, {dungeon_id: run_id,
     quest_id: "", mission_id})`. The dungeon takes the place of the table, so
     leaving it returns to the town, like a run reopened from a save
     ([save system](save-system.md#dungeon-run)).
4. In the dungeon, the exit stays sealed until the boss room is cleared
   (`DungeonWorld.is_boss_defeated`).
5. Leave at the exit, or when the game offers it once all is explored
   ([way out](dungeon-world-system.md#way-out)) → `_do_exit_leave()` calls
   `MissionLauncher.finish_mission(mission_id, boss_beaten)` (true only when
   the dungeon has a BOSS room and it is cleared) before popping
   back to the town with `{mission_done: id, gold, items}`; the hub then tells the mission
   and its pay. The table opens on the next mission to do.

Leaving any other way pays nothing. After a lost fight the hub gets `{party_fell: true}` and says
so: the game is back as it was before the departure ([defeat](dungeon-world-system.md#defeat)).

### Rewards

`MissionLauncher.compute_outcome(mission, boss_defeated, already_completed)`
(pure) returns `{complete, gold_awarded, items}`. `finish_mission` applies it:
`GameManager.mark_mission_complete(id)`, `GameManager.add_gold(gold_reward)`, and
`reward_items` to the stash, even a full one, since they are given only once. The dungeon
opens the stash again just before. Every mission gives a Spatial Rune, for the
[next bag](backpack-tier-system.md#between-tiers-tier-unlock) of a hero
([decision](decisions/2026-12-25-bag-rune-from-mission-bosses.md)). There is no XP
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

A locked mission shows "Complete first: <names>" or "Not available yet", and
cannot be left for. `MissionDatabase.get_available(completed)` returns the unlocked,
not yet completed missions. Unlocks are derived from `completed_missions`
and story flags, so the save format does not change.

Alpha data (placeholder chain, 2026-12-22): Wolves at the Edge is open from
the start, Bandit Camp Raid needs it, The Beast in the Woods needs Bandit
Camp Raid.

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
@export var reward_items: Array[ItemData]  # given once, with the gold
@export var map_location_id: String    # its place on the map (data/map_locations/)
```

**Current missions:**

| id | display_name | Level | Dungeon template | Boss |
| --- | --- | --- | --- | --- |
| mission_easy_01 | Wolves at the Edge | 1 | basement | encounter_wolf_pack |
| mission_medium_01 | Bandit Camp Raid | 3 | bandit_toll | encounter_bandit_gang |
| mission_hard_01 | The Beast in the Woods | 5 | garden | encounter_minotaur |

How hard they are: [difficulty of the missions](combat-system.md#difficulty-of-the-missions).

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
completes, the mission's `gold_reward` and `reward_items` are given. Older saves may still carry
`mission_<id>_xp_awarded` / `quest_<id>_xp_*` story flags from before XP was
dropped; nothing reads them.

## Save & quit

```gdscript
SaveManager.auto_save()
SceneManager.replace_scene("res://scenes/main_menu/main_menu.tscn")
```

`replace` (not `push`) because the main menu is the root of the navigation
tree. Continue / Load Game always land back in the party's town via
`SceneManager.replace_scene(Towns.get_current().scene_path)`.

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
- [Dungeon World System](dungeon-world-system.md) — the 3D dungeon the departure table opens

### Changelog

- **2026-12-31** — the keepers have a living face and greet the leader; a breeze in the streets.
- **2026-12-31** — The fountain, the great tree, the tavern, the fires and the sea are heard where they stand ([decision](decisions/2026-12-31-layered-fight-sounds.md)).
- **2026-12-27** — A second town, Tarvil, and teleporting between towns ([decision](decisions/2026-12-27-second-town-and-teleport.md)).
- **2026-12-26** — A lost fight in a dungeon brings the party back to the village as it was before it left.
- **2026-12-25** — The wolves and the bandits have a boss fight of their own, bigger than the fights before it.
- **2026-12-23** — A station opens with the Interact key (E unless changed); the prompt shows it.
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
- **2026-12-24** — Leaving is offered once a dungeon is explored, from any room.
- **2026-12-24** — A dungeon is left for the village, which tells what the mission paid.
- **2026-12-23** — The departure table replaces the mission board, the guild board and the travel map; the journal screen is deleted ([decision](decisions/2026-12-23-departure-table.md)).
- **2026-12-23** — Goals have a box; the Quests page of the game menu uses the lines and the brief of the departure table.
- **2026-12-24** — The village is heard: ambience, distant sounds, very low music, steps by floor (cobbles, dirt, planks) ([decision](decisions/2026-12-24-steps-and-ambience.md)).
- **2026-12-25** — Missions have `reward_items`; each gives a Spatial Rune once.
- **2026-12-31** — Irregular cobbles in the towns ([decision](decisions/2026-12-31-stones-and-darker-rooms.md)).
- **2026-12-31** — The square is dressed: fountain, great tree, tavern terrace, lamps and flowers; the tree's leaves let the sky and the sun through ([decision](decisions/2026-12-31-dressed-square-and-dungeons.md)).
- **2026-12-31** — The fountain, the leaves and the fires move; the sun comes from behind the great tree; floors and crossing walls no longer flicker through the house fronts (`HouseBuilder.TUCK`) ([decision](decisions/2026-12-31-a-world-that-moves.md)).
