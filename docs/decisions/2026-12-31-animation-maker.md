# A maker of animations of our own, from a few points and physics

- **Decided by**: Thomas, 2026-12-31
- **Status**: in trial; the first clip, a bow shot, is not in the battles yet

## Context

The free library has no bow and no creature, and a villager's gestures are not in it either.
Thomas found a video of a tool that poses a body from a few points and lets physics do the rest,
and asked to take up the general idea in our own tool.

## Options

- Buy or install such a tool.
- Keep writing the angles of each limb by hand.
- Take up the idea in the project.

## Decision

- `tools/anim_maker/` makes our pose clips from a sketch: the hands, the feet and the eyes at a
  few moments. It bends the limbs, keeps the feet on the ground and the body in balance, and
  gives weight to the moves ([animation_format.md](../animation_format.md#animation-maker)).
- The maker knows how thick the body is: what would go through it is pushed out, and the tests
  refuse the bow shot if something still does beyond a small tolerance, on the body it is made
  for. Thomas asked for it after the first bow shot, whose string and hand crossed the head.
- It makes the clips of the beasts too (2027-01-01): Thomas found that their animations did not do,
  the bat beat no wing and the spider moved no leg. Their models are cut at the joints for it.
- First trial on the bow shot. Thomas sees it on video before it goes further.

## Consequences

- No paid tool, and no new clip format: the game plays these clips like the others.
- It is a tool of ours, not a system of the game: the scope of the alpha does not change.
- The library stays for what it has.
- The bows are models with parts of their own, so that the string can be drawn.
