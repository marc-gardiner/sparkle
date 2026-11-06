"""Bug-hunt repros, 2026-11-06 sweep, area D: benchmark/ (harness.py, metrics.py,
compare.py) and its config example.

Every case marked `@bughunt` asserts the CORRECT behaviour of a defect that is
still unfixed, so it FAILS today. It is skipped unless SPARKLE_BUGHUNT=1:

    SPARKLE_BUGHUNT=1 python -m pytest tests/python/test_bughunt_d_benchmark.py -q

The remediation document (.untracked/bug-hunt-2026-11-06-d.md, gitignored) has one
section per BUG id. As each bug is fixed, delete that case's `@bughunt` line so it
runs unconditionally, and move it beside its siblings (test_benchmark_harness.py,
test_benchmark_metrics.py, test_benchmark_compare.py) or leave it here under its
BUG id (tests/README.md, "Bug-hunt cases").

Cases named `..._control` are NOT gated: they pin the neighbouring behaviour that
is correct today, so a fix that turns one red is too broad.
"""

import json
import os
import re
import subprocess
import sys
from pathlib import Path

import pytest

import compare as bc
import harness as bh
import metrics as bm

REPO_ROOT = Path(__file__).resolve().parent.parent.parent

bughunt = pytest.mark.skipif(
    os.getenv("SPARKLE_BUGHUNT") != "1",
    reason="bug-hunt repro, area D (SPARKLE_BUGHUNT=1 to run)",
)


def _fixture(tmp_path):
    fixture = tmp_path / "fixture"
    (fixture / ".sparkle").mkdir(parents=True)
    (fixture / "hello.py").write_text("def greet():\n    return 'hi'\n", encoding="utf-8")
    (fixture / ".sparkle" / "sparkle-config.md").write_text(
        "worktree_root: {{WORKTREE_ROOT}}\n", encoding="utf-8")
    return fixture


def _exit_code(fn):
    """main()'s status, whether it returns it or raises SystemExit."""
    try:
        rc = fn()
    except SystemExit as e:
        rc = e.code
    return 0 if rc is None else rc


# ---------------------------------------------------------------------------
# BUG-250  benchmark/harness.py main() lines 742-757; benchmark/README.md
# "Procedure (cost comparison)" step 2; skills/benchmark-compare/SKILL.md
# "Procedure" step 1.
#
# main() calls teardown(config, keep=args.keep or failed). A run that succeeds
# has failed=False, so without --keep teardown() deletes benchmark/.runs/<label>/
# whole: the scratch SUT AND <label>.harness.log. Every documented invocation of
# harness.py omits --keep, and the very next documented step is
# `metrics.py --run-dir benchmark/.runs/<label> ...`, which reads that log, then
# `compare.py --sut-dir benchmark/.runs/<label>/sut`, which runs the SUT's tests.
# So the procedure as written can only produce a metrics file for a run that
# FAILED; a successful run leaves nothing to measure (and metrics.py then writes
# an all-zero summary without complaint, BUG-251).
#
# The test runs every `python benchmark/harness.py ...` line the two documents
# print, with run_lifecycle stubbed to a successful run, and asserts what the next
# step reads is still there. It passes under either fix: harness.py keeping a
# successful run, or the documents adding --keep.

def _documented_invocations():
    found = []
    for doc in (REPO_ROOT / "benchmark" / "README.md",
                REPO_ROOT / "skills" / "benchmark-compare" / "SKILL.md"):
        for m in re.finditer(r"python benchmark/harness\.py ([^`\n]*)", doc.read_text(encoding="utf-8")):
            found.append((doc.relative_to(REPO_ROOT).as_posix(), m.group(1).strip()))
    return found


@bughunt
@pytest.mark.parametrize("doc,args", _documented_invocations())
def test_documented_harness_invocation_leaves_what_metrics_and_compare_read(tmp_path, monkeypatch, doc, args):
    cfg = tmp_path / "config.json"
    cfg.write_text(json.dumps({
        "label": "doc-run",
        "fixture_dir": str(_fixture(tmp_path)),
        "scratch_root": str(tmp_path / "runs"),
    }), encoding="utf-8")
    argv = args.split()
    if "--config" in argv:
        argv[argv.index("--config") + 1] = str(cfg)
    seen = {}

    def successful_run(config):
        sut = bh.stage(config)
        bh._append_log(config.run_dir(), config.label,
                       {"event": "phase_start", "phase": "task", "timestamp": "t", "session_id": "s"})
        seen["run_dir"], seen["label"], seen["sut"] = config.run_dir(), config.label, sut
        return []

    monkeypatch.setattr(bh, "run_lifecycle", successful_run)
    monkeypatch.setattr(sys, "argv", ["harness.py"] + argv)
    assert _exit_code(bh.main) == 0
    log = seen["run_dir"] / f"{seen['label']}.harness.log"
    assert log.exists(), (
        f"{doc}: `harness.py {args}` succeeded and deleted {log.name} -- the next documented "
        "step (metrics.py --run-dir benchmark/.runs/<label>) has nothing to read")
    assert seen["sut"].is_dir(), (
        f"{doc}: `harness.py {args}` succeeded and deleted the SUT that compare.py --sut-dir runs")


