#!/usr/bin/env python3
"""Migrate existing item .tres files from the 6-tier to the 9-tier rarity system.

The 9-tier expansion inserts 3 new tiers between the old ones, which shifts the
integer values stored in .tres files for LEGENDARY (4→6) and UNIQUE (5→8).

Old enum:  COMMON=0  MAGIC/UNCOMMON=1  RARE=2  MYTHIC/ELITE=3  LEGENDARY=4  UNIQUE=5
New enum:  COMMON=0  UNCOMMON=1        RARE=2  ELITE=3          ...          LEGENDARY=6  ...  UNIQUE=8

Only rarity=4 and rarity=5 need updating; 0-3 are unchanged.

Usage:
    python tools/migrate_rarity.py           # dry run (show what would change)
    python tools/migrate_rarity.py --apply   # write changes
"""

import os
import re
import sys

DATA_DIR = os.path.join(os.path.dirname(__file__), "..", "data", "items")

MIGRATIONS = {
    4: 6,  # LEGENDARY: old int 4 → new int 6
    5: 8,  # UNIQUE:    old int 5 → new int 8
}

# Matches exactly "rarity = N" or "rarity = N\n" (not mid-word)
RARITY_PATTERN = re.compile(r"\brarity = (\d+)")


def migrate_file(path: str, apply: bool) -> bool:
    with open(path, "r", encoding="utf-8") as f:
        content = f.read()

    changed = False
    new_content = content

    def replace_rarity(m: re.Match) -> str:
        nonlocal changed
        old_val = int(m.group(1))
        if old_val in MIGRATIONS:
            changed = True
            return f"rarity = {MIGRATIONS[old_val]}"
        return m.group(0)

    new_content = RARITY_PATTERN.sub(replace_rarity, content)

    if changed and apply:
        with open(path, "w", encoding="utf-8") as f:
            f.write(new_content)

    return changed


def main() -> None:
    apply = "--apply" in sys.argv
    updated = 0
    skipped = 0

    for root, _dirs, files in os.walk(DATA_DIR):
        for fname in files:
            if not fname.endswith(".tres"):
                continue
            path = os.path.join(root, fname)
            if migrate_file(path, apply):
                rel = os.path.relpath(path, DATA_DIR)
                print(f"{'Updated' if apply else 'Would update'}: {rel}")
                updated += 1
            else:
                skipped += 1

    print(f"\n{'Applied' if apply else 'Dry run'}: {updated} files changed, {skipped} unchanged.")
    if not apply and updated:
        print("Run with --apply to write changes.")


if __name__ == "__main__":
    main()
