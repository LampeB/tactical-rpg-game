# Backpack Tier System

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

Each character has a **10-tier** progressive backpack built on a **25×25
master grid**. Cell coordinates are stable across all tiers — upgrading only
adds new cells, never removes them. Within each tier, players purchase
individual cells with gold. Advancing between tiers costs gold + Spatial Rune
items. Purchased cells are **cumulative** and never reset on tier upgrade.

**Key files:**

- `scripts/resources/backpack_data.gd` — single-file resource (25×25 grid + tier metadata)
- `scripts/resources/backpack_tier_config.gd` — runtime tier config (generated lazily from BackpackData)
- `scripts/resources/character_data.gd` — `backpack_data: BackpackData` with a computed `backpack_tiers` getter
- `scripts/utils/backpack_upgrade_system.gd` — upgrade logic (static utility)
- `scripts/models/party.gd` — state storage (`backpack_states`)
- `data/backpack_tiers/` — 3 BackpackData `.tres` files (one per character)

## Master grid architecture

Each character's backpack lives on a shared 25×25 coordinate space. Tiers
progressively reveal cells on this grid:

- **Tier 1**: core cells (auto-unlocked + purchasable)
- **Tiers 2–10**: additional cells appear as locked; they must be purchased with gold

**Cell states (runtime):**

- **VOID** — not in the current layout (never rendered)
- **LOCKED** — in the layout but not purchased (grayed out, purchasable if adjacent)
- **UNLOCKED** — auto-unlocked at start or purchased by the player

**Key invariant**: `purchased_cells` accumulates across ALL tiers. Upgrading
never resets purchases. The grid only grows.

## Tier configuration

```gdscript
@export var tier_index: int              # 0-9 (Tier 1-10)
@export var display_name: String
@export var new_cells: Array[Vector2i]   # Cells introduced at this tier (master grid coords)
@export var auto_unlock_count: int       # First N cells in new_cells are free
@export var cell_costs: Array[int]       # Gold per purchasable cell (in order)
@export var unlock_gold_cost: int        # Gold to advance TO this tier (0 for tier 0)
@export var unlock_rune_count: int       # Spatial Runes needed (0 for tier 0)
```

- `new_cells`: absolute coordinates on the master grid introduced at this tier
- `auto_unlock_count`: for tier 0, the starting inventory size; for higher tiers, typically 0
- `cell_costs`: length = `new_cells.size() - auto_unlock_count`

## State format

Stored in `Party.backpack_states[char_id]`, persisted in save data:

```text
{
  "tier": int,                       // Current tier (0-9)
  "purchased_cells": Array[Vector2i] // CUMULATIVE across all tiers — never resets
}
```

## BackpackData resource

`scripts/resources/backpack_data.gd` stores the entire backpack layout for one character in a single file.

```gdscript
@export var cell_tiers: PackedInt32Array         # 625 elements (25×25), values -1 to 10
@export var tier_names: PackedStringArray        # Display name per tier (10 entries)
@export var tier_unlock_gold: PackedInt32Array   # Gold cost to unlock each tier
@export var tier_unlock_runes: PackedInt32Array  # Rune cost to unlock each tier
@export var tier_cell_costs: Array               # Array of Array[int], per-cell gold costs per tier
```

**Grid encoding** (`cell_tiers`):

- `-1` = void (not part of any tier)
- `0` = auto-unlocked at start (free cells at Tier 1)
- `1` = purchasable at Tier 1 (available from start, must be bought)
- `2`–`10` = appears at Tiers 2–10 (purchasable)

**Mapping**: `0`/`1` → tier_index 0, `2` → tier_index 1, …, `10` → tier_index 9

**Lazy cache**: `get_tier_configs()` generates `BackpackTierConfig` objects on
demand. Call `invalidate_cache()` after modifying `cell_tiers`.

**CharacterData integration**: `character_data.backpack_data: BackpackData`
replaces the old `backpack_tiers` array. A computed getter `backpack_tiers`
returns the lazy-cached configs for backward compatibility.

## Upgrade flow

### Within a tier: cell purchase

