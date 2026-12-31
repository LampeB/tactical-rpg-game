# Architecture Overview

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page
> and in Git. From now on this file is the reference; Notion only keeps tasks.

## Current direction (2026-12-19)

The target is the alpha described in [PROJECT_STATUS.md](../PROJECT_STATUS.md)
and decided in [decisions/2026-12-19-alpha-plan.md](decisions/2026-12-19-alpha-plan.md).
Where this page and those two disagree, they win.

- **Loop (alpha target)**: main menu → hub (walkable market square) → departure table →
  3D dungeon world → turn-based combat, 4 heroes against N →
  loot, gold → back to the hub, save. No XP: progression is bought with gold
  ([decision](decisions/2026-12-21-no-xp-progression-by-gold.md)).
- **Loop (today)**: main menu → hub (walkable market square) → a station:
  the departure table (missions, story, contracts, towns) → 3D dungeon world → combat in rooms
  → back to the hub.
- **Exploration**: `scenes/dungeon_world/` is a persistent 3D dungeon with
  procedural generation, room instancing, special rooms, in-room combat, a
  minimap and a quest tracker; navigation is third person since 2026-12-22
  ([dungeon-world-system.md](dungeon-world-system.md)). Dungeons launch from
  the departure table.
  The older 2D grid dungeon (`scenes/dungeon/`,
  [dungeon-exploration-system.md](dungeon-exploration-system.md)) still exists.
