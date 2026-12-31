# Clicks and hits change at each play

- **Decided by**: Thomas, 2026-12-25; amounts proposed by Claude
- **Status**: applies; follows [steps and ambiences](2026-12-24-steps-and-ambience.md) and
  [sound levels](2026-12-24-sound-levels.md)

## Context

Moving an item or striking always played the very same sound. Thomas asked for some
variation and life: a rise, a fall and a small delay of random lengths, 0.1 to 0.5 s.

## Options

- Apply the rise and the delay to every sound. A click lasts a hundredth of a second and a hit
  is strongest at its start: a rise would erase them, and a delay would feel like a slow mouse.
- Change pitch, volume and end, with several versions of the frequent sounds, and keep
  the rise for long sounds. Thomas said yes to this one.

## Decision

- **Every sound**: another pitch (4% up or down) and volume (down to 4 dB lower) at each play. The
  end falls over a random part of the sound, up to 0.5 s, except under 0.2 s.
- **Frequent sounds** (button click; item taken, placed, turned; slashes, stab, bash, critical hit,
  dodge, knock-out, projectile): four versions each, never the same twice in a row, and
  10% of pitch. The versions themselves are 6 to 15% higher or lower than the first.
- **Long spells** (fire, ice, lightning, dark): a rise of 0.1 to 0.3 s.
- **No delay** at the start of any sound.

## Consequences

- The first version is the file Thomas chose to keep. The three others are made from it: another
  tone, another pitch, and a CC0 sound by Kenney mixed in, at about the same loudness
  (`assets/audio/sfx/CREDITS.md`).
- The volume only goes down, because `SFX_LEVEL_DB` leaves 1 dB before a sound saturates.
- Changing the file of a frequent sound means making its versions again
  (`<sound>_2.ogg` to `<sound>_4.ogg`); `SFX_VARIED` in `audio_manager.gd` lists them.
- The rise and fall follow the game's time: a freeze on a hit delays them, so that sound may
  end as recorded. Real time would silence a sound played after a slow frame.
- The sound editor plays the sounds as in the game, so they vary there too: listen to a few
  plays before moving a volume.
- The projectile impact is played since [2026-12-31](2026-12-31-layered-fight-sounds.md).
- A first try, with half these amounts and versions close to the original, was too light for Thomas
  (2026-12-25).
- The new amounts have not been judged by ear in the game: Thomas adjusts them.
