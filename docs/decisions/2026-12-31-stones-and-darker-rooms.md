# Irregular stones, and darker dungeon rooms lit by their torches

- **Decided by**: Thomas, 2026-12-31; the light levels by Claude
- **Status**: applies

## Context

Thomas found the floors and walls artificial: bricks and cobbles that stand out of the
ground, all perfectly rectangular, all the same size, each in one flat colour. Every floor
or wall piece was the same 2 m module repeated. He then found the dungeon rooms a little
too bright: less ambient light, more light from the torches.

## Options

For the stones, two trials in the game's scenes, with irregular shapes, uneven relief and
shades inside each stone:

1. Voxels of 6 cm, the size of the rest of the architecture: the outlines are stairs.
2. Voxels of 3 cm: natural outlines, heavier meshes.

## Decision

- **Stones**: the second one, for the floors, walls, ceilings, pillars and arches of the
  dungeon and the cobbles of the towns. They are drawn on one seamless pattern that loops
  after 6 m on the ground and 8 m along a wall, cut into 2 m pieces.
- **Light**: the ambient light of the dungeons is divided by about 2.3, the chandeliers go
  from 4.0 to 2.6, and each torch has its own light (2.4) where one light (1.6) stood
  between two torches.

## Consequences

- A piece is chosen by its place (`StonePattern`), and a floor piece is never turned.
- A room has about 1.6 times the triangles it had, and more draw calls; to check on
  Thomas's computer.
- A room has eight torch lights per cell instead of four, still without shadows.
- Timber, thatch and plaster stay at 6 cm.
