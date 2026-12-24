# Big weapons are held with both hands, and metal looks like metal

- **Decided by**: Thomas, 2026-12-24; details by Claude
- **Status**: applies

## Context

A blade and a plate armour were as matt as cloth. Vex seemed to hold two weapons in one
hand: the arm on their back was short and ended next to their own fist. Two-handed weapons
were held with one hand.

## Options

- Shine: standard materials with one texture per property, or the VoxelGen surface shader,
  which knows what each voxel is made of.
- Second hand: a set of clips for two-handed weapons, or a correction over every clip.

## Decision

- Characters, weapons and armour use the VoxelGen shader, with a grain per surface:
  brushed metal, twill, worn leather, fibres, specks. The voxels keep their flat colours;
  the grain is about half their size and fades out from afar.
- The game's places have no sky to mirror, so the shader gives metal a light and a dark
  band that slide over it, and rounds the light on its flat voxel sides.
- For who commands plants, the Plant Arm is a long arm out of the back, clearly apart from
  the hero's own hands, like the arms of Doc Ock (Thomas).
- What can be held (Thomas), with one Plant Arm then two:
  - who commands plants: three one-handed weapons, or a big one and a one-handed one; then
    four one-handed, a big one and two one-handed, or two big ones;
  - the others: two one-handed weapons, or a big one and a one-handed one; then two big ones.
- A weapon that takes two hands is held by both (Thomas), in every move: the arms are
  corrected over the clips, which stay the same for all weapons. A big weapon that the
  vines help to hold stays in one hand.

## Consequences

- A new two-handed weapon needs an `off_grip` socket; a test checks it.
- The shader files and `surfaces.json` are copies of those of VoxelGen: copy them together.
- Scenery keeps its plain look for now.
