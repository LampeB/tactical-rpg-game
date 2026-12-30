# The texts of the menus follow a soft curve

- **Decided by**: Thomas, 2026-12-30, after trials shown on three screens; details by Claude
- **Status**: applies

## Context

Thomas found that the menus still looked generated because every text lined up on the
same edge, at the same size and the same spacing.

## Options

1. Slanted lists in steps, with a very large choice.
2. Names and values on both sides of a straight axis.
3. The axis bent into a curve that follows the choice.
4. A broken axis, each line with its own shift.

## Decision

The axis, bent into a curve: softer than in the trial, and fixed. It does not move with
the choice.

- One curve for all screens, given by the height on the screen (`CampKit.curve_at`).
- Names end on the axis, values begin after it. The sheets on the right follow the
  same curve.
- The number that matters on a sheet is written very large, its caption small.

## Consequences

- The backpack, the stash, the item sheet and the forge list stay straight: they are
  dense, and read in columns.
- The fight menu does not change: it already leans beside the hero.
