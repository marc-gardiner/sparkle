"""Tests for benchmark/harness.py (ROADMAP.md Phase 14).

stage()/teardown() run against a real throwaway git repo (no mocking, same
convention as the other tests here).
run_lifecycle() stubs the `execute` (subprocess) call deliberately — a real
`claude -p` invocation costs API money and isn't reproducible in a unit
test; harness.py's own docstring calls this the one legitimate mocking case.
"""

import json
from pathlib import Path
from types import SimpleNamespace

import pytest

import harness as bh
import os
import re
import subprocess
import sys


def make_fixture(tmp_path):
    fixture = tmp_path / "fixture"
    (fixture / ".sparkle").mkdir(parents=True)
    (fixture / "hello.py").write_text("def greet():\n    return 'hi'\n")
    (fixture / ".sparkle" / "sparkle-config.md").write_text(
        "worktree_root: {{WORKTREE_ROOT}}\n", encoding="utf-8"
    )
    return fixture


def make_config(tmp_path, **overrides):
    kwargs = dict(
        label="test-run",
        fixture_dir=make_fixture(tmp_path),
        scratch_root=tmp_path / "runs",
    )
    kwargs.update(overrides)
    return bh.RunConfig(**kwargs)


# ---------------------------------------------------------------------------
# build_claude_argv
# ---------------------------------------------------------------------------

class TestBuildClaudeArgv:
    def test_first_call_uses_session_id_not_resume(self, tmp_path):
        config = make_config(tmp_path)
        argv = bh.build_claude_argv(config, "/sparkle:build foo", session_id="abc", resume=False)
        assert "--session-id" in argv
        assert "abc" in argv
        assert "--resume" not in argv

    def test_resumed_call_uses_resume(self, tmp_path):
        config = make_config(tmp_path)
        argv = bh.build_claude_argv(config, "/sparkle:build foo", session_id="abc", resume=True)
        assert "--resume" in argv
        assert argv[argv.index("--resume") + 1] == "abc"
        assert "--session-id" not in argv

    def test_qualified_command_form_used_in_prompt(self, tmp_path):
        # docs/automation-notes.md § Use the qualified command name: scripted input must use /sparkle:<command>
        config = make_config(tmp_path)
        argv = bh.build_claude_argv(config, "/sparkle:close some-slug", session_id="x", resume=True)
        assert argv[2] == "/sparkle:close some-slug"

    def test_optional_flags_only_included_when_set(self, tmp_path):
        config = make_config(tmp_path, model=None, settings_file=None)
        argv = bh.build_claude_argv(config, "p", session_id="x", resume=False)
        assert "--model" not in argv
        assert "--settings" not in argv

    def test_optional_flags_included_when_set(self, tmp_path):
        config = make_config(tmp_path, model="sonnet", settings_file=tmp_path / "s.json")
        argv = bh.build_claude_argv(config, "p", session_id="x", resume=False)
        assert "--model" in argv and "sonnet" in argv
        assert "--settings" in argv

    def test_max_budget_usd_never_supported(self, tmp_path):
        # The Anthropic API is not a supported path — there is no
        # max_budget_usd field on RunConfig at all, and --max-budget-usd is
        # never emitted (it's an API-billing-specific flag per `claude --help`).
        config = make_config(tmp_path)
        assert not hasattr(config, "max_budget_usd")
        argv = bh.build_claude_argv(config, "p", session_id="x", resume=False)
        assert "--max-budget-usd" not in argv


# ---------------------------------------------------------------------------
# _parse_result / _find_status_marker
# ---------------------------------------------------------------------------

class TestParseResult:
    def test_valid_json(self):
        assert bh._parse_result('{"result": "ok", "is_error": false}') == {"result": "ok", "is_error": False}

    def test_invalid_json_marked_as_error(self):
        parsed = bh._parse_result("not json")
        assert parsed["is_error"] is True
        assert parsed["_parse_error"] is True


