# Only VoxelGen art in the game

- **Date**: 2026-12-20
- **Decided by**: Thomas ("et si on dégagait tout ce qui est pas du
  voxelGen ?", then "Oui, tout retirer d'un coup" on the follow-up card, and
  "oui go" to the file list)
- **Status**: accepted. Applies
  [2026-12-19-alpha-plan.md](2026-12-19-alpha-plan.md) decision 1 (VoxelGen
  is the single model pipeline) at once instead of asset by asset.

Since 2026-12-24 the heroes have dressed models and VoxelGen weapons, see
[a hero looks the same everywhere](2026-12-24-heroes-look-the-same.md).

## Context

After Kael moved to VoxelGen, the rest of the game still mixed old art: the
legacy `.vox` heroes, enemies and NPCs, the vendor 3D packs (local only), the
open-world prefabs and the forest clearing battle background with its
terrain textures (about 380 MB in Git).

## Options considered

1. Remove everything that is not VoxelGen at once; enemies with no VoxelGen
   model become a grey silhouette until they are generated.
2. Same, and cut the alpha enemy list to the ones generated.
3. Replace asset by asset, keeping the old art meanwhile.

## Decision

Option 1. Every 3D model and background in the game comes from VoxelGen.
UI, 2D sprites (icons, portraits) and audio are not concerned.

## Consequences

- Lyra and Vex use `body_female` and `body_male`; the wolf uses `wolf.glb`.
- The 12 other enemies show a grey VoxelGen body scaled to their height
  (times their `model_scale`) until VoxelGen generates them.
- The battle background is the VoxelGen hall (`VoxelGenHall`).
- Melee weapons (sword, mace, dagger, axe) show `PlaceholderSword` until
  VoxelGen makes weapons; bows and staves show nothing yet.
- Removed: `assets/models/`, `assets/terrain_textures/`, `assets/voxels/`,
  `scenes/world/`, `scenes/maps/`, `scripts/terrain/`, `AssetPaths`,
  `AnimatedCharacter`, the `.vox` importer and generators.
- The dungeon decor (code-built boxes and cylinders) moves to VoxelGen kit
  pieces in a follow-up PR (done the same day for floors, walls, pillars,
  torches, chests and barrels).
