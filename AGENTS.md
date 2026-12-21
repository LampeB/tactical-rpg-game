# Tactical RPG — operating instructions for agents

This is the single source of process for every AI agent working in this
repository (Claude Code, Codex or any other). `CLAUDE.md` only points here and
adds tool notes. If another file gives process rules that contradict this one,
this file wins; report the contradiction.

## Documentation is the contract

Before proposing, designing, implementing or reviewing a change:

1. read [`PROJECT_STATUS.md`](PROJECT_STATUS.md): the alpha goal, the current
   phase, what is delivered and the open questions;
2. read the portal [`docs/README.md`](docs/README.md), then the documents it
   links that match the change;
3. read the decisions in [`docs/decisions/`](docs/decisions/) that apply.

The repository documentation is the source of truth for game design,
architecture, data rules, tests and alpha scope. Do not silently replace a
documented decision with an assumption, an old Notion page, a mockup or a
previous conversation.

If a change needs a decision that is missing, ambiguous or contradicts the
docs:

1. say so and ask Thomas for the decision;
2. do not invent the answer to unblock yourself;
3. once answered, write it down (a new file in `docs/decisions/`, the matching
   spec, and `PROJECT_STATUS.md` if the delivery state changes) in the same
   commit as the work.

### Source hierarchy

1. `PROJECT_STATUS.md`: what is delivered, what is next, what is open.
2. `docs/decisions/`: dated decisions by Thomas. A later decision overrides an
   earlier one.
3. `docs/README.md` and the specification it points to for the area.
4. Code and tests: evidence of the current behaviour. When a spec is stale,
   fix the spec in the same PR.
5. Historical files (marked "Historical" at the top), Notion pages, old
   audits: context only, never authoritative alone.

## Alpha scope freeze

Until the alpha ships, no new system: only finish, connect and fill what
exists. A new idea goes into the "After the alpha" list of
`PROJECT_STATUS.md`, not into code. The scope table is in
[`docs/decisions/2026-12-19-alpha-plan.md`](docs/decisions/2026-12-19-alpha-plan.md).

## Documentation in every commit

- The versioned pre-commit hook (`.githooks/pre-commit`, which runs
  `tools/check_docs_policy.py --staged`) rejects a commit that changes code,
  scenes, data, tools, CI or configuration without also changing a document
  (`docs/`, `PROJECT_STATUS.md`, `AGENTS.md`, `README.md` or another `.md`).
  It also checks that local Markdown links in staged docs point to real files.
- Install it once per clone: `git config core.hooksPath .githooks`.
- `DOCS_EXEMPT=1 git commit ...` is only for a genuinely mechanical change
  (formatting, a test repair, a typo, an asset re-export with no behaviour
  change). Say why in the commit body.
- Update the canonical spec of the area, not just a changelog line. When a
  doc page changes meaning, add a line to its `Changelog` section at the
  bottom (`- **YYYY-MM-DD** — what changed`).

## Branches, pull requests and review

No direct commit on `main`. Every change goes:

```text
branch → commits (hook) → PR to main → AI reviewers → review table → CI green → merge
```

The full rules are in [`docs/pr-validation.md`](docs/pr-validation.md). In
short:

- reviewers are read-only sub-agents with a fresh context, defined in
  `.claude/agents/`: Gameplay/contract, GDScript code, Tests/build, and AI
  instructions when the PR touches agent instructions or configuration;
- each report ends with `Final verdict: CLEAN` or `Final verdict: BLOCKED`,
  with findings typed `Blocker`, `Important` or `Suggestion`;
- the PR body opens with the review table; the review-report workflow reads
  it and sets the `PR / Review report` commit status (`pending` while the
  table does not allow the merge; only `success` counts as green, not the
  green job that sets it);
- merge needs two clean passes in a row on the head commit, CI green and the
  PR conversations resolved. Any new commit restarts the count;
