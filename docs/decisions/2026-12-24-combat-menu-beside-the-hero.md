# The combat menu stands beside the hero, the target is chosen from behind the party

- **Decided by**: Thomas, 2026-12-24 ("like Clair Obscur"), after a summary of the
  change; details by Claude
- **Status**: applies; replaces the place of the menu and the camera of
  [One HUD for every fight](2026-12-23-combat-hud.md) while a hero plays;
  in a dungeon the hero may shift slightly
  ([long lens](2026-12-31-long-lens-in-fights.md))

## Context

The menu stood in the bottom left corner, far from the hero who played, and the camera
looked over the hero's shoulder all the time. While a target was chosen it moved to each
fighter under the mouse, which made the fighter slide away from the cursor.

## Options

For the mouse over a fighter while a target is chosen:

1. a camera that does not move, the fighter only lights up;
2. a camera that comes even closer to the fighter.

## Decision

- On a hero's turn the camera shows them from the front, at a fixed place of the screen,
  and the menu stands on their left.
- Every change in the menu (action pointed at, list opened, way back) turns the camera
  around the hero. The hero stays at the same place of the screen, so the words do not
  move under the mouse.
- Once the action is chosen, the camera turns around the hero, goes behind the party,
  steps back and rises until it sees the whole battlefield: the shot already used
  between turns. What is aimed at is told in the bottom left corner.
- Option 1: the camera then keeps still.
- An action meant for allies still shows the party from the front. Enemy turns and the
  shots of the actions do not change.

## Consequences

- The over-the-shoulder shot and the two close shots of a target are removed.
- The same shots serve the battle scene and the dungeon: they are told from the hero, and
  turn by themselves when another fighter would hide them.
