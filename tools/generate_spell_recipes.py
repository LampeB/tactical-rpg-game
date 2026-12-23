#!/usr/bin/env python3
"""Write data/spell_recipes.tres: which item and which gems make each spell.

Edit RECIPES, then run: python tools/generate_spell_recipes.py
Rules: docs/spell-recipes.md. Steps of a line go from the weakest to the strongest.
"""

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "data" / "spell_recipes.tres"

# Enums.EquipmentCategory
SWORD, MACE, BOW, STAFF, DAGGER, SHIELD, AXE = range(7)

# (line, item categories, [(skill, {gem family: count}), ...])
RECIPES = [
    ("fire_bolt", [STAFF], [
        ("fire_bolt", {"fire": 1}), ("fire_bolt_ii", {"fire": 2}), ("fire_bolt_iii", {"fire": 3})]),
    ("ice_shard", [STAFF], [
        ("ice_shard", {"ice": 1}), ("ice_shard_ii", {"ice": 2}), ("ice_shard_iii", {"ice": 3})]),
    ("thunder_bolt", [STAFF], [("thunder_bolt", {"thunder": 1})]),
    ("chain_lightning", [STAFF], [("chain_lightning", {"thunder": 2, "fire": 1})]),
    ("explosion", [STAFF], [("explosion", {"fire": 2, "megummy": 1})]),
    ("heal", [STAFF], [
        ("heal_minor", {"mystic": 1}), ("heal_light", {"mystic": 1, "precision": 1}),
        ("heal_moderate", {"mystic": 2, "precision": 1}), ("heal_major", {"mystic": 2, "precision": 2}),
        ("heal_superior", {"mystic": 3, "precision": 2})]),
    ("slash", [SWORD], [
        ("slash", {"power": 1}), ("slash_ii", {"power": 2}), ("slash_iii", {"power": 3})]),
    ("soul_rend", [SWORD], [("soul_rend", {"power": 1, "devastation": 1, "vampiric": 1})]),
    ("power_strike", [MACE, AXE], [
        ("power_strike", {"power": 1}), ("power_strike_ii", {"power": 2}),
        ("power_strike_iii", {"power": 3})]),
    ("warcry", [MACE, AXE], [("warcry", {"power": 1, "mystic": 1})]),
    ("shield_bash", [SHIELD], [
        ("shield_bash", {"power": 1}), ("shield_bash_ii", {"power": 2}),
        ("shield_bash_iii", {"power": 3})]),
    ("backstab", [DAGGER], [
        ("backstab", {"vampiric": 1}), ("backstab_ii", {"vampiric": 1, "devastation": 1}),
        ("backstab_iii", {"vampiric": 2, "devastation": 1})]),
]


def build() -> str:
    steps = [(line, items, skill, gems) for line, items, all_steps in RECIPES for skill, gems in all_steps]
    out = ['[gd_resource type="Resource" script_class="SpellRecipeTable" format=3]', "",
           '[ext_resource type="Script" path="res://scripts/resources/spell_recipe_table.gd" id="table"]',
           '[ext_resource type="Script" path="res://scripts/resources/spell_recipe.gd" id="recipe"]']
    for _line, _items, skill, _gems in steps:
        if not (ROOT / "data" / "skills" / f"{skill}.tres").exists():
            raise SystemExit(f"No such skill: {skill}")
        out.append(f'[ext_resource type="Resource" path="res://data/skills/{skill}.tres" id="{skill}"]')
    for line, items, skill, gems in steps:
        families = ", ".join(f'"{name}_gem": {count}' for name, count in gems.items())
        out += ["", f'[sub_resource type="Resource" id="r_{skill}"]', 'script = ExtResource("recipe")',
                f'skill = ExtResource("{skill}")', f"item_categories = Array[int]({items})",
                f"gems = {{ {families} }}", f'line = "{line}"']
    refs = ", ".join(f'SubResource("r_{skill}")' for _l, _i, skill, _g in steps)
    out += ["", "[resource]", 'script = ExtResource("table")',
            f'recipes = Array[ExtResource("recipe")]([{refs}])', ""]
    return "\n".join(out)


if __name__ == "__main__":
    OUTPUT.write_text(build(), encoding="utf-8", newline="\n")
    print(f"Written: {OUTPUT.relative_to(ROOT)}")
