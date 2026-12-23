# Scene Management & UI

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

Scene transitions use a stack-based `SceneManager` with fade effects. UI
follows consistent patterns with centralized theming.

**Key files:**

- `scripts/autoload/scene_manager.gd` — scene transitions
- `scripts/utils/ui_themes.gd` — theme override helpers
- `scripts/autoload/ui_colors.gd` — color palette
- `scripts/utils/constants.gd` — UI constants (colors, font sizes)
- `scripts/autoload/live_tweaks.gd` — runtime-tweakable game variables
- `scenes/debug/tweaks_editor.gd` — dev UI for editing LiveTweaks values

## SceneManager

### API

| Method | Description |
| --- | --- |
| `push_scene(path, data)` | Push onto the stack, remembers the current scene for back |
| `replace_scene(path, data)` | Replace the current scene without adding to the stack (no back) |
| `pop_scene(data)` | Return to the previous scene in the stack |
| `clear_stack()` | Wipe navigation history (frees all stashed scene nodes) |
| `can_go_back()` | Whether the stack has entries |

### push_scene (scene stashing)

`push_scene` **stashes** the current scene in memory instead of freeing it:

1. Fade out
2. Remove the current scene from the tree (kept alive in `_scene_stack`)
3. `change_scene_to_file(path)` for the new scene
4. Await 2 process frames, call `receive_data(data)`
5. Fade in

On `pop_scene`, the stashed scene is **restored instantly** (no `_ready()`, no rebuild):

1. Fade out
2. Free the current scene
3. Re-add the stashed scene to the tree
4. Call `receive_data(data)` (always, even if empty — allows a HUD refresh).
   Scenes that need to refresh on restore implement `receive_data()`; e.g.
   `guild_board.gd` calls `_refresh_quest_list()` after returning from a dungeon.
5. Fade in

Stashing keeps the mission board alive while its mission dungeon is on top;
its `receive_data()` refreshes the `[Done]` marks when the dungeon pops.

Returning to the dungeon from the Esc menu's Settings or Save screens passes
an empty `receive_data`; `dungeon_world` keeps its run (GUT
`test_empty_receive_data_keeps_the_dungeon`). The bug noted on 2026-12-19
was in the legacy `scripts/systems/dungeon/dungeon_scene.gd`, which no scene
reaches any more.

### replace_scene (full change)

Frees the current scene via `change_scene_to_file`:

1. Fade out
2. `change_scene_to_file(path)` — old scene freed
3. Await 2 process frames, call `receive_data(data)`
4. Fade in

Used for hub → main menu (Save & Quit), main menu → hub (Continue / Load),
dialogue → shop, and any case where back-navigation would be wrong.

**Why 2 frames?** The first frame handles the scene swap + root `_ready()`.
The second ensures all child nodes have completed `_ready()` before
`receive_data()` delivers the initial state.

## Navigation patterns

### push vs replace

- **push**: screens the player should be able to go back from (inventory, stats, dialogue)
- **replace**: seamless transitions where back-navigation would be wrong (dialogue → shop, avoids a double fade)

### ESC navigation

ESC leaves the current screen (except during battles):

- Inventory / Stats / Passive Tree → close (pop)
- Dialogue → skip/close
- Mission Board → back to the hub
- Hub → opens the game menu overlay (ESC toggles it)

### Unified 3-column layout

All inventory/stash screens (character stats, loot, shop, crafting) share one layout:

```text
LEFT (content)      | CENTER (player 1.2) | RIGHT (0.8-1.0)
Screen-specific     | Character tabs      | ItemTooltip (embedded)
content area        | Player grid         | ─────────
                    | [DiscardZone]       | StashPanel
```

- **ItemTooltip** with `embedded = true` stays in the layout (no floating
  CanvasLayer) and shows "Hover an item to see details" when idle
- **DiscardZone** (loot, shop): PanelContainer drop target, highlights red on drag hover, asks for confirmation
- Wireframe reference: [ui_layouts.md](ui_layouts.md)

## UIThemes (static utility)

