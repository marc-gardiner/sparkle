"""templates/claude_telemetry.py: subagent transcripts, and the close-out's usage lines
(ROADMAP.md Phase 97, "Record how each task was done").

Claude Code writes each subagent's turns to `<session_id>/subagents/agent-<id>.jsonl`
beside the session's own `<session_id>.jsonl`
(https://code.claude.com/docs/en/sub-agents). The session file holds none of them, so a
reader of that file alone counts every subagent token as 0.

`--usage <slug>` sums the sessions that worked on a task, found through the dispatch
log hooks/dispatch-record.sh keeps, plus the session running it
(`CLAUDE_CODE_SESSION_ID`, https://code.claude.com/docs/en/env-vars). Transcripts are
found under `<CLAUDE_CONFIG_DIR>/projects/*/<id>.jsonl`
(https://code.claude.com/docs/en/sessions#where-transcripts-are-stored). Run as a
subprocess, the way close runs it.
"""

import json
import os
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
TELEMETRY_PY = REPO_ROOT / "templates" / "claude_telemetry.py"


def _assistant(msg_id, inp=10, cache_read=0, cache_write=0, out=5, model="claude-sonnet-5-5",
               sidechain=False, agent=None):
    ev = {
        "type": "assistant",
        "timestamp": "2026-01-01T00:00:01Z",
        "message": {
            "id": msg_id,
            "role": "assistant",
            "model": model,
            "content": [{"type": "text", "text": "x"}],
            "usage": {
                "input_tokens": inp,
                "cache_read_input_tokens": cache_read,
                "cache_creation_input_tokens": cache_write,
                "output_tokens": out,
            },
        },
    }
    if sidechain:
        ev["isSidechain"] = True
    if agent:
        ev["agentId"] = agent
    return json.dumps(ev)


def _write(path, lines):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def _env(tmp_path, session=None):
    env = dict(os.environ)
    env["HOME"] = str(tmp_path)
    env["USERPROFILE"] = str(tmp_path)
    env["CLAUDE_CONFIG_DIR"] = str(tmp_path / "config")
    env.pop("CLAUDE_CODE_SESSION_ID", None)
    if session:
        env["CLAUDE_CODE_SESSION_ID"] = session
    return env


def _usage(tmp_path, slug, log_lines, session=None, extra=()):
    log = tmp_path / "sparkle-dispatches.log"
    log.write_text("".join(line + "\n" for line in log_lines), encoding="utf-8")
    result = subprocess.run(
        [sys.executable, str(TELEMETRY_PY), "--usage", slug, "--dispatch-log", str(log), *extra],
        cwd=tmp_path, capture_output=True, text=True, env=_env(tmp_path, session),
    )
    assert result.returncode == 0, result.stderr
    return result.stdout


def _line(out, field):
    for line in out.splitlines():
        if line.startswith(f"- {field}: "):
            return line[len(f"- {field}: "):]
    raise AssertionError(f"no '- {field}:' line in:\n{out}")


PROJECTS = "config/projects"


# --- the SessionEnd record ----------------------------------------------------------

def test_the_session_record_counts_its_subagent_transcripts(tmp_path):
    main = tmp_path / "proj" / "s.jsonl"
    _write(main, [_assistant("m1", inp=100)])
    _write(tmp_path / "proj" / "s" / "subagents" / "agent-a1.jsonl",
           [_assistant("a1", inp=7000, sidechain=True, agent="a1")])
    result = subprocess.run(
        [sys.executable, str(TELEMETRY_PY)],
        input=json.dumps({"transcript_path": str(main), "session_id": "s"}),
        cwd=tmp_path, capture_output=True, text=True, env=_env(tmp_path),
    )
    assert result.returncode == 0, result.stderr
    record = json.loads((tmp_path / ".untracked" / "agent-logs" / "telemetry" / "s.json")
                        .read_text(encoding="utf-8"))
    assert record["telemetry_schema"] == 3
    assert record["subagents_aggregate"]["turns"] == 1
    assert record["subagents_aggregate"]["input"] == 7000
    assert record["peak_context_by_agent"]["a1"] == 7000
    assert record["main_loop"]["input"] == 100


# --- --usage <slug> -------------------------------------------------------------------

