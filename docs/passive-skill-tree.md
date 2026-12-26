# Passive Skill Tree

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

One skill tree for all characters
([decision](decisions/2026-12-26-shared-passive-tree.md)): the same six entrances
are open to everyone, and each hero buys passives of their own. Nodes provide stat bonuses or special combat effects. Unlocked with
gold. For the alpha the current tree is kept as is; the 1,000-node expansion
is frozen.

**Key files:**

- `scripts/resources/passive_tree_data.gd` — tree structure
- `scripts/resources/passive_node_data.gd` — node definition
- `scripts/autoload/passive_tree_database.gd` — tree registry
- `scripts/utils/passive_effects.gd` — special effect IDs
- `scripts/utils/passive_route.gd` — `PassiveRoute`: the way to a passive and its price
- `scenes/menus/camp/passives/` — Passives page of the game menu: `passives_page.gd`, `passive_map.gd` (the tree), `passive_detail.gd`, `passive_glyphs.gd` (the signs)
- `data/passive_trees/tree_unified.json` — the shared tree (JSON source of truth)
- `data/passive_trees/tree_unified.tres` — legacy backup; no longer loaded at runtime

## PassiveTreeData

```gdscript
@export var display_name: String
@export var starting_nodes: Array[String]   # The entrances, for every hero
@export var nodes: Array[PassiveNodeData]

func build_caches() -> void                              # Populate _node_map + _neighbor_map; called once by PassiveTreeDatabase after JSON load
func get_node_by_id(node_id: String) -> PassiveNodeData  # O(1) lookup via _node_map
func get_neighbor_map() -> Dictionary                    # Cached bidirectional adjacency {node_id: [neighbor_ids]}
```

`PassiveTreeDatabase` parses `tree_unified.json` at startup (no bake step) and
calls `build_caches()`.

## PassiveNodeData

```gdscript
@export var id: String
@export var display_name: String
@export var description: String
@export var icon: Texture2D
@export var stat_modifiers: Array[StatModifier]  # Bonuses applied
@export var special_effect_id: String            # e.g. "lifesteal_5"
@export var gold_cost: int = 50
@export var prerequisites: Array[String]         # Node IDs required first
@export var prerequisite_mode: int               # 0=ALL, 1=ANY (no longer used for unlock logic)
@export var position: Vector2                    # Canvas position for UI
```

## Unlock rules

1. **Symmetric adjacency**: connections are bidirectional — if A lists B as a
   prerequisite, both A→B and B→A are valid paths. `get_neighbor_map()` builds
   this adjacency from the `prerequisites` field.
2. **Entrances**: a hero starts with no passive. The six `starting_nodes` of the
   tree can be learnt by any hero at any time, and so can any neighbour of what
   they know. What a hero learns is for that hero only.
3. **Price**: 50 gold for a hero's first passive, 10 more for each one they
   already know (`Constants.get_passive_cost`), whichever it is; the node's
   `gold_cost` is not used. The shortest way to a passive is therefore the cheapest.
4. A passive is learnt for good: there is no refund.

## Node effects

### Stat modifiers

`Array[StatModifier]` applied to the character's computed stats:

- `{stat: MAX_HP, modifier_type: FLAT, value: 20}` → +20 max HP
- `{stat: CRIT_RATE, modifier_type: PERCENT, value: 5}` → +5% crit rate

### Special effects

String IDs processed by the combat system (see [Combat System](combat-system.md)):
`COUNTER_ATTACK`, `LIFESTEAL_5`, `LIFESTEAL_10`, `START_SHIELD`, `THORNS`,
`MANA_REGEN`, `EVASION`, `FIRST_STRIKE`, `DOUBLE_GOLD`.

## The page

A page of the game menu, on the current hero (Q and E change hero). The whole
tree is on the screen, without scrolling or zooming.

- **Colours**: known passives are filled with the hero's colour, those that can
  be learnt now have a bright outline, the others are dim. The sign on a tile is
  what it improves (heart: HP, sword: attack, chevrons: speed...).
- **Cursor**: shows a passive, the way to it (bright tiles), what is learnt on the
  way, the price, and what it changes in the hero's stats on the left. When it
  leaves the tile, the chosen passive is shown again.
- **On opening**: a passive that can be learnt now, next to the known ones if any.
- **Click or arrows**: choose a passive. **Double click, Enter or the button**:
  learn the passive shown and everything on the way, if the party has the gold.
  `EventBus.passive_unlocked` is emitted for each one.

A new `special_effect_id` or stat needs its sign in `passive_glyphs.gd` (GUT
`test_every_passive_has_a_sign_of_its_kind`).

## Party integration

```gdscript
party.unlocked_passives[char_id]          # Array of unlocked node IDs
party.get_unlocked_passives(char_id)      # Getter
party.unlock_passive(char_id, node_id)    # Persist unlock
party.get_passive_bonuses(char_id, tree)  # Compute bonuses from all unlocked nodes; a third argument adds ids, for a preview
```

Bonuses are fed into `CombatEntity.from_character()` during battle setup.

## Tree editor (dev tool)

`scenes/tree_editor/tree_editor.tscn` — add/remove nodes and set positions,
edit stat modifiers and special effects, set prerequisites and costs, visual
canvas editing. Hidden from the alpha build.

## Related pages

- [Combat System](combat-system.md) — passive effects applied during combat
- [Characters & Party](characters-and-party.md) — `unlocked_passives` per character
- [Loot & Economy](loot-and-economy.md) — gold cost per node
- [Constants & Enums Reference](constants-and-enums.md) — stat enum values

## Changelog

- **2026-12-26** — The six entrances are open to every hero (`starting_nodes` in the JSON); `CharacterData.starting_passive_nodes` is gone.
- **2026-12-23** — A page of the camp on the chosen hero, with the way to a passive and its price; the queue, its confirmation and `scenes/passive_tree/` are gone.
