# Tactical RPG

A tactical RPG made with Godot 4.6 (GDScript): a hub with missions, 3D
dungeons, turn-based combat with 4 heroes and a cinematic camera, grid
inventory with gem modifiers, passive skill tree. Models are made with
[VoxelGen](https://github.com/LampeB/voxelgen).

## Quick start

1. Open the project in Godot 4.6.
2. Run `scenes/main_menu/main_menu.tscn` (F5).
3. Install the docs hook once: `git config core.hooksPath .githooks`.

Tests (GUT): `godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://tests/.gutconfig.json`
(or `tools/run_tests.ps1` on Windows).

## Documentation

- [PROJECT_STATUS.md](PROJECT_STATUS.md): goal, current phase, gaps.
- [docs/README.md](docs/README.md): all design and technical docs.
- [AGENTS.md](AGENTS.md): how AI agents and pull requests work here.

Tasks are tracked in Notion (cache in `.claude/notion_tasks.md`).