def test_bug250_control_keep_preserves_a_successful_run(tmp_path, monkeypatch):
    cfg = tmp_path / "config.json"
    cfg.write_text(json.dumps({"label": "kept", "fixture_dir": str(_fixture(tmp_path)),
                               "scratch_root": str(tmp_path / "runs")}), encoding="utf-8")

    def successful_run(config):
        bh.stage(config)
        bh._append_log(config.run_dir(), config.label, {"event": "phase_start", "phase": "t",
                                                        "timestamp": "t", "session_id": "s"})
        return []

    monkeypatch.setattr(bh, "run_lifecycle", successful_run)
    monkeypatch.setattr(sys, "argv", ["harness.py", "--config", str(cfg), "--keep"])
    assert _exit_code(bh.main) == 0
    assert (tmp_path / "runs" / "kept" / "kept.harness.log").exists()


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


@bughunt
def test_metrics_refuses_a_run_dir_with_no_harness_log(tmp_path, monkeypatch):
    run_dir = tmp_path / "runs" / "gone"
    run_dir.mkdir(parents=True)
    root = tmp_path / "projects"
    root.mkdir()
    rc = _metrics_main(monkeypatch, run_dir, "gone", run_dir / "sut", tmp_path / "m.json", root)
    assert rc != 0, (
        "no gone.harness.log in the run dir, yet metrics.py exited 0 with a zero-cost summary "
        "-- compare.py would call this run 'cheaper' than any baseline")


@bughunt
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
# BUG-252  benchmark/harness.py stage() lines 371-374 (and teardown() 409-411).
#
# run_dir = scratch_root / label, and stage() rmtree's it if it exists. The label
# is free text from --label or the config, and nothing checks it. `--label .`
# (or "label": "" in a config) makes run_dir the scratch root itself, so stage()
# deletes every other run kept there for post-mortem; `..` deletes the scratch
# root's PARENT (benchmark/ by default); an absolute path deletes wherever it
# points. Correct: refuse a label that is not a single plain path component (or
# whose resolved run dir is not strictly inside scratch_root) BEFORE deleting
# anything. Raising is an acceptable outcome; the assertion is only that nothing
# outside <scratch_root>/<label>/ was removed.

@bughunt
@pytest.mark.parametrize("label", [".", ".."])
def test_stage_never_deletes_outside_its_own_run_dir(tmp_path, label):
    outer = tmp_path / "outer"
    scratch = outer / "runs"
    kept = scratch / "earlier-run" / "earlier-run.harness.log"
    kept.parent.mkdir(parents=True)
    kept.write_text("post-mortem\n", encoding="utf-8")
    precious = outer / "precious.txt"
    precious.write_text("not the harness's to delete\n", encoding="utf-8")
    config = bh.RunConfig(label=label, fixture_dir=_fixture(tmp_path), scratch_root=scratch)
    try:
        bh.stage(config)
    except Exception:
        pass  # refusing the label is a correct fix
    assert precious.exists(), f"--label {label!r}: stage() deleted a file outside the scratch root"
    assert kept.exists(), f"--label {label!r}: stage() deleted another run's kept post-mortem"


def test_bug252_control_a_plain_label_leaves_other_runs(tmp_path):
    scratch = tmp_path / "runs"
    kept = scratch / "earlier-run" / "earlier-run.harness.log"
    kept.parent.mkdir(parents=True)
    kept.write_text("post-mortem\n", encoding="utf-8")
    config = bh.RunConfig(label="new-run", fixture_dir=_fixture(tmp_path), scratch_root=scratch)
    sut = bh.stage(config)
    assert (sut / "hello.py").exists()
    assert kept.exists()


