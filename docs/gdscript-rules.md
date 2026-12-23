# GDScript rules and conventions

Replaces `QUALITY_RULES.md` and `PROJECT_CONFIG.md` (2026-12-19). Reviewers
use this page; see [pr-validation.md](pr-validation.md) for how a finding is
classified.

Two kinds of rules:

- **Errors**: Godot 4.6 refuses or silently breaks the script, or the change
  leaks a secret. A new occurrence in a PR is at least `Important`.
- **Conventions**: what new code should follow. The existing code does not
  always follow them; do not rewrite old code only for that. A new deviation
  is a `Suggestion` unless it causes a real bug.

Excluded from both: `addons/` (third-party).

## Errors

- No `for x: Type in untyped_array`: a typed for-in loop over an untyped
  collection makes Godot 4.6 fail to parse the script silently. Use an index
  loop: `for i in range(arr.size()): var x: Type = arr[i]`.
- No `:=` when the right-hand side returns `Variant` (`Dictionary.get()`,
  `Node.get()`, `call()`, untyped arrays): write the type,
  `var x: int = d.get("k", 0)`.
- No chained assignment (`a = b = value`).
- Typed arrays from a `Dictionary` or a `Variant`: use `.assign()`,
  `var arr: Array[int] = []; arr.assign(d.get("key", []))`.
- Cast an `int` to an enum explicitly: `item.rarity = idx as Enums.Rarity`.
- A `class_name` script must not reference an autoload in a constant
  initializer or at parse time (it compiles before autoloads register). Pass
  values as parameters, or in autoload scripts use
  `const _Alias = preload("res://scripts/...")`.
- No statement at column 0 inside a function or class body (the
  `tools/gdscript_check.py` Claude hook catches this after each edit).
- No hardcoded credentials, API keys or user-specific absolute paths
  (`E:/Projects/...`, `C:/Users/...`).
- No code after a `return` in the same block.

## Conventions

### Naming

- Files `snake_case.gd` / `.tscn` / `.tres`; `class_name` in `PascalCase`;
  functions and variables `snake_case`; constants `ALL_CAPS`.
- Private members start with `_`; unused parameters start with `_`
  (`_delta`).
- Signals in the past tense: `quest_completed`, not `on_quest_complete`.
- Do not shadow global identifiers (`sign`, `clamp`, `lerp`, `min`, `max`,
  `abs`, `floor`, `ceil`, `round`).

### Typing and structure

- Static typing for variables, parameters and return values.
- Named constants rather than magic numbers when the value has a meaning.
- No commented-out code: delete it, Git keeps it.
- Functions do one thing; a function over about 40 lines or nested more than
  3 levels deep is worth splitting when you touch it.
- A failure that can happen at runtime is logged with `DebugLogger`, not
  swallowed.
- No file I/O or heavy work in `_process()` / `_physics_process()`.

### Architecture

- Cross-system signals live in `EventBus`; local signals between a scene and
  its own children may stay on the node.
- Navigation with `SceneManager.push_scene(path, data)` /
  `pop_scene()` / `replace_scene()`; the target receives
  `receive_data(data: Dictionary)`. Full-screen content never via
  `add_child()`.
- Game data in `.tres` under `data/`, read through the database autoloads
  (`ItemDatabase.get_item(id)`), not with `load()` in game code.
- UI colours from `DesignTokens` ([ui-style.md](ui-style.md)) rather than literal `Color(...)`.
- `@onready var` rather than `get_node()` with string paths; connect signals
  with a `Callable` (`.connect(_on_x)`), not a string.
- `PanelContainer` children use `layout_mode = 2`.

See [architecture.md](architecture.md) for the autoloads, the scene map and
the data flows, and [constants-and-enums.md](constants-and-enums.md) for the
shared enums.

### Changelog

- **2026-12-19** — Created from `QUALITY_RULES.md` and `PROJECT_CONFIG.md`;
  rules the existing code does not follow became conventions instead of
  failures.
