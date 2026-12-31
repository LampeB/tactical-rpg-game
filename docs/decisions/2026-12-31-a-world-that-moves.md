# Water, leaves, fire, hair and clothes move

- **Decided by**: Thomas, 2026-12-31; how each thing moves by Claude
- **Status**: applies; the square and the fires are in the game, and so are the hair, clothes and faces of the heroes and of the keepers

## Context

Thomas wants the game to feel alive, not like walking through a scale model. He asked for
hair, beards, faces and cloth that move, and for fire, torches and water that are animated.
He judged video trials made outside the game, then chose to put all of it in the game,
starting with the square. It is an addition to the alpha, whose scope was frozen.

## Decision

- **First**: the fountain (jets, splashes, rings, the square mirrored in the water), the wind in
  the great tree with its spots of sun on the ground, and the flames of the torches,
  chandeliers, candles, lamps and campfires.
- **Then**: hair, beards, faces, a cape and a skirt. They must not go into the body: Thomas
  saw hair pass through a head in the first trial.
- Everything keeps the voxel look: cubes on a grid, a dozen drawings a second for the fire
  and the surface of the water, never a smooth or transparent effect.
- **Sun**: in the towns it comes from behind the great tree, as in the trial, so that the shade
  and the light through the leaves fall on the square.

## Consequences

- Beards are part of the head: they follow it and do not swing (choice of the implementation,
  short beards; still open to Thomas). Enemies stay as they were.
- Heroes and keepers are drawn at full detail (128 voxels a metre): their files are heavier,
  4 to 15 MB each.
- The square and the fires move in shaders. A script only makes the light of a fire flicker.
- The scope of the alpha grows by this work and nothing else.
