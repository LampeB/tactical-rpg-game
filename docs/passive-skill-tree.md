# Passive Skill Tree

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

A unified skill tree shared by all characters, with per-character unlock
tracking. Nodes provide stat bonuses or special combat effects. Unlocked with
gold. For the alpha the current tree is kept as is; the 1,000-node expansion
is frozen.

**Key files:**

- `scripts/resources/passive_tree_data.gd` — tree structure
- `scripts/resources/passive_node_data.gd` — node definition
- `scripts/autoload/passive_tree_database.gd` — tree registry
- `scripts/utils/passive_effects.gd` — special effect IDs
- `scenes/passive_tree/passive_tree.gd` — tree UI
- `data/passive_trees/tree_unified.json` — the shared tree (JSON source of truth)
- `data/passive_trees/tree_unified.tres` — legacy backup; no longer loaded at runtime

## PassiveTreeData

```gdscript
@export var display_name: String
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
2. **Availability**: a node is available if any of its neighbors is already unlocked or pending.
3. **Gold cost**: deducted on unlock.
4. **Starting nodes**: each character has `CharacterData.starting_passive_nodes`
   — pre-unlocked, reachable without neighbors.

## Node effects

### Stat modifiers

`Array[StatModifier]` applied to the character's computed stats:

- `{stat: MAX_HP, modifier_type: FLAT, value: 20}` → +20 max HP
- `{stat: CRIT_RATE, modifier_type: PERCENT, value: 5}` → +5% crit rate

### Special effects

String IDs processed by the combat system (see [Combat System](combat-system.md)):
`COUNTER_ATTACK`, `LIFESTEAL_5`, `LIFESTEAL_10`, `START_SHIELD`, `THORNS`,
`MANA_REGEN`, `EVASION`, `FIRST_STRIKE`, `DOUBLE_GOLD`.

## UI workflow

1. Character tabs select the active character
2. The tree view renders nodes on a canvas, color-coded:
   - **Unlocked**: bright / active
   - **Available**: highlighted border
   - **Locked**: dimmed
3. Click a node → details panel
4. Double-click → queue for unlock (pending)
5. Pending unlocks accumulate the total cost
6. **Confirm** unlocks all pending nodes (batch)
7. Gold deducted, `EventBus.passive_unlocked` emitted per node

## Party integration

```gdscript
party.unlocked_passives[char_id]          # Array of unlocked node IDs
party.get_unlocked_passives(char_id)      # Getter
party.unlock_passive(char_id, node_id)    # Persist unlock
party.get_passive_bonuses(char_id, tree)  # Compute bonuses from all unlocked nodes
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
