# Shop System

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

Shops are reached from the hub's market stall station (it pushes `shop_ui` with
`shop_id: "merchant_general"`), from a dungeon NPC room, or through a
shopkeeper NPC's dialogue. The screen is the inventory page with the merchant's
stall in place of the stash ([decision](decisions/2026-12-23-merchant-and-forge.md)).

**Key files:**

- `scripts/resources/shop_data.gd` — shop definition
- `scripts/utils/shop_system.gd` — pricing logic
- `scripts/autoload/shop_database.gd` — shop registry
- `scripts/utils/shop_visit.gd` — one visit: goods on the stall, prices, buy-back, stock flags
- `scenes/shop/shop_ui.gd` — the screen (`CounterScreen`)
- `scenes/inventory/counter/shop_panel.gd` — its page: buying and selling by drag or double click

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
Sell price = base_price × sell_multiplier
```

Default multipliers: buy = 1.0×, sell = 0.5×.

## The screen

The hero is on the left, their backpack at the same place as in the game menu,
and on the right the item under the cursor, then the **Stall** or the **Stash**
(the two words above the list, or Tab). An item held over a word opens its list.
A click on a slot of the hero, and F, act on the list shown.
Prices are written on the tiles: to pay on the stall (red when the party cannot
afford it), to receive in the stash.

| Input | Does |
| --- | --- |
| Double click on the stall | **buys**, for the best place in the backpack, or for the stash when none fits |
| Double click in the backpack or the stash | **sells** |
| Drag from the stall | buys where it is dropped: backpack, slot of the hero, stash |
| Drag to the stall | sells |
| Drag between backpack and stash | moves, for free, as in the inventory |

At a merchant met in a dungeon, the [ground of the room](loot-and-economy.md#in-a-dungeon)
takes the place of the stash.

Nothing is paid before the drop, nor for a drop that is refused; Delete puts a
good back on the stall. A good dropped
on its twin in the backpack is bought and merged when the party has the
catalyst. The other keys are those of the
[inventory](scene-management-and-ui.md#inventory-controls).

## One visit

`ShopVisit` is made when the screen opens:

- What was **bought** during the visit is taken back at the price paid, and
  returns to its place in the stock.
- What was **sold** during the visit stays on the stall, first and with a pale edge, and is
  bought back at the same price. It is gone when the screen closes.

## Permanent stock removal

Items purchased from a shop are **permanently removed** from its stock,
tracked in `GameManager.story_flags` with index-based keys:

```text
Flag key: "shop_<shop_id>_slot_<index>"
```

- Each stock item gets a `shop_slot_index` meta via `set_meta()` on the duplicated `ItemData`
- **Buying** marks the slot as purchased (`ShopVisit.pay_for()`)
- **Selling back** a merchant-origin item restores the slot (`ShopVisit.take_in()`) in the same visit
- A **reset** clears all `shop_`-prefixed flags, restoring all inventories

## Entry flows

**Hub station:**

1. The player presses E at the hub's market stall (`use_station("merchant")`)
2. `SceneManager.push_scene("shop_ui", {shop_id: "merchant_general"})`
3. The screen loads `data/shops/<shop_id>.tres`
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
  tailor's needle, jeweler's orb); no Spatial Rune, which comes from
  [missions](hub-and-missions.md#rewards)

**Pricing:** `buy_multiplier = 1.3`, `sell_multiplier = 0.4`, `shop_type = SPECIAL`.

**Entry flow:** the player interacts with the NPC room → the NPC panel lists
NPCs → selects the merchant → `dungeon_world.gd` reads `npc_data.shop_id` and
calls `SceneManager.push_scene("shop_ui.tscn", {shop_id: "travelling_merchant"})`.
Returning from the shop re-enables dungeon player input.

## Related pages

- [NPC & Dialogue System](npc-and-dialogue-system.md) — shopkeeper NPCs
- [Items & Equipment](items-and-equipment.md) — item pricing, `base_price`
- [Loot & Economy](loot-and-economy.md) — gold sinks and sources
- [Inventory & Grid System](inventory-and-grid-system.md) — drag-and-drop on grids
- [Scene Management & UI](scene-management-and-ui.md) — the `replace_scene` pattern

### Changelog

- **2026-12-23** — The stall replaces the merchant grid and the sold panel; a double click buys or sells; merging at the merchant's asks for the catalyst, as in the inventory.
