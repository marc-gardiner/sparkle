"""Regression tests for the Python half of the 2026-09-27 bug hunt
(ROADMAP.md Phase 86): BUG-79 through BUG-82.

Every repro here was red against the code as it stood when the hunt ran, and
each has a control beside it asserting the neighbouring correct behaviour — a
fix that turns a control red is too broad.
"""

import json
import os
import subprocess
import sys
from pathlib import Path
from unittest import mock

import pytest

import claude_transcript_to_md as ttm
import harness
import metrics

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
TELEMETRY_PY = REPO_ROOT / "templates" / "claude_telemetry.py"


# ---------------------------------------------------------------------------
# BUG-79  templates/claude_telemetry.py + benchmark/metrics.py
#
# Claude Code writes one assistant API response as several transcript lines,
# one per content block, each repeating the response's full `usage`. Summing
# per line multiplied turns and tokens by the block count.
# ---------------------------------------------------------------------------

def _split_response(msg_id, request_id, blocks, usage, sidechain=False, model="m"):
    """One API response as Claude Code writes it: one line per content block,
    every line carrying the same id, requestId and usage."""
    return [
        {
            "type": "assistant",
            "requestId": request_id,
            "isSidechain": sidechain,
            "timestamp": "2026-09-27T10:00:00Z",
            "message": {
                "id": msg_id,
                "role": "assistant",
                "model": model,
                "content": [block],
                "usage": usage,
            },
        }
        for block in blocks
    ]


USAGE = {"input_tokens": 10, "cache_read_input_tokens": 100,
         "cache_creation_input_tokens": 5, "output_tokens": 7}

THREE_BLOCKS = [
    {"type": "thinking", "thinking": "..."},
    {"type": "text", "text": "hi"},
    {"type": "tool_use", "id": "t1", "name": "Agent", "input": {"subagent_type": "x"}},
]


def _run_telemetry(tmp_path, events):
    transcript = tmp_path / "transcript.jsonl"
    transcript.write_text("\n".join(json.dumps(e) for e in events) + "\n", encoding="utf-8")
    env = dict(os.environ, HOME=str(tmp_path))
    proc = subprocess.run(
        [sys.executable, str(TELEMETRY_PY)],
        input=json.dumps({"transcript_path": str(transcript), "session_id": "s86"}),
        cwd=tmp_path, capture_output=True, text=True, env=env,
    )
    assert proc.returncode == 0, proc.stderr
    record = tmp_path / ".untracked" / "agent-logs" / "telemetry" / "s86.json"
    return json.loads(record.read_text(encoding="utf-8"))


def test_bug79_telemetry_counts_a_split_response_once(tmp_path):
    rec = _run_telemetry(tmp_path, _split_response("msg_1", "req_1", THREE_BLOCKS, USAGE))
    assert rec["main_loop"]["turns"] == 1
    assert rec["main_loop"]["output"] == 7
    assert rec["main_loop"]["total_input"] == 115
    assert rec["by_model"]["m"]["turns"] == 1


def test_bug79_telemetry_still_counts_every_dispatch_block(tmp_path):
    # The tool_use lives in ONE of the split lines; deduplicating usage must
    # not deduplicate the dispatch count along with it.
    rec = _run_telemetry(tmp_path, _split_response("msg_1", "req_1", THREE_BLOCKS, USAGE))
    assert rec["totals"]["sub_agent_dispatch_count"] == 1


def test_bug79_control_telemetry_counts_distinct_responses_separately(tmp_path):
    events = (_split_response("msg_1", "req_1", THREE_BLOCKS[:1], USAGE)
              + _split_response("msg_2", "req_2", THREE_BLOCKS[:1], USAGE))
    rec = _run_telemetry(tmp_path, events)
    assert rec["main_loop"]["turns"] == 2
    assert rec["main_loop"]["output"] == 14


def test_bug79_control_telemetry_lines_without_an_id_are_each_counted(tmp_path):
    # No id means nothing to deduplicate on: the old per-line behaviour stands.
    events = _split_response(None, None, THREE_BLOCKS[:2], USAGE)
    rec = _run_telemetry(tmp_path, events)
    assert rec["main_loop"]["turns"] == 2


def _metrics_summary(tmp_path, events):
    run_dir = tmp_path / "run"
    run_dir.mkdir()
    (run_dir / "L.harness.log").write_text(
        json.dumps({"event": "phase_start", "phase": "task", "timestamp": "t0", "session_id": "sid"}) + "\n",
        encoding="utf-8",
    )
    root = tmp_path / "projects"
    (root / "x").mkdir(parents=True)
    (root / "x" / "sid.jsonl").write_text("\n".join(json.dumps(e) for e in events) + "\n", encoding="utf-8")
    return metrics.summarize_run(run_dir, "L", tmp_path, transcript_root=root)


def test_bug79_metrics_counts_a_split_response_once(tmp_path):
    summary = _metrics_summary(tmp_path, _split_response("msg_1", "req_1", THREE_BLOCKS, USAGE))
    assert summary["totals"]["turns"] == 1
    assert summary["main_loop"]["output"] == 7
    single = metrics.bucket_cost(dict(metrics.empty_bucket(), **{
        "input": 10, "cache_read": 100, "cache_creation": 5, "output": 7}), "m")
    assert summary["totals"]["cost_usd"] == round(single, 4)