class TestFindStatusMarker:
    def test_build_complete_is_not_a_marker(self):
        # No command prints it; build success is judged by is_error.
        assert bh._find_status_marker("Phase done: BUILD_COMPLETE") is None

    def test_no_marker_present(self):
        assert bh._find_status_marker("just some text") is None

    def test_decision_needed(self):
        assert bh._find_status_marker("status: DECISION_NEEDED\n...") == "DECISION_NEEDED"


# ---------------------------------------------------------------------------
# stage / teardown
# ---------------------------------------------------------------------------

class TestStageTeardown:
    def test_stage_creates_committed_sut_with_worktree_root_substituted(self, tmp_path):
        config = make_config(tmp_path)
        sut_dir = bh.stage(config)

        assert (sut_dir / "hello.py").exists()
        cfg_text = (sut_dir / ".sparkle" / "sparkle-config.md").read_text()
        assert "{{WORKTREE_ROOT}}" not in cfg_text
        assert str(config.run_dir() / "worktrees") in cfg_text

        log = bh._run(["git", "log", "--oneline"], cwd=sut_dir)
        assert "pinned hello-world baseline" in log.stdout

    def test_stage_writes_the_worktree_root_override_inside_the_run_folder(self, tmp_path):
        """scripts/worktree-root.sh reads .sparkle/.local/worktree_root first; it
        must name a folder inside the run folder, so teardown removes every
        worktree a build made."""
        config = make_config(tmp_path)
        sut_dir = bh.stage(config)

        override = sut_dir / ".sparkle" / ".local" / "worktree_root"
        value = Path(override.read_text(encoding="utf-8").strip())
        assert value == config.run_dir() / "worktrees"
        assert config.run_dir() in value.parents
        # Left out of the committed baseline, as a gitignored file would be.
        tracked = bh._run(["git", "ls-files"], cwd=sut_dir).stdout
        assert ".sparkle/.local" not in tracked

    def test_stage_gives_the_sut_an_origin_inside_the_run_folder(self, tmp_path):
        """Sparkle cuts every new branch from origin (scripts/worktree-setup.sh
        refuses a base that is not origin/*) and reads origin/HEAD, so a fixture
        with no origin stops build at its worktree step."""
        config = make_config(tmp_path)
        sut_dir = bh.stage(config)

        url = Path(bh._run(["git", "remote", "get-url", "origin"], cwd=sut_dir).stdout.strip())
        assert url == config.run_dir() / "origin.git"
        local = bh._run(["git", "rev-parse", "main"], cwd=sut_dir).stdout.strip()
        remote = bh._run(["git", "rev-parse", "origin/main"], cwd=sut_dir).stdout.strip()
        assert local == remote
        head = bh._run(["git", "symbolic-ref", "refs/remotes/origin/HEAD"], cwd=sut_dir).stdout.strip()
        assert head == "refs/remotes/origin/main"

    def test_default_sequence_is_spec_then_one_build_per_phase_then_verify_close(self):
        """/sparkle:build builds one phase per run, and the fixture's task asks for two."""
        config = bh.RunConfig(label="x")
        assert [c for c, _ in config.commands] == ["spec", "build", "build", "verify", "close"]

    def test_the_smoke_check_expects_as_many_approvals_as_the_sequence_builds_phases(self):
        import smoke
        builds = [c for c, _ in bh.RunConfig(label="x").commands if c == "build"]
        assert smoke.PHASES == len(builds)
        feature = (bh.DEFAULT_FIXTURE / ".sparkle" / "roadmap" / "hello-world-greeting.md").read_text(encoding="utf-8")
        assert "exactly two phases" in feature

    def test_the_fixture_task_keeps_spec_so_spec_has_a_task_to_specify(self, tmp_path):
        """The default sequence starts at `/sparkle:spec <slug>`, which resolves the slug from a
        graph on the metadata branch whose task keeps `spec` (commands/spec.md § Route by what was asked and
        § Resolve and Start the Task).  The staged fixture must carry that graph, committed on main."""
        config = make_config(tmp_path, fixture_dir=bh.DEFAULT_FIXTURE)
        sut_dir = bh.stage(config)
        graph = bh._run(["git", "show", "main:.sparkle/roadmap/hello-world-greeting.md"],
                        cwd=sut_dir).stdout
        task = graph.split(f"  - slug: {config.slug}\n", 1)[1]
        steps = next(l for l in task.splitlines() if l.startswith("    steps:"))
        dropped = next(l for l in task.splitlines() if l.startswith("    dropped:"))
        assert "spec" in steps.split("[", 1)[1].split(",")[0]
        assert "spec" not in dropped

    def test_stage_is_idempotent_across_reruns(self, tmp_path):
        config = make_config(tmp_path)
        bh.stage(config)
        sut_dir2 = bh.stage(config)  # re-staging shouldn't fail on a leftover dir
        assert sut_dir2.exists()

    def test_teardown_removes_run_dir_unless_kept(self, tmp_path):
        config = make_config(tmp_path)
        bh.stage(config)
        assert config.run_dir().exists()

        bh.teardown(config, keep=True)
        assert config.run_dir().exists()

        bh.teardown(config, keep=False)
        assert not config.run_dir().exists()

    # ROADMAP.md Phase 87, Wave 2 item 7: a run can stage a quality topology. The
    # default run must stage none, so it stays comparable with the baselines.
    def test_stage_writes_no_quality_md_by_default(self, tmp_path):
        sut_dir = bh.stage(make_config(tmp_path))
        assert not (sut_dir / ".sparkle" / "quality.md").exists()

    def test_stage_commits_the_quality_topology_when_one_is_set(self, tmp_path):
        topo = tmp_path / "small-cli.quality.md"
        topo.write_text("dimensions:\n  - id: platform-support\n    mode: off\n", encoding="utf-8")
        sut_dir = bh.stage(make_config(tmp_path, quality_topology=topo))
        staged = sut_dir / ".sparkle" / "quality.md"
        assert staged.read_text(encoding="utf-8") == topo.read_text(encoding="utf-8")
        tracked = bh._run(["git", "ls-files", ".sparkle/quality.md"], cwd=sut_dir)
        assert tracked.stdout.strip() == ".sparkle/quality.md"

    def test_stage_refuses_a_missing_quality_topology(self, tmp_path):
        with pytest.raises(FileNotFoundError, match="quality_topology"):
            bh.stage(make_config(tmp_path, quality_topology=tmp_path / "nope.md"))

    def test_shipped_topologies_and_the_default_fixture(self):
        # The two topologies 7b runs exist, and the default fixture carries no
        # quality.md of its own (staging one is the config's job).
        root = Path(bh.REPO_ROOT)
        for name in ("small-cli", "ui-api"):
            assert (root / "benchmark" / "topologies" / f"{name}.quality.md").is_file()
        assert not (bh.DEFAULT_FIXTURE / ".sparkle" / "quality.md").exists()


