# A second town, and teleporting between towns

- **Decided by**: Thomas, 2026-12-27: "vu le jeu il faudrait qu'on puisse se TP
  d'une ville a l'autre", then "Maintenant, avec une 2e ville" on the decision card
- **Status**: applies. Overrides, for this feature only, "Multi-hub: after the
  alpha" in the [alpha plan](2026-12-19-alpha-plan.md)

## Context

The game had one town, and the alpha plan kept the others for later. The story
written with Thomas goes through many towns.

## Options

1. Write the rule down and build it with the second town, after the alpha.
2. Now: a second simple town made with the existing houses, then teleporting
   between the two.

## Decision

Option 2, with the rules shown to Thomas beside the card:

- a town is chosen on the map of the departure table, and the party is there at once;
- only towns already visited; the first journey is opened by the story;
- it is free, from town to town only, never from a dungeon.

Details chosen by Claude, easy to change: the second town is Tarvil, the island
of the second act; "Wolves at the Edge" opens the road to it, until the story
does; it has a merchant and a doctor, but no weaver and no forge.

## Consequences

- The alpha has two towns. More towns, chapters and shops of their own stay after it.
- A town is a `TownData` and a scene ([Towns](../hub-and-missions.md#towns)).