def test_bug79_control_metrics_counts_distinct_responses_separately(tmp_path):
    events = (_split_response("msg_1", "req_1", THREE_BLOCKS[:1], USAGE)
              + _split_response("msg_2", "req_2", THREE_BLOCKS[:1], USAGE, sidechain=True))
    summary = _metrics_summary(tmp_path, events)
    assert summary["main_loop"]["turns"] == 1
    assert summary["subagents_aggregate"]["turns"] == 1


# ---------------------------------------------------------------------------
# BUG-80  templates/claude_transcript_to_md.py
#
# A tool_result whose content is a list of blocks was json.dumps'd onto one
# line, so trim_long_output never saw a line break and nothing was trimmed.
# ---------------------------------------------------------------------------

def _render(result_content):
    events = [
        {"type": "assistant", "message": {"role": "assistant", "content": [
            {"type": "tool_use", "id": "t1", "name": "Bash", "input": {}}]}},
        {"type": "user", "message": {"role": "user", "content": [
            {"type": "tool_result", "tool_use_id": "t1", "content": result_content}]}},
    ]
    return ttm.generate_markdown(
        "s", Path("/x"), Path("/r"), {"branch": "b", "commit": "c", "dirty": False}, events,
    )


def test_bug80_list_shaped_result_is_trimmed_like_a_string():
    long_text = "\n".join(f"line {i}" for i in range(1000))
    md = _render([{"type": "text", "text": long_text}])
    assert "lines omitted" in md
    assert "*(Output trimmed)*" in md
    assert "line 0\nline 1\n" in md          # real line breaks, not escaped "\\n"


def test_bug80_list_text_blocks_render_as_text_not_json():
    md = _render([{"type": "text", "text": "hello"}, {"type": "text", "text": "world"}])
    assert "```\nhello\nworld\n```" in md
    assert '"type": "text"' not in md


def test_bug80_control_a_non_text_block_is_still_rendered_as_json():
    md = _render([{"type": "text", "text": "caption"},
                  {"type": "image", "source": {"type": "base64", "data": "AAAA"}}])
    assert "caption" in md
    assert '"type": "image"' in md


def test_bug80_control_a_string_result_is_unchanged():
    long_text = "\n".join(f"line {i}" for i in range(1000))
    md = _render(long_text)
    assert "lines omitted" in md


# ---------------------------------------------------------------------------
# BUG-81  benchmark/harness.py RunConfig.from_json
#
# fixture_dir and scratch_root were not resolved against the repo root, unlike
# plugin_dir and settings_file, so a relative config path depended on the cwd.
# ---------------------------------------------------------------------------

def test_bug81_relative_paths_resolve_against_the_repo_root(tmp_path, monkeypatch):
    cfg = tmp_path / "cfg.json"
    cfg.write_text(json.dumps({
        "label": "x",
        "fixture_dir": "benchmark/fixtures/hello-world",
        "scratch_root": "benchmark/.runs",
    }), encoding="utf-8")
    monkeypatch.chdir(tmp_path)                     # anywhere but the repo root
    config = harness.RunConfig.from_json(cfg)
    assert config.fixture_dir == harness.REPO_ROOT / "benchmark" / "fixtures" / "hello-world"
    assert config.fixture_dir.is_dir()
    assert config.scratch_root == harness.REPO_ROOT / "benchmark" / ".runs"


def test_bug81_the_shipped_example_config_names_a_real_fixture(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    config = harness.RunConfig.from_json(REPO_ROOT / "benchmark" / "config.example.json")
    assert config.fixture_dir.is_dir()


def test_bug81_control_absolute_paths_are_kept_as_given(tmp_path):
    cfg = tmp_path / "cfg.json"
    cfg.write_text(json.dumps({"label": "x", "fixture_dir": str(tmp_path / "fx"),
                               "scratch_root": str(tmp_path / "runs")}), encoding="utf-8")
    config = harness.RunConfig.from_json(cfg)
    assert config.fixture_dir == tmp_path / "fx"
    assert config.scratch_root == tmp_path / "runs"


# ---------------------------------------------------------------------------
# BUG-82  benchmark/harness.py main()
#
# Any exception other than HarnessHalt reached `finally` with failed=False and
# teardown() deleted the run dir — the post-mortem of exactly the failed run.
# ---------------------------------------------------------------------------

def _main_with(tmp_path, monkeypatch, side_effect):
    calls = []
    monkeypatch.setattr(harness, "run_lifecycle", mock.Mock(side_effect=side_effect))
    monkeypatch.setattr(harness, "teardown", lambda config, keep: calls.append(keep))
    monkeypatch.setattr(sys, "argv", ["harness.py", "--label", "t86"])
    return calls


def test_bug82_an_unexpected_exception_keeps_the_run_dir(tmp_path, monkeypatch):
    calls = _main_with(tmp_path, monkeypatch, subprocess.CalledProcessError(1, ["claude"]))
    with pytest.raises(subprocess.CalledProcessError):
        harness.main()
    assert calls == [True]


def test_bug82_a_halt_keeps_the_run_dir(tmp_path, monkeypatch):
    calls = _main_with(tmp_path, monkeypatch, harness.HarnessHalt("stop"))
    assert harness.main() == 1
    assert calls == [True]


def test_bug82_control_a_clean_run_is_torn_down(tmp_path, monkeypatch):
    calls = _main_with(tmp_path, monkeypatch, None)
    harness.run_lifecycle.return_value = []
    assert harness.main() == 0
    assert calls == [False]
