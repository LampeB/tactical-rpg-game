# Crafting System

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

Crafting uses ingredient-family matching (not exact items) with optional
rarity minimums. Recipes can be locked behind blueprints. The crafting UI is
reached from the hub's forge station (it pushes `crafting_ui` with
`station_id: "blacksmith"`), from a dungeon craftsman, or through a craftsman
NPC's dialogue.

**Key files:**

- `scripts/resources/crafting_recipe_data.gd`
- `scripts/resources/crafting_station_data.gd`
- `scripts/resources/crafting_ingredient.gd`
- `scripts/utils/crafting_system.gd` — which items a recipe takes, and taking them
- `scenes/crafting/crafting_ui.gd` — the screen (`CounterScreen`)
- `scenes/inventory/counter/forge_panel.gd` — its page: the inventory with the workbench
- `scenes/crafting/forge_bench.gd` — the workbench: recipes, ingredients, action

## Data resources

### CraftingStationData

```gdscript
@export var id: String
@export var display_name: String
@export var recipes: Array[CraftingRecipeData]
```

Station files live in `data/crafting/<station_id>.tres`.

### CraftingRecipeData

```gdscript
@export var id: String
@export var display_name: String
@export var description: String
@export var ingredients: Array[CraftingIngredient]
@export var result_item_id: String
@export var unlock_flag: String  # Empty = always known
```

Crafting requires only ingredients — no gold cost.

### CraftingIngredient

```gdscript
@export var item_family: String        # ID prefix (e.g. "sword", "fire_gem")
@export var min_rarity: Enums.Rarity   # Minimum rarity; higher accepted
@export var quantity: int = 1
```

## Ingredient matching

An item satisfies an ingredient if **both** conditions hold:

```gdscript
item.id.begins_with(ingredient.item_family)
int(item.rarity) >= int(ingredient.min_rarity)
```

Higher rarity items can substitute for lower rarity requirements. Family
matching uses ID prefixes, so `"iron_sword"` matches family `"iron_sword"` and
`"sword"` matches any sword.

## Blueprint system

1. **Blueprint item**: `item_type = BLUEPRINT`, `id` must equal the recipe's `unlock_flag`
2. A right click on a blueprint, in the stash or a backpack, learns it (`ItemUse`)
3. That calls `GameManager.set_flag(item.id, true)` → recipe unlocked, blueprint consumed
4. `ItemDatabase` scans `data/items/blueprints/` for blueprint items

## The screen

The inventory page with the **Workbench** in place of the stash
([decision](decisions/2026-12-23-merchant-and-forge.md)); the words above it, or
Tab, show the stash instead. Known recipes are listed with "ready" or how many
ingredients are missing. Under them, the ingredients of the selected recipe,
what it gives, a line that says what is melted and from where (or what is
missing), and **Forge it**. With nothing under the cursor, the top right tells
about the item the recipe gives.

| Input | Does |
| --- | --- |
| Up / Down, or a click | chooses a recipe |
| Cursor on an ingredient | tells about the item, and lights what fits in the backpack |
| Click on an ingredient | tries the next item the party has for it |
| Double click in the stash or the backpack | to its best place in the backpack, or back to the stash |
| Drag an item on an ingredient | chooses that item |
| Enter, or "Forge it" | melts the ingredients; the result goes to the stash, even full; in a dungeon, to a backpack (the hero shown first) or on the ground |

**Which items are melted** (`CraftingSystem.pick_ingredients()`): the stash before
what is worn, then the hero shown, then the others; in each, the lowest rarity
first. Nothing moves before "Forge it": leaving, or changing recipe, has nothing
to give back. In a dungeon, what lies [on the ground](loot-and-economy.md#in-a-dungeon)
takes the place of the stash.

## Entry flows

**Hub station:**

1. The player presses E at the hub's forge (`use_station("blacksmith")`)
2. `SceneManager.push_scene("crafting_ui", {station_id: "blacksmith"})`
3. The screen loads `data/crafting/<station_id>.tres`
4. On close: `SceneManager.pop_scene()` → back to the hub

**NPC dialogue:**

1. An NPC with `role=CRAFTSMAN` starts dialogue
2. A choice with `action: "open_crafting:station_id"` is selected
3. `SceneManager.replace_scene("crafting_ui", {station_id})`
4. On close: `SceneManager.pop_scene()` → back to where the dialogue was launched

## Related pages

- [NPC & Dialogue System](npc-and-dialogue-system.md) — craftsman NPC integration
- [Items & Equipment](items-and-equipment.md) — blueprints, ingredients, crafted results
- [Loot & Economy](loot-and-economy.md) — crafted item values
- [Inventory & Grid System](inventory-and-grid-system.md) — drag-and-drop in the crafting UI

### Changelog

- **2026-12-24** — In a dungeon the ground of the room replaces the stash.
- **2026-12-23** — The workbench: ingredients are chosen on their own and stay in place until forged; the stash goes first, before the backpacks; the result goes to the stash.
