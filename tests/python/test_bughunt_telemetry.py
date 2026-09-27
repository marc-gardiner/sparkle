"""Regression tests for templates/claude_telemetry.py. Found by the
2026-09-26 hunt (ROADMAP.md Phase 85); fixed in 9.1.7, so they run in the
ordinary suite.

Invoked as a subprocess, not imported: `main()` reads stdin and calls
`sys.exit()` itself, and the defect was specifically that it did NOT do so
gracefully in these cases — importing and calling it in-process would raise
inside the test process for a different reason (SystemExit vs. the
exception under test) and prove less.
"""

import json
import os
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
TELEMETRY_PY = REPO_ROOT / "templates" / "claude_telemetry.py"


def _record(tmp_path):
    """The per-session record the script wrote. repo_root() falls back to the
    cwd (tmp_path, not a git repo), so it lands under tmp_path/.untracked/."""
    path = tmp_path / ".untracked" / "agent-logs" / "telemetry" / "test-session.json"
    return json.loads(path.read_text(encoding="utf-8"))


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
    # The record is still written, and the object lines around the null count.
    assert _record(tmp_path)["totals"]["turns"] == 1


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


# ---------------------------------------------------------------------------
# BUG-55  templates/claude_telemetry.py:49-55,114-116,138-140
#
# `parse_ts()` does `datetime.fromisoformat(value.replace("Z", "+00:00"))`.
# A transcript event's `timestamp` with a `Z`/offset parses as
# timezone-AWARE; one with no offset at all (a bare
# "2026-01-01T00:00:01", which the schema comment itself calls
# undocumented) parses as timezone-NAIVE. Both non-None results land in the
# same `timestamps` list, which is then `.sort()`ed and subtracted pairwise.
# Comparing a naive and an aware datetime raises TypeError — a second,
# independent crash in the same unguarded aggregation loop as BUG-41.
# ---------------------------------------------------------------------------


def test_a_timestamp_with_no_utc_offset_does_not_crash_the_script(tmp_path):
    result = _run_telemetry(
        tmp_path,
        [
            '{"type":"user","message":{"role":"user","content":"hi"},"timestamp":"2026-01-01T00:00:00Z"}',
            '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"hi"}],'
            '"usage":{"input_tokens":10,"output_tokens":5},"model":"claude-x"},"timestamp":"2026-01-01T00:00:01"}',
        ],
    )
    assert result.returncode == 0, (
        "a transcript mixing a 'Z'-suffixed timestamp with an offset-less one crashed "
        f"the script instead of exiting 0:\n{result.stderr}"
    )
    assert "Traceback" not in result.stderr
    # The offset-less timestamp is read as UTC, so the span is one second —
    # not dropped (None) and not shifted by the machine's local offset.
    assert _record(tmp_path)["wall_seconds_session"] == 1.0


def test_control_all_z_suffixed_timestamps_do_not_crash_the_script(tmp_path):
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