# ---------------------------------------------------------------------------
# _default_permission_mode — root-aware, so a normal (non-root) local run
# gets the deterministic bypassPermissions instead of being forced onto the
# classifier-driven "auto" mode that exists only to work around
# bypassPermissions being refused under root.
# ---------------------------------------------------------------------------

class TestDefaultPermissionMode:
    def test_bypass_permissions_when_not_root(self, monkeypatch):
        monkeypatch.setattr(bh.os, "geteuid", lambda: 1000, raising=False)
        assert bh._default_permission_mode() == "bypassPermissions"

    def test_auto_when_root(self, monkeypatch):
        monkeypatch.setattr(bh.os, "geteuid", lambda: 0, raising=False)
        assert bh._default_permission_mode() == "auto"

    def test_bypass_permissions_when_geteuid_unavailable(self, monkeypatch):
        monkeypatch.delattr(bh.os, "geteuid", raising=False)
        assert bh._default_permission_mode() == "bypassPermissions"

    def test_runconfig_uses_it_as_the_default(self, tmp_path, monkeypatch):
        monkeypatch.setattr(bh.os, "geteuid", lambda: 0, raising=False)
        config = make_config(tmp_path)
        assert config.permission_mode == "auto"


# ---------------------------------------------------------------------------
# _clean_subprocess_env — the child `claude` process must not inherit the
# host session's CLAUDE_CODE_*/CLAUDECODE vars. Confirmed live: a real
# live run ESCALATED because the host's
# CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH leaked into the child and got counted
# against the *nested* session's own subagent dispatches.
# ---------------------------------------------------------------------------

