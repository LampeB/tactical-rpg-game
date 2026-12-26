# One HUD for every fight, with portraits taken from the models

- **Decided by**: Thomas (camp direction, plan of screens), 2026-12-23; details by Claude
- **Status**: applies; the place of the menu and the camera of a hero's turn are replaced by
  [2026-12-24](2026-12-24-combat-menu-beside-the-hero.md), and what follows a defeat in a
  dungeon by [2026-12-26](2026-12-26-defeat-undoes-the-dungeon.md)

## Context

The battle scene and the dungeon each had their own set of panels around the same
fight, with buttons, a pixel art portrait per hero and a boxed log. The portraits do
not show the VoxelGen models. Targets could only be chosen with the mouse.

## Options

1. Restyle the two sets of panels.
2. One `CombatHud` built in code, used by both, in the style of the camp.

## Decision

Option 2.

- The actions are big words on brush strokes; the menu goes away while an enemy plays,
  and the name of its spell takes its place.
- Portraits are pictures of the fighters' own 3D models, taken once per fight.
- Everything can be played with the keyboard: arrows and Enter also choose the target.
- Defend no longer asks for a confirmation: one press ends the turn. Fleeing asks for a
  second press. The log is hidden until L is pressed and leaves out
  the technical notes, which stay in the log file.
- The rules of the fight and the combat camera do not change.

## Consequences

- The pixel art portraits are no longer shown in fights.
- The defeat screen has the same style; it still only comes in the battle scene: after a
  defeat in a dungeon the exploration goes on, as before.
