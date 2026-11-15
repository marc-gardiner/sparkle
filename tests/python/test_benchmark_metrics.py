"""Tests for benchmark/metrics.py (ROADMAP.md Phase 14).

Same tmp_path/no-mocking convention as the other tests here:
synthetic JSONL fixtures on disk, no mocking of the module's own logic.
"""

import json
from pathlib import PurePosixPath, PureWindowsPath

import metrics as bm
import sys


def write_jsonl(path, records):
    with open(path, "w", encoding="utf-8") as f:
        for r in records:
            f.write(json.dumps(r) + "\n")


# ---------------------------------------------------------------------------
# usage accounting
# ---------------------------------------------------------------------------

class TestUsageAccounting:
    def test_empty_bucket_shape(self):
        b = bm.empty_bucket()
        assert b == {"turns": 0, "input": 0, "cache_read": 0, "cache_creation": 0, "output": 0}

    def test_add_usage_accumulates(self):
        b = bm.empty_bucket()
        bm.add_usage(b, {"input_tokens": 10, "output_tokens": 5})
        bm.add_usage(b, {"input_tokens": 3, "cache_read_input_tokens": 100})
        assert b["turns"] == 2
        assert b["input"] == 13
        assert b["output"] == 5
        assert b["cache_read"] == 100

    def test_add_usage_ignores_non_numeric(self):
        b = bm.empty_bucket()
        bm.add_usage(b, {"input_tokens": "not-a-number"})
        assert b["input"] == 0
        assert b["turns"] == 1

    def test_bucket_cost_uses_default_rate_for_unknown_model(self):
        b = bm.empty_bucket()
        b["input"] = 1_000_000
        b["output"] = 1_000_000
        cost = bm.bucket_cost(b, "some-unrecognized-model")
        expected = bm.RATES["_default"]["input"] + bm.RATES["_default"]["output"]
        assert cost == expected

    def test_bucket_cost_prices_each_5_5_model_at_its_published_rate(self):
        # Pinned against the pricing page's own figures (checked 2026-11-15),
        # not against RATES, so a typo in the table or a model id that misses
        # its key fails here. One million tokens on each line, so the cost is
        # the sum of the four $/MTok rates; cache_creation is the 1-hour write.
        b = bm.empty_bucket()
        for key in ("input", "cache_read", "cache_creation", "output"):
            b[key] = 1_000_000
        assert round(bm.bucket_cost(b, "claude-opus-5-5"), 4) == 4.00 + 0.20 + 8.00 + 20.00
        assert round(bm.bucket_cost(b, "claude-sonnet-5-5"), 4) == 2.00 + 0.10 + 4.00 + 10.00
        assert round(bm.bucket_cost(b, "claude-haiku-5-5"), 4) == round(0.10 + 0.01 + 0.20 + 0.50, 4)

    def test_rates_are_marked_verified_with_their_source(self):
        assert bm.RATES_VERIFIED is True
        assert bm.RATES_SOURCE == "https://platform.claude.com/docs/en/about-claude/pricing"
        assert bm.RATES_CHECKED == "2026-11-15"


# ---------------------------------------------------------------------------
# transcript discovery
# ---------------------------------------------------------------------------

class TestEncodeCwd:
    """The encoding is pinned against literals, not against the implementation.

    The two staging tests below call encode_cwd() so they cannot drift from it
    — which is exactly how the previous bug survived, with the test mirroring
    `str(cwd).replace("/", "-")` inline and agreeing with the defect. That makes
    them circular on their own, so these cases carry the rule independently.

    Pure string work, so both cases run on both platforms.
    """

    def test_windows_path_encodes_drive_colon_and_backslashes(self):
        # Ground truth: this directory exists as
        # ~/.claude/projects/C--Users-marca-projects-sparkle on a real Windows
        # install (checked 2026-09-01). The doubled dash is the colon plus the
        # backslash that follows it, each mapping to one "-".
        assert bm.encode_cwd(PureWindowsPath(r"C:\Users\marca\projects\sparkle")) == \
            "C--Users-marca-projects-sparkle"

    def test_posix_path_encoding_is_unchanged(self):
        # The behaviour that already worked, pinned so the Windows fix cannot
        # quietly alter it.
        assert bm.encode_cwd(PurePosixPath("/home/me/projects/sparkle")) == \
            "-home-me-projects-sparkle"


