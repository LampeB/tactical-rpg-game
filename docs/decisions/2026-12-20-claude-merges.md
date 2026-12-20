# Claude merges the pull requests

- **Date**: 2026-12-20
- **Decided by**: Thomas ("C'est toi qui merge, c'est pas moi ? [...] J'ai
  jamais mergé une seule PR", then "Oui, fusionne-la" for PR 1)
- **Status**: accepted. Amends
  [2026-12-19-repo-docs-and-pr-workflow.md](2026-12-19-repo-docs-and-pr-workflow.md).

## Context

The first version of [pr-validation.md](../pr-validation.md) said Thomas
merges every PR. Thomas has never merged a PR and expects Claude to do it.

## Decision

Once a PR meets the merge conditions (two clean review passes in a row on the
head commit, CI green, conversations resolved), the session that prepared it
asks Thomas for the go on that PR and merges it. Merging with a merge
commit (not squash or rebase) is a convention of the workflow, not part of
Thomas's words.

## Consequences

- `AGENTS.md` and `docs/pr-validation.md` say so; merging a PR that does not
  meet the conditions stays forbidden.
- Tasks are marked Done in Notion once their PR is merged.
