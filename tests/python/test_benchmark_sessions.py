"""The harness measures what a person would run: one fresh session per command, and the
model Sparkle recommends for it, not the person's default.

The 2026-11-14 Hello World run drove all five commands through one resumed session on
whatever model the person had set (Fable 5.2), so it measured neither what Sparkle tells a
person to do (a fresh session per command, `hooks/session-notice.sh`) nor what it recommends
(`context/model-selection-strategy.md`, Command-Level Model Selection).

`run_lifecycle(execute=...)` is stubbed: a real `claude -p` run uses plan usage. The
`claude` flag claims (`--session-id` takes a uuid, `--resume` continues a session, `--model`
applies to a resumed turn too) are from https://code.claude.com/docs/en/cli-reference and
were probed once on the subscription login on 2026-11-15; a reused `--session-id` is refused
with "Session ID ... is already in use", which is why a command never reuses one.
"""

import json
import shutil
import subprocess
import sys
import uuid
from pathlib import Path
from types import SimpleNamespace

import pytest

import harness as bh
import metrics as bm
import smoke

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
SLUG = "hello-world-greeting-arg"


def make_fixture(tmp_path):
    fixture = tmp_path / "fixture"
    (fixture / ".sparkle").mkdir(parents=True)
    (fixture / "hello.py").write_text("def greet():\n    return 'hi'\n")
    (fixture / ".sparkle" / "sparkle-config.md").write_text(
        "worktree_root: {{WORKTREE_ROOT}}\n", encoding="utf-8")
    return fixture


def make_config(tmp_path, **overrides):
    kwargs = dict(label="sessions", fixture_dir=make_fixture(tmp_path), scratch_root=tmp_path / "runs")
    kwargs.update(overrides)
    return bh.RunConfig(**kwargs)


def recording_execute(replies=None):
    """A stub for `claude` that records each argv and answers with the next reply (default:
    a plain success)."""
    calls = []

    def _execute(argv, cwd, env, capture_output, text, **kwargs):
        calls.append(argv)
        reply = (replies[len(calls) - 1] if replies else None) or {"result": "done", "is_error": False}
        return SimpleNamespace(stdout=json.dumps(reply), stderr="", returncode=0)

    _execute.calls = calls
    return _execute


def flag(argv, name):
    return argv[argv.index(name) + 1] if name in argv else None


def log_records(config):
    text = (config.run_dir() / f"{config.label}.harness.log").read_text(encoding="utf-8")
    return [json.loads(line) for line in text.splitlines() if line.strip()]


DECISION = {"result": "DECISION_NEEDED: review the specification", "is_error": False}
FIVE = [("spec", "{slug}"), ("build", "{slug}"), ("build", "{slug}"), ("verify", "{slug}"), ("close", "{slug}")]


# ---------------------------------------------------------------------------
# D2: one fresh session per command, and a resolution resumes its own command's
# ---------------------------------------------------------------------------

class TestSessions:
    def test_every_command_starts_its_own_session(self, tmp_path):
        config = make_config(tmp_path, commands=FIVE)
        execute = recording_execute()
        bh.run_lifecycle(config, execute=execute, task_model=lambda c, s: "sonnet")

        assert len(execute.calls) == 5
        ids = [flag(argv, "--session-id") for argv in execute.calls]
        assert all(ids), "a command was run without --session-id"
        assert len(set(ids)) == 5, "two commands shared a session"
        assert all(uuid.UUID(i) for i in ids), "--session-id must be a valid uuid"
        assert not any("--resume" in argv for argv in execute.calls)

    def test_a_resolution_resumes_the_session_of_the_command_that_asked(self, tmp_path):
        config = make_config(tmp_path, commands=FIVE[:3], resolutions={"spec": "A", "build": "B"})
        # spec asks, its answer; build asks, its answer; the second build runs clean.
        execute = recording_execute([DECISION, None, DECISION, None, None])
        bh.run_lifecycle(config, execute=execute, task_model=lambda c, s: "sonnet")

        spec, spec_answer, build1, build1_answer, build2 = execute.calls
        assert flag(spec_answer, "--resume") == flag(spec, "--session-id")
        assert flag(build1_answer, "--resume") == flag(build1, "--session-id")
        assert flag(build2, "--session-id") not in (flag(spec, "--session-id"), flag(build1, "--session-id"))
        assert "--session-id" not in spec_answer and "--session-id" not in build1_answer

    def test_the_log_names_each_commands_session_and_its_resolution_shares_it(self, tmp_path):
        config = make_config(tmp_path, commands=FIVE[:2], resolutions={"spec": "A"})
        bh.run_lifecycle(config, execute=recording_execute([DECISION, None, None]),
                         task_model=lambda c, s: "sonnet")
        by_phase = {}
        for rec in log_records(config):
            by_phase.setdefault(rec["phase"], set()).add(rec["session_id"])
        assert by_phase["spec"] == by_phase["spec:resolution"]
        assert len(by_phase["spec"]) == 1
        assert by_phase["build"] != by_phase["spec"]


