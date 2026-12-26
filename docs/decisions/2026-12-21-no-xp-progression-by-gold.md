# No XP: everything is bought with gold, heroes grow through their backpack

> The item that unlocks a backpack tier was decided on 2026-12-25:
> [the rune comes from the boss of a mission](2026-12-25-bag-rune-from-mission-bosses.md).
> The passive tree stays in the alpha, common to all heroes:
> [one passive tree](2026-12-26-shared-passive-tree.md) (2026-12-26).

- **Date**: 2026-12-21
- **Decided by**: Thomas, in the Phase 3 thread, after the XP and levels
  proposal: "Est-ce qu'au final on a besoin de niveau ? [...] C'est un
  leveling par les objets plutot qu'un leveling par les niveaux", then "tout
  s'achète avec de l'argent, il n'y a pas d'expérience. Par contre, le
  leveling passe par l'inventaire", then "Les deux, mais après l'alpha" on the
  card about bags to equip.
- **Status**: accepted. Overrides the "Progression (XP, levels)" row and the
  Phase 3 "XP and levels" item of
  [2026-12-19-alpha-plan.md](2026-12-19-alpha-plan.md), and the "XP and
  levels" step in [2026-12-21-3d-hub-in-alpha.md](2026-12-21-3d-hub-in-alpha.md).

## Context

XP was shown on missions and quests but never given, and heroes had no level.
Phase 3 planned to add XP and levels. Thomas asked whether levels are needed
at all, since gold already buys passive-tree nodes and backpack cells, and
items fill the backpack.

## Options considered

1. XP and levels (one level per hero, 1 to 10, stats per level).
2. No XP: gold buys progression, and a hero grows through a bigger backpack
   and what goes in it.

For the per-profile bags: one bag shape per hero (what exists), bags as
items any hero can equip, or both but bags to equip after the alpha.

## Decision

Option 2. There is no experience and no hero level. Everything is bought
with gold. Heroes grow through their backpack: the Weaver (couturier) sells
backpack cells for gold; each backpack tier ends at a cap, and moving to the
next tier needs a specific item on top of gold. Heroes differ by the backpack
they have access to (shapes suited to a mage, a melee fighter, a dual-dagger
rogue...).

For the alpha, each hero keeps one backpack line of its own (what
`data/backpack_tiers/` already does). Bags as items to choose and equip go to
"After the alpha".

## Consequences

- XP is removed from missions, quests, quest phases, the boards, the journal
  and the party cards, and the Party screen no longer shows a level. Rewards
  are gold and items.
- Gold carries all progression (shop, passive tree, backpack cells and
  tiers): balancing the economy is a Phase 4 task, including repeatable
  tasks that could be farmed.
- The mission "recommended level" stays a difficulty hint for now (shown as
  "Difficulty N"); mission
  unlock conditions (Phase 3) give the order.
- Open questions: which item unlocks a backpack tier (the generic Spatial
  Rune today, or one item per tier, for example dropped by a mission boss),
  and whether the gold-bought passive tree stays in the alpha.