class TestFindTranscript:
    def test_direct_path_found(self, tmp_path):
        root = tmp_path / "projects"
        cwd = tmp_path / "some" / "sut"
        encoded = bm.encode_cwd(cwd)
        session_dir = root / encoded
        session_dir.mkdir(parents=True)
        target = session_dir / "abc123.jsonl"
        target.write_text("{}\n")

        found = bm.find_transcript("abc123", cwd, transcript_root=root)
        assert found == target

    def test_glob_fallback_when_encoding_assumption_wrong(self, tmp_path):
        root = tmp_path / "projects"
        odd_dir = root / "totally-different-encoding"
        odd_dir.mkdir(parents=True)
        target = odd_dir / "xyz789.jsonl"
        target.write_text("{}\n")

        found = bm.find_transcript("xyz789", tmp_path / "some" / "sut", transcript_root=root)
        assert found == target

    def test_missing_root_returns_none(self, tmp_path):
        assert bm.find_transcript("nope", tmp_path, transcript_root=tmp_path / "does-not-exist") is None

    def test_no_match_returns_none(self, tmp_path):
        root = tmp_path / "projects"
        root.mkdir()
        assert bm.find_transcript("nope", tmp_path, transcript_root=root) is None


# ---------------------------------------------------------------------------
# parse_transcript / phase_windows
# ---------------------------------------------------------------------------

class TestParseTranscript:
    def test_valid_jsonl(self, tmp_path):
        path = tmp_path / "t.jsonl"
        write_jsonl(path, [{"a": 1}, {"b": 2}])
        assert bm.parse_transcript(path) == [{"a": 1}, {"b": 2}]

    def test_blank_lines_and_malformed_lines_skipped(self, tmp_path):
        path = tmp_path / "t.jsonl"
        path.write_text('{"a": 1}\n\n not json \n{"b": 2}\n', encoding="utf-8")
        assert bm.parse_transcript(path) == [{"a": 1}, {"b": 2}]


class TestPhaseWindows:
    def test_pairs_start_and_end(self):
        records = [
            {"event": "phase_start", "phase": "task", "timestamp": "t0"},
            {"event": "phase_end", "phase": "task", "timestamp": "t1", "status_marker": "TASK SLUG:", "is_error": False},
            {"event": "phase_start", "phase": "build", "timestamp": "t2"},
            {"event": "phase_end", "phase": "build", "timestamp": "t3", "status_marker": "BUILD_COMPLETE", "is_error": False},
        ]
        windows = bm.phase_windows(records)
        assert windows == [
            {"phase": "task", "start": "t0", "end": "t1", "status_marker": "TASK SLUG:", "is_error": False,
             "model": None},
            {"phase": "build", "start": "t2", "end": "t3", "status_marker": "BUILD_COMPLETE", "is_error": False,
             "model": None},
        ]


# ---------------------------------------------------------------------------
# summarize_run (end-to-end over synthetic fixtures)
# ---------------------------------------------------------------------------

