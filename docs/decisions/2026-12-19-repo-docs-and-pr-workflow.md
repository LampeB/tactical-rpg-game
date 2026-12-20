# Docs in the repo, PR workflow with AI reviewers

> Amended by [2026-12-20-claude-merges.md](2026-12-20-claude-merges.md): Claude merges the PRs.

- **Date**: 2026-12-19
- **Decided by**: Thomas (decision 7 of the alpha plan, and "Dans le dépôt"
  on the follow-up card)
- **Status**: accepted
- **Inspired by**: the PonderIn repository workflow

## Context

Three files gave process rules and contradicted each other on when to update
Notion: `CLAUDE.md`, `AGENTS.md` (an agent pipeline whose spec,
`ai_dev_studio.md`, did not exist) and `tools/workflow.yaml`, injected into
every prompt by `tools/prompt_guard.py`. A PostToolUse hook also sent every
edit to GPT-4o and Gemini for review. Design docs lived in Notion, out of
reach of the code review and often stale compared with the code (they
described a branch that was never pushed).

## Decision

1. `AGENTS.md` is the single source of process. `CLAUDE.md` only points to
   it and adds Claude tool notes.
2. Game design and technical docs move from Notion into `docs/`. Notion keeps
   only the task list (with the local cache `.claude/notion_tasks.md`).
3. `docs/decisions/` keeps dated decisions; `PROJECT_STATUS.md` says what is
   delivered, what is next and what is open.
4. A versioned pre-commit hook refuses code changes without a doc change
   (`DOCS_EXEMPT=1` for mechanical work) and checks local Markdown links.
5. Every change goes branch → PR to `main` → AI reviewers (Gameplay/contract,
   GDScript code, Tests/build, plus AI instructions when agent files change)
   → review table in the PR body, checked by CI → merge after two clean
   passes in a row on the head commit and green CI.
6. `tools/workflow.yaml`, `tools/prompt_guard.py` and `tools/review_hook.py`
   are removed, with their hook entries. The confirmation gates of
   `workflow.yaml` (restate the request, list the files, wait for Thomas,
   minimum set of files) move unchanged to `AGENTS.md` "Before
   implementing"; its
   Notion steps are replaced by the repository docs.

Simplifications compared with PonderIn: one engine (Claude) is required, a
Codex row is optional; no size levels; four profiles instead of five.

## Consequences

- See [pr-validation.md](../pr-validation.md) for the rules and
  [AGENTS.md](../../AGENTS.md) for the day-to-day process.
- The Notion documentation pages stay as an archive and are no longer
  updated.
- Bugs and follow-ups found during work go to "Known gaps" in
  `PROJECT_STATUS.md` rather than straight into new Notion tasks; a task is
  marked Done once its PR is merged.
- `QUALITY_RULES.md` and `PROJECT_CONFIG.md` are folded into
  [gdscript-rules.md](../gdscript-rules.md); the May 2026 `ARCHITECTURE.md`
  audit becomes a historical document.
