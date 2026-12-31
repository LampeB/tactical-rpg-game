# The camp of the menus is seen through the same long lens

- **Decided by**: Thomas asked for the 85 mm diorama look on 2026-12-31 and got a sheet of
  the camp from 5° to 60°; the 25° are Claude's proposal, announced to him, to change if he
  prefers another angle
- **Status**: applies to `CampStage` (game menu, main menu, dialogues, merchants, forge, loot)

## Context

The [fights](2026-12-31-long-lens-in-fights.md) are seen through an 85 mm lens with blur. The
camp was still a wide angle, almost level: long dark gaps between the cubes of the ground,
heroes cut out on a black sky.

## Options

1. 85 mm with the present tilt (about 5°): the ground stays a thin, striped band;
2. tipped down to 25°: the circle around the fire shows, the faces stay readable;
3. 35° and more: mostly the ground, the faces turn away.

## Decision

- Option 2, for the squad, each hero and the chest (which was already seen from 37°).
- The stalls and the forge stay seen from the front (3°): from higher the roof of a stall
  hides its keeper.
- The shots keep their framing: the squad still stands in the gap between two panels.

## Consequences

- The shots are still written as before in `CampStage`; `_place_camera` takes them from
  further back and higher.
- Depth of field blurs the whole picture when MSAA is on: the camp uses SMAA instead.
- The squad is not drawn while the camera shows a counter: the lens stands behind it.
- The cost of the blur on a real graphics card is not measured yet.
