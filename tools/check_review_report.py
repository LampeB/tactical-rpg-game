#!/usr/bin/env python3
"""Check the review table of a pull request (docs/pr-validation.md).

  python tools/check_review_report.py --head-sha <sha> --body-env PR_BODY \
      [--changed-files files.txt]
  python tools/check_review_report.py --required-for a.gd docs/x.md

Exit code 0 when the table allows the merge, 1 otherwise (reasons on stderr).
"""
from __future__ import annotations

import argparse
import os
import re
import sys
from dataclasses import dataclass, field

GAMEPLAY = "Gameplay/contract"
CODE = "GDScript code"
TESTS = "Tests/build"
AI = "AI instructions"
PROFILES = (GAMEPLAY, CODE, TESTS, AI)
ENGINES = ("Claude", "Codex")
MAX_PASSES = 10

_AI_FILES = {
    "agents.md", "claude.md", ".mcp.json", "docs/pr-validation.md",
    "tools/check_review_report.py", "tools/test_check_review_report.py",
    ".githooks/pre-commit", "tools/check_docs_policy.py",
}
_AI_FOLDERS = (".claude/", ".codex/", ".agents/")
_NO_REVIEW = {".claude/notion_tasks.md"}

_SHA = re.compile(r"^[0-9a-f]{40}$")
_COLUMN = re.compile(r"^P(\d+) \(([0-9a-f]{40})\)$")
_CELL = re.compile(r"^(\d+),(\d+),(\d+)$")
_COMMENT = re.compile(r"^ {0,3}<!--.*-->\s*$")


def _norm(path: str) -> str:
    return path.strip().replace("\\", "/").lstrip("/").lower()


def required_profiles(paths: list[str] | None) -> set[str]:
    """Profiles a PR needs for these changed files (None or [] = unknown)."""
    if not paths:
        return set(PROFILES)
    needed: set[str] = set()
    for raw in paths:
        p = _norm(raw)
        if not p or p in _NO_REVIEW:
            continue
        if p in _AI_FILES or p.startswith(_AI_FOLDERS + (".github/workflows/",)) or p.rsplit("/", 1)[-1] in (
            "agents.md", "claude.md"
        ):
            needed.add(AI)
        if p.startswith("docs/") or p.endswith(".md"):
            needed.add(GAMEPLAY)
            if p.startswith(("tests/", "tools/", ".github/", ".githooks/")):
                needed.update((CODE, TESTS))
        elif p.startswith(("tests/", "tools/", ".github/", ".githooks/")):
            needed.update((CODE, TESTS))
        else:
            needed.update((GAMEPLAY, CODE, TESTS))
    return needed


@dataclass
class Table:
    columns: list[tuple[int, str]] = field(default_factory=list)  # (pass, sha)
    rows: dict[str, list[str]] = field(default_factory=dict)  # row name -> cells


def _split_row(line: str) -> list[str]:
    inner = line.strip()
    if not (inner.startswith("|") and inner.endswith("|")):
        raise ValueError(f"table line must start and end with '|': {line!r}")
    return [c.strip() for c in inner[1:-1].split("|")]


def parse_table(body: str) -> Table:
    lines = body.replace("\r\n", "\n").split("\n")
    i = 0
    while i < len(lines) and (not lines[i].strip() or _COMMENT.match(lines[i])):
        i += 1
    if i == len(lines) or not lines[i].startswith("|"):
        raise ValueError("the description must open with the review table")
    header = _split_row(lines[i])
    if header[0] != "Reviewer":
        raise ValueError("the first header cell must be 'Reviewer'")
    table = Table()
    for title in header[1:]:
        m = _COLUMN.match(title)
        if not m:
            raise ValueError(f"bad pass column {title!r}: expected 'P<n> (<40-char SHA>)'")
        table.columns.append((int(m.group(1)), m.group(2)))
    i += 1
    if i == len(lines) or not re.match(r"^\|(\s*:?-+:?\s*\|)+\s*$", lines[i]):
        raise ValueError("the header must be followed by a separator line")
    i += 1
    while i < len(lines) and lines[i].strip():
        if not lines[i].startswith("|"):
            raise ValueError(f"table line must start with '|' in column 1: {lines[i]!r}")
        cells = _split_row(lines[i])
        name, values = cells[0], cells[1:]
        if len(values) != len(table.columns):
            raise ValueError(f"row {name!r} has {len(values)} cells for {len(table.columns)} passes")
        if name in table.rows:
            raise ValueError(f"row {name!r} appears twice")
        table.rows[name] = values
        i += 1
    for rest in lines[i:]:
        if re.match(r"^\s*(>\s*)*\|\s*Reviewer\s*\|", rest):
            raise ValueError("a second review table follows the first one")
    return table


