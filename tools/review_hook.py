"""
PostToolUse review hook for Claude Code.

Fires after every Write/Edit. Routes the written file to the appropriate
review type, calls GPT-4o and Gemini 2.0 Flash in parallel, and injects
combined feedback as additionalContext if either model flags issues.

Silent (no output) when both models approve or the file type is skipped.

Install dependencies once:
    pip install openai google-generativeai python-dotenv
"""

import json
import os
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

from dotenv import load_dotenv

PROJECT_ROOT = Path(os.environ.get("PROJECT_ROOT", "e:/Projects/tactical-rpg-game")).resolve()

load_dotenv(PROJECT_ROOT / ".env")

OPENAI_KEY = os.environ.get("OPENAI_API_KEY", "")
GEMINI_KEY = os.environ.get("GEMINI_API_KEY", "")

_MAX_FILE_CHARS = 50_000


# ---------------------------------------------------------------------------
# Routing
# ---------------------------------------------------------------------------

def _review_type(file_path: str) -> str | None:
    """Return 'code', 'architecture', or 'docs', or None to skip."""
    try:
        p = Path(file_path).resolve()
        # Must be inside project root
        p.relative_to(PROJECT_ROOT)
    except (ValueError, OSError):
        return None

    suffix = p.suffix.lower()
    rel = str(p.relative_to(PROJECT_ROOT)).replace("\\", "/")

    # Skip binary / non-text files
    if suffix in {".tscn", ".tres", ".png", ".jpg", ".jpeg", ".webp",
                  ".import", ".svg", ".ico", ".ttf", ".otf", ".wav",
                  ".mp3", ".ogg", ".uid"}:
        return None

    if suffix == ".gd":
        return "code"

    if suffix == ".py" and rel.startswith("tools/orchestration/"):
        return "architecture"

    if suffix == ".md":
        return "docs"

    return None


# ---------------------------------------------------------------------------
# Prompts
# ---------------------------------------------------------------------------

_PROMPTS = {
    "code": {
        "system": (
            "You are a Godot 4 GDScript expert reviewing code for a tactical RPG. "
            "Be concise and precise. Only flag real violations — do not invent issues."
        ),
        "user": (
            "Review this GDScript file for ONLY these Godot 4.6 violations:\n"
            "1. Typed for-in over untyped arrays: `for x: Type in arr` — silent parse failure\n"
            "2. Autoload refs (EventBus, GameManager, Constants, DebugLogger) inside class_name scripts\n"
            "3. Chained assignment: `a = b = value`\n"
            "4. Missing explicit type annotations on variables or parameters\n"
            "5. Shadowing global identifiers (sign, clamp, lerp, abs, etc.)\n"
            "6. Unused parameters not prefixed with `_`\n\n"
            "Reply with exactly:\n"
            "- `APPROVED` on line 1 if no violations found, or\n"
            "- `NEEDS CHANGES: <one-line summary>` on line 1, then bullet list with line numbers\n\n"
            "File: {path}\n\n```gdscript\n{content}\n```"
        ),
    },
    "architecture": {
        "system": (
            "You are a senior software architect reviewing a Python orchestration pipeline "
            "that calls LLMs (Claude, GPT-4o, Gemini) to help develop a Godot 4 game. "
            "Be concise. Only flag genuine issues."
        ),
        "user": (
            "Review this Python file for:\n"
            "1. Separation of concerns violations\n"
            "2. API error handling gaps (timeouts, rate limits, missing retries)\n"
            "3. Context / prompt size risks that could exceed model token limits\n"
            "4. Unnecessary complexity — is there a simpler approach?\n"
            "5. Missing or broken rate-limit handling\n\n"
            "Reply with exactly:\n"
            "- `APPROVED` on line 1 if no issues found, or\n"
            "- `NEEDS CHANGES: <one-line summary>` on line 1, then bullet list with line numbers\n\n"
            "File: {path}\n\n```python\n{content}\n```"
        ),
    },
    "docs": {
        "system": (
            "You are a technical writer reviewing documentation for a Godot 4 tactical RPG project. "
            "Be concise. Only flag genuine issues."
        ),
        "user": (
            "Review this Markdown document for:\n"
            "1. Technical inaccuracies specific to Godot 4 / GDScript\n"
            "2. Incomplete sections — missing context, steps, or acceptance criteria\n"
            "3. Contradictions within the document\n"
            "4. Unclear or ambiguous instructions\n"
            "5. Stale references (renamed files, removed systems)\n\n"
            "Reply with exactly:\n"
            "- `APPROVED` on line 1 if no issues found, or\n"
            "- `NEEDS CHANGES: <one-line summary>` on line 1, then bullet list\n\n"
            "File: {path}\n\n{content}"
        ),
    },
}


