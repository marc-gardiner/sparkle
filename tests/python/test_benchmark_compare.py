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


class TestQualityGateMeasuresTheWholeRun:
    """A real run ends on a close-out commit that touches no code. The gate
    used to diff against HEAD~1, so it saw that last commit only: both LOC
    deltas read 0 and `coverage_held` passed with nothing measured (both
    9.3.1 baseline runs reported 0/0 over a 29-line change). It now diffs
    against the fixture's root commit, so everything the run did counts."""

    CODE = {"production": ["*.py"], "test": ["test_*.py"]}

    def _commit(self, repo, message):
        _git(["add", "-A"], cwd=repo)
        _git(["-c", "user.email=t@t.com", "-c", "user.name=t", "commit", "-q", "-m", message], cwd=repo)

    def _run_shaped_repo(self, tmp_path, with_tests):
        _git(["init", "-q", "-b", "main"], cwd=tmp_path)
        (tmp_path / "hello.py").write_text("def greet():\n    return 'hi'\n")
        self._commit(tmp_path, "pinned fixture")
        (tmp_path / "hello.py").write_text("def greet(shout=False):\n    if shout:\n        return 'HI'\n    return 'hi'\n")
        if with_tests:
            (tmp_path / "test_hello.py").write_text("from hello import greet\n\ndef test_greet():\n    assert greet() == 'hi'\n")
        self._commit(tmp_path, "feat: add shout")
        (tmp_path / "closeout.md").write_text("done\n")
        self._commit(tmp_path, "close out task")
        return tmp_path

    def test_code_changed_before_a_closeout_commit_is_still_counted(self, tmp_path):
        repo = self._run_shaped_repo(tmp_path, with_tests=True)
        gate = bc.quality_gate(repo, [sys.executable, "-m", "pytest", "-q"], self.CODE)
        assert gate["production_loc_delta"] > 0
        assert gate["test_loc_delta"] > 0
        assert gate["gate_passed"] is True

    def test_untested_code_is_caught_even_with_a_closeout_commit_after_it(self, tmp_path):
        repo = self._run_shaped_repo(tmp_path, with_tests=False)
        gate = bc.quality_gate(repo, [sys.executable, "-c", "pass"], self.CODE)
        assert gate["production_loc_delta"] > 0
        assert gate["coverage_held"] is False
        assert gate["gate_passed"] is False


# ===========================================================================
# Bug-hunt regression cases (bug hunt 2026-11-06, area D)
#
# Each case asserted the CORRECT behaviour of a defect that was still there,
# so it was red until its fix landed; each keeps its BUG id, the comment on
# what was wrong, and a control (tests/README.md, "Bug-hunt cases").
# ===========================================================================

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

def _git265(cwd, *args):
    subprocess.run(["git", "-c", "user.email=t@t", "-c", "user.name=t", *args],
                   cwd=cwd, check=True, capture_output=True)


def _sut_with(tmp_path, name):
    sut = tmp_path / "sut"
    sut.mkdir()
    _git265(sut, "init", "-q")
    (sut / "test_base.py").write_text("def test_x():\n    assert True\n", encoding="utf-8")
    _git265(sut, "add", "-A")
    _git265(sut, "commit", "-qm", "root")
    (sut / name).write_text("a = 1\nb = 2\nc = 3\nd = 4\ne = 5\n", encoding="utf-8")
    _git265(sut, "add", "-A")
    _git265(sut, "commit", "-qm", "untested production code")
    return sut


GLOBS = {"production": ["*.py"], "test": ["test_*.py"]}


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
