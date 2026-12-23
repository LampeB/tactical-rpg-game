# Inventory & Grid System

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

The inventory uses a **Tetris-style grid** where items have shapes (L-pieces,
T-pieces, etc.) that must fit within a character's backpack grid. Items can be
rotated. Gem modifiers affect adjacent modifiable items (weapons and armor,
but not jewelry) based on reach patterns.

**Key files:**

- `scripts/resources/grid_template.gd` — grid shape definition
- `scripts/systems/inventory/grid_inventory.gd` — item placement state
- `scripts/systems/inventory/tool_modifier_state.gd` — gem adjacency bonuses
- Undo: handled inside each screen (`scenes/shop/shop_ui.gd`, `scenes/loot/loot.gd`, `scenes/crafting/crafting_ui.gd`), no shared undo system
- `scenes/inventory/ui/grid_panel.gd` — grid UI rendering (dynamic cell sizing, from 25 px up to `max_cell_size`: 45 by default, 100 in the game menu, centred via `_grid_origin`)
- `scenes/inventory/ui/grid_cell.gd` — individual cell with state-driven coloring
- `scenes/inventory/ui/drag_preview.gd` — floating ghost preview during drag (syncs `cell_size` from the grid)

The inventory element points bar shows all 7 elements with 28×28 icons
and the number beside each, dimmed at 0 points. Icons: `assets/sprites/ui/icons/elements/`,
dict `ELEMENT_ICONS` in `constants.gd`. Items on the grid show only their icon;
the name is in the details panel on hover.

## GridTemplate (grid shape)

Defines the shape and dimensions of an inventory grid.

```gdscript
@export var width: int
@export var height: int
@export var active_cells: Array[Vector2i]   # Purchasable cells
@export var layout_cells: Array[Vector2i]   # Full shape (initial + purchasable)
```

- **`layout_cells`**: all cells that exist in the grid. If empty, defaults to
  the full bounding box rectangle (backward compat). Cells NOT in the layout
  are **VOID** — never rendered.
- **`active_cells`**: cells currently usable for item placement. Subset of `layout_cells`.
- **`grid_panel._build_cells()`** only creates UI nodes for cells in `layout_cells`.

Each character has its own `.tres` grid template file. When backpack tiers
are configured, `BackpackUpgradeSystem.build_grid_template()` generates
templates dynamically from the cumulative master grid tiers.

## GridInventory (placement state)

Manages which items are placed where on the grid.

### PlacedItem

```gdscript
class PlacedItem:
    var item_data: ItemData
    var grid_position: Vector2i  # Top-left anchor
    var rotation: int            # 0-3 (90° increments)

    func get_occupied_cells() -> Array[Vector2i]:
        # grid_position + rotated shape cells
```

### Placement API

| Method | Returns | Description |
| --- | --- | --- |
| `can_place(item, pos, rotation)` | bool | Collision + equipment slot checks |
| `place_item(item, pos, rotation)` | PlacedItem | Adds to grid, updates cell map |
| `remove_item(placed)` | void | Removes from grid |
| `get_item_at(cell)` | PlacedItem | Fast lookup via `_cell_map` |
| `get_placement_failure_reason()` | String | Human-readable error |
| `get_blocking_items(item, pos, rot)` | Array | Unique PlacedItems blocking placement; empty if any cell is out of bounds |
| `can_place_ignoring(item, pos, rot, ignored)` | bool | Validates placement as if `ignored` were absent (for swap checks) |

### Placement validation

`can_place()` checks:

1. All item cells within grid bounds
2. All item cells are **active** in the template
3. No collision with existing items
4. **Equipment slot limits**:
   - Hand slots: 2 base + bonus (from items). Weapons require 1 or 2 hands.
   - Armor: max 1 per slot (helmet, chestplate, gloves, legs, boots)
   - Rings: max 10
   - Necklace: max 1

`skip_equipment_checks: bool` — set true for loot grids (no slot restrictions).

## Item shapes & rotation

### ItemShape

```gdscript
@export var cells: Array[Vector2i]  # Offsets from pivot (0,0)
@export var rotation_states: int     # 1, 2, or 4
```

Example: L-shape = `[(0,0), (0,1), (0,2), (1,2)]`

### Rotation

- Items rotate 90° clockwise per increment (0–3)
- `rotation_states` controls valid shape rotations (1 = none, 2 = 180°, 4 = all)
- Cells are normalized to non-negative coordinates after rotation
- **Reach patterns always rotate through all 4 orientations**, independent of
  `rotation_states` (so 1×1 gems can still rotate their reach)
- **Rotation keybind**: R or right-click during drag (ESC cancels the drag); all
  the controls: [game menu](scene-management-and-ui.md#inventory-controls)
- The rotation preview updates immediately without requiring mouse movement
- **Click-relative drag anchor**: `DragPreview` has an `_anchor_cell: Vector2i`
  property. When picking up an item by clicking a specific cell, the cursor
  stays locked to that cell during the entire drag.
  `setup(item, rotation, anchor)` accepts an optional anchor — grid pickups
  pass `clicked_pos - placed.grid_position`, stash/swap pickups default to the
  center via `ItemShape.get_center_cell_offset()`. Rotation pivots around the
  anchor cell: the anchor transforms through the same `(x,y) → (-y, x)` +
  normalize as `ItemShape.get_rotated_cells()`. `get_center_cell_offset()`
  returns `_anchor_cell` so all grid handlers use the anchor for
  placement/hover checks.
- **Using an item** (right click): a potion heals the hero on screen and is
  kept when they are not hurt; a blueprint is learned once. The loot screen
  asks which hero to heal.
- **Item details**: at the top right of the page (fixed). While dragging they
  tell why the item cannot go where the cursor is, and the hero's stats show
  what it would change (computed on a copy of the backpack).

### Single-item swap

Loot, shop and crafting screens. The inventory page instead sends every item
in the way to the stash, however many they are.

When placement fails because **exactly one item** blocks the target cells:

- `get_blocking_items()` identifies the single blocker
- `can_place_ignoring()` validates placement as if the blocker were absent
  (including equipment slot adjustments)
- If valid: the blocker is removed, the held item is placed, then the blocker
  becomes the new held/dragged item
- Grid cells show the `SWAP_DROP` state (amber) instead of `INVALID_DROP` (red)
- If 2+ items block, or any cell is out of bounds, swap is not offered
- Signal ordering: `_end_drag()` must be called before
  `EventBus.inventory_changed` to prevent `setup_embedded` → `_cancel_drag`
  from clearing the new drag state

## Grid panel highlight methods

- `highlight_upgradeable_items(dragged_item)` — marks cells as `UPGRADEABLE`
  for items that can be merged/upgraded with the dragged item
- `clear_upgradeable_highlights()` — resets `UPGRADEABLE` cells back to `OCCUPIED` with rarity tint
- `highlight_matching_ingredient(ingredient)` — marks cells as `INGREDIENT_MATCH` for crafting
- `clear_ingredient_highlights()` — resets `INGREDIENT_MATCH` cells back to `OCCUPIED`
- `set_cell_purchasable(cell)` — highlights a single inactive cell as purchasable (golden tint)

## Related pages

- [Items & Equipment](items-and-equipment.md) — item types, shapes, conditional rules
- [Backpack Tier System](backpack-tier-system.md) — grid expansion and custom shapes
- [Combat System](combat-system.md) — stats from equipment feed into combat
- [Characters & Party](characters-and-party.md) — each character has its own grid
