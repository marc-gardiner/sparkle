"""Tests for benchmark/harness.py (ROADMAP.md Phase 14).

stage()/teardown() run against a real throwaway git repo (no mocking, same
convention as test_claude_transcript_to_md.py's subprocess-backed tests).
run_lifecycle() stubs the `execute` (subprocess) call deliberately — a real
`claude -p` invocation costs API money and isn't reproducible in a unit
test; harness.py's own docstring calls this the one legitimate mocking case.
"""

import json
from pathlib import Path
from types import SimpleNamespace

import pytest

import harness as bh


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
        argv = bh.build_claude_argv(config, "/sparkle:task foo", session_id="abc", resume=False)
        assert "--session-id" in argv
        assert "abc" in argv
        assert "--resume" not in argv

    def test_resumed_call_uses_resume(self, tmp_path):
        config = make_config(tmp_path)
        argv = bh.build_claude_argv(config, "/sparkle:auto-build foo", session_id="abc", resume=True)
        assert "--resume" in argv
        assert argv[argv.index("--resume") + 1] == "abc"
        assert "--session-id" not in argv

    def test_qualified_command_form_used_in_prompt(self, tmp_path):
        # automation-notes.md §1: scripted input must use /sparkle:<command>
        config = make_config(tmp_path)
        argv = bh.build_claude_argv(config, "/sparkle:archive some-slug", session_id="x", resume=True)
        assert argv[2] == "/sparkle:archive some-slug"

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
    def test_auto_build_complete_not_shadowed_by_build_complete(self):
        assert bh._find_status_marker("...AUTO_BUILD_COMPLETE...") == "AUTO_BUILD_COMPLETE"

    def test_plain_build_complete(self):
        assert bh._find_status_marker("Phase done: BUILD_COMPLETE") == "BUILD_COMPLETE"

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
# auto-build run ESCALATED because the host's
# CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH leaked into the child and got counted
# against the *nested* session's own sub-agent dispatches.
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
        config = make_config(tmp_path, commands=[("task", '"{brief}" --slug {slug}')])
        seen_envs = []

        def _execute(argv, cwd, env, capture_output, text):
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
        config = make_config(tmp_path, commands=[("task", '"{brief}" --slug {slug}')])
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

    def _execute(argv, cwd, env, capture_output, text):
        calls.append(argv)
        payload = responses[len(calls) - 1]
        return SimpleNamespace(stdout=json.dumps(payload), stderr="", returncode=0)

    _execute.calls = calls
    return _execute


class TestRunLifecycle:
    def test_happy_path_records_phases_and_logs(self, tmp_path):
        config = make_config(tmp_path, commands=[
            ("task", '"{brief}" --slug {slug}'),
            ("auto-build", "{slug}"),
        ])
        execute = fake_execute_factory([
            # A real /sparkle:task final summary doesn't reliably contain any
            # literal marker -- task-phase success is judged by is_error alone.
            {"result": "Task complete. Slug: hello-world-greeting-arg", "is_error": False, "total_cost_usd": 0.01, "num_turns": 2},
            {"result": "run summary ... AUTO_BUILD_COMPLETE", "is_error": False, "total_cost_usd": 0.20, "num_turns": 30},
        ])

        results = bh.run_lifecycle(config, execute=execute)

        assert [r.command for r in results] == ["task", "auto-build"]
        assert results[0].status_marker is None
        assert results[1].status_marker == "AUTO_BUILD_COMPLETE"
        assert results[1].cost_usd == 0.20

        log_path = config.run_dir() / f"{config.label}.harness.log"
        lines = log_path.read_text().strip().splitlines()
        assert len(lines) == 4  # start/end x 2 phases
        assert json.loads(lines[0])["event"] == "phase_start"

    def test_undeclared_decision_needed_halts_closed(self, tmp_path):
        config = make_config(tmp_path, commands=[("auto-build", "{slug}")])
        execute = fake_execute_factory([
            {"result": "status: DECISION_NEEDED", "is_error": False},
        ])
        with pytest.raises(bh.HarnessHalt, match="DECISION_NEEDED"):
            bh.run_lifecycle(config, execute=execute)

    def test_declared_resolution_re_dispatches_instead_of_halting(self, tmp_path):
        config = make_config(
            tmp_path,
            commands=[("auto-build", "{slug}")],
            resolutions={"auto-build": "use default"},
        )
        execute = fake_execute_factory([
            {"result": "status: DECISION_NEEDED", "is_error": False},
            {"result": "AUTO_BUILD_COMPLETE", "is_error": False},
        ])
        results = bh.run_lifecycle(config, execute=execute)
        assert len(execute.calls) == 2
        assert results[0].status_marker == "DECISION_NEEDED"

    def test_halted_marker_raises(self, tmp_path):
        config = make_config(tmp_path, commands=[("archive", "{slug}")])
        execute = fake_execute_factory([
            {"result": "HALTED: gh not authenticated", "is_error": False},
        ])
        with pytest.raises(bh.HarnessHalt, match="HALT"):
            bh.run_lifecycle(config, execute=execute)

    def test_halted_marker_allowed_for_expected_halt_commands(self, tmp_path):
        # e.g. smoke.py's archive->PR-gate halt: expected, not a failure.
        config = make_config(
            tmp_path, commands=[("archive", "{slug}")],
            expected_halt_commands=frozenset({"archive"}),
        )
        execute = fake_execute_factory([
            {"result": "HALT before PR creation, branch pushed", "is_error": False},
        ])
        results = bh.run_lifecycle(config, execute=execute)
        assert results[0].status_marker == "HALT"

    def test_escalation_still_raises_even_if_command_is_in_expected_halt_for_a_different_phase(self, tmp_path):
        config = make_config(
            tmp_path, commands=[("auto-build", "{slug}")],
            expected_halt_commands=frozenset({"archive"}),  # not "auto-build"
        )
        execute = fake_execute_factory([
            {"result": "ESCALATION: cannot proceed", "is_error": False},
        ])
        with pytest.raises(bh.HarnessHalt, match="ESCALATION"):
            bh.run_lifecycle(config, execute=execute)

    def test_is_error_without_marker_raises(self, tmp_path):
        config = make_config(tmp_path, commands=[("task", '"{brief}" --slug {slug}')])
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
            "commands": [["task", "\"{brief}\" --slug {slug}"]],
        }))
        config = bh.RunConfig.from_json(cfg_path)
        assert config.label == "from-json"
        assert config.slug == "my-slug"
        assert config.commands == [("task", '"{brief}" --slug {slug}')]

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
