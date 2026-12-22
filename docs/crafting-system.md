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
- `scripts/utils/crafting_system.gd` — validation logic
- `scenes/crafting/crafting_ui.gd` — crafting interface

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
2. Blueprints appear in the stash with a **"Learn"** button
3. "Learn" calls `GameManager.set_flag(item.id, true)` → recipe unlocked, blueprint consumed
4. `ItemDatabase` scans `data/items/blueprints/` for blueprint items

## Crafting UI layout

3-column layout with an embedded tooltip (no floating CanvasLayer):

```text
LEFT (Station 1.0)  | CENTER (Player 1.2) | RIGHT (1.0)
Recipe icon list    | Character tabs      | ItemTooltip (embedded)
Ingredient slots    | Player grid         | ─────────
Result + Craft btn  |                     | StashPanel
Output zone         |                     |
```

## Crafting workflow

1. Select a recipe from the icon list (✓/✗ badge shows craftability at a glance)
2. Ingredient slots appear based on the recipe
3. **Drag** matching items from the player grid/stash **into** each slot — or click **Auto-fill** to pull the lowest-rarity matching items
4. **Hover** an empty ingredient slot to highlight matching items in the grid (cyan) and stash
5. The Craft button enables when all ingredients are present
6. Click **Craft** → items consumed, the result appears in the output zone
7. **Drag** the result from the output zone **into** the player inventory

**Auto-fill search order**: current character grid → other characters' grids
→ stash. Prefers the lowest rarity that satisfies the requirement.

**Slot origins tracking**: `_slot_origins` remembers where each ingredient
came from (grid position + rotation, or stash index) so items can be returned
when switching recipes.

## Entry flows

**Hub station:**

1. The player presses E at the hub's forge (`use_station("blacksmith")`)
2. `SceneManager.push_scene("crafting_ui", {station_id: "blacksmith"})`
3. CraftingUI loads `data/crafting/<station_id>.tres`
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