- **Camera**: combat uses a framed third-person camera with cinematic shots
  during attacks ([combat-system.md](combat-system.md#cinematic-melee-rush)).
  Dungeon exploration uses a third-person follow camera behind the party
  since 2026-12-22 ([decision](decisions/2026-12-19-third-person-everywhere.md)).
- **Art**: all models come from VoxelGen, a separate Python tool
  (`LampeB/voxelgen`), exported as `.glb` with a single palette. Voxels are an
  authoring format only: the engine never parses a voxel grid at runtime.
  Nothing else is in the game since 2026-12-20
  ([decision](decisions/2026-12-20-voxelgen-only.md)): the old `.vox`
  pipeline, the vendor 3D packs and the forest battle background are gone.
  VoxelGen models live in `assets/voxelgen/` (`characters/`, `enemies/`,
  `kit/`, `village/` for the hub) and are loaded by `scripts/utils/voxelgen_model.gd`
  (`VoxelGenModel`), which renames the parts to the battle names and flags the
  model as a pose rig. `CSGCharacterFactory` maps heroes and enemies to their
  glb (all 13 enemies have one; a future enemy without one shows a grey
  VoxelGen silhouette). Models above 2 m are built smaller (a VoxelGen
  character stays under 256 voxels per axis) and scaled by the enemy's
  `model_scale`.
  Weapons, armour and the Plant Arm are VoxelGen models too, put on the heroes
  by `HeroGear` ([characters-and-party.md](characters-and-party.md#items-on-the-model)).
  `VoxelSurfaces` (`scripts/utils/voxel_surfaces.gd`) puts `assets/shaders/voxel_surface.gdshader`
  on all of them: the surface id in the vertex colour alpha and the table
  `assets/voxelgen/surfaces.json` give roughness, metal and grain. These are not
  `StandardMaterial3D`: use `VoxelSurfaces.set_glow()` and `set_fade()` on them.
- **Renderer**: Forward+ (`config/features=PackedStringArray("4.6", "Forward Plus")`),
  so `LightmapGI`, `VoxelGI`, `SDFGI`, volumetric fog, SSIL and SSR are available.
- **Lighting language**: Octopath / Bravely Default 2 (warm high contrast,
  bloom on emissives, volumetric shafts, saturated grading).
- **Removed from scope**: open world, terrain, rivers, day/night cycle. Their
  code is dead and is being removed in Phase 1.

## Design philosophy

The game is a turn-based, hub-based RPG. Three architectural principles run through it:

1. **Resource-driven data** — all game content (characters, items, NPCs,
   enemies, skills, shops, recipes, missions, encounters, quests) lives in
   `.tres` Resource files scanned by Database autoloads at startup. No hardcoded data.
2. **Decoupled systems** — cross-system communication uses the `EventBus`
   singleton. Systems never directly reference each other.
3. **Stack-based navigation** — `SceneManager` manages scene transitions with
   push/pop/replace and fade effects. Pushed scenes are stashed (kept alive,
   not freed) so signals connected in their `_ready()` keep firing while a
   child scene is on top.

## Mission loop

The departure table is a station of the walkable 3D hub
([decision](decisions/2026-12-21-3d-hub-in-alpha.md)).

1. **Main Menu** — Continue / New game / Load / Settings / Quit.
2. **Hub** — a walkable market square (`scenes/hub/hub.tscn`, Node3D); see
   [hub-and-missions.md](hub-and-missions.md#3d-hub) for its stations. A second town, `tarvil.tscn`, is reached from the departure table.
3. **Departure table** — missions, story, contracts and towns on a relief map → Set out.
4. **Mission dungeon** — a procedural dungeon from the mission's template,
   explored room by room; combat rooms fight in place (turn-based ATB) with
   loot after each victory.
5. **Boss** — the last room fights the mission's encounter; beating it
   unseals the exit.
6. **Leave** — mission marked complete, gold paid once, back
   to the village.

Story quests and contracts leave from the same table. See [hub-and-missions.md](hub-and-missions.md) and
[dungeon-world-system.md](dungeon-world-system.md).

## Autoloads (singletons)

Registered in `project.godot`, always available globally. 24 in total (order matters: `MCPRuntimeProbe` must stay last):

| Autoload | File | Purpose |
| --- | --- | --- |
| DebugLogger | `scripts/autoload/debug_logger.gd` | File-based logging with category prefixes |
| EventBus | `scripts/autoload/event_bus.gd` | Decoupled signal hub for all systems |
| ItemDatabase | `scripts/autoload/item_database.gd` | Scans `data/items/` — index by ID, type, rarity |
| CharacterDatabase | `scripts/autoload/character_database.gd` | Scans `data/characters/` |
| PassiveTreeDatabase | `scripts/autoload/passive_tree_database.gd` | Loads the unified skill tree from `data/passive_trees/tree_unified.json` (JSON, not .tres); builds PassiveTreeData in code with O(1) lookup caches |
| GameManager | `scripts/autoload/game_manager.gd` | Global state: party, gold, story flags, completed missions, quest items, pre-loaded battle BG |
| DungeonManager | `scripts/autoload/dungeon_manager.gd` | Dungeon run state: current dungeon, path, cleared rooms |
| SaveManager | `scripts/autoload/save_manager.gd` | Multi-slot ring buffer save/load (v12) |
| SceneManager | `scripts/autoload/scene_manager.gd` | Scene transitions with fade + stack navigation (push/pop/replace + stash) |
| InputManager | `scripts/autoload/input_manager.gd` | Custom keybinding persistence |
| UIColors | `scripts/autoload/ui_colors.gd` | Background colours of full screens; the palette is `DesignTokens` ([ui-style.md](ui-style.md)) |
| NpcDatabase | `scripts/autoload/npc_database.gd` | Scans `data/npcs/` |
| MissionDatabase | `scripts/autoload/mission_database.gd` | Scans `data/missions/` — index by ID; unlocks (`is_unlocked`) and available missions |
| ShopDatabase | `scripts/autoload/shop_database.gd` | Scans `data/shops/` |
| ChestDatabase | `scripts/autoload/chest_database.gd` | Scans `data/chests/` |
| QuestManager | `scripts/autoload/quest_manager.gd` | Scans `data/quests/`, tracks quest state via story flags, auto-updates objectives |
| TutorialManager | `scripts/autoload/tutorial_manager.gd` | First-encounter tutorial tooltips |
| DisplayManager | `scripts/autoload/display_manager.gd` | Fullscreen, window scaling, font scale, debug-mode toggle, colorblind palette |
| DayNightCycle | `scripts/autoload/day_night_cycle.gd` | Time-of-day state for battle lighting (cosmetic; to be removed in Phase 1) |
| AudioManager | `scripts/autoload/audio_manager.gd` | Music + SFX playback with named buses; volume and start of each sound, varied at each play ([decision](decisions/2026-12-25-varied-clicks-and-hits.md)); `enter_place()` starts the ambience and music of the village or a dungeon, `play_step()` a step ([decision](decisions/2026-12-24-steps-and-ambience.md)); `play_swing()`, `play_blow()` and `play_voice()` the layers of a blow (`BlowSounds`, `FighterSounds`), `set_surroundings()` the distant sounds of a room ([decision](decisions/2026-12-31-layered-fight-sounds.md)) |
| LocaleManager | `scripts/autoload/locale_manager.gd` | CSV-based translations, language selector |
| LiveTweaks | `scripts/autoload/live_tweaks.gd` | Runtime-tweakable game variables (dev/balance) |
| DebugMenu | `scenes/debug/debug_menu.gd` | F1: the debug window, which gives gold and items ([scene-management-and-ui.md](scene-management-and-ui.md#debug-window)) |
| MCPRuntimeProbe | `addons/godot_mcp/mcp_runtime_probe.gd` | godot-mcp bridge probe (editor visual verification, see CLAUDE.md) |

## Project file structure

```text
res://
├── assets/                        # Visual + audio assets
│   ├── voxelgen/                  # .glb exported by VoxelGen: characters/, enemies/, kit/, village/ (the only 3D art)
│   ├── sprites/                   # Item icons, UI icons, status effect icons
│   └── audio/                     # Music + SFX
├── data/                          # All game data (.tres resources)
│   ├── animations/                # Keyframed pose clips (JSON), see animation_format.md
│   ├── characters/                # CharacterData
│   ├── items/
│   │   ├── weapons/               # ACTIVE_TOOL items
│   │   ├── armor/                 # PASSIVE_GEAR items
│   │   ├── consumables/           # CONSUMABLE items
│   │   ├── modifiers/             # MODIFIER (gems)
│   │   └── blueprints/            # BLUEPRINT items
│   ├── enemies/                   # EnemyData
│   ├── encounters/                # EncounterData (referenced by missions)
│   ├── missions/                  # MissionData (mission_easy_01, mission_medium_01, …)
│   ├── npcs/                      # NpcData
│   ├── shops/                     # ShopData
│   ├── crafting/                  # CraftingStationData
│   ├── chests/                    # ChestData (folder missing today: Phase 1 bug)
│   ├── quests/                    # QuestData
│   ├── skills/                    # SkillData
│   ├── status_effects/            # StatusEffectData
│   ├── loot_tables/               # LootTable
│   ├── shapes/                    # ItemShape
│   ├── grid_templates/            # GridTemplate (fallback)
│   ├── backpack_tiers/            # BackpackTierConfig (18 files)
│   └── passive_trees/             # Passive tree JSON
├── scripts/
│   ├── autoload/                  # Singleton scripts
│   ├── resources/                 # Custom Resource classes (CharacterData, ItemData,
│   │                              #   MissionData, EncounterData, QuestData, etc.)
│   ├── models/                    # Party (RefCounted)
│   ├── systems/
│   │   ├── combat/                # CombatEntity, CombatManager, DamageCalculator, EnemyAI
│   │   ├── inventory/             # GridInventory, ToolModifierState, InventoryUndo
│   │   └── loot/                  # LootGenerator
│   ├── utils/                     # Constants, Enums, MissionLauncher, RandomEncounterGenerator,
│                                  #   VoxelGenModel, VoxelGenHall, ModelAnimator, PoseAnimPlayer
├── scenes/
│   ├── main_menu/                 # The camp, the title and the first list
│   ├── hub/                       # hub.tscn, tarvil.tscn + departure/ (departure table, relief map)
│   ├── dungeon_world/             # 3D dungeon: generation, rooms, in-room combat, minimap, quest tracker
│   ├── dungeon/                   # Older 2D grid dungeon
│   ├── battle/                    # Combat scene + battle UI + attack cinematic
│   ├── loot/                      # Loot screen (spoils)
│   ├── inventory/                 # Tetris grid UI
│   ├── dialogue/                  # Dialogue UI (used by NPC interactions)
│   ├── shop/                      # Shop interface
│   ├── crafting/                  # Crafting station UI
│   ├── menus/                     # game_menu + camp/ (its pages, options included)
│   ├── shared/                    # environment_3d.tscn + starry sky shader
│   └── item_editor/, tree_editor/, npc_editor/, backpack_editor/, debug/
├── tools/                         # Offline scripts (Python, GDScript), the animation maker and preview, and the fight simulator (balance/)
└── tests/                         # GUT unit + integration tests
    ├── unit/
    └── integration/
```

## Scene map

```mermaid
graph TD
    MM["Main Menu"] --> HUB["Hub"]
    MM --> SL["Saves and settings (pages)"]
    HUB --> DEP["Departure table"]
    DEP --> DW["Dungeon World"]
    DW --> B["Battle (in the room)"]
    B --> LOOT["Loot Screen"]
    LOOT --> DW
    HUB --> CS["Game menu (party camp)"]
    HUB --> SHOP["Shop (Merchant)"]
    HUB --> CRAFT["Crafting (Blacksmith)"]
    HUB --> MM
```

**Stashing model:** `push_scene` keeps the previous scene alive (detached).
`pop_scene` re-adds it to the tree without re-running `_ready()` and calls its
`receive_data()`; the hub tells there what a mission paid.

## Data flow examples

### Starting a new game

1. Main Menu → `GameManager.new_game()`
2. Creates Party with starter characters (warrior, mage, rogue) + initializes vitals
3. Adds starter items to stash, sets starting gold (`Constants.STARTING_GOLD`)
4. Resets `completed_missions` to empty
5. `SceneManager.clear_stack()` + `SceneManager.replace_scene(Towns.get_current().scene_path)`
6. Starter loadouts are equipped by `_auto_equip_starter_loadouts()`

### Launching a mission

1. Departure table (hub station) → select a mission
2. Set out → `Departures.prepare()` → `MissionLauncher.build_dungeon(mission, run_id)` generates the mission's dungeon (template rooms, mission encounter as the boss)
3. `DungeonManager.register_generated_dungeon(dungeon)`
4. `SceneManager.replace_scene(dungeon_world.tscn, {dungeon_id, quest_id: "", mission_id})`
5. Boss cleared → exit opens → Leave → `MissionLauncher.finish_mission(mission_id, true)` (completion, gold)
6. Pop: dungeon → hub, which tells the pay

See [hub-and-missions.md](hub-and-missions.md#mission-loop).

### NPC interaction (in-hub)

The hub's stations push shops and crafting directly (no intermediate dialogue
scene); only the weaver's tailor stall opens the dialogue scene. See
[hub-and-missions.md](hub-and-missions.md#3d-hub).

## Related documentation

See the [documentation index](README.md).
