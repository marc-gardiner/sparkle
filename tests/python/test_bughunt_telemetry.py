"""Repro test for templates/claude_telemetry.py. Found by the 2026-09-26
hunt (ROADMAP.md Phase 85). Not fixed yet.

Invoked as a subprocess, not imported: `main()` reads stdin and calls
`sys.exit()` itself, and the defect is specifically that it does NOT do so
gracefully in this case — importing and calling it in-process would raise
inside the test process for a different reason (SystemExit vs. the
AttributeError under test) and prove less.
"""

import json
import os
import subprocess
import sys
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
TELEMETRY_PY = REPO_ROOT / "templates" / "claude_telemetry.py"

# Applied only to the repro below, not its control.
_bug_gate = pytest.mark.skipif(
    os.environ.get("SPARKLE_BUGHUNT") != "1",
    reason="BUG-41 is not fixed yet — set SPARKLE_BUGHUNT=1 to run this repro",
)


def _run_telemetry(tmp_path, transcript_lines):
    transcript = tmp_path / "transcript.jsonl"
    transcript.write_text("\n".join(transcript_lines) + "\n")
    hook_input = json.dumps({"transcript_path": str(transcript), "session_id": "test-session"})
    env = dict(os.environ)
    env["HOME"] = str(tmp_path)  # repo_root() falls back to cwd; keep .untracked/ scoped
    return subprocess.run(
        [sys.executable, str(TELEMETRY_PY)],
        input=hook_input,
        cwd=tmp_path,
        capture_output=True,
        text=True,
        env=env,
    )


# ---------------------------------------------------------------------------
# BUG-41  templates/claude_telemetry.py:96,109-135
#
# `events.append(json.loads(line))` only guards the JSON-decode step
# (`except Exception: continue`) — it never checks that the parsed value is
# a dict. A transcript line that is syntactically valid JSON but not an
# object (a bare `null`, a number, a list) parses fine and is appended
# as-is. The aggregation loop then does `ev.get("message", {})`
# unconditionally; if `ev` is `None` (or any non-dict), that raises
# AttributeError. Unlike every other stage in this file (and unlike the
# sibling templates/claude_transcript_to_md.py, whose main() wraps
# everything in try/except so it "always exits 0"), this loop has no
# surrounding try/except and main() has no top-level one either — so instead
# of the documented graceful-degradation path ("telemetry write skipped:
# ..."), the script crashes with an unhandled traceback and that session's
# telemetry record is silently and completely lost.
# ---------------------------------------------------------------------------


@_bug_gate
def test_a_bare_json_null_line_does_not_crash_the_script(tmp_path):
    result = _run_telemetry(
        tmp_path,
        [
            '{"type":"user","message":{"role":"user","content":"hi"},"timestamp":"2026-01-01T00:00:00Z"}',
            "null",
            '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"hi"}],'
            '"usage":{"input_tokens":10,"output_tokens":5},"model":"claude-x"},"timestamp":"2026-01-01T00:00:01Z"}',
        ],
    )
    assert result.returncode == 0, (
        "claude_telemetry.py is documented to always exit 0 so it never breaks the "
        f"hook chain, but a bare 'null' transcript line crashed it:\n{result.stderr}"
    )
    assert "Traceback" not in result.stderr


def test_control_an_all_object_transcript_does_not_crash_the_script(tmp_path):
    result = _run_telemetry(
        tmp_path,
        [
            '{"type":"user","message":{"role":"user","content":"hi"},"timestamp":"2026-01-01T00:00:00Z"}',
            '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"hi"}],'
            '"usage":{"input_tokens":10,"output_tokens":5},"model":"claude-x"},"timestamp":"2026-01-01T00:00:01Z"}',
        ],
    )
    assert result.returncode == 0
    assert "Traceback" not in result.stderr