class TestCleanSubprocessEnv:
    def test_strips_claude_prefixed_vars(self, monkeypatch):
        monkeypatch.setenv("CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH", "1")
        monkeypatch.setenv("CLAUDECODE", "1")
        monkeypatch.setenv("CLAUDE_PID", "123")
        env = bh._clean_subprocess_env()
        assert "CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH" not in env
        assert "CLAUDECODE" not in env
        assert "CLAUDE_PID" not in env

    def test_preserves_non_claude_vars(self, monkeypatch):
        monkeypatch.setenv("PATH", "/usr/bin")
        monkeypatch.setenv("HOME", "/root")
        env = bh._clean_subprocess_env()
        assert env.get("PATH") == "/usr/bin"
        assert env.get("HOME") == "/root"

    def test_run_lifecycle_passes_clean_env_to_execute(self, tmp_path, monkeypatch):
        monkeypatch.setenv("CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH", "1")
        config = make_config(tmp_path, commands=[("build", '"{brief}" --slug {slug}')])
        seen_envs = []

        def _execute(argv, cwd, env, capture_output, text, **kwargs):
            seen_envs.append(env)
            return SimpleNamespace(stdout=json.dumps({"result": "TASK SLUG: x", "is_error": False}), stderr="", returncode=0)

        bh.run_lifecycle(config, execute=_execute)
        assert len(seen_envs) == 1
        assert "CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH" not in seen_envs[0]


# ---------------------------------------------------------------------------
# _check_subscription_auth — unconditionally refuse metered API-key billing.
# The Anthropic API is not, and will not be, a supported path for this
# harness — no opt-in, no --allow-api-key-billing flag.
# ---------------------------------------------------------------------------

class TestCheckSubscriptionAuth:
    def test_raises_when_api_key_env_var_present(self, monkeypatch):
        monkeypatch.setenv("ANTHROPIC_API_KEY", "sk-ant-fake")
        with pytest.raises(bh.HarnessHalt, match="ANTHROPIC_API_KEY"):
            bh._check_subscription_auth()

    def test_raises_for_auth_token_var_too(self, monkeypatch):
        monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)
        monkeypatch.setenv("ANTHROPIC_AUTH_TOKEN", "fake")
        with pytest.raises(bh.HarnessHalt, match="ANTHROPIC_AUTH_TOKEN"):
            bh._check_subscription_auth()

    def test_passes_when_no_api_key_env_vars_present(self, monkeypatch):
        for var in bh.API_KEY_ENV_VARS:
            monkeypatch.delenv(var, raising=False)
        bh._check_subscription_auth()  # does not raise

    def test_run_lifecycle_checks_before_staging_or_executing(self, tmp_path, monkeypatch):
        monkeypatch.setenv("ANTHROPIC_API_KEY", "sk-ant-fake")
        config = make_config(tmp_path, commands=[("build", '"{brief}" --slug {slug}')])
        execute = fake_execute_factory([{"result": "unused"}])
        with pytest.raises(bh.HarnessHalt, match="ANTHROPIC_API_KEY"):
            bh.run_lifecycle(config, execute=execute)
        assert execute.calls == []
        assert not config.run_dir().exists()  # never staged


