# Steps, ambiences and quiet music while exploring

- **Decided by**: Thomas, 2026-12-24; levels and times proposed by Claude
- **Status**: applies; more floors and distant sounds since
  [2026-12-31](2026-12-31-layered-fight-sounds.md)

## Context

Exploring had no sound but music: no steps, no ambience, and the music at full level
"takes your head" very quickly. The music heard was the main menu's: nothing replaced it in
the village or in a dungeon. The ambience files were there, but nothing played them.

Thomas also asked for sounds that vary: a small delay, a rise and a fall of random
lengths (0.1 to 0.5 s), so that a repeated sound is never the same.

## Options for the music

- In the village only, very low.
- Very low everywhere.
- None while exploring.

## Decision

- **Music**: very low in the village and in the dungeons (15 dB under its file), with one to two
  minutes without music after each time it ends. After a fight or the shop it goes on from
  where it was, or stays silent until its pause is over. A fight lost or fled brings it back too. The shop's is 6 dB lower, so that coming in is not
  a shock. Fights and the main menu keep theirs.
- **Steps**: each hero is heard when a foot lands, the leader more than the others. The
  floor chooses the sounds: stone (square, dungeon), dirt (streets), wood (houses). Each step
  changes sound, pitch, volume, delay, rise and fall. A dungeon echoes.
- **Ambiences**: the village and the dungeon play theirs. The recording starts again under its
  own end with a fade of 2 to 5 s. Distant sounds come at random, 5 to 16 s apart, with a rise
  and a fall of 0.1 to 0.5 s: hammer and wood in the village, creaks and stones in a dungeon.
- The rise and delay of a step are shorter than Thomas's 0.1 to 0.5 s (5 to 50 ms, up to 30 ms
  of delay for the leader and 120 ms for the others): a step lasts a quarter of a second, and
  the longer times would erase it or detach it from the foot.
- Menu and combat sounds were left as they were; they vary since
  [2026-12-25](2026-12-25-varied-clicks-and-hits.md).

## Consequences

- The levels come from measures, not from listening: Thomas adjusts them by ear.
  `audio_manager.gd` holds them (`MUSIC_LEVEL_DB`, `AMBIENT_LEVEL_DB`), with the music of each
  place (`PLACE_MUSIC`, `""` for none); `footsteps.gd` and `ambience.gd` hold the times.
- The steps and distant sounds are CC0 files by Kenney
  (`assets/audio/sfx/steps/CREDITS.md`). The sounds already there do not change.
- The SFX volume also sets the steps, the Ambient volume the ambiences and distant sounds.