class TestSummarizeRun:
    def _stage(self, tmp_path):
        run_dir = tmp_path / "run"
        run_dir.mkdir()
        cwd = tmp_path / "sut"
        cwd.mkdir()
        return run_dir, cwd

    def test_end_to_end_aggregates_main_loop_and_subagents(self, tmp_path):
        run_dir, cwd = self._stage(tmp_path)
        label = "candidate"
        session_id = "sess-1"

        write_jsonl(run_dir / f"{label}.harness.log", [
            {"event": "phase_start", "phase": "task", "timestamp": "t0", "session_id": session_id},
            {"event": "phase_end", "phase": "task", "timestamp": "t1", "session_id": session_id,
             "status_marker": "TASK SLUG:", "is_error": False},
        ])

        transcript_root = tmp_path / "projects"
        encoded = bm.encode_cwd(cwd)
        (transcript_root / encoded).mkdir(parents=True)
        write_jsonl(transcript_root / encoded / f"{session_id}.jsonl", [
            {
                "isSidechain": False,
                "message": {
                    "model": "claude-sonnet-5",
                    "usage": {"input_tokens": 100, "output_tokens": 50},
                    "content": [{"type": "tool_use", "name": "Task", "input": {"subagent_type": "sparkle:build-orchestrator-agent"}}],
                },
            },
            {
                "isSidechain": True,
                "message": {
                    "model": "claude-sonnet-5",
                    "usage": {"input_tokens": 20, "output_tokens": 10},
                },
            },
        ])

        summary = bm.summarize_run(run_dir, label, cwd, transcript_root=transcript_root)

        assert summary["main_loop"]["turns"] == 1
        assert summary["subagents_aggregate"]["turns"] == 1
        assert summary["subagent_dispatches"] == {"sparkle:build-orchestrator-agent": 1}
        assert summary["totals"]["turns"] == 2
        assert summary["totals"]["sub_agent_dispatch_count"] == 1
        assert summary["phases"][0]["status_marker"] == "TASK SLUG:"
        # Replaced by per-dispatch records (TestPerDispatch); the null field is gone.
        assert "turns_removed_per_dispatch" not in summary
        assert summary["grounding_ratio"] is None

    def test_reads_subagent_transcripts_beside_the_main_one(self, tmp_path):
        # Claude Code writes subagent turns to <sid>/subagents/agent-*.jsonl,
        # not inline. Reading only <sid>.jsonl reported subagent cost as 0.
        run_dir, cwd = self._stage(tmp_path)
        label = "candidate"
        session_id = "sess-1"
        write_jsonl(run_dir / f"{label}.harness.log", [
            {"event": "phase_start", "phase": "task", "timestamp": "t0", "session_id": session_id},
        ])
        session_dir = tmp_path / "projects" / bm.encode_cwd(cwd)
        (session_dir / session_id / "subagents").mkdir(parents=True)
        write_jsonl(session_dir / f"{session_id}.jsonl", [
            {"message": {"id": "m1", "model": "claude-opus-5-5",
                         "usage": {"input_tokens": 100, "output_tokens": 50}}},
        ])
        write_jsonl(session_dir / session_id / "subagents" / "agent-a1.jsonl", [
            {"message": {"id": "s1", "model": "claude-sonnet-5-5",
                         "usage": {"input_tokens": 20, "output_tokens": 10}}},
        ])

        summary = bm.summarize_run(run_dir, label, cwd, transcript_root=tmp_path / "projects")

        assert summary["main_loop"]["turns"] == 1
        assert summary["subagents_aggregate"]["turns"] == 1
        assert summary["subagents_aggregate"]["output"] == 10
        assert set(summary["by_model"]) == {"claude-opus-5-5", "claude-sonnet-5-5"}

    def test_missing_harness_log_yields_empty_phases(self, tmp_path):
        run_dir, cwd = self._stage(tmp_path)
        summary = bm.summarize_run(run_dir, "nolog", cwd, transcript_root=tmp_path / "projects")
        assert summary["phases"] == []
        assert summary["totals"]["turns"] == 0
        assert summary["totals"]["cost_per_turn_usd"] is None


# ---------------------------------------------------------------------------
# per-dispatch attribution (ROADMAP.md Phase 27's metric, in a form one run can compute)
# ---------------------------------------------------------------------------

