"""templates/claude_telemetry.py's peak_context (ROADMAP.md Phase 89, calibration item).

The token totals are sums across turns, which is cost. Scout's estimate is how full
ONE context gets, so the record carries the largest single response's input as well.
Run as a subprocess, the same way the SessionEnd hook runs it.
"""

import json
import os
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
TELEMETRY_PY = REPO_ROOT / "templates" / "claude_telemetry.py"


def _assistant(msg_id, inp, cache_read, cache_write, sidechain=False, agent=None, ts="2026-01-01T00:00:01Z"):
    ev = {
        "type": "assistant",
        "timestamp": ts,
        "message": {
            "id": msg_id,
            "role": "assistant",
            "model": "claude-sonnet-5-5",
            "content": [{"type": "text", "text": "x"}],
            "usage": {
                "input_tokens": inp,
                "cache_read_input_tokens": cache_read,
                "cache_creation_input_tokens": cache_write,
                "output_tokens": 5,
            },
        },
    }
    if sidechain:
        ev["isSidechain"] = True
    if agent:
        ev["agentId"] = agent
    return json.dumps(ev)


def _run(tmp_path, lines):
    transcript = tmp_path / "transcript.jsonl"
    transcript.write_text("\n".join(lines) + "\n")
    env = dict(os.environ)
    env["HOME"] = str(tmp_path)
    result = subprocess.run(
        [sys.executable, str(TELEMETRY_PY)],
        input=json.dumps({"transcript_path": str(transcript), "session_id": "s"}),
        cwd=tmp_path,
        capture_output=True,
        text=True,
        env=env,
    )
    assert result.returncode == 0, result.stderr
    path = tmp_path / ".untracked" / "agent-logs" / "telemetry" / "s.json"
    return json.loads(path.read_text(encoding="utf-8"))


def test_peak_context_is_the_largest_single_response_not_the_sum(tmp_path):
    record = _run(tmp_path, [
        _assistant("m1", 100, 1000, 0),
        _assistant("m2", 50, 3000, 200),   # 3250: the largest
        _assistant("m3", 10, 2000, 0),
    ])
    assert record["main_loop"]["peak_context"] == 3250
    # The sum across turns is far bigger, which is the point of keeping both.
    assert record["main_loop"]["total_input"] == 6360


def test_each_subagent_gets_its_own_peak(tmp_path):
    record = _run(tmp_path, [
        _assistant("m1", 10, 500, 0),
        _assistant("a1", 10, 9000, 0, sidechain=True, agent="tdd"),
        _assistant("b1", 10, 4000, 0, sidechain=True, agent="verifier"),
        _assistant("a2", 10, 7000, 0, sidechain=True, agent="tdd"),
    ])
    assert record["peak_context_by_agent"] == {"main": 510, "tdd": 9010, "verifier": 4010}
    assert record["subagents_aggregate"]["peak_context"] == 9010


def test_a_sidechain_without_an_agent_id_falls_back_to_one_shared_key(tmp_path):
    record = _run(tmp_path, [
        _assistant("a1", 10, 900, 0, sidechain=True),
        _assistant("a2", 10, 100, 0, sidechain=True),
    ])
    assert record["peak_context_by_agent"] == {"(sidechain)": 910}


def test_a_split_response_counts_once_for_the_peak_too(tmp_path):
    # One API response written as two transcript lines with the same id (BUG-79).
    line = _assistant("m1", 10, 1000, 0)
    record = _run(tmp_path, [line, line])
    assert record["main_loop"]["peak_context"] == 1010
    assert record["main_loop"]["turns"] == 1
    assert record["telemetry_schema"] == 2
