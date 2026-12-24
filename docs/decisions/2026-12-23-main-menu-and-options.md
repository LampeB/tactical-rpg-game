# The main menu is the camp, and the UI scale setting goes

- **Decided by**: Thomas (camp direction, plan of screens), 2026-12-23; details by Claude
- **Status**: applies

## Context

The main menu showed a painted landscape that looks like nothing in the game. Saving
and settings were two screens of their own, each reached by leaving the menu. The UI
scale setting (75 to 150 %) enlarged every screen without giving it more room: at
150 % the camp pages lose a third of their content.

## Options

1. Restyle the three screens and keep their places.
2. One options page for saves and settings, in the game menu and in the main menu,
   which itself is the camp.

## Decision

Option 2.

- The main menu shows the three starting heroes around the fire. The painted
  picture, not made with VoxelGen, is deleted; the title is written over the camp.
- The UI scale setting is deleted. Every screen is laid out for 1920 × 1080 (2160 × 1215 since
  [2026-12-24](2026-12-24-home-rarity-and-size.md)) and
  follows the size of the window. The font size setting (80 to 140 %) stays.
- Only keys that do something are listed. Esc cannot be changed: every screen uses it.
- The sound previews move from the settings to the developer tools.

## Consequences

- A UI scale stored earlier is ignored.
- A wider choice of sizes would need pages that lay themselves out again.
