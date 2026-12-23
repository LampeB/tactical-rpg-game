# One interface style: dark oak

> Overridden on 2026-12-23 by [the camp](2026-12-23-camp-ui.md): this style
> stays only on the screens not redone yet.

- **Decided by**: Thomas, 2026-12-23
- **Status**: applies to every player screen

## Context

Thomas found the interfaces ugly and mismatched: parchment in the character
screens, navy and purple boards, pixel frames in the Esc menu. Two directions
were shown on the real inventory and mission board, with the same layout.

## Options

1. **Parchment panels in a dark wood frame**: close to the existing character screens.
2. **Dark oak everywhere**: same layout, all dark, and the hard-to-read icons made lighter.

## Decision

Option 2, dark oak everywhere.

The mockups also came with two layout changes, announced to Thomas with the
start of the work:

- the mission briefing is part of the mission board (no separate screen);
- the Stats tab is part of the inventory (a short summary, and a full page).

## Consequences

- One theme and one set of colours for all screens: [ui-style.md](../ui-style.md).
- `mission_briefing.tscn` is deleted; the board starts the mission.
- Screens are redone in steps: Esc menu and mission board, then shop, forge
  and loot, then the other menus, then the combat and dungeon HUD.
- The frames are drawn by a script of the repo and the fonts are under the
  OFL, so the style adds no art whose rights are unclear.