# ---------------------------------------------------------------------------
# Model callers
# ---------------------------------------------------------------------------

def _call_gpt4(review_type: str, rel_path: str, content: str) -> str:
    """Returns the model's first-line verdict + details, or an error string."""
    if not OPENAI_KEY:
        return "(skipped — OPENAI_API_KEY not set)"
    try:
        from openai import OpenAI
        client = OpenAI(api_key=OPENAI_KEY)
        prompt_tmpl = _PROMPTS[review_type]
        user_msg = prompt_tmpl["user"].format(path=rel_path, content=content)
        resp = client.chat.completions.create(
            model="gpt-4o",
            messages=[
                {"role": "system", "content": prompt_tmpl["system"]},
                {"role": "user", "content": user_msg},
            ],
            max_tokens=1024,
            timeout=60,
        )
        return resp.choices[0].message.content.strip()
    except Exception as exc:
        return f"(skipped — GPT-4o error: {exc})"


def _call_gemini(review_type: str, rel_path: str, content: str) -> str:
    """Returns the model's first-line verdict + details, or an error string."""
    if not GEMINI_KEY:
        return "(skipped — GEMINI_API_KEY not set)"
    try:
        import google.generativeai as genai
        genai.configure(api_key=GEMINI_KEY)
        model = genai.GenerativeModel(
            model_name="gemini-2.0-flash",
            system_instruction=_PROMPTS[review_type]["system"],
        )
        prompt_tmpl = _PROMPTS[review_type]
        user_msg = prompt_tmpl["user"].format(path=rel_path, content=content)
        resp = model.generate_content(
            user_msg,
            generation_config={"max_output_tokens": 1024},
            request_options={"timeout": 60},
        )
        return resp.text.strip()
    except Exception as exc:
        return f"(skipped — Gemini error: {exc})"


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def _approved(text: str) -> bool:
    first_line = text.split("\n")[0].strip().upper()
    return first_line.startswith("APPROVED") or first_line.startswith("(SKIPPED")


def main() -> None:
    raw = sys.stdin.read()
    try:
        hook_input = json.loads(raw)
    except json.JSONDecodeError:
        sys.exit(0)

    tool_input = hook_input.get("tool_input", {})
    file_path: str = tool_input.get("file_path", "")
    if not file_path:
        sys.exit(0)

    review_type = _review_type(file_path)
    if review_type is None:
        sys.exit(0)

    try:
        full_path = Path(file_path).resolve()
        content = full_path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        sys.exit(0)

    if len(content) > _MAX_FILE_CHARS:
        sys.exit(0)  # Too large to review meaningfully

    rel_path = str(full_path.relative_to(PROJECT_ROOT)).replace("\\", "/")

    # Run both reviewers in parallel
    results: dict[str, str] = {}
    with ThreadPoolExecutor(max_workers=2) as pool:
        futures = {
            pool.submit(_call_gpt4, review_type, rel_path, content): "GPT-4o",
            pool.submit(_call_gemini, review_type, rel_path, content): "Gemini 2.0 Flash",
        }
        for fut in as_completed(futures):
            name = futures[fut]
            try:
                results[name] = fut.result()
            except Exception as exc:
                results[name] = f"(error: {exc})"

    # If both approve → stay silent
    if all(_approved(v) for v in results.values()):
        sys.exit(0)

    review_label = {"code": "Code Review", "architecture": "Architecture Review", "docs": "Documentation Review"}[review_type]

    lines = [f"=== Multi-model {review_label}: {rel_path} ===", ""]
    for model_name, verdict in results.items():
        if _approved(verdict):
            lines.append(f"✅ {model_name}: APPROVED")
        else:
            lines.append(f"⚠️ {model_name}:")
            for line in verdict.split("\n"):
                lines.append(f"  {line}")
        lines.append("")

    lines.append("Please review the flagged issues. Fix them if valid before continuing.")

    output = {
        "hookSpecificOutput": {
            "hookEventName": "PostToolUse",
            "additionalContext": "\n".join(lines),
        }
    }
    print(json.dumps(output))


if __name__ == "__main__":
    main()