- Claude merges, with a merge commit, as soon as those conditions hold on
  the head commit, without asking Thomas for a go
  ([decision](docs/decisions/2026-12-21-merge-without-asking.md)). No PR is
  put on hold: the policy is fail fast, and a problem found after a merge is
  handled by a revert or a new fix PR
  ([decision](docs/decisions/2026-12-22-fail-fast-no-held-pr.md)). Claude
  never merges a PR whose conditions are not met, even if asked. Until the `main` ruleset exists, the merging session
  checks right before the merge that, on the head SHA, the `PR / Review
  report` status is `success` and the `PR / Tests` check passed.

## Tasks (Notion)

Notion only keeps the task list. Design docs, decisions and status live in the
repository.

- Tasks database data source: `fe3e9c59-0d0b-4072-a5ee-96051dc534b9`
  (root page `3147700f-d0fb-8147-85dc-e1bb6aba4513`).
- Columns: `Name`, `Status` (Todo, In Progress, Done, Canceled, OnHold),
  `Category` (UI, Items, Combat, World, Audio, Story, Gamepad, Localisation,
  QoL, Map Editor, Prerequisites, Terrain, Cleanup), `Priority`, `Date`.
- Notion search only returns about ten results per query, so the local cache
  [`.claude/notion_tasks.md`](.claude/notion_tasks.md) is the quick reference:
  read it first, fetch a task by its id for details. Keep it in sync with
  every status change (move the row, keep tables sorted by name, update the
  `Total tasks` and `Last updated` header lines).
- Without being asked, the only Notion write allowed is setting a task to
  In Progress when you start it (or creating it In Progress if none exists).
  The session that prepared a PR marks its tasks Done once the PR is merged,
  or when Thomas asks.
- A bug or follow-up found during work goes under "Known gaps" in
  `PROJECT_STATUS.md` (in the same PR), or becomes a Notion Todo task when
  Thomas asks.
- Never write design documentation or changelogs to Notion any more.

## Before implementing

Carried over from the former `tools/workflow.yaml` (2026-12-19):

1. Restate in 2–3 sentences what you understood the request to mean, and
   wait for Thomas's explicit confirmation before going on.
2. List exactly which files you plan to create or change, and why, and wait
   for his explicit confirmation before writing any plan or code.
3. For a fix, state the minimum set of files needed; touch nothing else
   without asking.

## Never without being asked

- Commit, push or open a PR unless Thomas explicitly asks for it.
- Rewrite Git history, force-push, or delete a branch.
- Create or change a commit status or check run by hand (`gh api
  .../statuses`, `.../check-runs`): only CI sets them.
- Spend money (paid APIs such as the VoxelGen API agent).
- Commit a secret: `.mcp.json`, `.codex/config.toml`,
  `.claude/settings.local.json`, `.env` are local only and ignored.
- Commit third-party assets you do not have the rights to.

## Godot

- Engine: Godot 4.6, GDScript, Forward+ renderer. 23 autoloads; the
  `MCPRuntimeProbe` autoload must stay last.
- Tests: GUT, `godot --headless --path . -s addons/gut/gut_cmdln.gd
  -gconfig=res://tests/.gutconfig.json`. After adding a `class_name`, run
  `godot --headless --path . --import` once first.
- GDScript rules: [`docs/gdscript-rules.md`](docs/gdscript-rules.md).
- Do not touch `scenes/battle/`, `scripts/systems/combat*` or the cinematic
  camera unless the task explicitly names them: combat is the most fragile
  area.
- The Godot MCP bridge (see `CLAUDE.md`) has a single holder: only one agent
  at a time may run or drive the game through it, whatever the agent.
- Assets come from VoxelGen (`LampeB/voxelgen`) as `.glb`; see
  [`docs/architecture.md`](docs/architecture.md).

## Language

Thomas writes in French: answer him in French. Code, comments, commit
messages, docs and PR descriptions are in English. His Godot editor is in
French: give editor menu paths in French (`Projet` → **Paramètres du projet**).
