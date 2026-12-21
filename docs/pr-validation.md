# Pull request validation

The gate before any merge into `main`. CI checks what is deterministic (GUT
tests, Godot import, review table); AI reviewers look for the judgement
defects CI cannot see. Decided on 2026-12-19
([decision](decisions/2026-12-19-repo-docs-and-pr-workflow.md)), adapted from
the PonderIn workflow.

**Words read by tools.** `tools/check_review_report.py` reads the table header
`Reviewer`, the profile names below and the `X,Y,Z` cells. Reviewer reports
end with `Final verdict: CLEAN` or `Final verdict: BLOCKED`. Change these
words only together with the script and the profiles in `.claude/agents/`.

## The reviewers

Each reviewer reads the diff between the PR branch and `main`, starts without
the author's context, is read-only, and returns a report. It never modifies
the branch.

| Profile (table row) | Agent | Looks for |
| --- | --- | --- |
| `Gameplay/contract` | `reviewer-gameplay` | The change contradicts a decision, the alpha scope, `PROJECT_STATUS.md` or a spec in `docs/`; a doc became wrong or is missing; something a player sees breaks (navigation, save, a screen, the combat loop). |
| `GDScript code` | `reviewer-code` | Errors from [gdscript-rules.md](gdscript-rules.md), wrong layer (autoload, scene, system), duplicated capability, signal or lifecycle mistakes, per-frame cost, dead code left behind. |
| `Tests/build` | `reviewer-tests-build` | Regression, edge case, a broken GUT test or a missing one for new logic, Godot import or export breakage, resource paths and UIDs, CI and hooks, secrets, large or unlicensed files. |
| `AI instructions` | `reviewer-ai-instructions` | Only when the PR changes agent instructions or configuration: weakened or contradictory rule, a decision of Thomas dropped, a reviewer that can be skipped, a hook or permission that gives too much. |

### Required reviewers

The rows a PR needs follow the files it changes (renamed files count under
both names). A PR needs the union over its files:

| Changed path | Required profiles |
| --- | --- |
| `docs/…` or any other `.md` | Gameplay/contract |
| `tests/…` | GDScript code, Tests/build |
| `tools/…`, `.github/…`, `.githooks/…` | GDScript code, Tests/build |
| anything else (game code, scenes, data, assets, `project.godot`) | Gameplay/contract, GDScript code, Tests/build |
| `AGENTS.md`, `CLAUDE.md`, `.claude/…`, `.codex/…`, `.agents/…`, `.mcp.json`, `docs/pr-validation.md`, `tools/check_review_report.py` and its test, `.github/workflows/*`, `.githooks/pre-commit`, `tools/check_docs_policy.py` | AI instructions, on top of the rows above |

`.claude/notion_tasks.md` is a task cache: it needs no reviewer of its own.
If the list of changed files is unknown, all four profiles are required.
`python tools/check_review_report.py --required-for <files...>` prints the
rows for a list of files.

## Report format

Each finding has exactly one type:

- **Blocker**: the change does not do what was asked, breaks normal play or a
  tool, loses or corrupts data (saves), or exposes a secret.
- **Important**: a real bug in normal use with a concrete scenario (who does
  what, what goes wrong), a regression, or a doc changed by the PR that would
  make someone do the wrong thing.
- **Suggestion**: everything else, never blocking: missing test for a branch
  that works, wording, hardening, a convention of
  [gdscript-rules.md](gdscript-rules.md) not followed in new code without a
  bug, a doc the PR does not touch.

Before writing Blocker or Important, check the fact in the code and give the
scenario; without both, it is a Suggestion. PRs are written in good faith by
Thomas's sessions: do not assume an author trying to fool a check. Do not
report what the PR lists as a known limit, nor undo a fix requested by an
earlier pass.

```text
Reviewer: <profile>
Commit read: <full SHA>

- Type: Blocker | Important | Suggestion
  Location: <file:line or scenario>
  Evidence and risk: <checkable finding>
  Expected fix: <precise action>

Areas examined: <one line>
Limits: <one line>

Final verdict: BLOCKED | CLEAN
```

`BLOCKED` as soon as there is one Blocker or Important finding; `CLEAN` means
none (Suggestions allowed). A report fits in about forty lines: each
Suggestion on one line, no summary of the diff.

## Review loop

A **pass** = every required reviewer reads **the same commit**, in parallel,
each in a fresh sub-agent. No fix before all the reports of the pass are in.
Then the author fixes every Blocker and Important finding of the pass in one
change, and the next pass reads the new commit.

```text
PR commit → reports of all required reviewers → one fix of all Blocker/Important
  → next pass on the new commit
  (pass with no Blocker/Important: no change, a second pass reads the same commit)
  → merge after two clean passes in a row on the head commit
```

- Two clean passes in a row on the same final commit are required: the
  second one does not rely on the first. Running the reviewers again on the
  same commit until two come back clean is forbidden: a finding on a commit
  is fixed by a new commit.
- Any new commit restarts the count, an update from `main` included.
- At most 10 passes (`P1` to `P10`) per PR. If they are not enough, the PR is
  closed with a report and Thomas decides what comes next.

