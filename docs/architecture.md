# Architecture Overview

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page
> and in Git. From now on this file is the reference; Notion only keeps tasks.

## Current direction (2026-12-19)

The target is the alpha described in [PROJECT_STATUS.md](../PROJECT_STATUS.md)
and decided in [decisions/2026-12-19-alpha-plan.md](decisions/2026-12-19-alpha-plan.md).
Where this page and those two disagree, they win.

- **Loop (alpha target)**: main menu → hub (menu scene) → mission board →
  briefing → 3D dungeon world → turn-based combat, 4 heroes against N →
  loot, XP → back to the hub, save.
- **Loop (today)**: main menu → hub → guild board (accept a quest or task) →
  travel map → 3D dungeon world → combat in rooms → back to the hub. The
  mission board is not linked from the hub (no button since 2026-10-26).
- **Exploration**: `scenes/dungeon_world/` is a persistent 3D dungeon with
  procedural generation, room instancing, special rooms, in-room combat, a
  minimap and a quest tracker; navigation is first person since 2026-10-26
  ([dungeon-world-system.md](dungeon-world-system.md)). Dungeons launch from
  guild board tasks and the travel map, not yet from missions (alpha Phase 3).
  The older 2D grid dungeon (`scenes/dungeon/`,
  [dungeon-exploration-system.md](dungeon-exploration-system.md)) still exists.
