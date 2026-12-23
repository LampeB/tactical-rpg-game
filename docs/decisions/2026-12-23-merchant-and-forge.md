# The merchant and the smith are the inventory with a counter

- **Decided by**: Claude, within the plan of screens approved by Thomas, 2026-12-23
- **Status**: applies

## Context

The shop and the forge had their own layouts and their own drag code. The plan
of screens asks for one place for the backpack, whether the player equips, buys,
forges or loots ([the camp](2026-12-23-camp-ui.md)).

## Options

1. Restyle both screens and keep their layouts (merchant grid, ingredient slots
   to fill by hand).
2. One page: the inventory, with the stall or the workbench in place of the stash.

## Decision

Option 2. `counter_panel.gd` extends the inventory page, so dragging, merging,
search and the hero's slots work the same everywhere. `CounterScreen` puts it by
the fire, with the merchant or the smith behind their counter.

- At a merchant's a double click always trades. A sale by mistake is bought back
  at the same price during the visit.
- At the forge the ingredients are chosen automatically, spare items first, and
  stay in place until "Forge it".

## Consequences

- The merchant's goods are a list, not a 10×7 grid: a stock has no size limit.
- The discard zones are gone: Delete discards the item in hand, as in the inventory.
- What is forged goes to the stash instead of an output slot.
- Merging two items at a merchant's now asks for the catalyst.
