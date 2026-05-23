"""
UserPromptSubmit hook for Claude Code.

Injects the before/after workflow checklist into Claude's context on every
message, so the steps are enforced without relying on CLAUDE.md being read.

Edit tools/workflow.yaml to add, remove, or reword any step.
"""

import json
import sys
from pathlib import Path

PROJECT_ROOT = Path(__file__).parent.parent
WORKFLOW_FILE = PROJECT_ROOT / "tools" / "workflow.yaml"


def load_workflow() -> str:
    try:
        import yaml
        data = yaml.safe_load(WORKFLOW_FILE.read_text(encoding="utf-8"))
    except Exception:
        return ""

    lines = ["## Workflow — follow these steps every session\n"]

    before = data.get("before_implementation", [])
    if before:
        lines.append("### Before implementing anything:")
        for i, step in enumerate(before, 1):
            lines.append(f"{i}. {step.strip()}")
        lines.append("")

    after = data.get("after_implementation", [])
    if after:
        lines.append("### After implementing:")
        for i, step in enumerate(after, 1):
            lines.append(f"{i}. {step.strip()}")

    return "\n".join(lines)


def main() -> None:
    context = load_workflow()
    if not context:
        sys.exit(0)

    output = {
        "hookSpecificOutput": {
            "hookEventName": "UserPromptSubmit",
            "additionalContext": context,
        }
    }
    print(json.dumps(output))


if __name__ == "__main__":
    main()
