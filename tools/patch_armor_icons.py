#!/usr/bin/env python3
"""Patch broken armor icon paths in generated .tres files.

The generator used placeholder paths like helmet_common.png, chestplate_common.png,
boots_common.png. Real sprites are per-weight-class: cloth_helmet.png, chain_boots.png, etc.

Usage:
    python tools/patch_armor_icons.py           # dry run
    python tools/patch_armor_icons.py --apply   # write changes
"""

import os
import re
import sys

ARMOR_DIR = os.path.join(os.path.dirname(__file__), "..", "data", "items", "armor")
BASE_URL = "res://assets/sprites/items/"

# Map armor_id prefix -> correct sprite filename (no extension)
SPRITE_MAP = {
    "cloth_helmet":      "cloth_helmet",
    "leather_helmet":    "leather_helmet",
    "chain_helmet":      "chain_helmet",
    "plate_helmet":      "plate_helmet",
    "cloth_chestplate":  "cloth_chestplate",
    "leather_chestplate":"leather_chestplate",
    "chain_chestplate":  "chain_chestplate",
    "plate_chestplate":  "plate_chestplate",
    "cloth_gloves":      "cloth_gloves",
    "leather_gloves":    "leather_gloves",
    "chain_gloves":      "chain_gloves",
    "plate_gloves":      "plate_gloves",
    "cloth_legs":        "cloth_boots",      # no cloth_legs sprite — use boots
    "leather_legs":      "leather_legs",
    "chain_legs":        "chain_boots",      # no chain_legs sprite — use boots
    "plate_legs":        "plate_legs",
    "cloth_boots":       "cloth_boots",
    "leather_boots":     "leather_boots",
    "chain_boots":       "chain_boots",
    "plate_boots":       "plate_boots",
}

BROKEN_PATHS = {
    f"{BASE_URL}helmet_common.png",
    f"{BASE_URL}chestplate_common.png",
    f"{BASE_URL}boots_common.png",
}

RARITY_SUFFIXES = [
    "_common", "_uncommon", "_rare", "_elite",
    "_superior", "_epic", "_legendary", "_ascended", "_unique",
]

apply = "--apply" in sys.argv
mode = "APPLYING" if apply else "DRY RUN"
print(f"=== {mode} ===\n")

patched = 0
skipped = 0
unknown = 0

for fname in sorted(os.listdir(ARMOR_DIR)):
    if not fname.endswith(".tres"):
        continue
    fpath = os.path.join(ARMOR_DIR, fname)
    with open(fpath, "r", encoding="utf-8") as f:
        content = f.read()

    # Only process files that have a broken path
    if not any(bp in content for bp in BROKEN_PATHS):
        skipped += 1
        continue

    # Derive armor_id from filename: strip rarity suffix + .tres
    stem = fname[:-5]  # remove .tres
    armor_id = stem
    for suffix in RARITY_SUFFIXES:
        if stem.endswith(suffix):
            armor_id = stem[: -len(suffix)]
            break

    sprite = SPRITE_MAP.get(armor_id)
    if sprite is None:
        print(f"  UNKNOWN armor_id '{armor_id}' in {fname} — skipping")
        unknown += 1
        continue

    correct_path = f"{BASE_URL}{sprite}.png"

    # Replace all broken paths with the correct one
    new_content = content
    for bp in BROKEN_PATHS:
        new_content = new_content.replace(bp, correct_path)

    if new_content == content:
        skipped += 1
        continue

    print(f"  PATCH: {fname}  ->  {sprite}.png")
    if apply:
        with open(fpath, "w", encoding="utf-8") as f:
            f.write(new_content)
    patched += 1

print(f"\n{'Patched' if apply else 'Would patch'}: {patched} files")
print(f"Skipped (no broken path): {skipped}")
if unknown:
    print(f"Unknown armor_id (manual check needed): {unknown}")
if not apply:
    print("\nRun with --apply to write changes.")
