# UI style: the camp

The menus take place at the party's camp at night
([decision](decisions/2026-12-23-camp-ui.md)). Screens are redone one by one;
the others still use the [dark oak windows](#dark-oak-windows-older-screens).
A new screen reuses the pieces below and adds no colour, font or frame of its own.

## The camp

- **One place**: `CampStage` (`scenes/ui/camp/camp_stage.gd`) draws the camp, the
  squad around the fire and the camera: `go(shot, time)` moves to `WIDE`, `FAR`
  or a hero, `strike(id)` makes a hero move, `flare()` makes the fire jump.
- **No window**: text and grids lie on the night. A side shade makes them readable.
- **Selected** is a brush stroke of orange cubes (`CubeBrush`; `BrushButton` for
  a filter or a small choice), in the hero's colour for what is theirs (name,
  spells). Nothing else is orange, except weapons.
- **Every action answers**: a chosen entry, a landed item or a new hero sends
  sparks (`EmberSparks`) and moves the fire. Nothing lasts more than 0.8 s or
  stops the player's input. The banner of a new spell stays 2 s to be read.
- **Fonts** (`CampKit`): Almendra for names and titles, Newsreader for reading and
  for every number (Almendra's digits look Roman), Texturina for small choices.
- **Items** are drawn by `ItemArt` everywhere: a cut-corner tile coloured by kind
  (weapon orange, armour blue-grey, jewel gold, gem violet, consumable red), an
  outline for the rarity, the picture. An item without a picture shows its name.
  New pictures are transparent PNGs; `python tools/cut_item_tiles.py` cuts the
  old brown tile out.
- **A recipe** is a row of `RecipeTile`: lit when the item or gem is in place,
  hollow when it is missing, "?" when it is still to find.
- **Stand-ins**: the heroes at the camp wear simple clothes made of blocks
  (`camp_outfit.gd`) until their VoxelGen models have some.

## Dark oak windows (older screens)

Dark oak windows, brass for what is selected, cream text.

**Key files:**

- `scripts/utils/design_tokens.gd` — `DesignTokens`: every colour and the spacing scale
- `tools/ui_theme/build_ui_theme.tscn` — draws the frames and builds the theme from the tokens
- `assets/ui/oak/*.png`, `assets/ui/default_theme.tres` — what it produces; never edit them by hand
- `assets/ui/fonts/` — Newsreader (titles) and Inter Tight (everything else), both OFL, licences beside them
- `scenes/ui/components/screen_frame.tscn` — the window of a full screen
- `scenes/ui/components/ui_kit.gd` — `UiKit`: labels, sections, gauges, portraits for screens written in code
- `scenes/ui/components/model_view.gd` — a 3D model inside a panel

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
- **Smallest text**: 14 px at the 1920 × 1080 base. Sizes go through
  `UIThemes.set_font_size` so that the font size setting applies.
- **Key hints** at the bottom of a window name only keys that work there.

### Theme variations

Set `theme_type_variation` on the node:

| On | Variation | Use |
| --- | --- | --- |
| Label | `TitleLabel`, `BoldLabel`, `DimLabel` | titles, values, secondary text |
| PanelContainer | (none) | the normal panel |
| PanelContainer | `WindowPanel`, `BodyPanel` | the two layers of `ScreenFrame` |
| PanelContainer | `SelectedPanel`, `LockedPanel`, `InsetPanel`, `PopupBox`, `KeyPanel` | selected card, locked card, picture or well, dialog, keyboard key |
| Button | (none) | a normal action; pressed (toggle) is brass |
| Button | `PrimaryButton` | the main action |
| Button | `CardButton` | a whole card that is clicked (hero, mission) |

### ScreenFrame

```gdscript
var frame: Control = preload("res://scenes/ui/components/screen_frame.tscn").instantiate()
frame.title = "Mission Board"
add_child(frame)
frame.set_hints([["Esc", "Back to the village"]])
frame.body.add_child(content)       # frame.header takes tabs, next to the title
```

It shows the gold and, behind the window, a blurred picture of the 3D scene the
screen was opened from (`SceneManager.world_backdrop`). With `overlay = true`
the live scene shows through instead.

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
| Esc menu, inventory, spells | camp |
| Stats, quests, options | inside the camp, old content |
| Mission board | dark oak, new layout |
| Shop, forge, loot | theme and colours; layout to redo |
| Settings, saves, guild board, travel map, dialogue, squad, passives, main menu | theme and colours; layout to redo |
| Combat and dungeon HUD | theme only; to redo |

## Changelog

- **2026-12-23** — Spells page, recipe tiles, new spell banner.
- **2026-12-23** — The camp: Esc menu and inventory.
- **2026-12-23** — Page created with the dark oak style.
