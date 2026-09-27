"""Tests for benchmark/compare.py (ROADMAP.md Phase 14).

quality_gate() shells out to git/pytest, so it's exercised against a real
throwaway git repo (matching tests/README.md's convention for
subprocess-backed functions) rather than mocked.

The test command is `sys.executable`, never the literal "python3". On Windows
"python3" resolves to the Microsoft Store's Python alias, which is a DIFFERENT
interpreter from the one running this suite and has no pytest installed -- so
`python3 -m pytest` failed with "No module named pytest" and the passing case
below went red, while the two cases that assert FAILURE passed for the wrong
reason. sys.executable is the interpreter actually running these tests, on
every platform.
"""

import subprocess
import sys

import compare as bc


def _git(args, cwd):
    subprocess.run(["git"] + args, cwd=cwd, check=True, capture_output=True)


def make_metrics(cost_usd, turns, main_loop_turns, sub_turns, rates_verified=True):
    return {
        "label": "x",
        "rates_verified": rates_verified,
        "main_loop": {"turns": main_loop_turns},
        "subagents_aggregate": {"turns": sub_turns},
        "totals": {
            "cost_usd": cost_usd,
            "turns": turns,
            "cost_per_turn_usd": round(cost_usd / turns, 4) if turns else None,
        },
    }


class TestCompare:
    def test_cheaper_candidate_is_flagged_cheaper(self):
        baseline = make_metrics(cost_usd=10.0, turns=100, main_loop_turns=80, sub_turns=20)
        candidate = make_metrics(cost_usd=8.0, turns=90, main_loop_turns=60, sub_turns=30)
        report = bc.compare(baseline, candidate)
        assert report["verdict"] == "cheaper"
        assert report["cost_usd"]["delta_pct"] == -20.0

    def test_more_expensive_candidate_is_flagged(self):
        baseline = make_metrics(cost_usd=10.0, turns=100, main_loop_turns=80, sub_turns=20)
        candidate = make_metrics(cost_usd=22.5, turns=100, main_loop_turns=80, sub_turns=20)
        report = bc.compare(baseline, candidate)
        assert report["verdict"] == "more_expensive"
        assert report["cost_usd"]["delta_pct"] == 125.0

    def test_main_loop_turn_share_computed_from_turns(self):
        baseline = make_metrics(cost_usd=10.0, turns=100, main_loop_turns=75, sub_turns=25)
        candidate = make_metrics(cost_usd=10.0, turns=100, main_loop_turns=50, sub_turns=50)
        report = bc.compare(baseline, candidate)
        assert report["main_loop_turn_share_pct"]["baseline"] == 75.0
        assert report["main_loop_turn_share_pct"]["candidate"] == 50.0

    def test_rates_verified_requires_both_sides(self):
        baseline = make_metrics(cost_usd=1, turns=1, main_loop_turns=1, sub_turns=0, rates_verified=True)
        candidate = make_metrics(cost_usd=1, turns=1, main_loop_turns=1, sub_turns=0, rates_verified=False)
        report = bc.compare(baseline, candidate)
        assert report["rates_verified"] is False

    def test_noise_floor_warning_always_present(self):
        baseline = make_metrics(cost_usd=1, turns=1, main_loop_turns=1, sub_turns=0)
        report = bc.compare(baseline, baseline)
        assert "±25-35%" in report["noise_floor_warning"]


class TestQualityGate:
    def _init_repo_with_one_commit(self, tmp_path):
        _git(["init", "-q", "-b", "main"], cwd=tmp_path)
        _git(["-c", "user.email=t@t.com", "-c", "user.name=t", "commit", "--allow-empty", "-q", "-m", "base"], cwd=tmp_path)
        return tmp_path

    def test_passing_tests_and_added_coverage_passes_gate(self, tmp_path):
        repo = self._init_repo_with_one_commit(tmp_path)
        (repo / "hello.py").write_text("def greet():\n    return 'hi'\n")
        (repo / "test_hello.py").write_text("from hello import greet\n\ndef test_greet():\n    assert greet() == 'hi'\n")
        _git(["add", "-A"], cwd=repo)
        _git(["-c", "user.email=t@t.com", "-c", "user.name=t", "commit", "-q", "-m", "add greet"], cwd=repo)

        gate = bc.quality_gate(repo, [sys.executable, "-m", "pytest", "-q"], {"production": ["*.py"], "test": ["test_*.py"]})
        assert gate["tests_passed"] is True
        assert gate["production_loc_delta"] > 0
        assert gate["test_loc_delta"] > 0
        assert gate["coverage_held"] is True
        assert gate["gate_passed"] is True

    def test_production_added_without_tests_fails_coverage_held(self, tmp_path):
        repo = self._init_repo_with_one_commit(tmp_path)
        (repo / "hello.py").write_text("def greet():\n    return 'hi'\n")
        _git(["add", "-A"], cwd=repo)
        _git(["-c", "user.email=t@t.com", "-c", "user.name=t", "commit", "-q", "-m", "add greet, no tests"], cwd=repo)

        gate = bc.quality_gate(repo, [sys.executable, "-c", "pass"], {"production": ["*.py"], "test": ["test_*.py"]})
        assert gate["coverage_held"] is False
        assert gate["gate_passed"] is False

    def test_failing_test_command_fails_gate(self, tmp_path):
        repo = self._init_repo_with_one_commit(tmp_path)
        (repo / "hello.py").write_text("x = 1\n")
        (repo / "test_hello.py").write_text("def test_fail():\n    assert False\n")
        _git(["add", "-A"], cwd=repo)
        _git(["-c", "user.email=t@t.com", "-c", "user.name=t", "commit", "-q", "-m", "broken"], cwd=repo)

        gate = bc.quality_gate(repo, [sys.executable, "-m", "pytest", "-q"], {"production": ["*.py"], "test": ["test_*.py"]})
        assert gate["tests_passed"] is False
        assert gate["gate_passed"] is False
