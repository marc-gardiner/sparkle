"""Repro test for templates/claude_transcript_to_md.py. Found by the
2026-09-26 hunt, round 2 (ROADMAP.md Phase 85). Not fixed yet.

See tests/python/test_claude_transcript_to_md.py's TestFormatToolResult for
what's already covered — every case there uses a dict containing exactly the
keys format_tool_result() knows about (stdout/stderr/exit_code), never a mix
of a known key plus an extra unknown one.
"""

import os

import pytest

import claude_transcript_to_md as ctm

# Applied only to the repro below, not its control.
_bug_gate = pytest.mark.skipif(
    os.environ.get("SPARKLE_BUGHUNT") != "1",
    reason="BUG-53 is not fixed yet — set SPARKLE_BUGHUNT=1 to run this repro",
)


# ---------------------------------------------------------------------------
# BUG-53  templates/claude_transcript_to_md.py:186-217 (format_tool_result)
#
# The "generic result" JSON fallback only fires when NONE of
# stdout/stderr/exit_code are present in the result dict
# (`if not any(k in result_data for k in [...])`). A result dict that has
# exit_code (or a present-but-empty stdout/stderr) alongside OTHER fields —
# e.g. {"exit_code": 1, "stdout": "", "stderr": "", "interrupted": true,
# "duration_ms": 15000} — takes the known-field branches, renders only
# "**Exit Code**: 1" (stdout/stderr are skipped for being empty strings),
# and silently drops "interrupted" and "duration_ms" entirely, with no
# marker that anything was omitted (unlike trim_long_output's explicit
# "*(Output trimmed)*"). In a session log whose whole job is a faithful
# record, an interrupted tool call renders identically to a clean one.
# ---------------------------------------------------------------------------


@_bug_gate
def test_extra_fields_alongside_a_known_field_are_not_silently_dropped():
    result = {
        "name": "Bash",
        "result": {
            "exit_code": 1,
            "stdout": "",
            "stderr": "",
            "interrupted": True,
            "duration_ms": 15000,
        },
    }
    out = ctm.format_tool_result(result)
    assert "interrupted" in out.lower(), (
        f"'interrupted' was silently dropped from the rendered output:\n{out}"
    )
    assert "15000" in out, f"'duration_ms' was silently dropped from the rendered output:\n{out}"


def test_control_a_pure_generic_dict_with_no_known_fields_is_not_dropped():
    """Control: the existing fallback path (no known fields at all) already
    renders every field — this only breaks once a known field is ALSO
    present."""
    result = {"name": "Custom", "result": {"interrupted": True, "duration_ms": 15000}}
    out = ctm.format_tool_result(result)
    assert "interrupted" in out.lower()
    assert "15000" in out
