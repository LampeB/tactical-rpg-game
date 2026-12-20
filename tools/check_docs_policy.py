#!/usr/bin/env python3
"""Docs policy guard (AGENTS.md, "Documentation in every commit").

Refuses a set of changed files that touches code, scenes, data, tools, CI or
configuration without also touching a document, unless DOCS_EXEMPT=1. Also
checks that local links in the changed Markdown files point to existing files.

Usage:
  python tools/check_docs_policy.py --staged          # pre-commit hook
  python tools/check_docs_policy.py --base origin/main  # a whole branch
  python tools/check_docs_policy.py --diff origin/main  # tree diff (CI, shallow clones)
  python tools/check_docs_policy.py --files a.gd b.md   # explicit list
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent

# Changes to these need a doc change in the same commit.
_NEEDS_DOC_SUFFIXES = (
    ".gd", ".tscn", ".tres", ".res", ".gdshader", ".py", ".ps1", ".sh",
    ".yml", ".yaml", ".toml", ".cfg", ".godot", ".json",
)
_NEEDS_DOC_PREFIXES = (".githooks/", ".github/")

# Files that look like code or docs but are neither (caches, generated).
_IGNORED = (
    ".claude/notion_tasks.md",
    ".claude/settings.local.json",
)
_IGNORED_SUFFIXES = (".uid", ".import")

# Markdown link: [text](target). Images too. Skips code spans roughly by
# ignoring fenced blocks below.
_LINK = re.compile(r"!?\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
_FENCE = re.compile(r"^\s*(```|~~~)")


def _norm(path: str) -> str:
    return path.replace("\\", "/").lstrip("/")


def is_doc(path: str) -> bool:
    p = _norm(path)
    if p in _IGNORED:
        return False
    return p.lower().endswith(".md")


def needs_doc(path: str) -> bool:
    p = _norm(path)
    low = p.lower()
    if p in _IGNORED or low.endswith(_IGNORED_SUFFIXES) or is_doc(p):
        return False
    if low.startswith("addons/"):
        return False  # third-party code, updated as a block
    return low.endswith(_NEEDS_DOC_SUFFIXES) or low.startswith(_NEEDS_DOC_PREFIXES)


def broken_links(md_path: Path, text: str, repo: Path = REPO) -> list[str]:
    """Return 'line: target' for each local link that points nowhere."""
    problems: list[str] = []
    in_fence = False
    for lineno, line in enumerate(text.splitlines(), start=1):
        if _FENCE.match(line):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        # Drop inline code spans so `[a](b)` examples are not checked.
        line = re.sub(r"`[^`]*`", "", line)
        for match in _LINK.finditer(line):
            target = match.group(1)
            if re.match(r"^[a-z][a-z0-9+.-]*:", target, re.I) or target.startswith("#"):
                continue  # URL, mailto:, anchor
            file_part = target.split("#", 1)[0]
            if not file_part:
                continue
            if file_part.startswith("/"):
                resolved = repo / file_part.lstrip("/")
            else:
                resolved = (md_path.parent / file_part)
            if not resolved.exists():
                problems.append(f"{lineno}: {target}")
    return problems


def check(paths: list[str], read_text, exempt: bool, repo: Path = REPO) -> list[str]:
    """Return the list of errors for this set of changed paths.

    read_text(path) returns the new content of a changed file, or None if the
    file was deleted.
    """
    errors: list[str] = []
    paths = [_norm(p) for p in paths if p.strip()]
    code = [p for p in paths if needs_doc(p)]
    docs = [p for p in paths if is_doc(p)]
    texts = {doc: read_text(doc) for doc in docs}
    if code and not any(t is not None for t in texts.values()) and not exempt:
        listed = "\n  ".join(code[:15]) + ("\n  ..." if len(code) > 15 else "")
        errors.append(
            "These changes need a documentation update in the same commit "
            "(docs/, PROJECT_STATUS.md, AGENTS.md or another .md):\n  " + listed
            + "\nFor a purely mechanical change, commit with DOCS_EXEMPT=1 "
            "and say why in the commit body."
        )
    for doc in docs:
        text = texts[doc]
        if text is None:
            continue
        for problem in broken_links(repo / doc, text, repo):
            errors.append(f"{doc}:{problem} -> broken local link")
    return errors


def _git(*args: str) -> str:
    return subprocess.run(
        ["git", *args], cwd=REPO, check=True, capture_output=True, text=True,
        encoding="utf-8",
    ).stdout


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--staged", action="store_true", help="check the git index")
    group.add_argument("--base", help="check every change since the merge base with this ref")
    group.add_argument("--diff", help="check the tree difference between this ref and HEAD")
    group.add_argument("--files", nargs="+", help="check these working-tree files")
    args = parser.parse_args(argv)

    if args.staged:
        paths = _git("diff", "--cached", "--name-only", "--diff-filter=ACMRD").splitlines()

        def read_text(p: str) -> str | None:
            try:
                return _git("show", f":{p}")
            except subprocess.CalledProcessError:
                return None  # deleted
    else:
        if args.base:
            paths = _git("diff", "--name-only", f"{args.base}...HEAD").splitlines()
        elif args.diff:
            paths = _git("diff", "--name-only", args.diff, "HEAD").splitlines()
        else:
            paths = args.files

        def read_text(p: str) -> str | None:
            f = REPO / p
            return f.read_text(encoding="utf-8") if f.exists() else None

    exempt = os.environ.get("DOCS_EXEMPT") == "1"
    errors = check(paths, read_text, exempt)
    if errors:
        print("Docs policy (AGENTS.md):", file=sys.stderr)
        for e in errors:
            print(e, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
