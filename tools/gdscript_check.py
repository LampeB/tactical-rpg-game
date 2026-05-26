#!/usr/bin/env python3
"""
PostToolUse hook: scan edited .gd files for statements that landed at indent
level 0 inside what should be a class/function body.

Root cause this guards against: when an Edit old_string ends with \n\t, the Edit
tool consumes the leading tab of the *next* line, leaving it at column 0.  That
produces "Unexpected identifier in class body" parse errors in Godot 4.6.
"""
import json
import re
import sys

# Patterns that are valid at the outermost (column-0) scope of a .gd file.
# Anything else at column 0 is almost certainly a misindented statement.
_VALID_TOPLEVEL = re.compile(
    r"^("
    r"extends\b|class_name\b|"
    r"func\b|static\s+func\b|static\s+var\b|"
    r"var\b|const\b|enum\b|signal\b|"
    r"@[\w_]+|"      # annotations: @tool, @export, @onready, @warning_ignore, …
    r"##?\s|##?$|"   # comments (## doc or # regular)
    r"class\b|"
    r"pass\b|"       # rare but syntactically valid at class scope
    r"\}|"           # closing brace of enum or inner class block
    r"\s*$"          # blank line
    r")"
)


def check_file(path: str) -> list:
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            lines = f.readlines()
    except OSError:
        return []

    if len(lines) > 5000:
        return []  # skip enormous generated files

    violations = []
    for i, raw in enumerate(lines, 1):
        if not raw or raw[0] in (" ", "\t", "\n", "\r"):
            continue
        line = raw.rstrip()
        if not line or _VALID_TOPLEVEL.match(line):
            continue
        violations.append((i, line))
    return violations


def main() -> None:
    try:
        data = json.load(sys.stdin)
    except (json.JSONDecodeError, ValueError):
        sys.exit(0)

    path: str = (
        data.get("tool_input", {}).get("file_path")
        or data.get("tool_response", {}).get("filePath")
        or ""
    )
    if not path.endswith(".gd"):
        sys.exit(0)

    violations = check_file(path)
    if not violations:
        sys.exit(0)

    short_path = path.replace("\\", "/").split("/")[-1]
    lines_text = "\n".join(f"  Line {ln}: {text}" for ln, text in violations[:10])
    msg = (
        f"=== GDScript indent guard: {short_path} ===\n"
        f"⚠️  {len(violations)} line(s) at column 0 that look like function-body statements.\n"
        f"This is usually caused by an Edit old_string that consumed a leading tab.\n"
        f"{lines_text}\n"
        f"Fix: restore the missing leading tab(s) on the flagged lines."
    )
    print(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": "PostToolUse",
            "additionalContext": msg,
        }
    }))


if __name__ == "__main__":
    main()
