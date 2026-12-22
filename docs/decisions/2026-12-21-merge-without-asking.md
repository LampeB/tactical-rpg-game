# Claude merges without asking for a go

> Amended by [2026-12-22-fail-fast-no-held-pr.md](2026-12-22-fail-fast-no-held-pr.md): no PR is put on hold.

- **Date**: 2026-12-21
- **Decided by**: Thomas ("Arrête de me demander si tu dois merger des PR.
  Je veux que tu merges les PR tout seul, donc si tu me demandes à chaque
  fois si tu dois merger une PR, ça va contre le truc.")
- **Status**: accepted. Overrides the "go" part of
  [2026-12-20-claude-merges.md](2026-12-20-claude-merges.md).

## Context

Since 2026-12-20, Claude merged a PR only after asking Thomas for a go on
that PR, once the merge conditions held. Thomas does not want to be asked.

## Options considered

- Keep asking for a go on each PR (the 2026-12-20 rule).
- Merge without asking once the merge conditions hold (chosen).

## Decision

Once a PR meets the merge conditions on its head commit (two clean review
passes in a row, CI green, conversations resolved), the session that prepared
it merges it without asking Thomas. As workflow conventions (not Thomas's
words), the merge conditions themselves are unchanged, Claude still never
merges a PR that does not meet them, even if asked, and merging still uses
a merge commit.

## Consequences

- `AGENTS.md` and `docs/pr-validation.md` drop the go.
- As a workflow convention (not Thomas's words), Thomas can still ask Claude
  to hold a given PR; then Claude waits until he releases it.
- As a workflow convention (not Thomas's words), with the per-PR go gone and
  no `main` ruleset yet, the merging session checks the `PR / Review report`
  status and the `PR / Tests` check on the head SHA right before merging.
- Opening a PR still needs Thomas to ask for the work, as before
  (`AGENTS.md`, "Never without being asked").