# ---------------------------------------------------------------------------
# run_lifecycle (subprocess execution stubbed — see module docstring)
# ---------------------------------------------------------------------------

def fake_execute_factory(responses):
    """responses: list of dicts to json-dump as successive stdout results."""
    calls = []

    def _execute(argv, cwd, env, capture_output, text, **kwargs):
        calls.append(argv)
        payload = responses[len(calls) - 1]
        return SimpleNamespace(stdout=json.dumps(payload), stderr="", returncode=0)

    _execute.calls = calls
    return _execute


class TestRunLifecycle:
    def test_happy_path_records_phases_and_logs(self, tmp_path):
        config = make_config(tmp_path, commands=[
            ("build", '"{brief}" --slug {slug}'),
            ("verify", "{slug}"),
        ])
        execute = fake_execute_factory([
            # A real /sparkle:build final summary doesn't reliably contain any
            # literal marker -- build-phase success is judged by is_error alone.
            {"result": "Task complete. Slug: hello-world-greeting-arg", "is_error": False, "total_cost_usd": 0.01, "num_turns": 2},
            {"result": "run summary ... all done", "is_error": False, "total_cost_usd": 0.20, "num_turns": 30},
        ])

        results = bh.run_lifecycle(config, execute=execute)

        assert [r.command for r in results] == ["build", "verify"]
        assert results[0].status_marker is None
        assert results[1].status_marker is None
        assert results[1].cost_usd == 0.20

        log_path = config.run_dir() / f"{config.label}.harness.log"
        lines = log_path.read_text().strip().splitlines()
        assert len(lines) == 4  # start/end x 2 phases
        assert json.loads(lines[0])["event"] == "phase_start"

    def test_undeclared_decision_needed_halts_closed(self, tmp_path):
        config = make_config(tmp_path, commands=[("verify", "{slug}")])
        execute = fake_execute_factory([
            {"result": "status: DECISION_NEEDED", "is_error": False},
        ])
        with pytest.raises(bh.HarnessHalt, match="DECISION_NEEDED"):
            bh.run_lifecycle(config, execute=execute)

    def test_declared_resolution_re_dispatches_instead_of_halting(self, tmp_path):
        config = make_config(
            tmp_path,
            commands=[("build", "{slug}")],
            resolutions={"build": "use default"},
        )
        execute = fake_execute_factory([
            {"result": "status: DECISION_NEEDED", "is_error": False},
            {"result": "Phase done", "is_error": False},
        ])
        results = bh.run_lifecycle(config, execute=execute)
        assert len(execute.calls) == 2
        assert results[0].status_marker == "DECISION_NEEDED"

    def test_halted_marker_raises(self, tmp_path):
        config = make_config(tmp_path, commands=[("close", "{slug}")])
        execute = fake_execute_factory([
            {"result": "HALTED: gh not authenticated", "is_error": False},
        ])
        with pytest.raises(bh.HarnessHalt, match="HALT"):
            bh.run_lifecycle(config, execute=execute)

    def test_halted_marker_allowed_for_expected_halt_commands(self, tmp_path):
        # e.g. smoke.py's close->PR-gate halt: expected, not a failure.
        config = make_config(
            tmp_path, commands=[("close", "{slug}")],
            expected_halt_commands=frozenset({"close"}),
        )
        execute = fake_execute_factory([
            {"result": "HALT before PR creation, branch pushed", "is_error": False},
        ])
        results = bh.run_lifecycle(config, execute=execute)
        assert results[0].status_marker == "HALT"

    def test_escalation_still_raises_even_if_command_is_in_expected_halt_for_a_different_phase(self, tmp_path):
        config = make_config(
            tmp_path, commands=[("build", "{slug}")],
            expected_halt_commands=frozenset({"close"}),  # not "build"
        )
        execute = fake_execute_factory([
            {"result": "ESCALATION: cannot proceed", "is_error": False},
        ])
        with pytest.raises(bh.HarnessHalt, match="ESCALATION"):
            bh.run_lifecycle(config, execute=execute)

    def test_is_error_without_marker_raises(self, tmp_path):
        config = make_config(tmp_path, commands=[("build", '"{brief}" --slug {slug}')])
        execute = fake_execute_factory([
            {"result": "", "is_error": True},
        ])
        with pytest.raises(bh.HarnessHalt):
            bh.run_lifecycle(config, execute=execute)