# ---------------------------------------------------------------------------
# BUG-253  benchmark/harness.py RATE_LIMIT_PATTERNS lines 86-97.
#
# The pattern for "You've hit your <x> limit" is
# `\bhit\s+(?:your|the)\s+(?:\w+\s+){0,2}limits?\b`. `\w+` cannot match "5-hour"
# (the hyphen), so Claude Code's current wording -- seen verbatim in a local
# transcript on 2026-11-06: "You've hit your 5-hour limit · resets 9:30pm
# (America/Toronto)" -- is not recognised. The run halts with the generic
# "ended with an error" instead of the distinct "subscription usage/rate limit --
# not a Sparkle bug" message the module promises. "weekly limit" and the older
# "session limit" still match.

def _failed(text):
    return bh.PhaseResult(command="task", session_id="s", started_at="a", ended_at="b",
                          status_marker=None, is_error=True, cost_usd=None, num_turns=None,
                          duration_ms=None, raw_result_text=text)


@bughunt
def test_the_five_hour_limit_message_is_a_rate_limit():
    text = "You've hit your 5-hour limit · resets 9:30pm (America/Toronto)"
    assert bh._is_rate_limited(_failed(text)), f"not recognised as a rate limit: {text!r}"


def test_bug253_control_weekly_limit_matches_and_plain_error_does_not():
    assert bh._is_rate_limited(_failed("You've hit your weekly limit · resets 11pm (America/Toronto)"))
    assert not bh._is_rate_limited(_failed("API Error: 500 Internal server error"))


# ---------------------------------------------------------------------------
# BUG-254  benchmark/config.example.json "resolutions": {}; harness.py
# RunConfig.resolutions default (lines 236-238) and from_json() (line 298).
#
# Since Scout (2026-10-29) RunConfig defaults resolutions to
# {"task": "Approve the Scout graph as shown, then continue."} -- "the one
# expected by default". config.example.json, which the README says to copy for
# every cost run, still carries "resolutions": {}, and from_json() replaces the
# default with it. So a config-driven run has no answer for Scout's approval: when
# the graph needs one (any graph that drops a quality step), DECISION_NEEDED fails
# the run closed, while the same fixture through `--label` or smoke.py proceeds.
# Correct: the copied example yields the same task answer as the default (fix the
# example, or merge config resolutions over the defaults).

@bughunt
def test_the_example_config_keeps_the_scout_approval_answer():
    config = bh.RunConfig.from_json(REPO_ROOT / "benchmark" / "config.example.json")
    default = bh.RunConfig(label="x").resolutions
    assert config.resolutions.get("task") == default["task"], (
        f"config.example.json yields resolutions={config.resolutions!r}; the default run has "
        f"{default!r}, so a config run halts at Scout's approval where a --label run proceeds")


def test_bug254_control_the_default_has_the_scout_answer():
    assert "task" in bh.RunConfig(label="x").resolutions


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

@bughunt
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


# ---------------------------------------------------------------------------
# BUG-265  benchmark/compare.py quality_gate() lines 178-201.
#
# `git diff --numstat` quotes a path with a non-ASCII byte under the default
# core.quotePath=true: `5<TAB>0<TAB>"h\303\251llo.py"`. Path('"h\\303\\251llo.py"')
# ends in `"`, so it matches neither `*.py` nor `test_*.py`, and the file drops
# out of BOTH deltas. A run that adds 5 lines of untested production code in
# héllo.py therefore reads production_loc_delta 0 and coverage_held True. The same
# shape as area B's BUG-153. Correct: read paths with `-z` (or
# `-c core.quotePath=false`) so the real name is matched.

def _git(cwd, *args):
    subprocess.run(["git", "-c", "user.email=t@t", "-c", "user.name=t", *args],
                   cwd=cwd, check=True, capture_output=True)


def _sut_with(tmp_path, name):
    sut = tmp_path / "sut"
    sut.mkdir()
    _git(sut, "init", "-q")
    (sut / "test_base.py").write_text("def test_x():\n    assert True\n", encoding="utf-8")
    _git(sut, "add", "-A")
    _git(sut, "commit", "-qm", "root")
    (sut / name).write_text("a = 1\nb = 2\nc = 3\nd = 4\ne = 5\n", encoding="utf-8")
    _git(sut, "add", "-A")
    _git(sut, "commit", "-qm", "untested production code")
    return sut


GLOBS = {"production": ["*.py"], "test": ["test_*.py"]}


@bughunt
def test_a_non_ascii_production_file_counts_in_the_loc_delta(tmp_path):
    sut = _sut_with(tmp_path, "héllo.py")
    result = bc.quality_gate(sut, ["git", "--version"], GLOBS)
    assert result["production_loc_delta"] == 5, result
    assert result["coverage_held"] is False, "5 untested production lines in héllo.py held coverage"


