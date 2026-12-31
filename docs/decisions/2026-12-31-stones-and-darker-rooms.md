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

Seeing the second one in the game, Thomas asked for less depth: one voxel of relief, and
the rest of a stone only painted. He then said what he meant: one voxel up or down, for a whole
stone or for a part of it. With a level drawn at random for each stone, he found that it varied
too much from a slab to the next, and asked for something more natural, more fluid.

## Decision

- **Stones**: the second one, for the floors, walls, ceilings, pillars and arches of the
  dungeon and the cobbles of the towns. They are drawn on one seamless pattern that loops
  after 6 m on the ground and 8 m along a wall, cut into 2 m pieces. On the
  floors, the lower walls and the cobbles, the surface swells by one voxel up or down over
  several stones, so that neighbours stand at nearly the same height; most stones are level,
  and a few lose one voxel in places (a worn edge, a hollow, a crack). The joints follow, one
  voxel lower. Shades are painted, and lighter, darker and warmer stones come in patches. The ceilings and the upper walls, far
  away, are only painted.
- **Light**: the ambient light of the dungeons is divided by about 2.3, the chandeliers go
  from 4.0 to 2.6, and each torch has its own light (2.4) where one light (1.6) stood
  between two torches.

- **Effects**, chosen by Thomas on captures of the darker rooms: a halo around the flames,
  darker corners and joints, and an edge of light around the heroes and the monsters.
  In the dungeons only. Left out: volumetric fog (it hazes the rooms), ACES (it whitens the
  flames), noise, gloss and bumps on the stones (nothing gained).

## Consequences

- A piece is chosen by its place (`StonePattern`), and a floor piece is never turned.
- The colours of the stones are in a texture (nearest filter) and no longer on the
  vertices: a room has about half the triangles it had before the irregular stones. It has
  more draw calls (about seventy instead of thirty).
- There are two torch lights per wall edge instead of one, still without shadows.
- Timber, thatch and plaster stay at 6 cm.
