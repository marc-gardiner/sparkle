"""Regression tests for the transcript reader in templates/claude_telemetry.py, which
`--usage` sums the close-out's tokens from. Found by the 2026-09-26 hunt (ROADMAP.md
Phase 85); fixed in 9.1.7, so they run in the ordinary suite.

They call read_events() and aggregate() in-process: the defect was an exception in that
path, so an exception here is the failure.
"""

import claude_telemetry as ct


def _aggregate(tmp_path, transcript_lines):
    transcript = tmp_path / "transcript.jsonl"
    transcript.write_text("\n".join(transcript_lines) + "\n")
    return ct.aggregate(ct.read_events(transcript))


# ---------------------------------------------------------------------------
# BUG-41  templates/claude_telemetry.py (read_events)
#
# `events.append(json.loads(line))` only guards the JSON-decode step
# (`except Exception: continue`) — it never checks that the parsed value is
# a dict. A transcript line that is syntactically valid JSON but not an
# object (a bare `null`, a number, a list) parses fine and is appended
# as-is. The aggregation loop then does `ev.get("message", {})`
# unconditionally; if `ev` is `None` (or any non-dict), that raises
# AttributeError: the whole read crashes instead of skipping the bad line.
# ---------------------------------------------------------------------------


def test_a_bare_json_null_line_does_not_crash_the_script(tmp_path):
    a = _aggregate(
        tmp_path,
        [
            '{"type":"user","message":{"role":"user","content":"hi"},"timestamp":"2026-01-01T00:00:00Z"}',
            "null",
            '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"hi"}],'
            '"usage":{"input_tokens":10,"output_tokens":5},"model":"claude-x"},"timestamp":"2026-01-01T00:00:01Z"}',
        ],
    )
    # The object lines around the null still count.
    assert a["main_loop"]["turns"] == 1


def test_control_an_all_object_transcript_does_not_crash_the_script(tmp_path):
    a = _aggregate(
        tmp_path,
        [
            '{"type":"user","message":{"role":"user","content":"hi"},"timestamp":"2026-01-01T00:00:00Z"}',
            '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"hi"}],'
            '"usage":{"input_tokens":10,"output_tokens":5},"model":"claude-x"},"timestamp":"2026-01-01T00:00:01Z"}',
        ],
    )


# ---------------------------------------------------------------------------
# BUG-55  templates/claude_telemetry.py (parse_ts)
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
    a = _aggregate(
        tmp_path,
        [
            '{"type":"user","message":{"role":"user","content":"hi"},"timestamp":"2026-01-01T00:00:00Z"}',
            '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"hi"}],'
            '"usage":{"input_tokens":10,"output_tokens":5},"model":"claude-x"},"timestamp":"2026-01-01T00:00:01"}',
        ],
    )
    # The offset-less timestamp is read as UTC, so the span is one second —
    # not dropped (None) and not shifted by the machine's local offset.
    assert a["wall_seconds"] == 1.0


def test_control_all_z_suffixed_timestamps_do_not_crash_the_script(tmp_path):
    a = _aggregate(
        tmp_path,
        [
            '{"type":"user","message":{"role":"user","content":"hi"},"timestamp":"2026-01-01T00:00:00Z"}',
            '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"hi"}],'
            '"usage":{"input_tokens":10,"output_tokens":5},"model":"claude-x"},"timestamp":"2026-01-01T00:00:01Z"}',
        ],
    )
