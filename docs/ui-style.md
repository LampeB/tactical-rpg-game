# UI style: the camp

The menus take place at the party's camp at night
([decision](decisions/2026-12-23-camp-ui.md)). The squad screen
and the editors still use the [dark oak windows](#dark-oak-windows-older-screens).
A new screen reuses the pieces below and adds no colour, font or frame of its own.

## The camp

- **One place**: `CampStage` (`scenes/ui/camp/camp_stage.gd`) draws the camp, the
  squad around the fire and the camera: `go(shot, time)` moves to `WIDE`, `FAR`,
  `BETWEEN` or `BETWEEN_WIDE` (the squad in the gap of two panels) or a hero, `strike(id)` makes a hero move, `flare()` makes the fire jump.
- **Like a model on a table**: the camp is seen through an 85 mm lens with blur, from 25°
  above; the stalls and the forge from the front
  ([decision](decisions/2026-12-31-long-lens-at-the-camp.md)). A shot of `CampStage` says
  what the picture shows (place, point looked at, field of view); the stage steps back and
  up from it by itself. What stands far in front of the point looked at is not drawn (`_CLEAR_SHARE`).
- **Panels** (`CampPanel`): every list, sheet and stash of a menu lies on a sheet of night coming from
  one side of the screen. Its inner edge follows the curve and breaks up into cubes,
  some of them glowing, that drift slowly towards the scene.
  The panels never cover the whole scene: the camp, the hero or the map stays in full
  light beside them. What belongs to the hero (backpack, slots, name, tabs) has none.
  The panels slide from one page to the next (`slide_to(width)`). A panel and what lies
  on it are placed from the same side: the screen can be wider than 16:9. The fight menu and the dungeon rooms still use a side shade.
- **Selected** is a brush stroke of cubes (`CubeBrush`; `BrushButton` for
  a filter or a small choice) in the colour of the act, or in the hero's colour for what
  is theirs (name, spells). Orange is left to the fire, to Kael, and in a fight to
  low health, critical hits, the trail of a gauge and the words at its end.
- **Colour of the act** ([decision](decisions/2026-12-31-a-colour-per-act.md)): green,
  turquoise, violet, then golden ivory. `DesignTokens.act_brush` is the stroke, `act_soft`
  the keys and selected names, `act_pale` the secondary text. Read them when the screen is
  built, never in a `const`. Words on a stroke take `DesignTokens.on_brush(color)`: they
  are dark on a bright stroke, so the stroke must be longer than the words.
- **Every action answers**: a chosen entry, a landed item or a new hero sends
  sparks (`EmberSparks`) and moves the fire. Nothing lasts more than 0.8 s or
  stops the player's input, except the greeting of a merchant, a smith or a chest
  (0.6 s on the way in). The banner of a new spell stays 2 s to be read.
- **Curve**: lists and sheets never line up on a straight edge. They follow one
  soft curve, deepest at the middle of the screen, that depends on the height only
  and does not move with the choice (`CampKit.curve_of`,
  [decision](decisions/2026-12-30-texts-on-a-curve.md)). A `BrushRow` and a sheet in
  a `CurveBox` follow it by themselves; a new kind of line extends `CurveLine`, which
  also keeps the mouse on what is drawn. A sheet leaves `CampKit.CURVE` free on its
  right. Dense grids (backpack, stash, forge) stay
  straight, and the fight menu keeps its own lean beside the hero. Page titles, main
  actions, room texts and spoken words keep their place.
- **Axis**: in a list with values, names end on an axis and values begin right after
  it. The stroke is as long as the words. Answers without a note begin on the left.
- **Sizes tell what matters**: the number of a sheet (total, reward) is much larger
  than its title; captions are small and dim.
- **Text sizes** at the 2160 px base ([decision](decisions/2026-12-31-smaller-menu-texts.md)):
  page title 50, title of a sheet 42 to 48, names of a list 30, heading in a list 26,
  reading 22, captions and keys 18 to 20. A player who wants more has the font size of
  the options: check a new screen at 140 % too.
- **Fonts** (`CampKit`): Almendra for names and titles, Newsreader for reading and
  for every number (Almendra's digits look Roman), Texturina for small choices.
- **The main action** of a screen is one `BrushAction`: `offer(word, enabled)`.
- **A screen with its own 3D scene** (the relief map of the departure table)
  follows the same rules: night, panels, brush strokes, `CampKit.hints_line`
  at the bottom, `CampKit.gold_label` at the right.
- **Items** are drawn by `ItemArt` everywhere: a cut-corner tile in the colour of
  its **rarity** (thick outline, and a glow from the bottom; a common item stays
  plain grey), the picture. An item without a picture shows its name.
  New pictures are transparent PNGs; `python tools/cut_item_tiles.py` cuts the
  old brown tile out.
- **A recipe** is a row of `RecipeTile`: lit when the item or gem is in place,
  hollow when it is missing, "?" when it is still to find.
- **A choice of answers** (room, dialogue, defeat) is a `BrushList`: mouse, or arrows and
  Enter. Esc gives the answer that leaves, when there is one.
- **An equipment slot** is a `RecipeTile` too: lit when taken, hollow when free.
- **The heroes** at the camp are the models of the dungeon and the fights, holding
  what is in their backpack ([characters-and-party.md](characters-and-party.md#items-on-the-model)).

## Dark oak windows (older screens)

Dark oak windows, brass for what is selected, cream text.

**Key files:**

- `scripts/utils/design_tokens.gd` — `DesignTokens`: every colour and the spacing scale
- `tools/ui_theme/build_ui_theme.tscn` — draws the frames and builds the theme from the tokens
- `assets/ui/oak/*.png`, `assets/ui/default_theme.tres` — what it produces; never edit them by hand
- `assets/ui/fonts/` — Newsreader (titles) and Inter Tight (everything else), both OFL, licences beside them
- `scenes/ui/components/ui_kit.gd` — `UiKit`: rows, columns and gauges for screens written in code

### Rules

- **Colours** come from `DesignTokens`. A `.tscn` cannot read constants: prefer
  a theme variation, and copy the token's value only when there is none.
- **Brass** means selected, focused or gold. **Primary** (rust red) is the one
  main action of a screen, never two. Green is a gain or HP, blue is MP or
  magic, orange-red is a loss or a danger.
- **Rarity colours** stay in `Constants`; pass them through
  `DesignTokens.on_dark()` before using them as text or outline.
- **Titles** are in Newsreader (`TitleLabel`), the rest in Inter Tight. Inter
  Tight has no `✕ ✦ █`; use `×`, a picture or a frame.
- **Smallest text**: 14 px at the 2160 × 1215 base (`project.godot`; the screen is scaled to the window). Sizes go through
  `UIThemes.set_font_size` so that the font size setting applies.
- **Key hints** at the bottom of a window name only keys that work there.

### Theme variations

Set `theme_type_variation` on the node:

| On | Variation | Use |
| --- | --- | --- |
| Label | `TitleLabel`, `BoldLabel`, `DimLabel` | titles, values, secondary text |
| PanelContainer | (none) | the normal panel |
| PanelContainer | `WindowPanel`, `BodyPanel` | the two layers of a window |
| PanelContainer | `SelectedPanel`, `LockedPanel`, `InsetPanel`, `PopupBox`, `KeyPanel` | selected card, locked card, picture or well, dialog, keyboard key |
| Button | (none) | a normal action; pressed (toggle) is brass |
| Button | `PrimaryButton` | the main action |
| Button | `CardButton` | a whole card that is clicked (hero, mission) |

## Changing the style

1. Edit `design_tokens.gd` (colours) or `build_ui_theme.gd` (shapes, sizes).
2. Rebuild, in this order:

```bash
godot --headless --path . tools/ui_theme/build_ui_theme.tscn -- --textures
godot --headless --path . --import
godot --headless --path . tools/ui_theme/build_ui_theme.tscn
```

## Where it is applied

| Screens | State (2026-12-23) |
| --- | --- |
| Esc menu, inventory, spells, passives, quests | camp |
| Options (saves, settings), main menu | camp |
| Stats | camp |
| Departure table | camp |
| Merchant, forge, loot | the camp, with their counter or the open chest behind the fire |
| Dialogue | the camp, with the stall of the one who speaks |
| Squad | theme and colours; no way to open it in the alpha |
| Combat, defeat | camp style over the arena; colour of the hero who plays |
| Dungeon map, quest, prompts and room panels; village prompts | camp style over the world |

## Changelog

- **2026-12-31** — The camp through a long lens, from higher.
- **2026-12-31** — A colour per act instead of orange (`DesignTokens.act_brush`, `on_brush`).
- **2026-12-31** — Smaller texts and narrower panels: the scene has more room.
- **2026-12-31** — `CampPanel` under every zone of the menus; their side shades and the night pools go.
- **2026-12-30** — Texts on a curve and an axis; `CurveBox`; large numbers on the sheets.
- **2026-12-24** — The camp heroes are the game's models with their items; the stand-in clothes are gone.
- **2026-12-24** — Base size 2160 × 1215 (everything 11 % smaller); item tiles in the colour of their rarity.
- **2026-12-23** — Dungeon panels, map and prompts, dialogues; `BrushList`.
- **2026-12-23** — Combat HUD; `BrushRow.name_size`.
- **2026-12-23** — All stats page; unused `UiKit` builders deleted.
- **2026-12-23** — Options and main menu; `BrushRow` is the line of every list.
- **2026-12-23** — Passives and quests pages.
- **2026-12-23** — Merchant and forge: `CounterScreen`, `CampToast`, prices on the item tiles.
- **2026-12-23** — Departure table, `BrushAction`, equipment slots; `ScreenFrame`, `ModelView` and `KbdChip` deleted.
- **2026-12-23** — Spells page, recipe tiles, new spell banner.
- **2026-12-23** — The camp: Esc menu and inventory.
- **2026-12-23** — Page created with the dark oak style.
