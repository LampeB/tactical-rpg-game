# A hero looks the same everywhere, with their items

- **Decided by**: Thomas (after playing), 2026-12-24; details by Claude
- **Status**: applies; the Skeletal Arm and the armour are changed by
  [the armour and the Plant Arm](2026-12-24-armour-and-plant-arm.md)

## Context

The heroes were dressed in the menu, with clothes made of blocks, and bare in the
dungeon and the fights. Items put in a backpack did not show on the hero, except one
placeholder sword in fights. The Skeletal Arm gave a hand that could not be seen.

## Options

- Dress the models with overlays, or make one dressed model per hero.
- Show weapons only in fights, or on every screen.

## Decision

- One dressed VoxelGen model per hero, after the portrait, used on every screen.
- The weapons of the backpack are in the hero's hands on every screen, as soon as they
  are placed.
- The Skeletal Arm shows on the back, and the third weapon goes in its hand (Thomas).
- Two-handed weapons take the hero's own hands first; bows and shields prefer the left.

## Consequences

- Vex's model is now a woman with dark red hair, like her portrait.
- Many items share a model: 23 for every weapon, whatever its rarity.
- Armour was left out here; it shows since [the next decision](2026-12-24-armour-and-plant-arm.md).
