# One passive tree for all heroes, with six entrances open to everyone

- **Decided by**: Thomas, 2026-12-25 (the tree stays, and is common) and
  2026-12-26 (its form, on a card)
- **Status**: applies to the alpha

## Context

Two questions were open: whether the passive tree bought with gold stays in the
alpha next to the backpack, and whether heroes have passives of their own or are
generic heroes who share one tree. Kael, Lyra and Vex are placeholders. All
heroes already used the same 39 passives, but each could only enter by two of
them, reserved for their class.

## Options

For the form of the common tree:

1. Six entrances open to all: each hero enters where they want and buys their
   own passives. The tree does not change.
2. One entrance in the middle: a new central passive, from which each hero
   chooses a direction.
3. One tree for the whole party: a passive bought serves every hero.

## Decision

The tree stays in the alpha. It is common to all heroes, in the form of option 1.

## Consequences

- A hero is no longer tied to a part of the tree by their class: heroes differ
  by their backpack
  ([no XP](2026-12-21-no-xp-progression-by-gold.md)) and by what the player buys.
- The entrances belong to the tree (`starting_nodes` in `tree_unified.json`),
  not to the characters: a new hero needs nothing for their passives.
- Passives, prices and effects are the same as before; three descriptions that
  named a warrior or a rogue are neutral.
- A hero can take the cheap first passives of all three areas. To watch when
  the economy is balanced.
- Who commands plants stays open.
