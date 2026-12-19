# Save System

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

**Version 11** save system with multi-slot ring buffer history and auto-save.
Each slot keeps a rolling history of saves. Legacy single-file saves are
auto-migrated.

**Key file:** `scripts/autoload/save_manager.gd`

**Version history:**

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
  "location": "Hub",
  "squad_names": ["Kael", "Lyra", "Vex"]
}
```

Used by the save/load menu without loading the full save.

## Serialized state

| Field | Source |
| --- | --- |
| version | Save format version (11) |
| gold | `GameManager.gold` |
| story_flags | `GameManager.story_flags` |
| current_location | `GameManager.current_location_name` |
| map_id | `GameManager.current_map_id` (default "forest_clearing" — the battle background) |
| completed_missions | `GameManager.completed_missions` (Array[String]) |
| dungeon_states | `DungeonManager.serialize()` |
| roster_ids | `Party.roster` keys |
| squad | `Party.squad` |
| stash | `Party.stash` (item IDs) |
| grid_inventories | Per-character placed items (item_id, pos, rotation) |
| backpack_states | Per-character `{tier, purchased_cells}` |
| unlocked_passives | Per-character unlocked node IDs |
| character_vitals | Per-character `{current_hp, current_mp}` |
| playtime_seconds | Accumulated play time |
| quest_items | `Party.quest_items` (item_id → count; keys cast to `str`, values to `int` on load) |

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

## Restore flow

1. `SaveManager.load_from_slot()` reads the JSON
2. Builds the Party object from serialized data
3. **Backpack states are restored BEFORE the roster** to get the right grid templates
4. Calls `GameManager.restore_game_state(party, gold, flags, location, map_id)`
   and replays each id in `completed_missions` through `mark_mission_complete`
5. `map_id` sets `GameManager.current_map_id` (battle background lookup)
6. The Continue / Load flow in `main_menu.gd` / `save_load_menu.gd` then calls
   `SceneManager.replace_scene("res://scenes/hub/hub.tscn")`

## Auto-save triggers

- `GameManager.new_game()` — after initial setup
- Hub Save & Quit button — explicit save then `replace_scene` to the main menu
- (Planned) after mission completion — currently the player saves manually on returning to the hub

Saving and resuming in the middle of a dungeon must be tested for the alpha (Phase 3).

## Legacy migration

The old `user://save.json` (pre-v5) is imported to slot_0 on first run.

## Playtime tracking

`_playtime_accumulator` tracks seconds since the last save. Started on
`new_game()` or `load_*`, added to the total on each save, shown in the slot metadata.

## Save/load menu

`scenes/menus/save_load_menu.tscn` — pushed via SceneManager with
`{mode: "save" or "load"}`. Auto-save card first, then slots 1–5. Each card
shows label, timestamp, playtime, gold and squad names; manual slots have a
Delete button.

## Related pages

- [Characters & Party](characters-and-party.md) — all party state serialized
- [Backpack Tier System](backpack-tier-system.md) — backpack states persisted
- [Passive Skill Tree](passive-skill-tree.md) — unlocked passives persisted
- [Hub & Missions](hub-and-missions.md) — `completed_missions`
- [Dungeon Exploration System](dungeon-exploration-system.md) — `dungeon_states`
- [Scene Management & UI](scene-management-and-ui.md) — save/load menu navigation
