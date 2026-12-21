# Loot & Economy

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

The economy revolves around gold earned in dungeon fights, as quest rewards
and as mission rewards (`gold_reward`, paid once,
[mission loop](hub-and-missions.md#rewards)), and spent on backpack
upgrades, passive-tree nodes, crafting and shops. There is no XP: gold buys
all progression ([decision](decisions/2026-12-21-no-xp-progression-by-gold.md)). Loot is generated from weighted tables
after each battle and displayed on a Tetris-style loot grid.

**Key files:**

- `scripts/resources/loot_table.gd`, `scripts/resources/loot_entry.gd`
- `scripts/systems/loot/loot_generator.gd`
- `scenes/loot/loot.gd` — post-battle loot grid UI (3-column layout with embedded tooltip and DiscardZone)

## Loot tables

```gdscript
# LootTable
@export var entries: Array[LootEntry]
@export var roll_count: int = 1
@export var guaranteed_drops: Array[ItemData]

# LootEntry
@export var item: ItemData
@export var drop_chance: float   # 0.0-1.0 (preferred)
@export var weight: float        # Legacy fallback
```

### Rolling methods

**Drop chance system** (if any `entry.drop_chance > 0`): each entry is rolled
independently; on success the item is added to the loot pool.

**Weighted system** (if all `drop_chance = 0`): roll `roll_count` times, pick
from the pool based on relative weights.

### Generation flow

```text
LootGenerator.generate_loot(encounter, enemies) -> Array[ItemData]
  1. Use encounter.override_loot_table if set
  2. Else: roll each enemy's loot_table
  3. Always include guaranteed_drops
```

## Post-battle loot grid

After victory, loot is placed on a **Tetris-style grid** (not a list):

- Grid shape defined by `EncounterData.loot_grid_template`
- Items placed one by one, highest rarity first
- Items that don't fit are **discarded** (no auto-stash)
- The player drags items from the loot grid into their inventory or stash
- Unclaimed items are lost when the screen closes

## Chest loot

The ChestData resource and ChestDatabase autoload remain in place for treasure
rooms and mission-reward chests. Chests are not currently spawned anywhere in
the live chain (the old overworld `chest_marker.gd` was deleted).

**Key files:**

- `scripts/resources/chest_data.gd` — ChestData resource (loot_table, guaranteed_items, gold_reward)
- `scripts/autoload/chest_database.gd` — autoload scanning `data/chests/`

### ChestData properties

```gdscript
@export var id: String
@export var loot_table: LootTable             # Rolled via LootGenerator.roll_table()
@export var guaranteed_items: Array[ItemData]
@export var gold_reward: int
@export var loot_grid_template: GridTemplate  # null = default 8x5
@export var unlock_flag: String               # Story flag required to open
@export var one_time_only: bool = true        # Persists opened state
@export var visual_type: String = "wooden"    # wooden/iron/gold/ornate
```

### Loot generation

```text
LootGenerator.roll_table(chest_data.loot_table) + chest_data.guaranteed_items
→ passed to the loot screen with source: "chest" (shows "Chest Loot" title)
```

### Persistence (when chests are spawned)

- Flag key: `chest_<chest_id>_opened` stored in `GameManager.story_flags`
- Checked on `_ready()` to show the opened visual
- Respawnable chests (`one_time_only = false`) skip the flag check

## Dungeon room loot

Vault and Cache dungeon rooms generate loot from dedicated loot tables using
`LootGenerator.roll_table()` (the same static method used for chest loot).
Loot is generated once per room on first open and cached in
`dungeon_world.gd`'s `_room_loot: Dictionary` for the dungeon run.

**Loot tables:**

- `data/loot_tables/loot_dungeon_cache.tres` — drop-chance table: potions (common/uncommon), common gems, T1 upgrade mats
- `data/loot_tables/loot_dungeon_vault.tres` — drop-chance table: uncommon/rare potions, uncommon gems, uncommon armor pieces, T2 upgrade mats

The loot is pushed to the standard `loot.tscn` screen with `source: "dungeon"`.
After taking, the room's loot cache is set to `[]` — items do not respawn. The
room remains re-interactable and shows an "emptied" state panel.
