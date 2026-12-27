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
   `hub.gd` tells what a mission paid.
5. Fade in

Stashing keeps the village alive while a dungeon is on top; the departure table
is replaced by its dungeon, so it is not on the way back.

An empty `receive_data` leaves `dungeon_world` as it is (GUT
`test_empty_receive_data_keeps_the_dungeon`).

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

- Dialogue → skip/close
- Departure table → back to the hub
- Hub → opens the game menu (ESC goes back one step in it)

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

Colours, fonts, the camp pieces and the `UiKit`
builders are described in [ui-style.md](ui-style.md). The `UIColors` autoload
only keeps the background colour of full screens, `BG_SCREEN`.

`SceneManager.is_transitioning()` is true during a fade: a screen that can be
left or confirmed twice checks it first.

## Scene hierarchy

| Scene | Navigation | Data passed |
| --- | --- | --- |
| Main Menu | Entry point | — |
| Hub: the party's [town](hub-and-missions.md#towns) | replace from main menu (New Game / Continue / Load), or from the departure table to another town | `{first_visit}` from another town |
| [Departure table](hub-and-missions.md#departure-table) | push from hub (its station) | — |
| Dungeon world | replaces the departure table; push from the hub for a saved run | `{dungeon_id, quest_id}`, plus `mission_id` for a mission |
| Battle | push from the VoxelGen combat test scene and the capture tool only (dungeon fights run in the room) | `{encounter, map_id, fight_position, grid_inventories}` |
| Loot | push from battle or from the dungeon world after a victory | `{loot, gold, source, title}` |
| Shop | push from hub (market stall station) | `{shop_id}` |
| Crafting | push from hub (forge station) | `{station_id}` |
| Main menu | replace, from the options (Leave) and after a defeat | `{page: "load"}` opens it on the saves |

## Game menu (ESC): the camp

`scenes/menus/game_menu.tscn` + `game_menu.gd` — a persistent CanvasLayer (layer
100), not pushed on the SceneManager stack. It opens on the camp (`HOME`): the
squad around the fire (`CampStage`) and the list of pages (`camp/camp_home.gd`).

| Page | Content | Key |
| --- | --- | --- |
| Inventory | `inventory_panel.tscn`: backpack, stash, item under the cursor | I |
| Spells | `camp/spells/spells_page.gd`: ready, taken apart, still to find ([spell-recipes.md](spell-recipes.md)) | K |
| Passives | `camp/passives/passives_page.gd`: the tree, the way to a passive and its price ([passive-skill-tree.md](passive-skill-tree.md#the-page)) | T |
| All stats | `camp/stats_page.gd`, opened from the hero's stats or its key: every number, what it does and what it is made of ([below](#all-stats)) | C |
| Quests | `camp/quests_page.gd`: under way, to take, done, with the lines and the brief of the [departure table](hub-and-missions.md#departure-table) | J |
| Glossary | an empty note | G |
| Options | `camp/options/options_page.gd`: save, load, screen, sound, keys, leave ([below](#options)) | O |

Inventory, Spells, Passives and All stats are about one hero: the camera goes to them,
their names are at the top left (Q and E by position, so A and E on AZERTY), their stats at the bottom left
(`camp/hero_plate.gd`), which also shows what a dragged item or a passive would change.

The "Party camp" station of the village opens the same menu.

On the Spells page, Up and Down (or the cursor) choose a spell and F shows a
ready one in the backpack. `SpellBanner` tells a spell just found, over the
menu, the shop, the forge and the loot screen.

### The hero's slots

On both sides of the hero, `scenes/inventory/ui/hero_slots.gd` shows what they
can wear: head, neck, torso, gloves, legs and boots on the left; hands (two, plus
one per Plant Arm for who commands plants; a two-handed weapon takes two, or one with the
help of a Plant Arm) and rings on the right. A
taken slot shows its item, a free one is hollow.

- The cursor on a taken slot lights its item in the backpack.
- A click on a slot lists in the stash, and lights in the backpack, only what
  fits it; a second click or Esc shows everything again.
- While an item is in hand, the slots that take it light up; dropped on one, it
  goes to its best place in the backpack.

### All stats

`HeroSheet` (`scripts/systems/inventory/hero_sheet.gd`) makes the 15 lines of the
page: value, what it does in a fight, and its sources (the hero, each item, the
gems linked to it, each passive, luck for the critical chance). Defenses are
shown up to 100%, as a fight counts them. "Effects" lists what weapons,
items and passives do on their own, and only what a fight applies: status chances and
self damage of the first weapon, the best healing and extra hits, and an effect given
by several things once, with their names. The cursor or Up and Down choose a line;
it stays chosen from one hero to the next. The critical chance is
`HeroStats.critical_chance()`, the formula of `damage_calculator.gd`.

### Inventory controls

| Input | Does |
| --- | --- |
| Drag | moves an item; what is under it goes to the stash; on its twin, in the backpack or the stash, merges them |
| Double click | stash to the best place (`ItemPlacer`: most links with gems, then the snuggest corner); backpack to stash |
| R or right click, item in hand | turns it |
| Right click | uses a potion or learns a blueprint (`ItemUse`) |
| Delete, item in hand | discards it, after a confirmation |
| F | finds by name; the filters also dim the backpack |
| Tab | goes to the spells and back |

### The counter: merchant, forge and loot

`CounterScreen` (`scenes/ui/camp/counter_screen.gd`) is a screen of its own around
an inventory page: it greets with the keeper behind their counter
(`CampStage.set_counter()`) and the name of the place, then goes to the hero. The
page is `scenes/inventory/counter/counter_panel.gd`, which extends the inventory
page with a second list in place of the stash: `shop_panel.gd`
([shop](shop-system.md#the-screen)), `forge_panel.gd`
([forge](crafting-system.md#the-screen)) and `loot_panel.gd`
([loot](loot-and-economy.md)). Tab changes list, Q and E change hero,
Esc undoes one step then leaves.

In a dungeon the stash is closed: on these pages and on the inventory, its list shows what lies
[on the ground](loot-and-economy.md#in-a-dungeon) of the room, and the loot has only this list.

### Lifecycle

- Instantiated **once** by `hub.gd` and by `dungeon_world.gd`, kept until they are freed; the 3D camp is built at the first opening
- `toggle()` — opens on the camp, or closes; `open_tab(tab)` — opens on a page
- While open: the tree is paused, the cursor is free, and the world behind is not drawn (`Viewport.disable_3d`)
- `can_open` — set by the scene; false refuses the page keys (a fight, a room panel)
- `_close()` — hides, unpauses, emits `closed`; does **not** `queue_free`. An item in hand goes back where it was

### Input handling

- `hub.gd` and `dungeon_world.gd` `_unhandled_input`: catch the `escape`
  press when the menu is **closed** → `toggle()`
- `game_menu.gd` `_shortcut_input`: acts on ESC **releases**. The release of
  the Esc press that opened the menu, or closed a tutorial, is swallowed
  (`_swallow_esc_release`). Then Esc undoes one step: what the page can undo
  (`handle_back()`: item in hand, search), the page, the camp
- The key of the open page closes the menu; keys are ignored while typing

### Toast notifications

`CampToast.say(message)` shows a line at the bottom for 3 s. The menu, the
merchant, the forge and the loot screen show `EventBus.show_message` with it.

### Over the village and the dungeons

`WorldHud` (`scenes/ui/camp/world_hud.gd`): `show_prompt(what)` writes the Interact key
and what it opens, `hide_prompt()` takes it away, `say(message)` shows a toast.

### Options

`camp/options/options_page.gd` shows one word per section, changed with Q and E. The
main menu uses the same page without Save and Leave.

- **Save, Load** (`saves_page.gd`): the quick save and the five slots, see
  [save-system.md](save-system.md#the-list-of-saves).
- **Screen, Sound, Keys** (`settings_page.gd`): one line per setting
  (`setting_row.gd`), changed with Left and Right, applied and stored at once. The
  list is in `game_settings.gd`: add a setting there. For a key, Enter waits for the
  new one (Esc keeps the old one); a key used twice is allowed and said.
- **Leave** (`leave_page.gd`): main menu or desktop, after a quick save.

When a game is loaded or left, the menu stays on screen and the game stays paused
until the next scene replaces it: nothing moves behind the fade.

## Main menu

`scenes/main_menu/main_menu.gd`: the same camp, the title, and a list made with
`camp_home.gd`. Continue and Load show only when there is a save. A new game asks
once more when there is one. Tools (the editors, and `scenes/debug/sound_editor.tscn`
for the volume of each sound) show when Developer tools is on in the settings.

## Debug window

F1 opens it over the village, a dungeon or a menu, when Developer tools is on in
the settings ([decision](decisions/2026-12-24-debug-window.md)). It gives gold, a
Spatial Rune (to try the [bags](backpack-tier-system.md)) and any item of `ItemDatabase` (search by name or id, filters by type and
rarity), 1 to 20 at a time, to the stash (on the ground in a dungeon) or to the backpack of a hero.

- `scenes/debug/debug_menu.gd` (autoload `DebugMenu`) says when it can open: a game
  is running, no fight, no scene transition, no tutorial, no mouse button held
  (an item may be in hand). It pauses the game while the window is open.
- `scenes/debug/debug_window.gd` is a `Window` of its own: the menu under it gets
  neither its keys nor its clicks.
- `scripts/systems/debug/debug_gifts.gd` does the giving, with the rules of the
  game: a stash of 100 places, a backpack that refuses what does not fit or what
  the hero has no slot for. A quest item always goes with the quest items.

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
- Displays a centered panel on a CanvasLayer (layer 120, over the game menu) and pauses the tree
- Dismissed by a click, Space/Enter/Escape, or the "Got it" button; on
  dismiss it sets the flag, processes queued tutorials, then pauses or not as before
- Body text supports `{action:action_name}` placeholders resolved via
  `InputManager.get_action_key_name()` (respects AZERTY/QWERTY)

| ID | Title | Trigger |
| --- | --- | --- |
| `first_battle` | Combat Basics | `EventBus.combat_started` |
| `first_inventory` | Grid Inventory | Inventory page opens (`game_menu.gd`) |
| `first_loot` | Loot screen | After the greeting (`loot.gd`) |
| `first_shop` | Shop | After the merchant's greeting (`shop_ui.gd`) |
| `first_skill_tree` | Passives | Passives page opens |
| `first_backpack_expand` | Backpack Expansion | `EventBus.backpack_expanded` |
| `first_quest` | Quests | `EventBus.quest_accepted` |

To add one: add an entry to the `TUTORIALS` dictionary, then connect an
EventBus signal in `_ready()` or call `TutorialManager.show_tutorial("id")` at
the trigger point.

## Related pages

- [Save System](save-system.md) — what a save holds
- [NPC & Dialogue System](npc-and-dialogue-system.md) — `replace_scene` (dialogue → shop)
- [Hub & Missions](hub-and-missions.md) — stashing model used for combat completion tracking
- [Constants & Enums Reference](constants-and-enums.md) — color and font size constants

## Changelog

- **2026-12-24** — The list of the stash shows the ground of the room in a dungeon.
- **2026-12-25** — The debug window gives a Spatial Rune with a button.
- **2026-12-24** — Debug window (F1).
- **2026-12-23** — `WorldHud` (prompt and messages of the village and the dungeons), `BrushList` (answers); dialogues at the camp.
- **2026-12-23** — One `CombatHud` for the battle scene and the dungeon; `action_menu`, `entity_status_bar`, `turn_order_bar`, `battle_log` and `dungeon_combat_hud` deleted.
- **2026-12-23** — All stats is a page of the camp; `stats_panel` and `equipment_slots_panel` deleted; the critical chance shown counts luck.
- **2026-12-23** — Options page and main menu in the camp; `save_load_menu`, `settings_menu` and the UI scale setting deleted.
- **2026-12-23** — Passives and Quests are pages of the camp; `passive_tree`, `quest_log_ui` and `character_tabs` deleted.
- **2026-12-23** — Merchant and forge: the inventory page with a counter; `CampToast`; an item can be dropped on a slot of the hero.
- **2026-12-24** — The dungeon replaces the departure table; base size 2160 × 1215.
- **2026-12-23** — The hero's slots on the inventory page; departure table; `ScreenFrame` and `world_backdrop` deleted.
- **2026-12-23** — Spells page and `SpellBanner`; `character_skills` deleted.
- **2026-12-23** — The game menu is the party's camp; inventory page with double click, right click, search and stats preview; `character_hub` and `character_stats.tscn` deleted ([decision](decisions/2026-12-23-camp-ui.md)).
- **2026-12-23** — Dark oak style, `ScreenFrame`, `world_backdrop`; the Esc menu has top tabs and shows the stats inside the inventory; the mission briefing screen is gone ([decision](decisions/2026-12-23-dark-oak-ui.md)).
