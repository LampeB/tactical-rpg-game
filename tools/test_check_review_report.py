"""Tests for tools/check_review_report.py and tools/check_docs_policy.py.

Run: python -m unittest discover -s tools -p "test_check_*.py"
"""
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_docs_policy as docs  # noqa: E402
import check_review_report as crr  # noqa: E402

A = "a" * 40
B = "b" * 40


def table(cols, rows, before=""):
    head = "| Reviewer | " + " | ".join(f"P{i + 1} ({sha})" for i, sha in enumerate(cols)) + " |"
    sep = "|" + "---|" * (len(cols) + 1)
    lines = [head, sep] + [f"| {name} | " + " | ".join(cells) + " |" for name, cells in rows]
    return before + "\n".join(lines) + "\n\n_Requested by Thomas_\n"


ALL3 = ["scripts/x.gd"]


def rows3(*cells):
    return [(crr.GAMEPLAY, list(cells)), (crr.CODE, list(cells)), (crr.TESTS, list(cells))]


class RequiredProfiles(unittest.TestCase):
    def test_unknown_list_needs_all(self):
        self.assertEqual(crr.required_profiles(None), set(crr.PROFILES))
        self.assertEqual(crr.required_profiles([]), set(crr.PROFILES))

    def test_docs_only(self):
        self.assertEqual(crr.required_profiles(["docs/combat-system.md"]), {crr.GAMEPLAY})

    def test_game_code(self):
        self.assertEqual(
            crr.required_profiles(["scenes/battle/battle.gd"]), {crr.GAMEPLAY, crr.CODE, crr.TESTS}
        )

    def test_tools_and_tests(self):
        self.assertEqual(crr.required_profiles(["tests/unit/t.gd", "tools/x.py"]), {crr.CODE, crr.TESTS})

    def test_ai_files(self):
        self.assertEqual(crr.required_profiles(["AGENTS.md"]), {crr.AI, crr.GAMEPLAY})
        self.assertIn(crr.AI, crr.required_profiles([".claude/agents/reviewer-code.md"]))
        self.assertIn(crr.AI, crr.required_profiles(["tools/check_review_report.py"]))
        self.assertIn(crr.AI, crr.required_profiles(["sub/dir/CLAUDE.md"]))

    def test_agent_config_needs_all_plus_ai(self):
        self.assertEqual(crr.required_profiles([".claude/settings.json"]), set(crr.PROFILES))
        self.assertIn(crr.AI, crr.required_profiles([".github/workflows/review-report.yml"]))
        self.assertIn(crr.AI, crr.required_profiles([".github/workflows/tests.yml"]))
        self.assertIn(crr.AI, crr.required_profiles(["tools/check_docs_policy.py"]))
        self.assertIn(crr.AI, crr.required_profiles([".githooks/pre-commit"]))

    def test_markdown_under_tools_adds_gameplay(self):
        self.assertEqual(crr.required_profiles(["tools/notes.md"]), {crr.GAMEPLAY, crr.CODE, crr.TESTS})

    def test_task_cache_needs_nothing(self):
        self.assertEqual(crr.required_profiles([".claude/notion_tasks.md"]), set())