# ---------------------------------------------------------------------------
# D1: the model per command, on the argv and in the log
# ---------------------------------------------------------------------------

class TestModelPerCommand:
    def test_spec_runs_on_opus_and_the_others_on_the_tasks_model(self, tmp_path):
        config = make_config(tmp_path, commands=FIVE)
        execute = recording_execute()
        asked = []

        def task_model(cfg, sut):
            asked.append(cfg.slug)
            return "sonnet"

        bh.run_lifecycle(config, execute=execute, task_model=task_model)
        assert [flag(a, "--model") for a in execute.calls] == ["opus", "sonnet", "sonnet", "sonnet", "sonnet"]
        assert asked == [config.slug] * 4, "spec does not read the task's model; the four others do"

    def test_a_task_with_no_model_falls_back_to_opus_never_to_the_default(self, tmp_path):
        config = make_config(tmp_path, commands=FIVE[1:2])
        execute = recording_execute()
        bh.run_lifecycle(config, execute=execute, task_model=lambda c, s: None)
        assert flag(execute.calls[0], "--model") == "opus"

    def test_a_fallback_is_said_aloud(self, tmp_path, capsys):
        config = make_config(tmp_path, commands=FIVE[1:2])
        bh.run_lifecycle(config, execute=recording_execute(), task_model=lambda c, s: None)
        assert "no model for task" in capsys.readouterr().err

    def test_a_task_with_a_model_gives_no_fallback_warning(self, tmp_path, capsys):
        config = make_config(tmp_path, commands=FIVE[1:2])
        bh.run_lifecycle(config, execute=recording_execute(), task_model=lambda c, s: "sonnet")
        assert capsys.readouterr().err == ""

    def test_a_model_in_the_config_overrides_every_command(self, tmp_path):
        config = make_config(tmp_path, commands=FIVE, model="haiku")
        execute = recording_execute()
        bh.run_lifecycle(config, execute=execute, task_model=lambda c, s: "sonnet")
        assert [flag(a, "--model") for a in execute.calls] == ["haiku"] * 5

    def test_a_resolution_turn_runs_on_its_commands_model(self, tmp_path):
        config = make_config(tmp_path, commands=FIVE[:1], resolutions={"spec": "A"})
        execute = recording_execute([DECISION, None])
        bh.run_lifecycle(config, execute=execute, task_model=lambda c, s: "sonnet")
        assert [flag(a, "--model") for a in execute.calls] == ["opus", "opus"]

    def test_every_log_record_carries_its_model(self, tmp_path):
        config = make_config(tmp_path, commands=FIVE[:2], resolutions={"spec": "A"})
        bh.run_lifecycle(config, execute=recording_execute([DECISION, None, None]),
                         task_model=lambda c, s: "sonnet")
        records = log_records(config)
        assert {r["event"] for r in records} == {"phase_start", "phase_end"}
        assert [(r["phase"], r["model"]) for r in records if r["event"] == "phase_start"] == [
            ("spec", "opus"), ("spec:resolution", "opus"), ("build", "sonnet")]
        assert all(r.get("model") for r in records), "a phase_start or phase_end has no model"
        assert [r["model"] for r in records if r["event"] == "phase_end"] == ["opus", "opus", "sonnet"]

    def test_the_metrics_windows_carry_the_model(self, tmp_path):
        config = make_config(tmp_path, commands=FIVE[:2])
        bh.run_lifecycle(config, execute=recording_execute(), task_model=lambda c, s: "sonnet")
        windows = bm.phase_windows(bm.read_harness_log(config.run_dir() / f"{config.label}.harness.log"))
        assert [(w["phase"], w["model"]) for w in windows] == [("spec", "opus"), ("build", "sonnet")]


