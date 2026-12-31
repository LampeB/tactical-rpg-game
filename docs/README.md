# Documentation portal

The repository documentation is the source of truth for the game (see
[AGENTS.md](../AGENTS.md)). Start with [PROJECT_STATUS.md](../PROJECT_STATUS.md),
then the [decisions](decisions/README.md), then the page for the area you
touch. Notion only keeps the task list; its old documentation pages are an
archive.

## Process

| Page | What it covers |
| --- | --- |
| [pr-validation.md](pr-validation.md) | PR workflow, AI reviewers, report format, review table, merge conditions |
| [gdscript-rules.md](gdscript-rules.md) | GDScript errors to avoid and code conventions |
| [decisions/](decisions/README.md) | Dated decisions by Thomas |

## Game and code

| Page | What it covers |
| --- | --- |
| [architecture.md](architecture.md) | Direction, autoloads, file tree, scene map, data flows |
| [constants-and-enums.md](constants-and-enums.md) | `Constants`, `Enums`, shared values |
| [scene-management-and-ui.md](scene-management-and-ui.md) | `SceneManager`, screens, UI conventions |
| [ui-style.md](ui-style.md) | The camp and the older dark oak windows: colours, fonts, components |
| [ui_layouts.md](ui_layouts.md) | Screen wireframes |
| [hub-and-missions.md](hub-and-missions.md) | Hub, departure table, mission loop |
| [dungeon-world-system.md](dungeon-world-system.md) | 3D persistent dungeon (the current exploration) |
| [dungeon-exploration-system.md](dungeon-exploration-system.md) | Older 2D grid dungeon (`scenes/dungeon/`): no scene or script opens it any more; candidate for the Phase 1 dead-code cleanup |
| [combat-system.md](combat-system.md) | Turn-based combat, orchestrator, cinematic melee rush |
| [animation_format.md](animation_format.md) | Pose animation clips, the animation maker and the preview tool |
| [characters-and-party.md](characters-and-party.md) | Characters, party, stats |
| [inventory-and-grid-system.md](inventory-and-grid-system.md) | Grid inventory |
| [backpack-tier-system.md](backpack-tier-system.md) | Backpack tiers |
| [items-and-equipment.md](items-and-equipment.md) | Items, rarities, equipment |
| [spell-recipes.md](spell-recipes.md) | Spells made by an item and its linked gems, how heroes learn them |
| [gem_design.md](gem_design.md) | Gem modifiers |
| [loot-and-economy.md](loot-and-economy.md) | Loot tables, gold, prices |
| [shop-system.md](shop-system.md) | Shops |
| [crafting-system.md](crafting-system.md) | Crafting and the blacksmith |
| [passive-skill-tree.md](passive-skill-tree.md) | Passive tree |
| [npc-and-dialogue-system.md](npc-and-dialogue-system.md) | NPCs and dialogue |
| [save-system.md](save-system.md) | Save and load |

## Historical

Context only, never authoritative alone: [history/](history/).

- [2026-05 architecture audit](history/2026-05-architecture-audit.md) (its
  dead-code list feeds the Phase 1 cleanup)
- [2026-05 dungeon system design](history/2026-05-dungeon-system-design.md)
- [Terrain layer guide](history/terrain_layer_guide.md) (old overworld)
- [Placeholder sprites guide](history/placeholder_sprites_guide.md)
- [Voxel kit and mesh pipeline](history/voxel-kit-and-mesh-pipeline.md) (old `.vox` kit, removed on 2026-12-20; its measurements still guide VoxelGen)

## Writing a page

- English, one page per system, named in `kebab-case.md`.
- Say what the code does now; mark planned work as planned.
- Link files by repository path (`scripts/systems/...`).
- When a change alters the meaning of a page, add a dated line to its
  `Changelog` section at the bottom.
