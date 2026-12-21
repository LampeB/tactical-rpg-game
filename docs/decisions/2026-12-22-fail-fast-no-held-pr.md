# Fail fast: no PR on hold, fix forward

- **Date**: 2026-12-22
- **Decided by**: Thomas ("Non. La politique, c'est fail fast, donc
  normalement, les PR, on les envoie sur main. Si jamais il y a des soucis,
  des trucs, soit en reverse, soit on fait des nouvelles PR de fixe. Mais on
  met pas de PR en attente.")
- **Status**: accepted. Overrides the "hold" convention of
  [2026-12-21-merge-without-asking.md](2026-12-21-merge-without-asking.md).

## Context

The 2026-12-21 decision added, as a workflow convention, that Thomas could
ask Claude to hold a PR. Thomas does not want PRs on hold.

## Options considered

- Keep the possibility of holding a PR (2026-12-21 convention).
- Fail fast: no PR on hold; a problem found after a merge is handled by a
  revert or a new fix PR (chosen).

## Decision

PRs are not put on hold: they go to `main` as soon as they can. A problem
found after a merge is handled by reverting the merge or by a new fix PR.
As a workflow convention (not Thomas's words), the merge conditions
themselves are unchanged and Claude still never merges a PR that does not
meet them.

## Consequences

- `AGENTS.md` and `docs/pr-validation.md` drop "unless he asked to hold that
  PR" and say that problems after a merge are fixed by a revert or a fix PR.
- A revert is itself a PR, reviewed and merged like any other.