@pytest.mark.skipif(shutil.which("bash") is None, reason="reads the model with scripts/task-model.sh")
class TestReadTaskModel:
    """The real lookup, against the real fixture's approved graph (model: sonnet)."""

    def staged(self, tmp_path):
        config = bh.RunConfig(label="tm", scratch_root=tmp_path / "runs")
        return config, bh.stage(config)

    def git(self, sut, *args):
        subprocess.run(["git", "-c", "user.email=t@example.invalid", "-c", "user.name=T", *args],
                       cwd=sut, check=True, capture_output=True)

    def task_branch(self, sut, feature):
        self.git(sut, "checkout", "-q", "-b", f"feat/{SLUG}")
        task = sut / ".sparkle" / "tasks" / f"{SLUG}.md"
        task.parent.mkdir(parents=True, exist_ok=True)
        task.write_text(f"---\nslug: {SLUG}\nfeature: {feature}\n---\n# task\n", encoding="utf-8", newline="\n")
        self.git(sut, "add", "-A")
        self.git(sut, "commit", "-q", "-m", "spec: task")
        self.git(sut, "checkout", "-q", "main")

    def test_reads_the_model_from_the_graph_once_spec_has_made_the_task_branch(self, tmp_path):
        config, sut = self.staged(tmp_path)
        self.task_branch(sut, "hello-world-greeting")
        assert bh.read_task_model(config, sut) == "sonnet"

    def test_before_spec_there_is_no_task_branch_and_no_answer(self, tmp_path):
        config, sut = self.staged(tmp_path)
        assert bh.read_task_model(config, sut) is None

    def test_a_task_whose_feature_has_no_graph_gets_no_answer(self, tmp_path):
        config, sut = self.staged(tmp_path)
        self.task_branch(sut, "some-other-feature")
        assert bh.read_task_model(config, sut) is None

    def stub_plugin(self, tmp_path, body):
        script = tmp_path / "plugin" / "scripts" / "task-model.sh"
        script.parent.mkdir(parents=True)
        script.write_text(f"#!/usr/bin/env bash\n{body}\n", encoding="utf-8", newline="\n")
        return tmp_path / "plugin"

    def test_an_answer_outside_the_allowed_models_is_refused(self, tmp_path):
        # The script refuses such a value itself; this is the harness not trusting it twice,
        # because the value goes straight into `--model`.
        config, sut = self.staged(tmp_path)
        self.task_branch(sut, "hello-world-greeting")
        config.plugin_dir = self.stub_plugin(tmp_path, "echo 'model: gpt-9'; echo 'effort: high'")
        assert bh.read_task_model(config, sut) is None

    def test_control_an_allowed_answer_from_the_same_stub_is_read(self, tmp_path):
        config, sut = self.staged(tmp_path)
        self.task_branch(sut, "hello-world-greeting")
        config.plugin_dir = self.stub_plugin(tmp_path, "echo 'model: haiku'; echo 'effort: high'")
        assert bh.read_task_model(config, sut) == "haiku"

    def test_a_script_that_exits_non_zero_gets_no_answer(self, tmp_path):
        config, sut = self.staged(tmp_path)
        self.task_branch(sut, "hello-world-greeting")
        config.plugin_dir = self.stub_plugin(tmp_path, "echo 'model: haiku'; exit 1")
        assert bh.read_task_model(config, sut) is None

    def test_a_missing_script_gets_no_answer(self, tmp_path):
        config, sut = self.staged(tmp_path)
        self.task_branch(sut, "hello-world-greeting")
        config.plugin_dir = tmp_path / "no-plugin-here"
        assert bh.read_task_model(config, sut) is None


# ---------------------------------------------------------------------------
# metrics.py: the Fable 5.2 row, and no silent pricing as Sonnet
# ---------------------------------------------------------------------------

class TestRates:
    def test_fable_5_2_is_priced_at_the_published_rate(self):
        # https://platform.claude.com/docs/en/about-claude/pricing (checked 2026-11-15):
        # Claude Fable 5.2: $8 input, $10 5m write, $16 1h write, $0.20 cache hit, $40 output.
        b = bm.empty_bucket()
        for key in ("input", "cache_read", "cache_creation", "output"):
            b[key] = 1_000_000
        assert round(bm.bucket_cost(b, "claude-fable-5-2"), 4) == 8.00 + 0.20 + 16.00 + 40.00


def stage_run(tmp_path, models):
    """A run whose one session's transcript has one response per model in `models`
    (a name or a (name, usage) pair)."""
    run_dir = tmp_path / "run"
    run_dir.mkdir()
    cwd = tmp_path / "sut"
    cwd.mkdir()
    (run_dir / "r.harness.log").write_text(
        json.dumps({"event": "phase_start", "phase": "spec", "timestamp": "t0", "session_id": "s1"}) + "\n",
        encoding="utf-8")
    root = tmp_path / "projects" / bm.encode_cwd(cwd)
    root.mkdir(parents=True)
    lines = []
    for n, m in enumerate(models):
        name, usage = m if isinstance(m, tuple) else (m, {"input_tokens": 100, "output_tokens": 10})
        lines.append(json.dumps({"message": {"id": f"m{n}", "model": name, "usage": usage}}))
    (root / "s1.jsonl").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return run_dir, cwd, tmp_path / "projects"