class TestPerDispatch:
    """One subagent file is one dispatch that actually ran; its .meta.json names
    the agent type and the tool call that started it. A dispatch the hooks
    blocked leaves a tool_use in the main transcript and no file at all."""

    def _stage(self, tmp_path, *, with_meta=True):
        run_dir = tmp_path / "run"
        run_dir.mkdir()
        cwd = tmp_path / "sut"
        cwd.mkdir()
        write_jsonl(run_dir / "c.harness.log", [
            {"event": "phase_start", "phase": "task", "timestamp": "t0", "session_id": "sess-1"},
        ])
        session_dir = tmp_path / "projects" / bm.encode_cwd(cwd)
        subdir = session_dir / "sess-1" / "subagents"
        subdir.mkdir(parents=True)
        write_jsonl(session_dir / "sess-1.jsonl", [
            {"message": {"id": "m1", "model": "claude-opus-5-5",
                         "usage": {"input_tokens": 10, "cache_read_input_tokens": 1000,
                                   "cache_creation_input_tokens": 500, "output_tokens": 20},
                         "content": [{"type": "tool_use", "id": "tu1", "name": "Agent",
                                      "input": {"subagent_type": "sparkle:build-tdd-agent"}}]}},
            {"message": {"id": "m2", "model": "claude-opus-5-5",
                         "usage": {"input_tokens": 10, "cache_read_input_tokens": 2000,
                                   "cache_creation_input_tokens": 100, "output_tokens": 30},
                         "content": [{"type": "tool_use", "id": "tu2", "name": "Agent",
                                      "input": {"subagent_type": "sparkle:build-tdd-agent"}}]}},
        ])
        write_jsonl(subdir / "agent-a1.jsonl", [
            {"message": {"id": "s1", "model": "claude-sonnet-5-5",
                         "usage": {"input_tokens": 2, "cache_creation_input_tokens": 30000, "output_tokens": 100}}},
            # The same response again (one line per content block): counted once.
            {"message": {"id": "s1", "model": "claude-sonnet-5-5",
                         "usage": {"input_tokens": 2, "cache_creation_input_tokens": 30000, "output_tokens": 100}}},
            {"message": {"id": "s2", "model": "claude-sonnet-5-5",
                         "usage": {"input_tokens": 2, "cache_read_input_tokens": 30000,
                                   "cache_creation_input_tokens": 1000, "output_tokens": 400}}},
        ])
        if with_meta:
            (subdir / "agent-a1.meta.json").write_text(json.dumps({
                "agentType": "sparkle:build-tdd-agent", "toolUseId": "tu1", "description": "TDD the flag",
            }), encoding="utf-8")
        return run_dir, cwd, tmp_path / "projects"

    def test_one_record_per_subagent_file_with_type_from_meta(self, tmp_path):
        run_dir, cwd, root = self._stage(tmp_path)
        summary = bm.summarize_run(run_dir, "c", cwd, transcript_root=root)
        assert len(summary["subagents"]) == 1
        rec = summary["subagents"][0]
        assert rec["agent_type"] == "sparkle:build-tdd-agent"
        assert rec["description"] == "TDD the flag"
        assert rec["model"] == "claude-sonnet-5-5"
        assert rec["turns"] == 2
        assert rec["cache_creation"] == 31000
        assert rec["cold_start_tokens"] == 30000
        assert rec["result_tokens"] == 400

    def test_peak_context_is_the_largest_single_request(self, tmp_path):
        run_dir, cwd, root = self._stage(tmp_path)
        summary = bm.summarize_run(run_dir, "c", cwd, transcript_root=root)
        # input + cache_read + cache_creation of the biggest response, not a sum over turns.
        assert summary["peak_context"] == {"main_loop": 2110, "subagent_max": 31002}
        assert summary["subagents"][0]["peak_context"] == 31002

    def test_cost_of_a_dispatch_uses_its_own_model(self, tmp_path):
        run_dir, cwd, root = self._stage(tmp_path)
        rec = bm.summarize_run(run_dir, "c", cwd, transcript_root=root)["subagents"][0]
        # 4 in @ $2 + 30000 read @ $0.10 + 31000 write @ $4 + 500 out @ $10, per million.
        assert rec["cost_usd"] == round(4 * 2 / 1e6 + 30000 * 0.10 / 1e6 + 31000 * 4 / 1e6 + 500 * 10 / 1e6, 4)

    def test_delegation_margin_is_negative_when_cold_start_dwarfs_the_work(self, tmp_path):
        run_dir, cwd, root = self._stage(tmp_path)
        summary = bm.summarize_run(run_dir, "c", cwd, transcript_root=root)
        rec = summary["subagents"][0]
        # X = 1000 written after the first turn, K = 30000 cold start, R = 400 returned.
        # Opus parent writes $8/M, Sonnet worker $4/M:
        #   X*8 - ((K+X)*4 + R*8) = 8000 - (124000 + 3200) = -119200 (micro-dollars)
        assert rec["delegation_margin_usd"] == -0.1192
        assert summary["parent_model"] == "claude-opus-5-5"
        assert "writes only" in summary["delegation_margin_basis"]

    def test_a_dispatch_with_no_subagent_file_is_counted_as_not_run(self, tmp_path):
        run_dir, cwd, root = self._stage(tmp_path)
        summary = bm.summarize_run(run_dir, "c", cwd, transcript_root=root)
        assert summary["subagent_dispatches"] == {"sparkle:build-tdd-agent": 2}
        assert summary["dispatches_not_run"] == 1  # tu2 was blocked

    def test_without_meta_files_the_type_is_unknown_and_not_run_is_unknowable(self, tmp_path):
        run_dir, cwd, root = self._stage(tmp_path, with_meta=False)
        summary = bm.summarize_run(run_dir, "c", cwd, transcript_root=root)
        assert summary["subagents"][0]["agent_type"] == "(unknown)"
        assert summary["dispatches_not_run"] is None

    def test_no_main_loop_responses_means_no_margin(self, tmp_path):
        run_dir, cwd, root = self._stage(tmp_path)
        write_jsonl(root / bm.encode_cwd(cwd) / "sess-1.jsonl", [])
        summary = bm.summarize_run(run_dir, "c", cwd, transcript_root=root)
        assert summary["parent_model"] is None
        assert summary["subagents"][0]["delegation_margin_usd"] is None

    def test_schema_version_marks_the_new_shape(self, tmp_path):
        run_dir, cwd, root = self._stage(tmp_path)
        assert bm.summarize_run(run_dir, "c", cwd, transcript_root=root)["metrics_schema"] == 2


