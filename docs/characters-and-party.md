# Characters & Party

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

Characters are defined as `CharacterData` resources. The `Party` model holds
all runtime state: roster, squad, inventories, stash, vitals, backpack states,
unlocked passives and quest items.

**Key files:**

- `scripts/resources/character_data.gd` — character definition
- `scripts/models/party.gd` — runtime party state
- `data/characters/*.tres` — character data files

Alpha target (decision of 2026-12-19): 4 characters in the combat squad and 6
playable characters to recruit, maybe 8. Three exist today.

## CharacterData

```gdscript
# Identity
@export var id: String
@export var display_name: String
@export var character_class: String
@export var description: String
@export var portrait: Texture2D
@export var sprite: Texture2D

# Base stats
@export var max_hp: int
@export var max_mp: int
@export var speed: int
@export var luck: int
@export var physical_attack: int
@export var physical_defense: int
@export var magical_attack: int
@export var magical_defense: int

# Abilities
@export var commands_plants: bool             # A Plant Arm is a third hand

# Inventory
@export var grid_template: GridTemplate     # Fallback when no backpack data
@export var backpack_data: BackpackData     # See backpack-tier-system.md

# Skills
@export var innate_skills: Array[SkillData]
```

Character `.tres` files live in `data/characters/`. Each character has its own
grid template file (not shared).

## Party model

`Party` is a `RefCounted` object (not a Resource, not a Node), held by `GameManager.party`.

### Properties

