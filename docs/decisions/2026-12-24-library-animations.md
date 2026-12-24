# Animations from a free library, converted to our models

- **Decided by**: Thomas, 2026-12-24
- **Status**: applies

## Context

Thomas asked to review the animations as a whole: most actions were a few arm movements
written by hand. He found the clips of the free library shown on our models "incredible"
and asked for them in the game.

## Options

- Keep animating by hand.
- Mixamo: free, but its files may not be shared in a public repository.
- Universal Animation Library 1 and 2 (Quaternius), CC0.

## Decision

- The fighters use the Universal Animation Library. A tool converts its clips to the
  pose clips of the game ([animation_format.md](../animation_format.md)); the models
  stay made of rigid parts.
- Blows, run, spell, Defend, blow taken, fall, getting up and three of the four ready poses.

## Consequences

- An action in the library is one line in the table of the tool.
- The bow and the creatures keep hand-made animations: the library has none.
- The idle and the walk do not change.
