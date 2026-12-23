# A spell is an item and its linked gems, found by combining

- **Decided by**: Thomas, 2026-12-23
- **Status**: applies

## Context

Gems gave element points wherever they were in the backpack, and enough points
unlocked skills. Placement did not matter and nothing was left to find. Thomas
asked for a menu of the spells whose "recipe" a hero knows.

## Options

1. Recipes are given (bought, looted, taught).
2. Recipes are discovered by combining.

## Decision

Option 2, "mais c'est les bonnes gemmes associé aux bons objets": a recipe is a
kind of item with the right gems linked to it in the backpack.

Settled by Claude while building, and told to Thomas:

- a hero keeps a recipe once found, but casts the spell only while the item and
  the gems are assembled;
- a recipe still to find shows its item and its number of gems, not which ones;
- the amounts of each recipe are a first draft.

## Consequences

- [spell-recipes.md](../spell-recipes.md) holds the rules and the table.
- Element points are removed: gem data, stats page, tooltips, skill table.
- This is a rework of how existing skills are unlocked, not a new system: the
  28 skills are the same ([alpha scope](2026-12-19-alpha-plan.md)).
- Bows make no spell until a skill is written for them.
