# Spell recipes

A spell is made in the backpack: **one item and the right gems linked to it**
([decision](decisions/2026-12-23-spell-recipes.md)).

**Key files:**

- `scripts/systems/inventory/spell_book.gd` — `SpellBook`: what a backpack makes
- `scripts/resources/spell_recipe.gd`, `data/spell_recipes.tres` — the recipes
- `tools/generate_spell_recipes.py` — writes the `.tres`; edit the recipes there
- `scenes/menus/camp/spells/` — the Spells page
- `scenes/ui/camp/spell_banner.gd` — `SpellBanner`, "New spell"

## Rules

1. A recipe names a kind of item (weapon or shield) and gems by family. The
   rarity of either does not matter.
2. A gem counts when its reach touches the item: the same link that gives its
   stat bonuses. A gem that reaches two items counts for both. Gems on two
   items do not add up. Extra gems do no harm.
3. A hero **learns** a recipe the first time it is assembled in their backpack,
   and keeps it. Each hero learns alone.
4. A hero **casts** a spell only while its item and gems are assembled. This is
   read at the start of the fight. Assembled means known, so the fight does not
   look at what is known.
5. Some spells go up in steps (Fire Bolt I, II, III). A step needs all that the
   one before needs, plus one or more gems. Only the strongest one assembled is
   offered in a fight.

## Recipes

| Spell | Item | Gems |
| --- | --- | --- |
| Fire Bolt I, II, III | staff | 1, 2, 3 fire |
| Ice Shard I, II, III | staff | 1, 2, 3 ice |
| Thunder Bolt | staff | 1 thunder |
| Chain Lightning | staff | 2 thunder, 1 fire |
| Explosion | staff | 2 fire, 1 MeGummy |
| Heal: Minor, Light, Moderate, Major, Superior | staff | mystic + precision: 1+0, 1+1, 2+1, 2+2, 3+2 |
| Slash I, II, III | sword | 1, 2, 3 power |
| Soul Rend | sword | 1 power, 1 devastation, 1 vampiric |
| Power Strike I, II, III | mace or axe | 1, 2, 3 power |
| Warcry | mace or axe | 1 power, 1 mystic |
| Shield Bash I, II, III | shield | 1, 2, 3 power |
| Backstab I, II, III | dagger | vampiric + devastation: 1+0, 1+1, 2+1 |

These amounts are a first draft. Bows and the poison, swift and ripple gems
have no recipe yet: that needs new skills.

## Learning

`GameManager` listens to `EventBus.inventory_changed`, calls
`Party.learn_recipes(id)` and emits `EventBus.spells_discovered(id, recipes)`.
A screen that changes a backpack only has to emit `inventory_changed`; it shows
the news by adding a `SpellBanner`. A new game and a loaded save learn what is
already assembled, without a banner.

`Party.known_recipes` is saved (skill IDs per hero). `Party.unseen_recipes`
(the "New" mark) is not.

## Spells page

- **Ready**: can be cast now. The right side shows where the item and the gems
  lie in the backpack.
- **Known, taken apart**: the right side says where the party has each part.
- **Not found yet**: the item and the number of gems, never which gems. Only
  the next step of each spell is listed.

## Changelog

- **2026-12-23** — Page created; recipes replace the element points of the gems.