`scripts/utils/ui_themes.gd` — `class_name UIThemes`:

```gdscript
UIThemes.style_label(label, font_size, color)
UIThemes.style_button(button, font_size, color)
UIThemes.set_font_size(ctrl, base_size)    # sets meta + scaled override
UIThemes.scaled_font_size(base_size)       # returns int(base * font_scale)
UIThemes.rescale_all(root)                 # walks the tree, re-applies scale
UIThemes.set_margins(container, l, r, t, b)
UIThemes.set_uniform_margins(container, margin)
UIThemes.set_separation(container, separation)
```

Always use `DesignTokens` ([ui-style.md](ui-style.md)) and `Constants.FONT_SIZE_*` instead of hardcoded values.

### Font scale system

`DisplayManager.font_scale` (80/100/120/140%) controls global font scaling:

1. `_apply_font_scale()` sets `UIThemes.font_scale`, updates
   `ThemeDB.fallback_font_size` and the project theme's `default_font_size` —
   this scales all controls without explicit overrides
2. `rescale_all()` re-applies scaling on controls with explicit `theme_override_font_sizes`
3. The `_on_node_added` hook auto-scales `.tscn` controls with font size overrides as they enter the tree (zero cost at 100%)
4. `UIThemes.set_font_size(ctrl, base)` stores `_base_font_size` metadata so controls rescale live without double-scaling

Rules for new code:

- Dynamic labels: `UIThemes.set_font_size(label, 14)` instead of raw `add_theme_font_size_override`
- `.tscn` labels: font size overrides are auto-scaled by the `node_added` hook
- Labels styled with `style_label`/`style_button` are already handled

## Style

Colours, fonts, frames, the shared window (`ScreenFrame`) and the `UiKit`
builders are described in [ui-style.md](ui-style.md). The `UIColors` autoload
only keeps the two background colours of full screens: `BG_SCREEN` and
`BG_DIALOGUE`.

`SceneManager.world_backdrop` is a blurred picture of the 3D scene the current
screen was opened from. `push_scene` takes it before the fade when a 3D camera
is active; `clear_stack` drops it. `ScreenFrame` shows it behind its window.

## Scene hierarchy

| Scene | Navigation | Data passed |
| --- | --- | --- |
| Main Menu | Entry point | — |
| Hub | replace from main menu (New Game / Continue / Load) | — |
| Mission Board | push from hub (notice board station) | — |
| Guild Board | push from hub (guild board station) | — |
| Dungeon world | push from the travel map (after accepting on the guild board), or from the mission board | `{dungeon_id, quest_id}`, plus `mission_id` from the mission board |
| Travel Map | push from hub (signpost station) | — |
| Journal | no in-game entry (the quest log is the Quests tab of the Esc menu) | — |
| Battle | push from the VoxelGen combat test scene and the capture tool only (dungeon fights run in the room) | `{encounter, map_id, fight_position, grid_inventories}` |
| Loot | push from battle or from the dungeon world after a victory | `{loot_items, grid_template}` |
| Character Stats / Party | push from hub (campfire station) | — |
| Shop | push from hub (market stall station) | `{shop_id}` |
| Crafting | push from hub (forge station) | `{station_id}` |
| Save/Load | push from main menu, or from the Esc game menu (Options) | `{mode: "save"/"load"}` |
| Passive Tree / Skill Tree | push from character stats | — |
| Settings | push from main menu, or from the Esc game menu (Options) | — |

## Game menu overlay (ESC)

`scenes/menus/game_menu.tscn` + `game_menu.gd` — an overlay in a `ScreenFrame`,
with tabs in the title bar for Inventory, Skills, Passives, Quests, Glossary,
Options. It is a persistent CanvasLayer (layer 100), not pushed on the
SceneManager stack. Passives closes it and pushes the passive tree.

The hero cards stay on the left in the hero tabs, with a summary under them
(`scenes/inventory/ui/hero_summary.tscn`: main stats, worn equipment). The full
stats have no tab button: "All stats" or the C key opens them as a page of the
inventory, with "Back to the inventory".