class Check(unittest.TestCase):
    def test_two_clean_passes_on_head(self):
        body = table([B, A, A], rows3("1,0,0", "0,0,2", "0,0,0"))
        self.assertEqual(crr.check(body, A, ALL3), [])

    def test_html_comment_before_table_allowed(self):
        body = table([A, A], rows3("0,0,0", "0,0,0"), before="<!-- note -->\n\n")
        self.assertEqual(crr.check(body, A, ALL3), [])

    def test_text_before_table_refused(self):
        body = table([A, A], rows3("0,0,0", "0,0,0"), before="Summary\n\n")
        self.assertTrue(crr.check(body, A, ALL3))

    def test_last_pass_not_on_head(self):
        body = table([A, A], rows3("0,0,0", "0,0,0"))
        self.assertTrue(any("not the PR head" in e for e in crr.check(body, B, ALL3)))

    def test_single_pass_refused(self):
        body = table([A], rows3("0,0,0"))
        self.assertTrue(crr.check(body, A, ALL3))

    def test_important_in_last_pass(self):
        body = table([A, A], rows3("0,0,0", "0,1,0"))
        self.assertTrue(crr.check(body, A, ALL3))

    def test_finding_on_head_then_rerun_refused(self):
        body = table([A, A, A], rows3("0,1,0", "0,0,0", "0,0,0"))
        self.assertTrue(any("new commit" in e for e in crr.check(body, A, ALL3)))

    def test_missing_required_row(self):
        body = table([A, A], [(crr.GAMEPLAY, ["0,0,0", "0,0,0"])])
        errors = crr.check(body, A, ALL3)
        self.assertTrue(any("GDScript code" in e for e in errors))

    def test_engine_suffix_rows(self):
        rows = [(f"{p} (Claude)", ["0,0,0", "0,0,0"]) for p in (crr.GAMEPLAY, crr.CODE, crr.TESTS)]
        self.assertEqual(crr.check(table([A, A], rows), A, ALL3), [])

    def test_na_only_before_last_two(self):
        rows = rows3("0,0,0", "0,0,0", "0,0,0") + [(crr.AI, ["n/a", "0,0,0", "0,0,0"])]
        self.assertEqual(crr.check(table([B, A, A], rows), A, ALL3), [])
        rows = rows3("0,0,0", "0,0,0") + [(crr.AI, ["n/a", "0,0,0"])]
        self.assertTrue(crr.check(table([A, A], rows), A, ALL3))

    def test_bold_cells(self):
        body = table([A, A], rows3("**0,0,1**", "__0,0,0__"))
        self.assertEqual(crr.check(body, A, ALL3), [])

    def test_gap_in_passes(self):
        body = table([A, A], rows3("0,0,0", "0,0,0")).replace("P2 (", "P3 (")
        self.assertTrue(crr.check(body, A, ALL3))

    def test_second_table_refused(self):
        body = table([A, A], rows3("0,0,0", "0,0,0")) + "\n| Reviewer | x |\n"
        self.assertTrue(crr.check(body, A, ALL3))

    def test_later_text_mentioning_reviewer_ok(self):
        body = table([A, A], rows3("0,0,0", "0,0,0")) + "\nThe Reviewer said a | b\n"
        self.assertEqual(crr.check(body, A, ALL3), [])

    def test_bad_cell(self):
        body = table([A, A], rows3("ok", "0,0,0"))
        self.assertTrue(crr.check(body, A, ALL3))


class DocsPolicy(unittest.TestCase):
    def test_code_without_doc_refused(self):
        self.assertTrue(docs.check(["scripts/a.gd"], lambda p: "", exempt=False))

    def test_code_with_doc_ok(self):
        self.assertEqual(docs.check(["scripts/a.gd", "docs/x.md"], lambda p: "plain", exempt=False), [])

    def test_deleted_doc_does_not_count(self):
        reader = lambda p: None if p.endswith(".md") else ""
        self.assertTrue(docs.check(["scripts/a.gd", "docs/old.md"], reader, exempt=False))

    def test_exempt(self):
        self.assertEqual(docs.check(["scripts/a.gd"], lambda p: "", exempt=True), [])

    def test_assets_and_task_cache_need_no_doc(self):
        paths = ["assets/a.png", "assets/a.png.import", "scripts/a.gd.uid", ".claude/notion_tasks.md"]
        self.assertEqual(docs.check(paths, lambda p: "", exempt=False), [])

    def test_broken_link(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = Path(tmp)
            (repo / "docs").mkdir()
            (repo / "docs" / "ok.md").write_text("x")
            text = "[ok](ok.md) [bad](missing.md#x) [web](https://x.y) `[code](nope.md)`\n"
            text += "```\n[fenced](nope.md)\n```\n"
            errors = docs.check(["docs/page.md"], lambda p: text, exempt=False, repo=repo)
            self.assertEqual(len(errors), 1)
            self.assertIn("missing.md", errors[0])


if __name__ == "__main__":
    unittest.main()