| Property | Type | Description |
| --- | --- | --- |
| `roster` | Dictionary | char_id → CharacterData (all recruited characters) |
| `squad` | Array[String] | Active squad member IDs (max 4) |
| `stash` | Array | Shared item storage (max 100 slots) |
| `is_stash_closed` | bool | In a dungeon: `get_store()` is then [the ground of the room](loot-and-economy.md#in-a-dungeon) |
| `grid_inventories` | Dictionary | char_id → GridInventory (persistent per character) |
| `unlocked_passives` | Dictionary | char_id → Array[String] of node IDs |
| `character_vitals` | Dictionary | char_id → `{current_hp, current_mp}` |
| `backpack_states` | Dictionary | char_id → `{tier, purchased_cells}` |
| `quest_items` | Dictionary | item_id → count. Quest items collected by the party; never stored in grid inventory or stash |

### Signals

- `squad_changed` — squad composition updated
- `roster_changed` — character added/removed
- `stash_changed` — contents of the stash, or of the ground, modified
- `passives_changed` — passive node unlocked
- `vitals_changed` — HP/MP updated

## Quest items

`Party.quest_items` is a separate pocket for quest items
(`ItemData.is_quest_item = true`). These items never enter the grid inventory
or stash — they are tracked as a simple id-to-count dictionary.

- `add_quest_item(item_id: String, qty: int = 1)` — increment the count (adds the key if absent)
- `remove_quest_item(item_id: String, qty: int = 1)` — decrement; erases the key when the count reaches 0
- `get_quest_item_count(item_id: String) -> int` — current held count (0 if absent)

The preferred entry point is `GameManager.add_quest_item(item_id, qty)`, which
calls `add_quest_item` and also emits `EventBus.quest_item_collected(item_id)`
so QuestManager can update COLLECT objectives automatically.

## Party limits

| Constant | Value |
| --- | --- |
| MAX_SQUAD | 4 |
| MAX_ROSTER | 12 |
| MAX_STASH | 100 |

## Vitals persistence

HP and MP persist across battles:

- After combat, vitals are written back to `character_vitals`
- Dead characters (HP = 0) stay dead until explicitly resurrected
- No auto-revive on victory
- `GameManager.initialize_vitals(char_id, tree)` sets current = max (used on new game)

## Starter party

`GameManager.new_game()` creates the initial party:

- **Warrior** (Kael) — high HP/defense, melee focus
- **Mage** (Lyra) — high MP/magic, spell focus
- **Rogue** (Vex) — high speed/luck, crit focus

The three heroes use VoxelGen models from `assets/voxelgen/characters/`:
Kael `hero_warrior.glb`, Lyra `hero_mage.glb`, Vex `hero_rogue.glb`, dressed after
their portraits. The same model is shown on every screen. They are
loaded by `CSGCharacterFactory` through `VOXELGEN_CHARACTER_MAP` and prepared
by `VoxelGenModel` (part renaming, `pose_rig` meta, hand attach). A character
with no entry gets the grey VoxelGen silhouette.

Starter items are added to the stash. Starting gold: 100.

## Items on the model

`HeroGear` (`scripts/utils/hero_gear.gd`) shows on the model what the backpack
holds, and follows `EventBus.inventory_changed`. It is used by the camp and the
inventory, the departure map, the hub, the dungeon and the fights
([decision](decisions/2026-12-24-heroes-look-the-same.md)).

- **Weapons** (`ACTIVE_TOOL`) fill the right hand, the left hand, then the
  hand of the Plant Arm, in backpack order. Two-handed weapons are placed first and
  take both hands, unless a Plant Arm helps. Bows and shields prefer the left hand. A weapon with no hand left
  is not shown.
- **Armour** (`PASSIVE_GEAR` for the head, torso, hands, legs and feet): the piece of
  the item's material, `assets/voxelgen/armor/armor_<hero>_<material>.glb`. The four
  materials are `cloth`, `leather`, `chain` and `plate`; the item id starts with it, or
  `_NAMED_ARMOR` gives it for a unique. A model holds the five pieces as parts named
  `<piece>_<body part>`, hung on the hero's own parts so they move with them.
- **Plant Arm** (any item with `bonus_hand_slots`;
  [rules](inventory-and-grid-system.md#placement-validation)): vines around the arm that
  holds the two-handed weapon, `vines_<hero>.glb`. For a hero who commands plants
  (`CharacterData.commands_plants`; Vex for now, to test), a long arm of vines out of the
  back, arched over the hero's side, with a fist that holds a weapon. Two are drawn at
  most, one per side; the others still count.
- **Two hands** ([decision](decisions/2026-12-24-two-hands-and-surfaces.md)): a weapon that
  takes two hands is held by both. The model says where, with the sockets `grip` and
  `off_grip`; on a bow the second one is the string. `TwoHandGrip` bends the arms just
  before each picture, over whatever the animation does, and gives the animation its pose
  back in the same breath: outside of a picture, the arms are those of the animation. A second big weapon goes to the two plant arms, posed once.
- **Models**: 23 weapons, an arrow and a quiver in `assets/voxelgen/weapons/`. The item id without its rarity
  picks one, else the weapon's category does. A new weapon family needs a line in
  `_FAMILY_MODELS` only when the category's model does not fit.
- Rings and amulets are not shown.
- **Surfaces**: `VoxelSurfaces` gives heroes, keepers, enemies and gear the shine and the grain of
  what each voxel is made of ([architecture.md](architecture.md#current-direction-2026-12-19)).

- **Hair, clothes**: the crest and the cape of Kael, the hair and the skirt of Lyra, the
  hair of Vex and the hair of the weaver are pieces of their own in the `.glb` (`loose_*`). `LoosePieces` swings a small
  cage of points for each one, 30 times a second, and only near the camera; the shader
  `voxel_loose.gdshader` bends the voxels with the cage and pushes them out of the body, whose
  shape is in the `.glb` too. The leg armour takes the place of the skirt
  (`HeroGear._make_room()`). `LoosePieces.wind` is the wind of a place; the hub sets it.
- **Faces**: `FaceMotion` shows one drawing of the eyes, the brows and the mouth at a time
  (`face_*` in the `.glb`). It blinks and looks around by itself; `feel(mood, seconds)` and
  `speak(seconds)` do the rest. In a fight, `PoseAnimPlayer.play()` gives it the clip: angry to
  strike or defend, hurt when hit, speaking for a spell, eyes closed when fallen.
- `VoxelGenModel.bring_to_life(model)` gives all of it to any VoxelGen character. Models
  without these pieces (enemies) stay as they are. They are cut by VoxelGen's `library/alive.py`.

To hold a weapon up, the elbows bend at rest (`hold_right` / `hold_left` metas,
read by `ModelAnimator`).

## Related pages

- [Inventory & Grid System](inventory-and-grid-system.md) — `grid_inventories` per character
- [Backpack Tier System](backpack-tier-system.md) — `backpack_states` per character
- [Spell recipes](spell-recipes.md) — `known_recipes` per character
- [Passive Skill Tree](passive-skill-tree.md) — `unlocked_passives` per character
- [Combat System](combat-system.md) — CombatEntity built from CharacterData + inventory + passives
- [Save System](save-system.md) — all party state serialized to JSON
- [Items & Equipment](items-and-equipment.md) — the `is_quest_item` flag routes items here instead of the stash

## Changelog

- **2026-12-31** — Hair, cape and skirt swing without entering the body; faces blink, speak and show moods.
- **2026-12-26** — `starting_passive_nodes` is gone: the entrances of the passive tree are the same for every hero.
- **2026-12-31** — The three heroes have smaller hands and lower shoulder joints; their armour is made again to fit.
- **2026-12-24** — Two-handed weapons are held with both hands; the Plant Arm on the back is longer and stands apart; metal, leather and cloth look like what they are.
