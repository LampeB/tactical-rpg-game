# Save System

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

**Version 13** save system with multi-slot ring buffer history and auto-save.
Each slot keeps a rolling history of saves. Legacy single-file saves are
auto-migrated.

**Key file:** `scripts/autoload/save_manager.gd`

**Version history:**

- **v12** — `dungeon_run`: the dungeon open when saving, reopened at the same
  place on load (see [Dungeon run](#dungeon-run)). Older saves have none.
- **v11** — `quest_items` (item_id → count, quest pocket). Older saves load with an empty dict.
- **v10** — `dungeon_states` (dungeon exploration persistence) via
  `DungeonManager.serialize()` / `deserialize()`: explored rooms, current
  room, boss-cleared state, one-shot triggered event IDs per room.
  `combat_cleared` is intentionally excluded (session-only, resets on
  dungeon re-entry). Older saves start all dungeons fresh.
- **v9** — `completed_missions`. Older saves load with an empty list.
- **v8** — version-gated vitals re-clamping: the "HP == base stat → assume
  full health" heuristic only runs for saves < v8. New saves clamp vitals to
  the equipment-aware max.
- **v7** — master grid backpack model: `purchased_cells` cumulative across
  tiers. Saves ≤ v6 have `purchased_cells` reset to `[]` on load.
- **v6** — backpack tier system with 10 tiers
- **v5** — multi-slot ring buffer

## Storage structure

```text
user://saves/
├── slot_0/
│   ├── meta.json         # Lightweight display metadata
│   ├── save_0.json       # Ring buffer entry 0
│   ├── save_1.json       # Ring buffer entry 1
│   └── ... (up to save_4.json)
├── slot_1/ ... slot_4/   # 5 manual slots total
└── auto/
    ├── meta.json
    └── save_0/1/2.json   # Auto-save history (3 entries)
```

**Ring buffer**: MAX_HISTORY = 5 (manual), 3 (auto). New saves overwrite the oldest entry.

## Meta entry format

```json
{
  "save_index": 0,
  "timestamp": "2026-02-28T15:30:45",
  "playtime_seconds": 3600.5,
  "gold": 1500,
  "location": "The village",
  "act": 1,
  "squad_names": ["Kael", "Lyra", "Vex"]
}
```

Used by the list of saves without loading the full save. `location` is the mission or
quest of the open dungeon, else the name of the town the party is in; saves made before 2026-12-23 say
"Overworld". `act` copies the story flag of that name (1 when missing) for the main menu,
which takes the colours of the last save (`get_last_act()`); a load reads the flag.

## Serialized state

| Field | Source |
| --- | --- |
| version | Save format version (13) |
| gold | `GameManager.gold` |
| story_flags | `GameManager.story_flags`, with the current and the visited [towns](hub-and-missions.md#towns) |
| current_location | `GameManager.current_location_name` |
| map_id | `GameManager.current_map_id` (default "forest_clearing" — the battle background) |
| completed_missions | `GameManager.completed_missions` (Array[String]) |
| dungeon_states | `DungeonManager.serialize()` |
| roster_ids | `Party.roster` keys |
| squad | `Party.squad` |
| stash | `Party.stash` (`{item_id, rarity}` each), also while it is closed in a dungeon |
| grid_inventories | Per-character placed items (item_id, pos, rotation) |
| backpack_states | Per-character `{tier, purchased_cells}` |
| unlocked_passives | Per-character unlocked node IDs |
| known_recipes | `Party.known_recipes`: per-character skill IDs of the [spell recipes](spell-recipes.md) assembled once |
| character_vitals | Per-character `{current_hp, current_mp}` |
| playtime_seconds | Accumulated play time |
| quest_items | `Party.quest_items` (item_id → count; keys cast to `str`, values to `int` on load) |
| dungeon_run | `DungeonManager.snapshot_active_run()`: the open dungeon run, `{}` in the hub |

## SaveManager API

| Method | Description |
| --- | --- |
| `save_to_slot(slot_index)` | Manual save to slot 0–4 |
| `load_from_slot(slot_index, history_index)` | Load from a slot, optionally a specific history entry |
| `auto_save()` | Auto-save to the auto slot |
| `load_auto_save(history_index)` | Load from the auto-save slot |
| `load_most_recent()` | Load the newest save across all slots |
| `get_slot_meta(slot_index)` | Display metadata for a slot |
| `get_all_slots_meta()` | Metadata for all 5 slots |
| `get_auto_save_meta()` | Auto-save slot metadata |
| `delete_slot(slot_index)` | Delete a manual slot |
| `has_any_save()` | Whether any save exists |
| `snapshot_game()` | The whole game as a save writes it, without an open dungeon; nothing is written on disk |
| `restore_game(snapshot)` | Puts that game back; the time played and the tutorials read stay |

## Restore flow

1. `SaveManager.load_from_slot()` reads the JSON
2. Builds the Party object from serialized data
3. **Backpack states are restored BEFORE the roster** to get the right grid templates
4. Calls `GameManager.restore_game_state(party, gold, flags, location, map_id)`
   and replays each id in `completed_missions` through `mark_mission_complete`
5. `map_id` sets `GameManager.current_map_id` (battle background lookup)
6. `dungeon_run` goes to `DungeonManager.set_pending_run()`
7. The Continue / Load flow in `main_menu.gd` / `options_page.gd` then calls
   `SceneManager.replace_scene(Towns.get_current().scene_path)`; the hub's
   `_ready()` takes the pending run, if any, and pushes `dungeon_world.tscn`
   with `{resume_run}`, so the player is back in the dungeon

## Dungeon run

Loading a save made inside a dungeon brings the party back into that
dungeon, in the same room
([decision](decisions/2026-12-22-load-resumes-dungeon.md)).

- While it shows a dungeon, `dungeon_world` registers itself with
  `DungeonManager.set_run_owner()` (a weak reference). On save,
  `DungeonManager.snapshot_active_run()` calls its `snapshot_run()`; once the
  scene is freed there is no run, so a save in the hub stores `{}`. A save
  from the Esc menu is made over the dungeon, so it always
  has it.
- A procedural dungeon is not saved room by room: `DungeonGenerator`
  records its recipe on the `DungeonData` (`generator_template`,
  `generator_seed`, `generator_boss`) and the same recipe rebuilds the same
  layout. An authored dungeon is just its id.
- `snapshot_run()` keys:

| Key | Content |
| --- | --- |
| dungeon_id | Run id (procedural) or `data/dungeons/` id |
| generator | `{template, seed, boss}`, `{}` for an authored dungeon |
| quest_id, mission_id | What the run is for; a mission still pays when the party leaves after its boss |
| current_room_id, player_position, player_yaw | Where the party stands |
| cleared | Cleared fights: room ids and `room#x_y` combat cells |
| revealed, used | Minimap: rooms seen, rooms whose content is spent |
| open_doors | Doors the party opened: `room_a\|room_b` → side the leaves swing to. Missing in older saves: doors between two rooms already entered are then open |
| exit_offered | Whether leaving was already offered, everything being explored |
| room_loot | Items in the shut vaults and caches, `{item_id, rarity}` (`[]` once opened; bare ids in older saves) |
| left_items | What lies [on the ground](loot-and-economy.md#in-a-dungeon): room id → `{items: [{item_id, rarity}], at: [x, z]}`. Missing in older saves: nothing |
| modifiers | Shrine modifiers of the run |
| cleared_fired | `dungeon_completed` already sent for this run |
| game_before | The game as it was before the party left, given back after a [defeat](dungeon-world-system.md#defeat) |

- On load, `dungeon_world._resume_run()` rebuilds or loads the dungeon
  (`DungeonManager.restore_run_dungeon`), then `apply_run_state()`. If the
  dungeon cannot be rebuilt, it pops back to the hub.
- Story flags (vault keys, secret rooms, events) and `dungeon_states`
  (one-shot events, visits) are saved as before.
- Known limits (alpha): a fight in progress cannot be saved (the Esc menu is
  closed during combat); unopened vault and cache loot is re-rolled; an NPC
  deal offered but not settled is dropped; a dungeon template edited after
  the save can rebuild a different layout: the party stands in the room with
  the saved id (or the entry room if there is none), and progress may not
  match. Secret rooms already open show their "new path" toast again. A run
  saved in the exit room does not reopen the exit panel: step out and back
  in. A run saved before 2026-12-24, when rooms were 24 m wide, reopens in the middle
  of its room. The hub shows for one fade before the dungeon reopens.

## Auto-save triggers

- Esc menu, Options: Quick save, and Leave (main menu or desktop) — `SaveManager.auto_save()`; inside a
  dungeon they keep the open run, so Continue goes back into it
- (Planned) after mission completion — currently the player saves manually on returning to the hub

Saving and resuming in the middle of a dungeon is covered by
`tests/integration/test_dungeon_run_save.gd`.

## Legacy migration

The old `user://save.json` (pre-v5) is imported to slot_0 on first run.

## Playtime tracking

`_playtime_accumulator` tracks seconds since the last save. Started on
`new_game()` or `load_*`, added to the total on each save, shown in the slot metadata.

## The list of saves

`scenes/menus/camp/options/saves_page.gd`, in the options of the game menu and of the
main menu. The quick save comes first, then the five slots; the chosen one shows its
date, place, squad, time played and gold.

- **Save**: Enter writes in the chosen line, the quick save to begin with. A line keeps
  its last saves (3 for the quick save, 5 for a slot), so writing over one loses nothing
  at once.
- **Load**: opens on the last game played. Left and Right choose an earlier save of the
  line.
- **Erase** (Delete key) asks once more; the quick save cannot be erased.

`SaveManager.saves_dir` is the folder of the saves; tests point it elsewhere.

## Related pages

- [Characters & Party](characters-and-party.md) — all party state serialized
- [Backpack Tier System](backpack-tier-system.md) — backpack states persisted
- [Passive Skill Tree](passive-skill-tree.md) — unlocked passives persisted
- [Hub & Missions](hub-and-missions.md) — `completed_missions`
- [Dungeon Exploration System](dungeon-exploration-system.md) — `dungeon_states`
- [Scene Management & UI](scene-management-and-ui.md) — the pages that save and load

## Changelog

- **2026-12-31** — `act` in the metadata, from the story flag of that name.
- **2026-12-27** — A game loads in the town the party was in.
- **2026-12-26** — `dungeon_run.game_before`, `snapshot_game()` and `restore_game()`: a defeat in a dungeon undoes it.
- **2026-12-24** — `dungeon_run.left_items`; vault and cache loot keeps its rarity.
- **2026-12-23** — The list of saves is a page of the camp; a save tells its place; leaving to the desktop saves too.
- **2026-12-23** — v13 `known_recipes`; an older save knows what its backpacks make.
- **2026-12-22** — v12 `dungeon_run`: a save made in a dungeon reopens it at the same place on load.