# ===========================================================================
# Bug-hunt regression cases (bug hunt 2026-11-06, area D)
#
# Each case asserted the CORRECT behaviour of a defect that was still there,
# so it was red until its fix landed; each keeps its BUG id, the comment on
# what was wrong, and a control (tests/README.md, "Bug-hunt cases").
# ===========================================================================

def _exit_code(fn):
    """main()'s status, whether it returns it or raises SystemExit."""
    try:
        rc = fn()
    except SystemExit as e:
        rc = e.code
    return 0 if rc is None else rc


# ---------------------------------------------------------------------------
# BUG-251  benchmark/metrics.py summarize_run() lines 279-296, main() 386-406.
#
# A missing <label>.harness.log reads as `log_records = []`; a session id whose
# transcript find_transcript() cannot locate is skipped. Either way no event is
# read, and main() still writes a complete-looking summary -- turns 0,
# cost_usd 0.0 -- prints "wrote ..." and exits 0. compare.py then reports the
# candidate as "cheaper" than any baseline. Measured nothing must not read as a
# free run: compare.py's own quality_gate fails closed on exactly that ("makes
# 'measured nothing' the one outcome it must never render as a pass"). Correct:
# exit non-zero (or refuse to write) when no harness log, or no transcript for
# any of its sessions, was found.

def _metrics_main(monkeypatch, run_dir, label, cwd, out, root):
    monkeypatch.setattr(sys, "argv", [
        "metrics.py", "--run-dir", str(run_dir), "--label", label, "--cwd", str(cwd),
        "--out", str(out), "--transcript-root", str(root)])
    return _exit_code(bm.main)


def test_metrics_refuses_a_run_dir_with_no_harness_log(tmp_path, monkeypatch):
    run_dir = tmp_path / "runs" / "gone"
    run_dir.mkdir(parents=True)
    root = tmp_path / "projects"
    root.mkdir()
    rc = _metrics_main(monkeypatch, run_dir, "gone", run_dir / "sut", tmp_path / "m.json", root)
    assert rc != 0, (
        "no gone.harness.log in the run dir, yet metrics.py exited 0 with a zero-cost summary "
        "-- compare.py would call this run 'cheaper' than any baseline")