# ---------------------------------------------------------------------------
# RunConfig.from_json
# ---------------------------------------------------------------------------

class TestRunConfigFromJson:
    def test_loads_label_and_commands(self, tmp_path):
        cfg_path = tmp_path / "config.json"
        cfg_path.write_text(json.dumps({
            "_comment": "ignored",
            "label": "from-json",
            "slug": "my-slug",
            "commands": [["build", "\"{brief}\" --slug {slug}"]],
        }))
        config = bh.RunConfig.from_json(cfg_path)
        assert config.label == "from-json"
        assert config.slug == "my-slug"
        assert config.commands == [("build", '"{brief}" --slug {slug}')]

    def test_quality_topology_resolves_against_repo_root_and_defaults_to_none(self, tmp_path):
        cfg_path = tmp_path / "config.json"
        cfg_path.write_text(json.dumps({"label": "x"}))
        assert bh.RunConfig.from_json(cfg_path).quality_topology is None
        cfg_path.write_text(json.dumps({
            "label": "x", "quality_topology": "benchmark/topologies/ui-api.quality.md",
        }))
        config = bh.RunConfig.from_json(cfg_path)
        assert config.quality_topology == bh.REPO_ROOT / "benchmark" / "topologies" / "ui-api.quality.md"

    def test_resolves_relative_plugin_dir_and_settings_file_against_repo_root(self, tmp_path):
        # plugin_dir/settings_file end up in a `claude` subprocess argv whose
        # cwd is the scratch SUT dir, not wherever config.json was loaded
        # from -- a relative value must resolve against REPO_ROOT (where
        # config.example.json's paths are written relative to), or `claude`
        # looks for them in the wrong place. Confirmed live: "." resolved
        # against the SUT dir made `claude` report "Settings file not
        # found: benchmark/settings.template.json".
        cfg_path = tmp_path / "config.json"
        cfg_path.write_text(json.dumps({
            "label": "from-json",
            "plugin_dir": ".",
            "settings_file": "benchmark/settings.template.json",
        }))
        config = bh.RunConfig.from_json(cfg_path)
        assert config.plugin_dir == bh.REPO_ROOT
        assert config.settings_file == bh.REPO_ROOT / "benchmark" / "settings.template.json"

    def test_leaves_absolute_plugin_dir_and_settings_file_unchanged(self, tmp_path):
        abs_plugin = tmp_path / "some-plugin-dir"
        abs_settings = tmp_path / "settings.json"
        cfg_path = tmp_path / "config.json"
        cfg_path.write_text(json.dumps({
            "label": "from-json",
            "plugin_dir": str(abs_plugin),
            "settings_file": str(abs_settings),
        }))
        config = bh.RunConfig.from_json(cfg_path)
        assert config.plugin_dir == abs_plugin
        assert config.settings_file == abs_settings


# ===========================================================================
# Bug-hunt regression cases (bug hunt 2026-11-06, area D)
#
# Each case asserted the CORRECT behaviour of a defect that was still there,
# so it was red until its fix landed; each keeps its BUG id, the comment on
# what was wrong, and a control (tests/README.md, "Bug-hunt cases").
# ===========================================================================