## Review table

The PR description **opens** with the table (only blank lines or single-line
HTML comments before it):

```text
| Reviewer | P1 (37b8e504c1d0e2f3a4b5c6d7e8f9a0b1c2d3e4f5) | P2 (d9cc2271a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7) | P3 (d9cc2271a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7) |
|---|---|---|---|
| Gameplay/contract | 0,1,2 | 0,0,1 | 0,0,1 |
| GDScript code | 1,0,0 | 0,0,0 | 0,0,0 |
| Tests/build | 0,0,3 | 0,0,0 | 0,0,0 |
```

- One row per required profile. A row may carry ` (Claude)` or ` (Codex)`
  after the profile when a second engine is used; each required profile needs
  at least one row, and every row present is checked.
- One column per pass, `P<n> (<full 40-character SHA>)`, from `P1`, without
  gaps.
- Each cell is `X,Y,Z` (Blockers, Important, Suggestions), or `n/a` for a
  reviewer that was not required yet at that pass (never in the last two
  columns).
- **Merge allowed** only if the last two columns are consecutive passes on the
  PR head SHA, every cell in them is `0,0,Z`, and no earlier pass on that same
  SHA has a Blocker or Important finding.

Below the table, the PR body gives the base, the Blocker and Important
findings of earlier passes with their fix, and the Suggestions kept for
Thomas.

## Merge conditions

On the final commit:

1. two clean passes in a row in the review table;
2. CI green: `PR / Tests` (Godot import, GUT, tools tests, doc links, docs
   policy on the whole PR) and the `PR / Review report` commit status at
   `success` (`pending` is not green, even though the job that sets it,
   `Review report (sets the status)`, is then green);
3. PR conversations resolved.

These conditions only bind if `main` is protected on GitHub: a ruleset (or
branch protection) on `main` that requires a pull request, requires the
`PR / Tests` check and the `PR / Review report` commit status, each with
**GitHub Actions** as its expected source (not "any source", or anyone with
write access could post the status by hand), and blocks force pushes and
deletion. Thomas sets it in the repository settings (Settings → Rules →
Rulesets); until then the gate is an instruction only.

Claude merges, not Thomas ([decision](decisions/2026-12-20-claude-merges.md)),
and without asking him for a go
([decision](decisions/2026-12-21-merge-without-asking.md)): once the
conditions above hold on the head commit, the session that prepared the PR
merges it with a merge commit. No PR is put on hold: the policy is fail fast,
and a problem found after a merge is handled by a revert or a new fix PR
([decision](decisions/2026-12-22-fail-fast-no-held-pr.md)). Claude never
merges a PR whose conditions are not met, even if asked. Until the
ruleset exists, the merging session checks right before the merge that, on
the head SHA, the `PR / Review report` status is `success` and the
`PR / Tests` check passed.

## Executable safeguards

| Where | What |
| --- | --- |
| `.githooks/pre-commit` | `tools/check_docs_policy.py --staged`: doc update and local links. Enable with `git config core.hooksPath .githooks`. |
| `.github/workflows/tests.yml` | Godot 4.6 headless import, GUT suite, Python tools tests, local links of every doc, docs policy on the PR's tree diff with `main`. |
| `.github/workflows/review-report.yml` | `tools/check_review_report.py` on the PR description and head SHA; sets the `PR / Review report` commit status. |
| `.claude/settings.json` | Claude hook `tools/gdscript_check.py` after each edit (column-0 statements). |

The review-report check runs on `pull_request`, with the script taken from
the tip of `main` (the PR's own copy only while `main` has none, on a 404), so a PR cannot lower its own requirements; the workflow
file itself comes from the PR, which is why `.github/` changes are reviewed.

`PR / Review report` is a **commit status** on the head commit, not the
result of the workflow job. Each run first sets it to `pending` ("Checking the
review table"), then to `success` when the table allows the merge, or leaves
it `pending` with the first reason as its description when the checker
refuses the table, which is the normal state right after every push. Only
when the check cannot run (the checker cannot be fetched, crashes, or the run
is cancelled) does the job fail, and the status is then set to `error`. So a
table that waits for its passes no longer sends a "workflow failed" email.
A ruleset must require the `PR / Review report` status context with GitHub
Actions as its source, not the job `Review report (sets the status)`, which is
green whenever the check ran. The workflow tells a refusal from a crash by the
checker's exit code 1 together with its first stderr line, `Review table
refused`: keep that line as it is. The
status needs a token that can write statuses, so a PR from a fork would fail
the job instead.

### Changelog

- **2026-12-19** — Created.
- **2026-12-20** — Claude merges after Thomas's go for each PR ([decision](decisions/2026-12-20-claude-merges.md)).
- **2026-12-21** — `PR / Review report` becomes a commit status that stays pending, instead of a failing job, until the table allows the merge (no more failure emails on every push).
- **2026-12-21** — Claude merges without asking Thomas for a go ([decision](decisions/2026-12-21-merge-without-asking.md)).
- **2026-12-22** — Fail fast: no PR on hold; revert or fix PR after a merge ([decision](decisions/2026-12-22-fail-fast-no-held-pr.md)).
