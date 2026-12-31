# Blows in layers, voices, and things heard where they stand

- **Decided by**: Thomas, 2026-12-31 (free libraries, layers, steps that follow the surface);
  sounds, levels and places proposed by Claude
- **Status**: applies

## Context

Thomas asked for the sounds of the game to be worked on: free sound libraries, and sounds laid
over each other where needed, "the whoosh of the sword, metal against metal, the oomf of the enemy
that takes the blow", with steps that follow the surface and ambiences.

Until then a basic attack of a hero played one sound, the same for every weapon and every target.
Those of the enemies were silent. The fountain, the tree, the tavern, the fires and the sea were
silent too, and a rug sounded like stone.

## Options

- Keep the files of [2026-12-24](2026-12-24-sound-levels.md) and vary them more.
- One new recording for each pair of weapon and target.
- Layers, played together by the game.

## Decision

- **Only CC0 files** (public domain): the game may be sold. The sources and authors are in
  [CREDITS.md](../../assets/audio/sfx/blows/CREDITS.md).
- **A blow has up to four layers**, each drawn among several recordings, with its own pitch, volume and end:
  1. the weapon in the air, loudest 0.05 s before the blow: blade, dagger, heavy weapon, staff, or
     a beast that throws itself;
  2. the blow: cut, crush or bite;
  3. what it lands on: flesh, metal, bone, wood, slime or spirit. Metal for whoever defends, and for
     a hero in chain or plate;
  4. the voice of the one hit, 0.05 to 0.11 s later, or its last cry. Each hero and each of the 13
     enemies has its own.
- A critical hit keeps its sound over the layers, and a dodge its own. A **skill** keeps its sound too; a
  physical one adds layers 1 to 3, and every one that hurts adds the voices. One without
  physical scaling, like Warcry or Explosion, swings no weapon.
- A **counter-attack** is heard 0.4 s after the blow it answers, with the same layers, then the cry of
  the attacker if it falls.
- The dark mage, the forest elemental and the wraith strike from afar: their basic attack keeps the
  sounds of a projectile, with the voice of the one hit.
- An enemy that defends is heard, and so are the steps of a fighter that runs to its target (not
  those of the bat, the slime, the spider and the wraith).
- **Steps**: a rug muffles them. The quay of Tarvil is paved: it sounds like stone.
- **Heard where they stand**, louder as one comes close: the fountain, the leaves of the great tree,
  the tavern's terrace, the campfires, the forge, and the sea along the quay of Tarvil. Those of a hidden dungeon room are silent.
- **Distant sounds** are added to those of the place: gulls and moored boats in Tarvil; pages and books in the
  study rooms, metal in the armouries, breath, bones and drops in the crypts.
- Everything together stops at -0.5 dB instead of saturating.

## Consequences

- Nobody has judged these sounds by ear yet: they were chosen by their names and measures.
  Thomas says which ones to change.
- `fighter_sounds.gd` says who has what: a new enemy needs a line there and its four voice files
  (a test says so). `blow_sounds.gd` holds the levels of the layers, `sound_spot.gd` those of the
  things heard where they stand.
- Every file of a kind has the same loudness: -18 LUFS for the layers of a blow, -20 for the things
  that stand, -24 for the distant sounds, -27 for the rug.
- The SFX volume sets the blows and voices, the Ambient volume the places.
- Damage, timing and camera of the fights do not change.
- A counter-attack is heard but not seen: no movement, no number on screen.
