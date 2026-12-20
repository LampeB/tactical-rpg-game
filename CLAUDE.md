# Tactical RPG — Claude notes

**Read [`AGENTS.md`](AGENTS.md) first: it is the single source of process
(docs as contract, PR and review workflow, Notion tasks, what never to do
without being asked).** This file only adds notes specific to Claude Code.

## Notion tools

Notion holds tasks only (see `AGENTS.md`). Use the Claude connector tools
(`mcp__claude_ai_Notion__*` or `mcp__Notion__*`, depending on the client), not
the local `mcp__notion__API-*` server from `.mcp.json`, whose token is not
valid.

## Reviewers

The PR reviewer profiles are sub-agents in `.claude/agents/`
(`reviewer-gameplay`, `reviewer-code`, `reviewer-tests-build`,
`reviewer-ai-instructions`). Launch each one with the Agent tool on the PR
diff, in parallel, with a fresh context; see
[`docs/pr-validation.md`](docs/pr-validation.md).

## Godot MCP — visual verification bridge (since 2026-10-24)

This project has the `godot-mcp` server wired up (hybridindie,
v2026.10.20.1). It lets Claude see the editor and the running game, inject
input and read debug output.

### The critical constraint: one holder

There is exactly one Godot editor. Two agents calling
`godot_runtime_play_scene` at the same time fight over the debugger session,
the runtime probe drops, and recovery needs a manual editor restart.

- Only one agent at a time may use the `runtime` / `input` / `testing`
  toolsets.
- Other agents work on things checkable another way: Python generation, GUT
  tests, static analysis, data or resource edits.
- Every task page states whether it needs the bridge. Honour it.
- If the bridge is busy, do not "just try it".

### Protocol (mandatory order)

1. `godot_health_check`: confirm `bridge_connected: true` (editor open).
2. `godot_list_toolsets`: only `core` and `inspection` are on by default.
3. `godot_enable_toolset("<category>")`: a comma-separated list or a bundle
   (`author` / `playtest` / `ship`).
4. Only then call the tools. A gated tool fails with
   `Tool '<name>' is not enabled`.

Mutating tools accept `dry_run=True`; destructive ones require `confirm=True`.

### Setup already done — do not redo

- Addon tracked at `addons/godot_mcp/`, enabled in `project.godot`.
- `MCPRuntimeProbe` registered last in the `[autoload]` list.
- Server registered under both `e:/` and `E:/` project keys in `.claude.json`
  (Windows drive-letter case creates two entries).

### Gotchas

- A play/stop/play cycle exhausts the debugger session cap →
  `probe is not connected`. Retrying is useless; Thomas must restart the
  editor.
- A newly registered probe autoload only works in play sessions after an
  editor restart.
- `dungeon_world.tscn` builds its rooms at runtime, so the editor 3D viewport
  is empty; only a running capture shows the dungeon.
- The editor screenshot also shows the Sortie / Débogueur panels: a usable
  diagnostic channel without a play session.

## Headless runs in a cloud session

- Import: `godot --headless --path . --import`.
- Rendering without a GPU: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
  GALLIVM_PERF=no_aos_sampling LP_NUM_THREADS=0 xvfb-run -a godot --path . ...`.
