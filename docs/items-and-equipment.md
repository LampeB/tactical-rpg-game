# Items & Equipment

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

All items are defined as `ItemData` resources in `data/items/`. Items have
Tetris shapes, rarity tiers, and type-specific behaviors (weapons deal damage,
gems modify adjacent weapons, armor provides passive stats).

**Key file:** `scripts/resources/item_data.gd`

## Item types

| Type | Enum | Behavior | Data directory |
| --- | --- | --- | --- |
| Weapons | ACTIVE_TOOL | Deal damage, grant skills, require hand slots, can be modified by gems | `data/items/weapons/` |
| Armor | PASSIVE_GEAR | Occupy an armor slot, provide stat modifiers, can be modified by gems (except jewelry) | `data/items/armor/` |
| Gems | MODIFIER | Enhance adjacent weapons and armor via reach, conditional rules | `data/items/modifiers/` |
| Consumables | CONSUMABLE | Single-use, trigger `use_skill` (healing, buffs) | `data/items/consumables/` |
| Materials | MATERIAL | Crafting ingredients, no direct use | `data/items/consumables/` |
| Blueprints | BLUEPRINT | Right click to learn a crafting recipe (id = recipe's `unlock_flag`) | `data/items/blueprints/` |

## ItemData properties

### Identity

- `id: String` — unique identifier (e.g. `"iron_sword"`, `"fire_gem"`)
- `display_name: String`, `description: String`, `icon: Texture2D`

### Classification

- `item_type: Enums.ItemType`
- `category: Enums.EquipmentCategory` — SWORD, MACE, BOW, STAFF, DAGGER, AXE, SHIELD, HELMET, etc.
- `rarity: Enums.Rarity`

### Shape

- `shape: ItemShape` — Tetris shape for grid placement (cells + rotation_states)

### Weapon properties (ACTIVE_TOOL)

- `base_power: int` — physical damage pool
- `magical_power: int` — magic damage pool
- `hand_slots_required: int` — 1 (one-hand) or 2 (two-hand)
- `bonus_hand_slots: int` — the Plant Arm: a two-handed weapon held in one hand, or extra hand slots for who commands plants ([rules](inventory-and-grid-system.md#placement-validation), [on the model](characters-and-party.md#items-on-the-model))
- `granted_skills: Array[SkillData]` — skills when equipped
- `innate_status_effect: StatusEffect` — built-in proc on hit
- `innate_status_effect_chance: float`, `innate_status_stacks: int`, `innate_crit_status_stacks: int`

### Armor properties (PASSIVE_GEAR)

- `armor_slot: Enums.EquipmentCategory` — which slot this occupies
- `stat_modifiers: Array[StatModifier]` — passive bonuses when equipped

### Gem properties (MODIFIER)

- `modifier_reach: int` — Manhattan distance reach
- `modifier_reach_pattern: Array[Vector2i]` — custom reach offsets (overrides reach)
- `modifier_bonuses: Array[StatModifier]` — applied to adjacent modifiable items (weapons + armor)
- `conditional_modifier_rules: Array[ConditionalModifierRule]` — weapon-type-specific effects (weapons only)

### Modifiability

`ItemData.is_modifiable() -> bool` determines whether an item can receive gem bonuses:

- **Weapons** (ACTIVE_TOOL): always modifiable — receive both `modifier_bonuses` and `conditional_modifier_rules`
- **Armor** (PASSIVE_GEAR, non-jewelry): modifiable — receive `modifier_bonuses`
  only. Conditional rules (status effects, granted skills, AoE) do NOT apply to armor.
- **Jewelry** (PASSIVE_GEAR, RING/NECKLACE): NOT modifiable

### Economy

- `base_price: int`
- `get_sell_price()` = `base_price × 0.5`

### Quest

- `is_quest_item: bool` — if true, the item bypasses the grid inventory and
  stash entirely. When given to the party via a dungeon GIVE_ITEM action or
  ADD_ITEM room event, it is added to `Party.quest_items` (a separate id →
  count Dictionary) and `EventBus.quest_item_collected(item_id)` is emitted.
  QuestManager listens for this signal to update COLLECT objectives
  automatically. Quest items are consumed (count decremented) when their quest
  is completed. First quest items: `moonberry` (repeatable guild task) and
  `landlord_receipt` (main quest evidence). See
  [Characters & Party](characters-and-party.md) for the `quest_items` API.

## Rarity tiers

9 tiers grouped 2-2-2-2-1. A catalyst consumable is required to merge items
between groups (see merge catalysts). Enum values are explicit integers; the
old MAGIC and MYTHIC identifiers were renamed to UNCOMMON and ELITE.

| Rarity | Enum int | Color | Price multiplier | Catalyst gate |
| --- | --- | --- | --- | --- |
| Common | 0 | Stone grey | 1.0× | — |
| Uncommon | 1 | Blue | 2.5× | — |
| Rare | 2 | Purple | 6.0× | T1 catalyst required ↑ |
| Elite | 3 | Orange | 15.0× | — |
| Superior | 4 | Yellow | 25.0× | T2 catalyst required ↑ |
| Epic | 5 | Red | 40.0× | — |
| Legendary | 6 | Pink | 65.0× | T3 catalyst required ↑ |
| Ascended | 7 | Turquoise | 100.0× | — |
| Unique | 8 | Pale gold | 150.0× | T4 catalyst required ↑ |

Tier multipliers affect pricing (`Constants.TIER_PRICE_MULTIPLIER`) and base
power scaling (`Constants.TIER_BASE_POWER`).

- `TIER_BASE_POWER = [5, 8, 13, 21, 28, 35, 42, 50, 60]`
- `TIER_PRICE_MULTIPLIER = [1.0, 2.5, 6.0, 15.0, 25.0, 40.0, 65.0, 100.0, 150.0]`

### Merge catalysts

Spatial Runes never merge: the Weaver counts the base one only
([backpack tiers](backpack-tier-system.md#between-tiers-tier-unlock)).

Merging items at group boundaries requires a catalyst. Free merges within a
group need no catalyst. Since 2026-05-25 the catalyst depends on the item
type: weapons use **Whetstones**, armor uses **Tailor's Needles**, gems use
**Jeweler's Orbs** (4 tiers each, 12 MATERIAL `.tres` files). The weapon line:

| Gate | Required catalyst | Item ID | Base price |
| --- | --- | --- | --- |
| Uncommon → Rare | Whetstone | `whetstone_t1` | 200g |
| Elite → Superior | Whetstone II | `whetstone_t2` | 800g |
| Epic → Legendary | Whetstone III | `whetstone_t3` | 2000g |
| Ascended → Unique | Master's Whetstone | `whetstone_t4` | 5000g |

Catalysts are MATERIAL items (1×1). They live in the stash or the
backpacks. In a dungeon the stash is closed: only those carried by the squad or lying in
the room can be used, so the player must carry catalysts to merge mid-dungeon.

#### ItemUpgradeSystem API

All helpers take `item_type` as their second parameter:

- `requires_catalyst(from_rarity, item_type) → String` — item ID of the required catalyst, or `""` if free
- `get_catalyst_name(from_rarity, item_type) → String` — display name
- `has_catalyst(items: Array, from_rarity, item_type) → bool` — checks the given collection
- `count_catalyst(...)` — counts catalysts in the collection
- `consume_catalyst(items: Array, from_rarity, item_type) → bool` — removes one catalyst

Callers pass `Party.list_reachable()`: the stash or, in a dungeon, the ground and the
backpacks of the squad. The loot screen
and the inventory page check for the catalyst before a
gated merge, show a message on failure and consume one on success. Hovering a
matching item during drag shows a merge preview tooltip ("Stat: 15 (+5)",
rarity-tinted frame).

#### Unlock progression (not yet implemented)

Catalysts are awarded by story missions and restock at the merchant once
unlocked. T1 catalysts are currently sold at Lyra's Wares for testing (1g each).

## Weapon categories

Each category has multiple distinct weapon types with unique stats, shapes and
skill loadouts. All types exist at all 9 rarity tiers (Superior/Epic/Ascended
files pending generation with `--apply`).

- **Swords** (SWORD=0): Sword, Katana, Scimitar, Rapier, Claymore (2H), Falchion
- **Maces** (MACE=1): Mace, War Hammer (2H), Flail, Morning Star, Cudgel, Maul (2H)
- **Bows** (BOW=2): Bow, Longbow, Crossbow, Shortbow, Recurve Bow, Greatbow
- **Staffs** (STAFF=3): Staff, Wand (1H), Rod (1H), Scepter (1H), Oracle Staff (2H), Grimoire (1H)
- **Daggers** (DAGGER=4): Dagger, Stiletto, Kris, Tanto, Kukri, Dirk
- **Shields** (SHIELD=5): Shield, Buckler, Tower Shield, Kite Shield, Round Shield, Pavise
- **Axes** (AXE=6): Axe, Hatchet, Halberd (2H), Tomahawk, Great Axe (2H), Cleaver

### Innate effect weapons

Some weapons have built-in status effect procs or stat bonuses using
`innate_status_effect`, `innate_status_effect_chance`, `innate_status_stacks`
and `innate_crit_status_stacks`.

**Effect chance scales by rarity:** Common 5%, Uncommon 15%, Rare 25%, Elite
35%, Superior 40%, Epic 45%, Legendary 50%, Ascended 55%, Unique 60%. Stacks
scale 1→1→1→2→2→2→2→3→3, crit stacks 2→2→3→3→3→4→4→4→5.

**Innate weapons:** Flamberge (burn), Vorpal Blade (crit), Windblade (speed),
Frostmallet (chill), Skullcracker (crit), Viper Bow (poison), Stormstring
(shock), Hawkeye (crit), Ember Wand (burn), Frostspire (chill), Frozen Fang
(chill), Ember Shiv (burn), Heartseeker (crit), Spellward (mag def), Infernal
Cleaver (burn), Permafrost Axe (chill), Snake Fang (poison), Frostbow (chill).

### Display names

Item display names do NOT include rarity prefixes. Rarity is shown via
the item tile and the text color (`Constants.RARITY_COLORS`) and the tooltip label
(`Constants.RARITY_NAMES`).

### Custom inventory shapes

Weapons use distinct inventory shapes defined in `data/shapes/shape_*.tres`:
1x1, 1x2, 1x3, 1x4, 2x2, 2x3, L, reverse-L, axe, bow, great axe, longbow,
shortbow, cross, bold-U, double-L, double-scythe, great crossbow, U, X.

A **basic weapon** is drawn upright and has the plain shape of its silhouette. A
**special weapon** (named, with a power of its own) with a long shape is drawn leaning,
and takes the cells it passes over: its outline is unusual and the weapon is never bent.
Among the 12 weapons the alpha gives, only the Frostbow leans. Small weapons (1x1, 1x2) keep their shape
([decision](decisions/2026-12-24-weapon-pictures-and-shapes.md)).
The weapons the alpha does not give still have their old shape and picture.

### Pictures

`python tools/draw_item_icons.py` draws the pictures of the items the alpha gives: these
12 weapons, the cloth and leather armour, the Chain Hauberk, the 12 gems, the potion and the
forge items (orb, needle, whetstone, rune). Each is `assets/sprites/items/<family>.png`, shared
by all its rarities: true pixel art, 24 art pixels per cell, one style. It stops if a drawing
leaves the cells of its shape. To change an item, change its function (weapons in
`draw_item_icons.py`, the rest in `item_icons_gear.py`) and run it again. An L-shaped picture
has two nearly invisible corner pixels: they keep it on its cells in the game, so do not
remove them. Each gem has its own outline and colour, to be told apart at a glance
([decision](decisions/2026-12-25-gear-pictures.md)).

### Generator scripts

- `tools/generate_weapons.py` — base weapon types (35 × 9 rarities = 315 files when fully generated)
- `tools/generate_innate_weapons.py` — innate-effect weapons (16 × 9 = 144 files when fully generated)
- `tools/rename_item_display_names.py` — batch rename `display_name` fields

### Spells

A weapon or a shield grants no skill by itself: it makes a spell with the gems
linked to it, see [spell-recipes.md](spell-recipes.md).

## Armor weight classes

Armor comes in 4 weight classes across 5 equipment slots (helmet, chestplate,
gloves, legs, boots). Each class has distinct stat profiles, inventory shapes
and minimum rarity thresholds.

| Weight class | Archetype | Min rarity | Focus stats | Shapes |
| --- | --- | --- | --- | --- |
| Cloth | Mage | Common | MAG_DEF, MAX_MP, MAG_ATK | 1x1 – 1x2 (compact) |
| Leather | Rogue | Common | SPEED, CRIT_RATE, PHYS_ATK | 1x1 – 1x2 (medium) |
| Chain | All-rounder | Uncommon | PHYS_DEF, MAG_DEF, MAX_HP | 1x2 – 1x3 (larger) |
| Plate | Tank | Uncommon/Rare | PHYS_DEF, MAX_HP, SPEED penalties | 1x2 – 2x3 (biggest) |

**20 armor types:** cloth_helmet, cloth_chestplate, cloth_gloves, cloth_legs,
cloth_boots, leather_helmet, leather_chestplate, leather_gloves, leather_legs,
leather_boots, chain_helmet (coif), chain_chestplate (hauberk), chain_gloves
(gauntlets), chain_legs (chausses), chain_boots, plate_helmet (helm),
plate_chestplate (cuirass), plate_gloves (gauntlets), plate_legs (greaves),
plate_boots (sabatons).

**Min rarity enforcement:** Cloth and Leather start at Common (9 tiers each),
Chain at Uncommon (8 tiers), Plate helmet/boots at Uncommon (8 tiers), Plate
chestplate/gloves/legs at Rare (7 tiers). Target: ~158 `.tres` files
(Superior/Epic/Ascended tiers pending generation).

**Negative stat scaling:** Plate armor has SPEED penalties that grow with
rarity (e.g. Plate Cuirass: -3 at Rare → -12 at Unique).

**Generator:** `tools/generate_armor.py` — supports `--apply` and `--force`.

## Jewelry

Rings and necklaces are standalone stat items (PASSIVE_GEAR) that cannot be modified by gems.

### Slot rules

The inventory page shows every slot, taken or free
([the hero's slots](scene-management-and-ui.md#the-heros-slots)).

- **Rings** (RING=13): 1x1 shape, max 10 per character
- **Necklaces** (NECKLACE=12): 1x2 shape, max 1 per character

### Ring types (8)

| Name | Primary stat | Base value |
| --- | --- | --- |
| Ruby Ring | PHYS_ATK | 8 |
| Sapphire Ring | MAG_ATK | 8 |
| Emerald Ring | MAX_HP | 25 |
| Diamond Ring | CRIT_RATE | 5 |
| Opal Ring | SPEED | 5 |
| Amethyst Ring | MAX_MP | 15 |
| Onyx Ring | PHYS_DEF | 6 |
| Topaz Ring | LUCK | 5 |

### Necklace types (4)

| Name | Stats | Base values |
| --- | --- | --- |
| Amber Pendant | PHYS_ATK + MAG_ATK | 6 + 6 |
| Crystal Amulet | MAX_HP + MAX_MP | 20 + 10 |
| Silver Chain | SPEED + LUCK | 4 + 4 |
| Gold Medallion | PHYS_DEF + MAX_HP | 5 + 15 |

**Rarity scaling:** same multipliers as weapons/armor. 12 types × 9 rarities =
108 `.tres` files (Superior/Epic/Ascended tiers pending generation). Base
prices: rings 80g, necklaces 150g (scaled by rarity).

**Generator:** `tools/generate_jewelry.py` — supports `--apply` and `--force`.

## Legendary items

16 hand-crafted Unique-rarity items with build-defining special effects,
powered by dedicated `ItemData` fields and combat hooks.

### Legendary ItemData fields

```gdscript
@export var granted_effects: Array[String] = []      # PassiveEffects merged at battle start
@export var extra_hit_count: int = 0                  # Bonus attacks per basic attack
@export var extra_hit_damage_fraction: float = 0.5    # Damage multiplier for extra hits
@export var innate_force_aoe: bool = false            # Attacks splash to all enemies
@export var innate_lifesteal_percent: float = 0.0     # Heal % of damage dealt
@export var on_kill_heal_percent: float = 0.0         # Heal % of max HP on kill
```

All defaults are zero/empty so other items are unaffected.

### Weapons (8)

Soulreaver (Sword 1H, 15% lifesteal), Vampiric Halberd (Axe 2H, 10% lifesteal
+ 15% on-kill heal), Zephyr Fangs (Dagger 1H, +2 extra hits at 40% damage),
Stormcaller (Staff 2H, force AoE + Chain Lightning + 40% Shocked), Harvester's
Scythe (Axe 2H, 25% on-kill heal), Mercy's End (Mace 1H, +50% damage below 25%
HP), Worldsplitter (Mace 2H, grants Warcry), Whispering Bow (Bow 2H, grants
Soul Rend + 30% Poison).

### Armor (5)

Aegis of the Eternal (Shield, auto-revive at 30% HP once per battle), Shadow
Mantle (Chestplate, guaranteed dodge on first hit), Crown of the Undying
(Helmet, +20 shield per kill), Boneweaver Gauntlets (Gloves, 15%
counter-attack), Ironhide Greaves (Boots, 15 HP shield at battle start).

### Jewelry (3)

Mindflayer's Band (Ring, restore 10 MP on kill), Ember Heart Pendant
(Necklace, reflect 5 damage when hit), Bloodstone Signet (Ring, restore 3 MP per turn).

### Skills granted by legendary weapons

- **Chain Lightning** — all enemies, 1.8× mag scaling, 12 MP, 2 CD (Stormcaller)
- **Soul Rend** — single enemy, 2.0× phys scaling, 15 MP, 2 CD (Whispering Bow)
- **Warcry** — all allies, applies Battle Fury (+8 PHYS_ATK for 3 turns), 8 MP, 3 CD (Worldsplitter)

**Generators:** `tools/generate_legendary_items.py` (16 item `.tres` files),
`tools/generate_legendary_data.py` (3 skills + 1 status effect).

## Conditional modifier rules (gems)

Gems can provide different bonuses depending on the adjacent weapon's type:

```gdscript
@export var target_weapon_type: Enums.WeaponType  # MELEE, RANGED, or MAGIC
@export var stat_bonuses: Array[StatModifier]
@export var status_effect: StatusEffect
@export var status_effect_chance: float
@export var granted_skills: Array[SkillData]
@export var force_aoe: bool
@export var hp_cost_per_attack: int
```

**Example — Fire Gem:**

- Adjacent to a **Sword** (MELEE): +10 magical attack, 20% chance to apply Burn (2 stacks, 4 on crit)
- Adjacent to a **Staff** (MAGIC): +5 attack, grants Fire Bolt, `force_aoe = true`
- Adjacent to a **Bow** (RANGED): +8 attack, 15% Burn chance

### Reach patterns

Gems affect nearby items via reach patterns. Two modes:

- **Default diamond**: `modifier_reach = N` → all cells within Manhattan
  distance N (reach=1 = 4 orthogonal neighbors)
- **Custom pattern**: `modifier_reach_pattern: Array[Vector2i]` → exact cell
  offsets from the gem position (overrides the default)

Patterns rotate with the gem. Each gem family has a shape theme that grows
with rarity (Common = 1–2 cells, Unique = 8–12 cells):

- **Fire** — vertical flame pillar (1→10 cells)
- **Ice** — horizontal frost spread (1→9)
- **Thunder** — diagonal zigzag bolt (1→9)
- **Poison** — diagonal seep (1→9)
- **Power/Mystic/Precision/Devastation** — expanding diamond (4→full reach=3)
- **Swift** — forward-pointing wedge (1→9)
- **MeGummy** — full 3×3 at all tiers (8 constant)
- **Fortify/Vitality/Arcane/Lucky** — compact cross (2→8)
- **Berserker** — wide frontal arc (1→10)
- **Vampiric** — twin fangs / prongs (1→9)
- **Multiple Strike** — stacked echo lines (1→8)
- **Lucky Bounce** — scattered distant cells (1→8)
- **Healing** — plus sign / radiance (1→12)
- **Thorns** — star / spikes (1→10)
- **Silence/Cleanse/Resurrect** — expanding aura ring (1→12)
- **Tradeoff gems** (Blood Pact, Phantom, Oath, Hunger, Chaos, Mirror) — slow-growing ring (1→6, small on purpose for powerful effects)

Full coordinate tables in [gem_design.md](gem_design.md).

### Gem design document

[gem_design.md](gem_design.md) covers:

- **10 existing gems** (Fire, Ice, Thunder, Poison, Power, Mystic, Precision, Devastation, Swift, MeGummy)
- **2 reworks** — Vampiric (lifesteal), Multiple Strike (extra attacks replacing Ripple)
- **5 new simple gems** (data only) — Fortify, Vitality, Arcane, Lucky, Berserker
- **5 new mechanic gems** (need code) — Lucky Bounce, Healing, Cleanse, Resurrect, Thorns
- **7 tradeoff gems** with per-equipment-slot effects — Silence, Blood Pact, Phantom, Oath, Hunger, Chaos, Mirror
- **Progressive reach pattern catalogue**
- **Implementation priority** in 4 batches + required enum/field/combat changes
- **New status effects** needed: Silenced, Bleeding

#### Tradeoff gems

Tradeoff gems change behavior depending on what they're adjacent to. Each
weapon subtype (Sword, Dagger, Bow, Staff) and armor slot (Helmet, Chest,
Legs, Boots, Gloves, Necklace) gets a distinct effect with a meaningful
tradeoff. Requires a `WeaponType` enum expansion (SWORD, DAGGER, AXE, MACE,
SHIELD, BOW, STAFF) and a `target_armor_slot` field on `ConditionalModifierRule`.

## Related pages

- [Inventory & Grid System](inventory-and-grid-system.md) — placement, shapes, rotation, gem adjacency
- [Combat System](combat-system.md) — weapon power in the damage formula, granted skills
- [Crafting System](crafting-system.md) — recipes consume items, blueprints unlock recipes
- [Loot & Economy](loot-and-economy.md) — drop tables, pricing
- [Backpack Tier System](backpack-tier-system.md) — grid size affects how many items fit

## Changelog

- **2026-12-25** — new pictures for the armour, gems, potion and forge items of the alpha.
- **2026-12-24** — the Skeletal Arm is a Plant Arm (`plant_arm_*`), with a picture; armour shows on the heroes.
- **2026-12-24** — new pictures for the 12 weapons of the alpha; axe, bow, frostbow,
  broadsword and staff take the shape of their picture.