def _row_profile(name: str) -> str | None:
    for profile in PROFILES:
        if name == profile:
            return profile
        for engine in ENGINES:
            if name == f"{profile} ({engine})":
                return profile
    return None


def _cell(value: str) -> tuple[int, int, int] | None:
    """(blockers, important, suggestions), or None for n/a."""
    v = value
    for mark in ("**", "__"):
        if v.startswith(mark) and v.endswith(mark) and len(v) > 4:
            v = v[2:-2]
    if v == "n/a":
        return None
    m = _CELL.match(v)
    if not m:
        raise ValueError(f"bad cell {value!r}: expected 'X,Y,Z' or 'n/a'")
    return int(m.group(1)), int(m.group(2)), int(m.group(3))


def check(body: str, head_sha: str, changed: list[str] | None) -> list[str]:
    errors: list[str] = []
    head_sha = head_sha.strip().lower()
    if not _SHA.match(head_sha):
        return [f"head SHA {head_sha!r} is not a full 40-character SHA"]
    try:
        table = parse_table(body)
    except ValueError as exc:
        return [str(exc)]

    numbers = [n for n, _ in table.columns]
    if numbers != list(range(1, len(numbers) + 1)):
        errors.append(f"passes must be P1, P2, ... in order without gaps, got {numbers}")
    if len(numbers) > MAX_PASSES:
        errors.append(f"more than {MAX_PASSES} passes: the PR must stop (docs/pr-validation.md)")
    if len(table.columns) < 2:
        errors.append("at least two passes are needed")

    present: set[str] = set()
    for name in table.rows:
        profile = _row_profile(name)
        if profile is None:
            errors.append(f"unknown reviewer row {name!r}; known: {', '.join(PROFILES)}")
        else:
            present.add(profile)
    for profile in sorted(required_profiles(changed) - present):
        errors.append(f"missing row for required reviewer {profile!r}")

    parsed: dict[str, list[tuple[int, int, int] | None]] = {}
    for name, values in table.rows.items():
        try:
            parsed[name] = [_cell(v) for v in values]
        except ValueError as exc:
            errors.append(f"row {name!r}: {exc}")
    if errors:
        return errors

    last_two = range(len(table.columns) - 2, len(table.columns))
    for col in last_two:
        n, sha = table.columns[col]
        if sha != head_sha:
            errors.append(f"pass P{n} reads {sha}, not the PR head {head_sha}")
        for name, cells in parsed.items():
            cell = cells[col]
            if cell is None:
                errors.append(f"row {name!r}: 'n/a' is not allowed in the last two passes (P{n})")
            elif cell[0] or cell[1]:
                errors.append(
                    f"row {name!r}: P{n} has {cell[0]} Blocker and {cell[1]} Important finding(s)"
                )
    for col in range(0, len(table.columns) - 2):
        n, sha = table.columns[col]
        if sha != head_sha:
            continue
        for name, cells in parsed.items():
            cell = cells[col]
            if cell is not None and (cell[0] or cell[1]):
                errors.append(
                    f"P{n} found a Blocker or Important finding on the head commit "
                    f"(row {name!r}): fix it with a new commit, do not re-run the reviewers"
                )
    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--head-sha")
    parser.add_argument("--body-env", help="environment variable holding the PR body")
    parser.add_argument("--body-file", help="file holding the PR body")
    parser.add_argument("--changed-files", help="file with one changed path per line")
    parser.add_argument("--required-for", nargs="*", help="print the rows these files need")
    args = parser.parse_args(argv)

    if args.required_for is not None:
        needed = required_profiles(args.required_for)
        for profile in PROFILES:
            if profile in needed:
                print(profile)
        return 0

    if not args.head_sha or not (args.body_env or args.body_file):
        parser.error("--head-sha and --body-env or --body-file are required")
    if args.body_env:
        body = os.environ.get(args.body_env, "")
    else:
        with open(args.body_file, encoding="utf-8") as fh:
            body = fh.read()
    changed: list[str] | None = None
    if args.changed_files:
        with open(args.changed_files, encoding="utf-8") as fh:
            changed = [line.strip() for line in fh if line.strip()] or None

    errors = check(body, args.head_sha, changed)
    if errors:
        # The review-report workflow matches this first line and the "- "
        # reason lines to tell a refusal from a crash: keep their wording.
        print("Review table refused (docs/pr-validation.md, 'Review table'):", file=sys.stderr)
        for e in errors:
            print(f"- {e}", file=sys.stderr)
        return 1
    print("Review table OK: two clean passes on the head commit.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