def test_usage_sums_the_task_sessions_and_this_one_and_nothing_else(tmp_path):
    # s1: an earlier session that dispatched for the task, with one subagent.
    _write(tmp_path / PROJECTS / "p1" / "s1.jsonl", [_assistant("m1", inp=100, out=10, model="claude-opus-5-5")])
    _write(tmp_path / PROJECTS / "p1" / "s1" / "subagents" / "agent-x.jsonl",
           [_assistant("x1", inp=1000, cache_read=4000, out=50, sidechain=True, agent="x")])
    # s2: the session running close, in another project directory (a worktree).
    _write(tmp_path / PROJECTS / "p2" / "s2.jsonl", [_assistant("m2", inp=20, cache_write=300, out=2, model="claude-opus-5-5")])
    # s3: dispatched for a different task.
    _write(tmp_path / PROJECTS / "p1" / "s3.jsonl", [_assistant("m3", inp=99999)])
    out = _usage(tmp_path, "login", [
        "1\tbuild-tdd-agent\tlogin\ts1",
        "2\tbuild-verifier-agent\tlogin\ts1",
        "3\tbuild-tdd-agent\tother\ts3",
    ], session="s2", extra=["--est", "10000", "--measured", "4200"])
    # 100+10 + 1000+4000+50 + 20+300+2
    assert _line(out, "Tokens used").startswith("5482 (")
    assert "uncached input 1120, cache read 4000, cache write 300, output 62" in _line(out, "Tokens used")
    # opus 432 tokens, sonnet 5050: most tokens first
    assert _line(out, "Models") == "claude-sonnet-5-5, claude-opus-5-5"
    assert _line(out, "Peak context") == "5000"
    assert _line(out, "Scout estimate") == "10000 (peak context 0.50x the estimate)"
    assert _line(out, "Scout measured") == "4200"
    source = _line(out, "Tokens source")
    assert "s1" in source and "s2" in source and "s3" not in source
    assert "not found: none" in source


def test_a_session_in_the_log_with_no_transcript_is_named_as_missing(tmp_path):
    _write(tmp_path / PROJECTS / "p1" / "s1.jsonl", [_assistant("m1")])
    out = _usage(tmp_path, "login", ["1\tbuild-tdd-agent\tlogin\ts1", "2\tbuild-tdd-agent\tlogin\tgone"])
    assert "not found: gone" in _line(out, "Tokens source")
    assert _line(out, "Tokens used").startswith("15 (")


def test_a_forked_session_that_copies_history_is_not_counted_twice(tmp_path):
    # /branch and --fork-session copy the transcript into a new session id
    # (https://code.claude.com/docs/en/sessions#branch-a-session): the same responses,
    # by message id, appear in both files.
    shared = _assistant("m1", inp=100, out=0)
    _write(tmp_path / PROJECTS / "p1" / "s1.jsonl", [shared])
    _write(tmp_path / PROJECTS / "p1" / "s2.jsonl", [shared, _assistant("m2", inp=1, out=0)])
    out = _usage(tmp_path, "login", ["1\tbuild-tdd-agent\tlogin\ts1", "2\tbuild-tdd-agent\tlogin\ts2"])
    assert _line(out, "Tokens used").startswith("101 (")


def test_no_transcript_at_all_says_unknown_rather_than_zero(tmp_path):
    out = _usage(tmp_path, "login", [])
    assert _line(out, "Tokens used") == "unknown"
    assert _line(out, "Models") == "unknown"
    assert _line(out, "Peak context") == "unknown"
    assert _line(out, "Scout estimate") == "-"
    assert "this session: not identified" in _line(out, "Tokens source")


def test_a_log_session_id_shaped_like_a_glob_is_ignored(tmp_path):
    _write(tmp_path / PROJECTS / "p1" / "s1.jsonl", [_assistant("m1", inp=100, out=0)])
    out = _usage(tmp_path, "login", ["1\tbuild-tdd-agent\tlogin\t*"])
    assert _line(out, "Tokens used") == "unknown"


def test_a_model_with_no_tokens_is_not_listed(tmp_path):
    # Claude Code writes error turns with model "<synthetic>" and zero usage.
    _write(tmp_path / PROJECTS / "p1" / "s1.jsonl",
           [_assistant("m1"), _assistant("m2", inp=0, out=0, model="<synthetic>")])
    out = _usage(tmp_path, "login", ["1\tbuild-tdd-agent\tlogin\ts1"])
    assert _line(out, "Models") == "claude-sonnet-5-5"


def test_old_three_column_log_lines_are_read_without_a_session(tmp_path):
    _write(tmp_path / PROJECTS / "p1" / "s9.jsonl", [_assistant("m1")])
    out = _usage(tmp_path, "login", ["1\tbuild-tdd-agent\tlogin"], session="s9")
    assert _line(out, "Tokens used").startswith("15 (")