def test_bug265_control_an_ascii_production_file_counts(tmp_path):
    sut = _sut_with(tmp_path, "hello.py")
    result = bc.quality_gate(sut, ["git", "--version"], GLOBS)
    assert result["production_loc_delta"] == 5
    assert result["coverage_held"] is False


# ---------------------------------------------------------------------------
# benchmark/agent-evals/c4_backlink_eval.py -- loaded from its path (the folder has a
# hyphen and is not on sys.path); it imports the same `harness` module as above.

def _load_eval():
    import importlib.util
    path = REPO_ROOT / "benchmark" / "agent-evals" / "c4_backlink_eval.py"
    spec = importlib.util.spec_from_file_location("c4_backlink_eval_d", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


# ---------------------------------------------------------------------------
# BUG-268  benchmark/agent-evals/c4_backlink_eval.py dispatch() lines 131-143.
#
# The module docstring says it reuses "benchmark/harness.py's proven argv builder
# and env handling". It reuses the argv builder only: dispatch() runs
# bh._run(argv, cwd=...), which passes no env, so the child `claude` inherits every
# CLAUDE*/CLAUDE_CODE_* variable of the session it is launched from.
# harness._clean_subprocess_env() exists because exactly that (an inherited
# CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH) made a real nested run ESCALATE. Correct: the
# eval's child gets harness's cleaned environment.

@bughunt
def test_the_c4_eval_child_does_not_inherit_the_host_sessions_claude_vars(tmp_path, monkeypatch):
    ev = _load_eval()
    seen = {}

    def fake_run(argv, **kwargs):
        seen.update(kwargs)
        return subprocess.CompletedProcess(argv, 0, stdout='{"is_error": false, "result": "ok"}', stderr="")

    monkeypatch.setattr(bh.subprocess, "run", fake_run)
    monkeypatch.setenv("CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH", "1")
    for var in bh.API_KEY_ENV_VARS:
        monkeypatch.delenv(var, raising=False)
    ev.dispatch(tmp_path, "haiku", "lbl")
    child_env = seen.get("env") if seen.get("env") is not None else dict(os.environ)
    assert "CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH" not in child_env, (
        "the eval's `claude` child inherited the host session's CLAUDE_CODE_* variables")


# ---------------------------------------------------------------------------
# BUG-269  benchmark/agent-evals/c4_backlink_eval.py main() lines 199-205.
#
# The idempotency check re-dispatches the agent and compares the files before and
# after -- but the second dispatch's result is thrown away. A re-run that errors
# (a rate limit, a crash, `claude` refusing) changes nothing, so the comparison
# reads "unchanged" and the check prints PASS: idempotency is reported proven by a
# run that never happened, the same shape as harness.py's BUG-25 (a resolution turn
# whose result was dropped). Correct: a second dispatch with is_error true fails the
# eval (or that check), as the first dispatch's error already does (line 192).

def _write_expected(ev, scratch):
    for rel, expected in ev.EXPECTED_BLOCKS.items():
        p = scratch / rel
        text = p.read_text(encoding="utf-8")
        old = ev._extract_block(text, ev._marker_name(rel))
        p.write_text(text.replace(old, expected), encoding="utf-8")


def _run_eval(ev, monkeypatch, tmp_path, second):
    monkeypatch.setattr(ev, "SCRATCH_ROOT", tmp_path / "runs")
    calls = []

    def fake_dispatch(scratch, model, label):
        calls.append(label)
        if len(calls) == 1:
            _write_expected(ev, scratch)
            return {"is_error": False, "result": "C4-BACKLINK STATUS: done"}
        return second

    monkeypatch.setattr(ev, "dispatch", fake_dispatch)
    monkeypatch.setattr(sys, "argv", ["c4_backlink_eval.py"])
    return _exit_code(ev.main)


@bughunt
def test_a_failed_rerun_does_not_pass_the_idempotency_check(tmp_path, monkeypatch, capsys):
    ev = _load_eval()
    rc = _run_eval(ev, monkeypatch, tmp_path,
                   {"is_error": True, "result": "You've hit your weekly limit"})
    assert rc != 0, ("the idempotency re-run errored and changed nothing, and the eval passed: "
                     + capsys.readouterr().out[-300:])


def test_bug269_control_a_clean_rerun_passes(tmp_path, monkeypatch):
    ev = _load_eval()
    assert _run_eval(ev, monkeypatch, tmp_path, {"is_error": False, "result": "no-op"}) == 0
