# The market square and the dungeon rooms are dressed

- **Decided by**: Thomas, 2026-12-31; the pieces, their places and the room themes by Claude
- **Status**: applies

## Context

Thomas wants the game to feel alive, not like walking through a scale model. He asked to
dress the test scenes to see what the game would really look like, with, on the market
square, a fountain with jets and moving water, and a tree taller than the roofs with a
tavern terrace under it.

## Decision

Chosen by Thomas on before/after captures: the whole dressing goes into the game.

- **Square**: a fountain in the middle in place of the well (which moves south), a great
  tree over a tavern terrace, lamps, flowers and barrels.
- **Dungeon rooms**: each room is a study, an armoury or a crypt, drawn from its id, so it
  is the same at each visit. The furniture stays along the walls, out of the doors and of
  the places of the fighters, and hides with its wall in a fight.
- **Foliage**: Thomas found the first tree too solid, a block of flat colours where he wanted
  a mesh with holes. Its leaves are now about 16,000 small separate boxes, each with its own
  green: the sky and the boughs show through them and the sun makes spots on the ground.
  They are placed by the game and not drawn in the model, so that the wind can move each one.

## Consequences

- What moves is a node of its own in the models (`water`, `flame`, `cloth`), and so are the leaves.
  Nothing moves yet: the jets, the wind and the moving shadow come in a change of their own.
- The great tree is the heaviest piece of the square: about 30,000 triangles for the wood and
  200,000 for the leaves. The frame
  rate on a real graphics card is not measured yet.
- Nobody sits at the terrace yet.
