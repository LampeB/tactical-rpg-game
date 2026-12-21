# Third-person camera everywhere, dungeon included

> The "hub stays a menu" part is overridden by
> [2026-12-21-3d-hub-in-alpha.md](2026-12-21-3d-hub-in-alpha.md): the alpha
> gets a walkable 3D hub.

The question Thomas answered was about the 3D dungeon ("Dans le donjon 3D, on
garde l'exploration en vue FPS ?" → "Non, tout en 3e personne"): every 3D
view of the game is third person.

- **Date**: 2026-12-19
- **Decided by**: Thomas (decision card, "Non, tout en 3e personne")
- **Status**: accepted

## Context

Since 2026-10-26 the persistent 3D dungeon (`scenes/dungeon_world/`) is
explored in first person, while combat uses a framed third-person camera with
cinematic shots during attacks. The VoxelGen bible was also written for a
first-person crawler, and decision 2 of the
[alpha plan](2026-12-19-alpha-plan.md) already moves it to third person.

Options:

1. keep first-person exploration and switch to third person for combat;
2. third person everywhere.

## Decision

Third person for dungeon exploration and combat. The first-person
navigation of the dungeon world is replaced by a third-person camera
following the party leader. The hub stays a menu scene for the alpha (no
camera); a walkable 3D hub remains an "after the alpha" idea.

## Consequences

- Alpha Phase 3 gets a task: third-person camera and movement in
  `scenes/dungeon_world/` (camera follow, collision with walls, readable rooms
  from above the shoulder).
- Hero models are always visible: their quality matters from the first minute,
  not only in combat close-ups. This raises the priority of the VoxelGen
  character work (Phase 2).
- Dungeon kit pieces must read well from a raised third-person camera: wall
  height, ceilings that can be hidden or cut away.
- [dungeon-world-system.md](../dungeon-world-system.md) describes the current
  first-person code; it is updated when the camera changes.
