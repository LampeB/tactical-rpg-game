# Loot & Economy

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

The economy revolves around gold earned in dungeon fights, as quest rewards
and as mission rewards (`gold_reward` and `reward_items`, paid once,
[mission loop](hub-and-missions.md#rewards)), and spent on backpack
upgrades, passive-tree nodes, crafting and shops. There is no XP: gold buys
all progression ([decision](decisions/2026-12-21-no-xp-progression-by-gold.md)). Loot is generated from weighted tables
after each battle and listed on the loot screen.

**Key files:**

- `scripts/resources/loot_table.gd`, `scripts/resources/loot_entry.gd`
- `scripts/systems/loot/loot_generator.gd`
- `scenes/loot/loot.gd` — loot screen (a `CounterScreen`, [the camp](scene-management-and-ui.md))
- `scenes/inventory/counter/loot_panel.gd` — its page: the inventory with the spoils in place of the stash
- `scripts/utils/loot_haul.gd` — what was found, and what stays behind (`LootHaul`)
- `scenes/dungeon_world/dungeon_ground.gd` — what lies in the rooms of a dungeon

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

## The loot screen

After a victory, or when a vault or a cache is opened, the chest opens by the fire
and the inventory page comes with the **spoils** in place of the stash
([decision](decisions/2026-12-23-loot-screen.md)). All that was found is listed,
the rarest first.

In a dungeon the spoils lie [on the ground](#in-a-dungeon) instead. Elsewhere,
**everything goes to the stash when the party leaves**, except what the player
marked to be left there.

| Gesture on the spoils | Effect |
| --- | --- |
| Right click | leaves the item there, or takes it after all |
| Double click | to its best place in the hero's backpack |
| Drag | to the backpack, a slot of the hero or the stash; merges with a twin |
| Delete, item in hand | leaves it there |
| Enter, Esc or the button | the party goes with what it keeps |

- An item of the party dropped on the spoils becomes one of them: it goes back
  to the stash on leaving, unless it is marked.
- The stash holds 100 items. When what is kept does not fit, the party cannot
  leave: the button tells how many items to leave.
- The rest works as in the inventory ([controls](scene-management-and-ui.md#inventory-controls)).
- `EncounterData.loot_grid_template`, `ChestData.loot_grid_template` and
  `data/loot_grids/` belonged to the old loot grid and are not read any more. They
  go with the rework of the combat screens, which still pass the first one.

After a fight the music fades out when the screen opens, and the one from before the
fight comes back when it closes. A chest, a cache or a vault keeps the music. The ambience of the place stops for the fight
and comes back with the music.

### In a dungeon

The stash stays in the village
([decision](decisions/2026-12-24-stash-stays-in-the-village.md)): from the entrance to
the way out, the list **On the ground** of the party's room takes its place on every
page (loot, inventory, merchant, forge). It has no limit.

- What a fight, a vault or a cache gives is laid on the ground, the rarest first, before
  what was already there. The party takes what it wants; the rest stays when it goes.
- An item of a backpack can be put down the same way, from the loot screen or from the
  Esc menu.
- While something lies in a room, a **sack** stands there (VoxelGen piece `loot_sack`),
  placed 1.5 m from the leader. The Interact key within 1.8 m opens it again. It is
  hidden during fights.
- A gift, a deal, an event, a quest reward or a forged item goes to the first backpack of
  the squad with room for it, else on the ground (`Party.receive()`). Deals, chests, events,
  gifts in a dialogue and the forge tell where.
- A quest that asks for items counts those in the stash and the backpacks, not on the ground.
- What lies on the ground is [saved with the run](save-system.md#dungeon-run) and lost when
  the party leaves the dungeon; the panel of the way out tells how many items that is.

In code, `Party.get_store()` is the stash, or the ground while `is_stash_closed`. Screens
go through it and its helpers (`add_to_store()`, `is_store_full()`, `tell_store()`);
`Party.stash` stays the real stash. `dungeon_ground.gd` closes the stash when a room is
entered and opens it when the party leaves or the scene is freed.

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
@export var loot_grid_template: GridTemplate  # not read any more
@export var unlock_flag: String               # Story flag required to open
@export var one_time_only: bool = true        # Persists opened state
@export var visual_type: String = "wooden"    # wooden/iron/gold/ornate
```

### Loot generation

```text
LootGenerator.roll_table(chest_data.loot_table) + chest_data.guaranteed_items
→ passed to the loot screen with source: "chest" (titled "Chest")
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

## Changelog

- **2026-12-24** — The loot of a fight is sorted in silence (asked by Thomas).
- **2026-12-24** — In a dungeon the stash is closed: what is not taken stays in the room, in a sack.
- **2026-12-23** — The loot screen is the inventory page with the spoils; what is not refused goes to the stash instead of being lost.
