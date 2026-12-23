# Rooms and dialogues are answered from one list, and Esc leaves

- **Decided by**: Thomas (camp direction, plan of screens), 2026-12-23; details by Claude
- **Status**: applies

## Context

A dungeon room, a dialogue and the defeat screen each had their own window and
buttons, to be clicked. In a dialogue the place and the one who speaks were not shown.

## Options

1. Restyle each window.
2. One list of answers (`BrushList`) for all, over the dungeon or over the camp.

## Decision

Option 2.

- Mouse, or arrows and Enter. Esc gives the answer that leaves or goes back.
- An event choice in a dungeon has no way out: Esc does nothing there.
- A dialogue takes place at the camp, with the stall of the one who speaks when they
  have one.
- Choosing the hero who pays, who is raised or who gets a pack is another list at the
  same place, not a window over it.
- The prompt over the world names what the key opens.

## Consequences

- Prices, effects of the rooms and dialogue data do not change.
- The squad screen keeps the old style: nothing opens it in the alpha.