1. The player selects a cell to buy
2. **Adjacency rule**: the cell must be orthogonally adjacent to an already-active cell
3. Gold deducted, cell added to `purchased_cells` (cumulative)
4. Grid template rebuilt with the new active cell
5. Cost = `global_costs[purchased_cells.size()]` (concatenated costs from all tiers 0..current)

### Between tiers: tier unlock

Tier-up is gated by gold + Spatial Rune items, at the weaver of the hub. The
upgrade is driven by `GameManager.unlock_next_tier_via_weaver()` /
`expand_all_inventories_via_weaver()`, wired through `BackpackUpgradeSystem`.

Every mission gives one Spatial Rune, once, when the party leaves after its boss
([decision](decisions/2026-12-25-bag-rune-from-mission-bosses.md),
[rewards](hub-and-missions.md#rewards)). The Weaver tells where to find them and gives none;
no merchant sells any. To test, the [debug window](scene-management-and-ui.md#debug-window)
gives one. Only the base item (`spatial_rune`) counts, not its rarer variants, so two runes do not merge.

1. The player asks the weaver for a tier upgrade
2. The system checks that gold + Spatial Rune count are sufficient
3. The character advances to the next tier (per-character selection)
4. New cells appear as LOCKED — purchased cells stay UNLOCKED
5. The grid only grows — no items are ever displaced
6. Gold and runes are consumed

## BackpackUpgradeSystem API

| Function | Description |
| --- | --- |
| `get_layout_cells(char, tier_idx)` | Union of all `new_cells` from tiers 0..tier_idx |
| `get_auto_unlocked_cells(char, tier_idx)` | Free cells from tiers 0..tier_idx |
| `get_global_costs(char, tier_idx)` | Concatenated `cell_costs` from all tiers |
| `compute_bounding_box(cells)` | Returns `Vector2i(width, height)` from cell positions |
| `build_grid_template(char, state)` | Constructs GridTemplate: layout from all tiers, active = auto + purchased |
| `get_purchasable_cells(char, state)` | Cells available to buy (adjacency-filtered) |
| `get_next_cell_cost(char, state)` | Cost of the next purchasable cell (-1 if maxed) |
| `can_expand(char, state, cell, gold)` | Validates a purchase: `{ok, reason, cost}` |
| `expand(char, state, cell, gold)` | Executes a purchase, returns gold spent |
| `can_unlock_next_tier(char, state, gold, runes)` | Validates tier-up: `{ok, reason, cost_gold, cost_runes}` |
| `unlock_next_tier(char, state, grid_inv)` | Advances the tier, grid only grows, returns an empty array |

## Cost escalation

**Rune costs per tier** (escalating): Tier 1: 0 → Tier 2: 1 → Tier 3: 2 → … → Tier 9: 8 → Tier 10: 9

**Cell costs**: base cost + premium cost for the last N cells in each tier. Both increase per tier.

## GameManager integration

```gdscript
GameManager.buy_backpack_cell(char_id, cell) -> bool
GameManager.unlock_next_tier_via_weaver() -> bool
GameManager.expand_all_inventories_via_weaver() -> bool
GameManager.can_expand_any() -> bool
```

## In-game backpack editor

`scenes/backpack_editor/backpack_editor.gd` — visual designer tool for painting tier layouts.

- Accessible from the main menu (no game session required)
- Displays the 25×25 master grid per character, color-coded by tier symbol
- **Left-click** raises the cell tier (`x → 0 → 1 → … → 9 → a → x`), **right-click** lowers it
- Shows per-tier cell counts and the total
- **Save** writes a single BackpackData `.tres` file per character, preserving existing costs/metadata
- Ctrl+Z undo, unsaved changes guard on back navigation

## Related pages

- [Inventory & Grid System](inventory-and-grid-system.md) — GridTemplate and GridInventory mechanics
- [Characters & Party](characters-and-party.md) — `backpack_states` stored in Party
- [Items & Equipment](items-and-equipment.md) — Spatial Rune item (`data/items/consumables/spatial_rune.tres`)
- [Save System](save-system.md) — backpack states persisted in save data
- [Hub & Missions](hub-and-missions.md) — tier upgrades triggered at the weaver

### Changelog

- **2026-12-25** — Spatial Runes come from the bosses of the missions, no longer from the Weaver.
