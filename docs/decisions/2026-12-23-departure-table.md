# One departure table instead of three boards

- **Decided by**: Claude, within the plan of screens approved by Thomas, 2026-12-23
- **Status**: applies

## Context

Leaving the village took three screens: missions on one board, quests and tasks
accepted on another, then entered from a travel map. Thomas allowed the UX to be
rethought completely ([the camp](2026-12-23-camp-ui.md)).

## Options

1. Redraw the three screens in the new style.
2. One table: everything to leave for, on one map, with one action.

## Decision

Option 2. Missions, story quests and contracts (the repeatable tasks) are three
lists of the same screen. A quest is accepted when the squad sets out for it.
The table stands on the square as the same relief map, in small.

## Consequences

- The mission board, the guild board, the travel map and the unused journal are
  deleted, with `ScreenFrame`, `ModelView` and `KbdChip`, which only they used.
- The picture of the old guild board is deleted from the village assets.
- Every mission and contract has a place on the map, so new ones need one
  ([hub-and-missions.md](../hub-and-missions.md#departure-table)).
- `MapLocationData` no longer says when a place is open: the quests do.
