# Shop System

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

Shops are reached from the hub's market stall station (it pushes `shop_ui` with
`shop_id: "merchant_general"`), from a dungeon NPC room, or through a
shopkeeper NPC's dialogue. The shop UI supports drag-and-drop buy/sell with
session tracking and buy-back.

**Key files:**

- `scripts/resources/shop_data.gd` — shop definition
- `scripts/utils/shop_system.gd` — pricing logic
- `scripts/autoload/shop_database.gd` — shop registry
- `scenes/shop/shop_ui.gd` — shop interface

## ShopData

```gdscript
@export var id: String
@export var display_name: String
@export var shop_type: Enums.ShopType     # GENERAL_GOODS, WEAPONS, ARMOR, SPECIAL, etc.
@export var pricing_type: Enums.PricingType
@export var stock: Array[ItemData]
@export var price_overrides: Dictionary   # item_id -> custom price
@export var buy_multiplier: float = 1.0
@export var sell_multiplier: float = 0.5
```

Shop files live in `data/shops/*.tres`, loaded by the `ShopDatabase` autoload.

## Pricing

`ShopSystem` (static utility):

```text
Buy price  = (price_overrides[id] or base_price) × buy_multiplier
Sell price = (price_overrides[id] or base_price) × sell_multiplier
```

Default multipliers: buy = 1.0×, sell = 0.5×.

## Shop UI layout

3-column layout with an embedded tooltip (no floating CanvasLayer):

```text
LEFT (Merchant 1.0)  | CENTER (Player 1.2) | RIGHT (0.8)
Merchant grid (10x7) | Character tabs      | ItemTooltip (embedded)
                     | Player grid         | ─────────
Sold panel           | DiscardZone         | StashPanel
(buy-back items)     | [x Discard]         |
```

## Drag & drop operations

| From | To | Action |
| --- | --- | --- |
| Merchant grid | Player grid/stash | **BUY** — gold deducted |
| Player grid/stash | Merchant grid | **SELL** — gold received |
| Sold panel | Player grid/stash | **BUY-BACK** — at the original price |
| Same side | Same side | **REPOSITION** — free movement |

**Upgrade highlights:** when a drag begins, `highlight_upgradeable_items()` is
called once on the player grid and the stash (items that
`ItemUpgradeSystem.can_upgrade()` with the dragged item). `_end_drag()` clears
them with `clear_upgradeable_highlights()`. One call per drag, not per frame.

## Session tracking

- `_purchase_prices`: maps item → gold paid (full refund on immediate resell)
- `_sold_log`: array of `{item, name, price}` — items available for buy-back
- The merchant inventory is a separate `GridInventory` (not party-owned)
- Switching character updates the player grid reference

## Permanent stock removal

Items purchased from a shop are **permanently removed** from its stock,
tracked in `GameManager.story_flags` with index-based keys:

```text
Flag key: "shop_<shop_id>_slot_<index>"
```

- Each stock item gets a `shop_slot_index` meta via `set_meta()` on the duplicated `ItemData`
- **Buying** marks the slot as purchased (`_mark_item_purchased`)
- **Selling back** a merchant-origin item restores the slot (`_unmark_item_purchased`)
- A **reset** clears all `shop_`-prefixed flags, restoring all inventories

Helpers in `shop_ui.gd`: `_slot_flag()`, `_is_slot_purchased()`, `_mark_item_purchased()`, `_unmark_item_purchased()`.

## Merchant grid setup

- `skip_equipment_checks = true` on the merchant `GridInventory` so equipment slot limits don't block placement
- **Bin-packing sort**: items sorted largest-first (by cell count) before greedy top-left placement
- Grid size: 10×7 (70 cells)

## Entry flows

**Hub station:**

1. The player presses E at the hub's market stall (`use_station("merchant")`)
2. `SceneManager.push_scene("shop_ui", {shop_id: "merchant_general"})`
3. ShopUI loads `data/shops/<shop_id>.tres`
4. On close: `SceneManager.pop_scene()` → back to the hub

**NPC dialogue:**

1. An NPC with `role=SHOPKEEPER` starts dialogue
2. A choice with `action: "open_shop:shop_id"` is selected
3. `SceneManager.replace_scene("shop_ui", {shop_id})` (replace, not push, to avoid a double fade)
4. On close: `SceneManager.pop_scene()` → back to where the dialogue was launched

## Dungeon travelling merchant

A dungeon-exclusive shop in NPC rooms that reference `dungeon_merchant`.

- `data/npcs/dungeon_merchant.tres` — "Renn the Wandering Merchant", `role=SHOPKEEPER`, `shop_id="travelling_merchant"`
- `data/shops/travelling_merchant.tres` — stock: uncommon and rare potions,
  uncommon gems (fire/ice/swift/thunder/power), T2 upgrade mats (whetstone,
  tailor's needle, jeweler's orb), spatial rune (uncommon)

**Pricing:** `buy_multiplier = 1.3`, `sell_multiplier = 0.4`, `shop_type = SPECIAL`.

**Entry flow:** the player interacts with the NPC room → the NPC panel lists
NPCs → selects the merchant → `dungeon_world.gd` reads `npc_data.shop_id` and
calls `SceneManager.push_scene("shop.tscn", {shop_id: "travelling_merchant"})`.
Returning from the shop re-enables dungeon player input.

## Related pages

- [NPC & Dialogue System](npc-and-dialogue-system.md) — shopkeeper NPCs
- [Items & Equipment](items-and-equipment.md) — item pricing, `base_price`
- [Loot & Economy](loot-and-economy.md) — gold sinks and sources
- [Inventory & Grid System](inventory-and-grid-system.md) — drag-and-drop on grids
- [Scene Management & UI](scene-management-and-ui.md) — the `replace_scene` pattern