class TestUnpricedModelWarning:
    def test_a_model_with_no_row_is_named_in_a_warning(self, tmp_path, capsys):
        run_dir, cwd, root = stage_run(tmp_path, ["claude-opus-5-5", "claude-mystery-9"])
        summary = bm.summarize_run(run_dir, "r", cwd, transcript_root=root)
        err = capsys.readouterr().err
        assert "claude-mystery-9" in err
        assert "Sonnet 5.5" in err, "the warning says what the model was priced as"
        assert "claude-opus-5-5" not in err
        assert summary["totals"]["cost_usd"] > 0

    def test_a_run_on_priced_models_warns_of_nothing(self, tmp_path, capsys):
        run_dir, cwd, root = stage_run(tmp_path, ["claude-opus-5-5", "claude-sonnet-5-5", "claude-fable-5-2"])
        bm.summarize_run(run_dir, "r", cwd, transcript_root=root)
        assert capsys.readouterr().err == ""

    def test_a_model_that_spent_no_tokens_is_not_named(self, tmp_path, capsys):
        # Claude Code writes `<synthetic>` for messages it made itself; no tokens, no cost.
        zero = ("<synthetic>", {"input_tokens": 0, "output_tokens": 0})
        run_dir, cwd, root = stage_run(tmp_path, ["claude-opus-5-5", zero])
        bm.summarize_run(run_dir, "r", cwd, transcript_root=root)
        assert capsys.readouterr().err == ""

    def test_a_response_that_names_no_model_is_named_as_unknown(self, tmp_path, capsys):
        run_dir, cwd, root = stage_run(tmp_path, [("unknown", {"input_tokens": 5, "output_tokens": 1})])
        bm.summarize_run(run_dir, "r", cwd, transcript_root=root)
        assert "'unknown'" in capsys.readouterr().err


# ---------------------------------------------------------------------------
# smoke.py: a pass keeps its harness log
# ---------------------------------------------------------------------------

class TestSmokeKeepsItsLog:
    def run(self, tmp_path, monkeypatch, *, failures):
        scratch = tmp_path / "runs"

        def fake_lifecycle(config, **kwargs):
            sut = bh.stage(config)
            bh._append_log(config.run_dir(), config.label,
                           {"event": "phase_start", "phase": "spec", "timestamp": "t", "session_id": "sid",
                            "model": "opus"})
            return []

        real_config = smoke.RunConfig
        monkeypatch.setattr(smoke, "RunConfig", lambda **kw: real_config(
            fixture_dir=make_fixture(tmp_path), scratch_root=scratch, **kw))
        monkeypatch.setattr(smoke, "run_lifecycle", fake_lifecycle)
        monkeypatch.setattr(smoke, "check_end_state", lambda sut, slug: failures)
        return scratch

    def test_a_pass_removes_its_run_folder_and_leaves_the_log_beside_it(self, tmp_path, monkeypatch, capsys):
        scratch = self.run(tmp_path, monkeypatch, failures=[])
        assert smoke.run_smoke("kept1") is True
        kept = scratch / "kept1.harness.log"
        assert kept.is_file(), "a pass left no harness log, so metrics.py has nothing to read"
        assert json.loads(kept.read_text(encoding="utf-8").splitlines()[0])["session_id"] == "sid"
        assert not (scratch / "kept1").exists(), "the run folder is still removed on a pass"
        err = capsys.readouterr().err
        assert str(kept) in err and "metrics.py --run-dir" in err

    def test_the_kept_log_is_what_metrics_reads(self, tmp_path, monkeypatch):
        scratch = self.run(tmp_path, monkeypatch, failures=[])
        smoke.run_smoke("kept2")
        records = bm.read_harness_log(scratch / "kept2.harness.log")
        assert {r["session_id"] for r in records} == {"sid"}

    def test_a_pass_whose_log_cannot_be_copied_keeps_the_whole_run_folder(self, tmp_path, monkeypatch):
        scratch = self.run(tmp_path, monkeypatch, failures=[])

        def broken(config):
            raise OSError("disk full")

        monkeypatch.setattr(smoke, "keep_log", broken)
        assert smoke.run_smoke("kept3") is True
        assert (scratch / "kept3" / "kept3.harness.log").is_file()

    def test_a_failure_keeps_the_whole_run_folder_and_copies_nothing(self, tmp_path, monkeypatch):
        scratch = self.run(tmp_path, monkeypatch, failures=["capture: no capture"])
        assert smoke.run_smoke("kept4") is False
        assert (scratch / "kept4" / "kept4.harness.log").is_file()
        assert not (scratch / "kept4.harness.log").exists()

    def test_keep_log_returns_none_when_there_is_no_log(self, tmp_path):
        config = make_config(tmp_path)
        bh.stage(config)
        assert bh.keep_log(config) is None