- **Camera**: combat uses a framed third-person camera with cinematic shots
  during attacks ([combat-system.md](combat-system.md#cinematic-melee-rush)).
  Dungeon exploration is first person in the current code; it moves to third
  person in Phase 3 ([decision](decisions/2026-12-19-third-person-everywhere.md)).
- **Art**: all models come from VoxelGen, a separate Python tool
  (`LampeB/voxelgen`), exported as `.glb` with a single palette. Voxels are an
  authoring format only: the engine never parses a voxel grid at runtime.
  The old pipeline (`tools/generate_vox_python.py`, `.vox` files under
  `assets/voxels/`, `scripts/utils/vox_importer.gd`) is legacy and will be
  replaced asset by asset. VoxelGen models live in `assets/voxelgen/` and are
  loaded by `scripts/utils/voxelgen_model.gd` (`VoxelGenModel`), which renames
  the parts to the battle names and flags the model as a pose rig; the first
  one in the game is Kael (`assets/voxelgen/characters/body_warrior.glb`). See [voxel-kit-and-mesh-pipeline.md](voxel-kit-and-mesh-pipeline.md).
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

## Mission loop (not reachable from the hub since 2026-10-26)

The steps below still work when the mission board scene is opened directly;
the hub button was removed in commit 68c41c3. Phase 3 links missions to the
dungeon world.

1. **Main Menu** — New Game / Continue / Load Game / Settings.
2. **Hub** — a `Control` menu scene (`scenes/hub/hub.tscn`); see
   [hub-and-missions.md](hub-and-missions.md) for its buttons.
3. **Mission Board** — list of missions, click → briefing.
4. **Mission Briefing** — preview enemies + rewards → Start.
5. **Battle** — turn-based ATB combat against the mission's encounter, with
   `scenes/maps/forest_clearing.tscn` as the visual backdrop.
6. **Loot** — post-battle Tetris-grid loot pickup.
7. **Pop back to hub** — mission marked complete, gold/xp recorded, next mission available.

The hub also has a Guild Board (quests and repeatable tasks), a Travel Map
and a Journal; accepted quests and tasks are entered from the Travel Map,
which launches the dungeon world. See [hub-and-missions.md](hub-and-missions.md) and
[dungeon-world-system.md](dungeon-world-system.md).

## Autoloads (singletons)

Registered in `project.godot`, always available globally. 23 in total (order matters: `MCPRuntimeProbe` must stay last):

| Autoload | File | Purpose |
| --- | --- | --- |
| DebugLogger | `scripts/autoload/debug_logger.gd` | File-based logging with category prefixes |
| EventBus | `scripts/autoload/event_bus.gd` | Decoupled signal hub for all systems |
| ItemDatabase | `scripts/autoload/item_database.gd` | Scans `data/items/` — index by ID, type, rarity |
| CharacterDatabase | `scripts/autoload/character_database.gd` | Scans `data/characters/` |
| PassiveTreeDatabase | `scripts/autoload/passive_tree_database.gd` | Loads the unified skill tree from `data/passive_trees/tree_unified.json` (JSON, not .tres); builds PassiveTreeData in code with O(1) lookup caches |
| GameManager | `scripts/autoload/game_manager.gd` | Global state: party, gold, story flags, completed missions, quest items, pre-loaded battle BG |
| DungeonManager | `scripts/autoload/dungeon_manager.gd` | Dungeon run state: current dungeon, path, cleared rooms |
| SaveManager | `scripts/autoload/save_manager.gd` | Multi-slot ring buffer save/load (v11) |
| SceneManager | `scripts/autoload/scene_manager.gd` | Scene transitions with fade + stack navigation (push/pop/replace + stash) |
| InputManager | `scripts/autoload/input_manager.gd` | Custom keybinding persistence |
| UIColors | `scripts/autoload/ui_colors.gd` | Centralized UI color palette |
| NpcDatabase | `scripts/autoload/npc_database.gd` | Scans `data/npcs/` |
| MissionDatabase | `scripts/autoload/mission_database.gd` | Scans `data/missions/` — index by ID, filter by completed missions |
| ShopDatabase | `scripts/autoload/shop_database.gd` | Scans `data/shops/` |
| ChestDatabase | `scripts/autoload/chest_database.gd` | Scans `data/chests/` |
| QuestManager | `scripts/autoload/quest_manager.gd` | Scans `data/quests/`, tracks quest state via story flags, auto-updates objectives |
| TutorialManager | `scripts/autoload/tutorial_manager.gd` | First-encounter tutorial tooltips |
| DisplayManager | `scripts/autoload/display_manager.gd` | Fullscreen, window scaling, font scale, debug-mode toggle, colorblind palette |
| DayNightCycle | `scripts/autoload/day_night_cycle.gd` | Time-of-day state for battle lighting (cosmetic; to be removed in Phase 1) |
| AudioManager | `scripts/autoload/audio_manager.gd` | Music + SFX playback with named buses |
| LocaleManager | `scripts/autoload/locale_manager.gd` | CSV-based translations, language selector |
| LiveTweaks | `scripts/autoload/live_tweaks.gd` | Runtime-tweakable game variables (dev/balance) |
| MCPRuntimeProbe | `addons/godot_mcp/mcp_runtime_probe.gd` | godot-mcp bridge probe (editor visual verification, see CLAUDE.md) |

## Project file structure

```text
res://
├── assets/                        # Visual + audio assets
│   ├── voxels/                    # Legacy MagicaVoxel .vox models (being replaced by VoxelGen)
│   ├── voxelgen/                  # .glb exported by VoxelGen (target pipeline; Kael so far)
│   ├── sprites/                   # Item icons, UI icons, status effect icons
│   ├── terrain_textures/          # PBR splatmap textures for the forest battle BG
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
│   │                              #   VoxImporter (legacy), ModelAnimator, PoseAnimPlayer
│   └── terrain/                   # forest_clearing_generator + heightmap pipeline
│                                  #   (battle background only)
├── scenes/
│   ├── main_menu/                 # Title + Continue / Load / New Game / Settings
│   ├── hub/                       # hub.tscn + mission_board.tscn + mission_briefing.tscn
│   ├── dungeon_world/             # 3D dungeon: generation, rooms, in-room combat, minimap, quest tracker
│   ├── dungeon/                   # Older 2D grid dungeon
│   ├── battle/                    # Combat scene + battle UI + attack cinematic
│   ├── loot/                      # Post-battle loot grid
│   ├── inventory/                 # Tetris grid UI
│   ├── character_stats/           # Stats + grid inventory + stash + passive tree access
│   ├── passive_tree/              # Skill tree viewer
│   ├── dialogue/                  # Dialogue UI (used by NPC interactions)
│   ├── shop/                      # Shop interface
│   ├── crafting/                  # Crafting station UI
│   ├── menus/                     # save_load_menu
│   ├── settings/                  # Settings menu
│   ├── maps/                      # forest_clearing.tscn (battle BG only)
│   ├── shared/                    # environment_3d.tscn + starry sky shader
│   └── item_editor/, tree_editor/, npc_editor/, backpack_editor/, debug/
├── tools/                         # Offline scripts (Python, GDScript) and the animation preview
└── tests/                         # GUT unit + integration tests
    ├── unit/
    └── integration/
```

## Scene map

```mermaid
graph TD
    MM["Main Menu"] --> HUB["Hub"]
    MM --> SL["Save/Load Menu"]
    HUB --> GB["Guild Board"]
    HUB --> MAP["Travel Map"]
    MAP --> DW["Dungeon World"]
    DW --> B
    MB["Mission Board (no hub button)"]
    HUB --> CS["Party (Character Stats)"]
    HUB --> SHOP["Shop (Merchant)"]
    HUB --> CRAFT["Crafting (Blacksmith)"]
    HUB --> MM
    MB --> MBR["Mission Briefing"]
    MBR --> B["Battle"]
    B --> LOOT["Loot Screen"]
    LOOT --> MBR
    CS --> PT["Passive Tree"]
    CS --> SKILL["Skill Tree"]
```

**Stashing model:** `push_scene` keeps the previous scene alive (detached).
When a battle ends, the mission board's `_on_combat_ended` handler still fires
because the scene was stashed. `pop_scene` re-adds it to the tree without
re-running `_ready()`.

## Data flow examples

### Starting a new game

1. Main Menu → `GameManager.new_game()`
2. Creates Party with starter characters (warrior, mage, rogue) + initializes vitals
3. Adds starter items to stash, sets starting gold (`Constants.STARTING_GOLD`)
4. Resets `completed_missions` to empty
5. `SceneManager.clear_stack()` + `SceneManager.replace_scene("res://scenes/hub/hub.tscn")`
6. No starter weapon is auto-equipped (the hub helper for it is dead code)

### Launching a mission

1. Mission Board (opened directly; no hub button today) → click mission → push briefing
2. Briefing Start → `MissionLauncher.resolve_encounter(mission)` (loads `encounter_path` or random fallback)
3. `MissionLauncher.build_battle_data(mission, encounter, party.grid_inventories)` returns the data dict
4. Pre-load `scenes/maps/forest_clearing.tscn`, run `_generate_all()`, disable collider picking
5. `SceneManager.push_scene("res://scenes/battle/battle.tscn", data)`
6. Battle resolves → emits `EventBus.combat_ended(victory, defeated_ids)`
7. Stashed mission board's handler updates `GameManager.completed_missions` + xp flag
8. Pop chain: battle → loot → briefing → mission board → hub

### NPC interaction (in-hub)

The hub uses direct button → scene push for shops/crafting (no intermediate
dialogue scene). The dialogue system is still in place for NPCs that need
conversation trees but isn't used by the current hub.

## Related documentation

See the [documentation index](README.md).
