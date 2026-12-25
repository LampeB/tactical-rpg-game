# The rune that opens the next bag comes from the boss of a mission

- **Date**: 2026-12-25
- **Decided by**: Thomas ("l'objet générique c'est un truc qui pourra etre donné par un
  boss ou une mission, là le marchand le donne mais c'était pour des aide de debug. mais
  on peut le passer dans l'écran de debug"); which missions and how, by Claude, easy to
  change
- **Status**: applies. Answers the open question of
  [2026-12-21-no-xp-progression-by-gold.md](2026-12-21-no-xp-progression-by-gold.md)
  about the item that unlocks a backpack tier.

## Context

A backpack tier needs gold and Spatial Runes. The Weaver gave runes for free, as many as
asked: a help to test, left in the game. The travelling merchant of the dungeons sold an
uncommon one, which the Weaver does not count.

## Options considered

- One item per tier, each from its own boss: more to draw and to explain.
- The generic rune as a random drop of the bosses: can be farmed, or never come.
- The generic rune, given once by each mission with its gold (chosen).

## Decision

The generic Spatial Rune stays. Every mission gives one the first time its boss is beaten,
with its gold, when the party leaves the dungeon; the departure table shows it beforehand.
The Weaver only tells where to find them, no merchant sells any, and the debug window (F1)
gives one with a button.

## Consequences

- The second bag of a hero costs one rune: the three missions of today open it for the
  three heroes, or go further with one of them (the third bag costs two).
- Bags past that need more runes than the alpha has missions: more sources, or lower
  costs, are a matter of balance for the missions to come.
- A rune is not lost by accident: it goes to the stash of the village even when that is
  full, and two runes no longer merge into a rarer one that the Weaver does not count. It
  can still be sold (250 gold) by choice.
- In a save where missions were already done, they give no rune: old saves do not matter
  ([decision](2026-12-24-no-old-saves.md)).