def test_metrics_refuses_when_no_session_transcript_is_found(tmp_path, monkeypatch):
    run_dir = tmp_path / "runs" / "r"
    run_dir.mkdir(parents=True)
    (run_dir / "r.harness.log").write_text(json.dumps(
        {"event": "phase_start", "phase": "task", "timestamp": "t", "session_id": "abc"}) + "\n",
        encoding="utf-8")
    root = tmp_path / "projects"
    root.mkdir()
    rc = _metrics_main(monkeypatch, run_dir, "r", run_dir / "sut", tmp_path / "m.json", root)
    assert rc != 0, "session abc has no transcript anywhere, yet metrics.py exited 0 with 0 turns"


def test_bug251_control_a_found_transcript_is_summarised(tmp_path, monkeypatch):
    run_dir = tmp_path / "runs" / "r"
    run_dir.mkdir(parents=True)
    (run_dir / "r.harness.log").write_text(json.dumps(
        {"event": "phase_start", "phase": "task", "timestamp": "t", "session_id": "abc"}) + "\n",
        encoding="utf-8")
    root = tmp_path / "projects"
    (root / "somewhere").mkdir(parents=True)
    (root / "somewhere" / "abc.jsonl").write_text(json.dumps({"type": "assistant", "message": {
        "id": "m1", "model": "claude-sonnet-5-5", "usage": {"input_tokens": 10, "output_tokens": 5}}}) + "\n",
        encoding="utf-8")
    out = tmp_path / "m.json"
    assert _metrics_main(monkeypatch, run_dir, "r", run_dir / "sut", out, root) == 0
    assert json.loads(out.read_text(encoding="utf-8"))["totals"]["turns"] == 1


# ---------------------------------------------------------------------------
# BUG-262  benchmark/metrics.py parse_transcript() lines 243-254, summarize_run()
# lines 296 and 312.
#
# The sibling of BUG-41 (fixed in templates/claude_telemetry.py read_events()):
# parse_transcript appends whatever json.loads returns. A line that is valid JSON
# but not an object (`null`, `[]`, a number) reaches `ev.get("message", {})` and
# raises AttributeError (or `{**ev, ...}` raises TypeError for a subagent file),
# so the whole metrics run dies with a traceback. Correct: skip non-object lines,
# as read_events() does, and count the rest.

def test_a_non_object_transcript_line_is_skipped_not_fatal(tmp_path):
    run_dir = tmp_path / "runs" / "r"
    run_dir.mkdir(parents=True)
    (run_dir / "r.harness.log").write_text(json.dumps(
        {"event": "phase_start", "phase": "task", "timestamp": "t", "session_id": "abc"}) + "\n",
        encoding="utf-8")
    root = tmp_path / "projects"
    (root / "p").mkdir(parents=True)
    (root / "p" / "abc.jsonl").write_text("null\n" + json.dumps({"type": "assistant", "message": {
        "id": "m1", "model": "claude-sonnet-5-5", "usage": {"input_tokens": 10, "output_tokens": 5}}}) + "\n",
        encoding="utf-8")
    summary = bm.summarize_run(run_dir, "r", tmp_path / "sut", root)
    assert summary["totals"]["turns"] == 1


def test_metrics_refuses_a_harness_log_that_names_no_session(tmp_path, monkeypatch):
    # BUG-251's third way to measure nothing: the log is there but holds no
    # session_id (a run that died before its first turn).
    run_dir = tmp_path / "runs" / "r"
    run_dir.mkdir(parents=True)
    (run_dir / "r.harness.log").write_text(json.dumps(
        {"event": "stage", "timestamp": "t"}) + "\n", encoding="utf-8")
    root = tmp_path / "projects"
    root.mkdir()
    out = tmp_path / "m.json"
    rc = _metrics_main(monkeypatch, run_dir, "r", run_dir / "sut", out, root)
    assert rc != 0 and not out.exists()
