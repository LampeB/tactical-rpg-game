# The sounds stay, at even volumes and on time

- **Decided by**: Thomas, 2026-12-24; levels proposed by Claude
- **Status**: applies, except to the basic attacks, made of new files since
  [2026-12-31](2026-12-31-layered-fight-sounds.md)

## Context

Thomas found the sounds bad. After comparing with free packs, he chose to keep the current
files and to work on their volume. Measured, the loudest sound was 28 dB above the
quietest, and nine sounds began with 0.1 to 1.8 seconds of near silence: a fire spell was heard
almost a second after its cast.

## Options

- Replace the files with a free pack.
- Edit the files.
- Keep the files and correct them when they play.

## Decision

- The files do not change. `audio_manager.gd` holds the volume of each sound
  (`SFX_LEVEL_DB`) and where the late ones start (`SFX_START`).
- Each kind has its loudness (highest momentary loudness, EBU R128):

| Kind | Target (LUFS) |
| --- | --- |
| Heavy slash, bash, critical hit, explosion | -12 |
| Other combat sounds | -14 |
| Chest, encounter, zone, quest | -15 |
| Gold, level up | -16 |
| Error, talking to someone | -19 |
| Menus and moving items | -21 |
| Button click | -24 |

- A mono file is measured as Godot plays it, at full level on both sides.
- A sound is only raised as far as its peak allows (1 dB of margin). This keeps five below
  their target: stab (-17), dodge (-16), projectile impact (-21.5), button click (-25) and,
  barely, chest (-15.3).
- Since [2026-12-25](2026-12-25-varied-clicks-and-hits.md) each play is up to 4 dB under
  its level.
- A volume set in the sound editor (`scenes/debug/sound_editor.tscn`) replaces the level.

## Consequences

- The levels come from measures, not from listening: Thomas adjusts them by ear. The sound
  editor saves on his machine only, so the values he keeps are copied into `SFX_LEVEL_DB`.
- The battle music plays at about -14 LUFS with the default settings: strong hits are above
  it, the other combat sounds level with it, when they play at their full level.
- The loudest sounds are quieter than before, the faintest louder.
- A new sound needs a line in `SFX_LEVEL_DB`; a test checks it.
