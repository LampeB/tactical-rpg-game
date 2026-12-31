# Fights are seen through a long lens, like a model on a table

- **Decided by**: Thomas, 2026-12-31 (85 mm, blur, camera tipped 15° further down), after
  a film of the same fight through four cameras; details by Claude
- **Status**: applies to the fights in the dungeons

## Context

Thomas asked for a more cinematic, diorama look that suits the voxels: an 85 mm lens. The
fight's camera was a wide angle (15 to 25 mm), which stretches what is near and keeps
everything sharp.

## Options

1. 85 mm and blur, with the present tilt: some low shots then pass under the floor;
2. the same, tipped 15° further down;
3. the same, tipped 30° further down: mostly the floor, the faces are hard to read;
4. the camera as it was.

## Decision

- Option 2. The shots, their moves and their timing do not change: only the lens does.
- When a target is chosen every fighter who can be aimed at is sharp.
- The hero may shift by a few hundredths of the screen between two menu shots, a small
  exception to [the menu beside the hero](2026-12-24-combat-menu-beside-the-hero.md).
- Exploration keeps its camera: the mouse already sets its angle, and from further back
  the walls and houses would stand in front of the party.

## Consequences

- `BattleLens` follows the camera of the fight and draws in its place
  ([combat-system.md](../combat-system.md#the-long-lens)).
- The cutaway of the room follows the lens, which stands far outside the walls.
- The battle scene (`battle.tscn`), which no mission opens any more, keeps its lens: its
  hall has no cutaway.
- On Thomas's computer (1920x1080), a fight runs at about 850 fps with the blur, 970 without.