REPO_ROOT = Path(__file__).resolve().parent.parent.parent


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
# "Procedure (cost comparison)" step 2; `.claude/skills/benchmark-compare/SKILL.md`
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
# step reads is still there. Fixed in the documents: all five lines pass --keep;
# harness.py's default (delete a successful run) is unchanged.

def _documented_invocations():
    found = []
    for doc in (REPO_ROOT / "benchmark" / "README.md",
                REPO_ROOT / ".claude" / "skills" / "benchmark-compare" / "SKILL.md"):
        for m in re.finditer(r"python benchmark/harness\.py ([^`\n]*)", doc.read_text(encoding="utf-8")):
            found.append((doc.relative_to(REPO_ROOT).as_posix(), m.group(1).strip()))
    return found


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
                       {"event": "phase_start", "phase": "build", "timestamp": "t", "session_id": "s"})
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
    return bh.PhaseResult(command="build", session_id="s", started_at="a", ended_at="b",
                          status_marker=None, is_error=True, cost_usd=None, num_turns=None,
                          duration_ms=None, raw_result_text=text)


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
# {"build": "Approve the Scout graph as shown, then continue."} -- "the one
# expected by default". config.example.json, which the README says to copy for
# every cost run, still carries "resolutions": {}, and from_json() replaces the
# default with it. So a config-driven run has no answer for Scout's approval: when
# the graph needs one (any graph that drops a quality step), DECISION_NEEDED fails
# the run closed, while the same fixture through `--label` or smoke.py proceeds.
# Correct: the copied example yields the same task answer as the default (fix the
# example, or merge config resolutions over the defaults).

def test_the_example_config_keeps_the_scout_approval_answer():
    config = bh.RunConfig.from_json(REPO_ROOT / "benchmark" / "config.example.json")
    default = bh.RunConfig(label="x").resolutions
    assert config.resolutions == default, (
        f"config.example.json yields resolutions={config.resolutions!r}; the default run has "
        f"{default!r}, so a config run halts at Scout's approval where a --label run proceeds")


def test_bug254_control_the_default_has_the_spec_and_build_answers():
    assert {"spec", "build"} <= set(bh.RunConfig(label="x").resolutions)


def test_the_example_config_runs_the_same_commands_as_the_default():
    config = bh.RunConfig.from_json(REPO_ROOT / "benchmark" / "config.example.json")
    assert config.commands == bh.RunConfig(label="x").commands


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


def test_a_failed_rerun_does_not_pass_the_idempotency_check(tmp_path, monkeypatch, capsys):
    ev = _load_eval()
    rc = _run_eval(ev, monkeypatch, tmp_path,
                   {"is_error": True, "result": "You've hit your weekly limit"})
    assert rc != 0, ("the idempotency re-run errored and changed nothing, and the eval passed: "
                     + capsys.readouterr().out[-300:])


def test_bug269_control_a_clean_rerun_passes(tmp_path, monkeypatch):
    ev = _load_eval()
    assert _run_eval(ev, monkeypatch, tmp_path, {"is_error": False, "result": "no-op"}) == 0


# BUG-252 in the agent eval: stage_fixture() deletes <SCRATCH_ROOT>/<label> too,
# so it runs the same check, and main() keeps a free-text --model out of the path.

def test_bug252_the_c4_eval_refuses_a_label_outside_its_scratch_root(tmp_path, monkeypatch):
    ev = _load_eval()
    monkeypatch.setattr(ev, "SCRATCH_ROOT", tmp_path / "runs")
    precious = tmp_path / "precious.txt"
    precious.write_text("keep\n", encoding="utf-8")
    with pytest.raises(bh.HarnessHalt):
        ev.stage_fixture("..")
    assert precious.exists()


def test_bug252_control_the_c4_eval_stages_a_plain_label(tmp_path, monkeypatch):
    ev = _load_eval()
    monkeypatch.setattr(ev, "SCRATCH_ROOT", tmp_path / "runs")
    assert ev.stage_fixture("c4-backlink-opus-1m-").is_dir()
