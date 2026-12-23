# The 3D hub is an outdoor village

- **Date**: 2026-12-22
- **Decided by**: Thomas ("Un village en extérieur" on the decision card "Le
  hub 3D de l'alpha, on le fait à quoi ressembler ?")
- **Status**: accepted

## Context

The alpha needs a walkable third-person hub
([decision](2026-12-21-3d-hub-in-alpha.md)). The dungeon's movement and
follow camera were ready; the hub's look was not decided.

## Options considered

1. An outdoor village: a square with stalls, a forge, boards and houses.
2. An indoor guild hall built from the dungeon kit (no new art).
3. A camp at the dungeon's entrance.

## Decision

Option 1. The village art is made in VoxelGen (`library/village.py`, 15
assets at first; the house kit, carts, crates and keepers came on
2026-12-23), so the "only VoxelGen art" rule
([decision](2026-12-20-voxelgen-only.md)) holds.

## Consequences

- `scenes/hub/hub.tscn` is a Node3D village; each service is a station used
  with E. The menu hub is gone; the quest log is the Quests tab of the Esc menu.
- New assets in `assets/voxelgen/village/`. The houses, the tree and the well
  use the VoxelGen LOD1 mesh to keep the triangle count down (until
  2026-12-23: houses are now assembled from kit pieces, see below).
- The mission board is reachable in game again.

## Update 2026-12-23: market square, walk-in houses

Thomas asked for houses assembled from kit pieces like the dungeon walls, so
they can be entered ("Maintenant, pour l'alpha" on the card "Les maisons en kit
où l'on peut entrer, on les fait quand ?"), and for the hub to read as a town:
a market square with buildings all round forming streets, the streets blocked
by carts or crates, only the party walking on it and a keeper at each service
stall. The one-block `house_small` / `house_large` and the fences are gone;
houses come from the VoxelGen house kit (`hk_*`), assembled by
`scenes/hub/house_builder.gd`. The 16 ring houses opening on the square can
be entered; the corner and street houses are closed facades.
