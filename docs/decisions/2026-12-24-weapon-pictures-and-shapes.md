# Weapon pictures in pixel art, shapes that follow them

- **Decided by**: Thomas, 2026-12-24; drawings and shapes proposed by Claude
- **Status**: applies

## Context

The item pictures were a mix of blurred, repainted and empty files, and a picture often
did not look like the cells it takes. Thomas asked for clean pictures that match
their shape in the backpack, or the reverse, and refused weapons bent to fill a shape.

## Options

- Bend the weapon to its shape, or give the shape the silhouette of a straight weapon.
- Style: VoxelGen render, pixel art, painted, or ink.
- Long weapons all leaning, or only the special ones.

## Decision

- True pixel art, one palette, 24 art pixels per cell, drawn by a script.
- The shape follows the weapon. A basic weapon is upright. A special weapon leans, which
  gives it an unusual outline without bending it.
- Only the 12 weapons the alpha gives are done now. The others follow when the game
  gives them.

| Weapon | Before | Now |
| --- | --- | --- |
| Axe | T, 5 cells | one blade, 4 cells |
| Broadsword | L, 4 cells | 1x3 |
| Bow | 6 cells | 1x3 |
| Staff | 6 cells | 1x4 |
| Frostbow | 6 cells | L, 4 cells (leaning) |

Sword, dagger, hooked dagger, Snake Fang, mace, Elder's Staff and shield keep their
shape.

## Consequences

- These weapons, the bow above all, are easier to pack. To watch when balancing.
- In an older save, a weapon (or an item next to it) that no longer fits where it was
  goes to the stash. A weapon that stays in place may no longer touch its gem, so its
  spell is gone until the gem is moved: the starting mage loses Heal this way. Accepted
  for the saves of the alpha; a new game is not concerned.