### Lifecycle

- Instantiated **once** in `hub.gd:_ready()` and kept alive until the hub is freed
- `toggle()` — opens if closed, closes if open
- `_open()` — shows the window, refreshes the heroes (HP, squad) and the current view, frees the cursor (`MOUSE_MODE_VISIBLE`, whatever key opened it: Esc or a tab shortcut), `get_tree().paused = true`, opens the Inventory tab on first open
- `_close()` — hides, unpauses, emits `closed`; does **not** `queue_free`
- `process_mode = PROCESS_MODE_ALWAYS` so the menu and its toast timer run while paused

### Input handling

- `hub.gd` and `dungeon_world.gd` `_unhandled_input`: catch the `escape`
  press when the menu is **closed** → `toggle()`
- `game_menu.gd` `_shortcut_input`: acts on ESC **releases**. The release of
  the Esc press that opened the menu is swallowed (`_swallow_esc_release`),
  so one tap opens it and keeps it open; the next release while **open** →
  `_close()` and consumes the event; ESC is not consumed when closed
- Tab shortcut keys (open_inventory, open_skills, …) open the matching tab

### Toast notifications

`show_toast(message: String)` shows a box at the bottom for
`TOAST_DURATION_SEC` (3 s). Connected at hub startup with
`EventBus.show_message.connect(_game_menu.show_toast)`. Six systems emit
`show_message`: character_stats, loot, shop_ui, dialogue_ui, inventory_panel, crafting_ui.

## Battle background pre-load

The VoxelGen combat test scene and the battle capture tool call
`VoxelGenHall.preload_as_battle_background()`
(`scripts/utils/voxelgen_hall.gd`) before pushing the battle. It builds the
VoxelGen hall and stashes it on `GameManager.preloaded_battle_bg` (read by
`battle.gd`'s `_sync_viewport_size`). The hall has no colliders, so nothing
needs its picking disabled.

## TutorialManager (autoload)

`scripts/autoload/tutorial_manager.gd` — first-encounter tutorial tooltips.

- Each tutorial has an ID (e.g. `first_battle`), a title and bbcode body text
- `show_tutorial(id)` skips if `GameManager.has_flag("tutorial_<id>")`
- Displays a centered panel on a CanvasLayer (layer 99) and pauses the tree
- Dismissed by a click, Space/Enter/Escape, or the "Got it" button; on
  dismiss it sets the flag and processes queued tutorials
- Body text supports `{action:action_name}` placeholders resolved via
  `InputManager.get_action_key_name()` (respects AZERTY/QWERTY)

| ID | Title | Trigger |
| --- | --- | --- |
| `first_battle` | Combat Basics | `EventBus.combat_started` |
| `first_inventory` | Grid Inventory | Character stats opens (`character_stats.gd`) |
| `first_loot` | Loot Screen | Loot grid populated (`loot.gd`) |
| `first_shop` | Shop | Shop opens (`shop_ui.gd`) |
| `first_skill_tree` | Passive Skill Tree | Skills tab selected (`character_stats.gd`) |
| `first_backpack_expand` | Backpack Expansion | `EventBus.backpack_expanded` |
| `first_quest` | Quests | `EventBus.quest_accepted` |

To add one: add an entry to the `TUTORIALS` dictionary, then connect an
EventBus signal in `_ready()` or call `TutorialManager.show_tutorial("id")` at
the trigger point.

## Related pages

- [Save System](save-system.md) — save/load menu navigation
- [NPC & Dialogue System](npc-and-dialogue-system.md) — `replace_scene` (dialogue → shop)
- [Hub & Missions](hub-and-missions.md) — stashing model used for combat completion tracking
- [Constants & Enums Reference](constants-and-enums.md) — color and font size constants

## Changelog

- **2026-12-23** — Dark oak style, `ScreenFrame`, `world_backdrop`; the Esc menu has top tabs and shows the stats inside the inventory; the mission briefing screen is gone ([decision](decisions/2026-12-23-dark-oak-ui.md)).
