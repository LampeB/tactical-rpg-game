# Walkable 3D hub in the alpha; missions launch their dungeon

> The "XP and levels" step of the Phase 3 order below was dropped the same
> day: [2026-12-21-no-xp-progression-by-gold.md](2026-12-21-no-xp-progression-by-gold.md).

- **Date**: 2026-12-21
- **Decided by**: Thomas, in the Phase 3 thread: "le hub en texte c'était un
  truc en attendant d'avoir de quoi faire un vrai hub 3D dans lequel on se
  déplace", then "Oui, après la caméra du donjon" on the decision card, then
  "mais aucun des trois du coup vu qu'on va avoir un hub 3D pour l'alpha"
  about putting the mission board back in the menu hub.
- **Status**: accepted. Overrides the "hub stays a menu for the alpha" part
  of [2026-12-19-third-person-everywhere.md](2026-12-19-third-person-everywhere.md)
  and the "walkable 3D hub after the alpha" idea in
  [PROJECT_STATUS.md](../../PROJECT_STATUS.md).

## Context

The alpha plan kept the hub as a menu scene and put a walkable 3D hub after
the alpha. Phase 3 started with "put the mission board back in the hub".
Thomas explained that the text hub was only a stand-in until a real 3D hub.

## Options considered

1. Walkable 3D hub in the alpha, built after the third-person dungeon camera,
   reusing its movement and camera.
2. Walkable 3D hub in the alpha, built first.
3. Menu hub for the alpha, 3D hub after it (the 2026-12-19 plan).

For the mission board: put its button back in the menu hub, merge it into the
guild board, or none of these.

## Decision

Option 1. The hub becomes a walkable third-person 3D place in the alpha,
after the dungeon's third-person camera. Its board, shops and NPCs become
places or characters in it.

The mission board gets no button in the menu hub. Phase 3 first wires the
mission loop itself (a mission launches its own dungeon, ends with its boss,
pays its rewards when the party leaves); the 3D hub will open the mission
board.

## Consequences

- Phase 3 order: mission → dungeon → boss loop, XP and levels, save with a
  dungeon in progress, mission unlock conditions, third-person dungeon
  camera, then the 3D hub.
- Until the 3D hub exists, the mission board is opened directly
  (`scenes/hub/mission_board.tscn`, F6 in the editor).
- The 3D hub needs VoxelGen hub pieces (buildings, board, stalls), on top of
  the dungeon kit.
