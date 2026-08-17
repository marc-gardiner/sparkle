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
        config = make_config(tmp_path, model=None, settings_file=None, max_budget_usd=None)
        argv = bh.build_claude_argv(config, "p", session_id="x", resume=False)
        assert "--model" not in argv
        assert "--settings" not in argv
        assert "--max-budget-usd" not in argv

    def test_optional_flags_included_when_set(self, tmp_path):
        # max_budget_usd is deliberately NOT covered here — see
        # TestMaxBudgetGating, it's gated on allow_api_key_billing.
        config = make_config(tmp_path, model="sonnet", settings_file=tmp_path / "s.json")
        argv = bh.build_claude_argv(config, "p", session_id="x", resume=False)
        assert "--model" in argv and "sonnet" in argv
        assert "--settings" in argv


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
# _check_subscription_auth — refuse metered API-key billing by default
# ---------------------------------------------------------------------------

class TestCheckSubscriptionAuth:
    def test_raises_when_api_key_env_var_present(self, tmp_path, monkeypatch):
        monkeypatch.setenv("ANTHROPIC_API_KEY", "sk-ant-fake")
        config = make_config(tmp_path)
        with pytest.raises(bh.HarnessHalt, match="ANTHROPIC_API_KEY"):
            bh._check_subscription_auth(config)

    def test_raises_for_auth_token_var_too(self, tmp_path, monkeypatch):
        monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)
        monkeypatch.setenv("ANTHROPIC_AUTH_TOKEN", "fake")
        config = make_config(tmp_path)
        with pytest.raises(bh.HarnessHalt, match="ANTHROPIC_AUTH_TOKEN"):
            bh._check_subscription_auth(config)

    def test_passes_when_no_api_key_env_vars_present(self, tmp_path, monkeypatch):
        for var in bh.API_KEY_ENV_VARS:
            monkeypatch.delenv(var, raising=False)
        config = make_config(tmp_path)
        bh._check_subscription_auth(config)  # does not raise

    def test_opt_in_override_allows_api_key_billing(self, tmp_path, monkeypatch):
        monkeypatch.setenv("ANTHROPIC_API_KEY", "sk-ant-fake")
        config = make_config(tmp_path, allow_api_key_billing=True)
        bh._check_subscription_auth(config)  # does not raise

    def test_run_lifecycle_checks_before_staging_or_executing(self, tmp_path, monkeypatch):
        monkeypatch.setenv("ANTHROPIC_API_KEY", "sk-ant-fake")
        config = make_config(tmp_path, commands=[("task", '"{brief}" --slug {slug}')])
        execute = fake_execute_factory([{"result": "unused"}])
        with pytest.raises(bh.HarnessHalt, match="ANTHROPIC_API_KEY"):
            bh.run_lifecycle(config, execute=execute)
        assert execute.calls == []
        assert not config.run_dir().exists()  # never staged


# ---------------------------------------------------------------------------
# max-budget-usd only passed under explicit API-key billing
# ---------------------------------------------------------------------------

class TestMaxBudgetGating:
    def test_not_passed_by_default_even_if_set(self, tmp_path):
        config = make_config(tmp_path, max_budget_usd=5.0, allow_api_key_billing=False)
        argv = bh.build_claude_argv(config, "p", session_id="x", resume=False)
        assert "--max-budget-usd" not in argv

    def test_passed_when_api_key_billing_explicitly_allowed(self, tmp_path):
        config = make_config(tmp_path, max_budget_usd=5.0, allow_api_key_billing=True)
        argv = bh.build_claude_argv(config, "p", session_id="x", resume=False)
        assert "--max-budget-usd" in argv


# ---------------------------------------------------------------------------
# run_lifecycle (subprocess execution stubbed — see module docstring)
# ---------------------------------------------------------------------------

def fake_execute_factory(responses):
    """responses: list of dicts to json-dump as successive stdout results."""
    calls = []

    def _execute(argv, cwd, capture_output, text):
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
            {"result": "TASK SLUG: hello-world-greeting-arg", "is_error": False, "total_cost_usd": 0.01, "num_turns": 2},
            {"result": "run summary ... AUTO_BUILD_COMPLETE", "is_error": False, "total_cost_usd": 0.20, "num_turns": 30},
        ])

        results = bh.run_lifecycle(config, execute=execute)

        assert [r.command for r in results] == ["task", "auto-build"]
        assert results[0].status_marker == "TASK SLUG:"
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
        with pytest.raises(bh.HarnessHalt, match="HALTED"):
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
