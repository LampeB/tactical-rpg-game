# Loading a save made in a dungeon resumes it, in the same room

- **Date**: 2026-12-22
- **Decided by**: Thomas ("Dans le donjon, à la même salle" on the decision
  card "Charger une sauvegarde faite en plein donjon, ça ramène où ?")
- **Status**: accepted

## Context

The Esc menu lets the player save inside a dungeon, but every load went back
to the hub. A procedural dungeon (missions, tasks) was then lost, since its
layout only lived in memory.

## Options considered

1. Load brings the party back into the dungeon, in the same room, with its
   progress; the procedural layout is saved as its generator seed.
2. No saving in dungeons: save only in the hub, auto-save when leaving a
   dungeon; quitting mid-dungeon loses the run.
3. Saving in a dungeon keeps gold and items, but a load returns to the hub
   and the dungeon starts over.

## Decision

Option 1.

## Consequences

- Save format v12 adds `dungeon_run`; procedural dungeons store their
  recipe (template, seed, boss), not their rooms
  ([save-system.md](../save-system.md#dungeon-run)).
- After a load, the hub reopens the dungeon; leaving it returns to the hub.
