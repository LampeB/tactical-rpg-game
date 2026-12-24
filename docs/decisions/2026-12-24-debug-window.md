# A debug window on F1, to get gold and items

- **Date**: 2026-12-24
- **Decided by**: Thomas ("il faudrait un menu de debug pour donner de l'argent ou
  des objets spécifique"; chose the F1 window over a page of the Esc menu); details
  by Claude
- **Status**: applies. An exception to the alpha scope freeze: it is a tool to test
  the game, not a part of it.

## Context

Trying a spell, an item or a purchase needed a game that had already found it.

## Options considered

- A page of the Esc menu: nothing new to open, but one more step each time.
- A window of its own on F1: faster to open, one more screen to maintain (chosen).

## Decision

F1 opens a window that adds gold (100, 1,000, 10,000, or back to zero) and gives any
item, to the stash or straight to the backpack of a hero, so that it also serves
where the stash cannot be reached. It only opens when Developer tools is on in the
settings.

## Consequences

- It stays shut during a fight, which reads the backpacks when it starts.
- What it gives is saved with the game like anything else.
- Developer tools can still be turned on by any player: see the known gaps in
  [PROJECT_STATUS.md](../../PROJECT_STATUS.md).
