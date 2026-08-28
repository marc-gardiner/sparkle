"""Repro tests for benchmark/compare.py. See .untracked/bug-hunt-2026-08-28.md.

Each test asserts the CORRECT behaviour of a defect that is still unfixed, so
each is RED. The whole module is gated behind SPARKLE_BUGHUNT=1 so the normal
suite stays green:

    bash tests/run.sh                             # normal suite, green
    SPARKLE_BUGHUNT=1 bash tests/run.sh python    # these repros, red

As each bug is fixed, delete its skip marker so the case becomes an ordinary
regression test.
"""

import contextlib
import io
import json
import os
import subprocess
import sys
from unittest import mock

import pytest

import compare as bc

pytestmark = pytest.mark.skipif(
    os.environ.get("SPARKLE_BUGHUNT") != "1",
    reason="bug-hunt repro; set SPARKLE_BUGHUNT=1 to run",
)


def _git(args, cwd):
    subprocess.run(["git"] + args, cwd=cwd, capture_output=True, check=True)


def _init_repo(path):
    _git(["init", "-q"], path)
    _git(["config", "user.email", "test@example.invalid"], path)
    _git(["config", "user.name", "Sparkle Test"], path)
    _git(["config", "commit.gpgsign", "false"], path)


def _metrics(cost_usd, turns):
    return {
        "metrics_schema": 1,
        "label": "x",
        "rates_verified": True,
        "main_loop": {"turns": turns},
        "subagents_aggregate": {"turns": 0},
        "totals": {"cost_usd": cost_usd, "turns": turns, "cost_per_turn_usd": 0.1},
    }


# ---------------------------------------------------------------------------
# BUG-13  compare.py:80-82
#
# `git diff --numstat HEAD~1` runs with no returncode check. In a SUT whose
# history has a single commit -- exactly the shape of a fresh benchmark
# fixture -- HEAD~1 does not resolve, git writes to stderr, stdout is empty,
# and both LOC deltas stay 0. coverage_held is then computed from `0 > 0`, so
# the gate reports PASS having measured nothing at all.
#
# The gate exists so a token win cannot hide a quality loss, which makes
# "measured nothing" the one outcome it must never render as a pass. Every
# sibling gate in this repo fails closed on an unusable input (commit-guard
# exits 2 on a missing --expect manifest rather than skipping C3); this one
# does the opposite.
# ---------------------------------------------------------------------------


def test_quality_gate_does_not_pass_when_the_diff_could_not_be_read(tmp_path):
    sut = tmp_path / "sut"
    sut.mkdir()
    _init_repo(sut)
    (sut / "app.py").write_text("def add(a, b):\n    return a + b\n")
    _git(["add", "-A"], sut)
    _git(["commit", "-qm", "the only commit"], sut)

    # Sanity: the diff this gate depends on genuinely cannot be read here.
    probe = subprocess.run(
        ["git", "diff", "--numstat", "HEAD~1"], cwd=sut, capture_output=True, text=True
    )
    assert probe.returncode != 0, "fixture no longer reproduces the unreadable diff"

    result = bc.quality_gate(
        sut, [sys.executable, "-c", "pass"], {"production": ["*.py"], "test": ["test_*.py"]}
    )

    assert not result["gate_passed"], (
        "the quality gate reported PASS on a diff it could not read — "
        "a gate that cannot measure must fail closed, not report success"
    )


def test_quality_gate_still_passes_a_genuinely_clean_change(tmp_path):
    """Control: with a readable diff and paired tests, the gate passes."""
    sut = tmp_path / "sut"
    sut.mkdir()
    _init_repo(sut)
    (sut / ".keep").write_text("")
    _git(["add", "-A"], sut)
    _git(["commit", "-qm", "baseline"], sut)

    (sut / "app.py").write_text("def add(a, b):\n    return a + b\n")
    (sut / "test_app.py").write_text("from app import add\n\n\ndef test_add():\n    assert add(1, 2) == 3\n")
    _git(["add", "-A"], sut)
    _git(["commit", "-qm", "code plus its tests"], sut)

    result = bc.quality_gate(
        sut, [sys.executable, "-c", "pass"], {"production": ["*.py"], "test": ["test_*.py"]}
    )
    assert result["gate_passed"]


# ---------------------------------------------------------------------------
# BUG-14  compare.py:22-24, 134
#
# _pct_change returns float("inf") when the baseline is 0, and that value is
# handed straight to json.dumps, which emits a bare `Infinity` token. RFC 8259
# has no such literal, so the report this tool exists to produce is not JSON:
# every strict parser rejects it, and so does any consumer that is not Python.
# A baseline cost of 0 is reachable -- it is what an unpriced or fully
# cache-read run produces.
# ---------------------------------------------------------------------------


def test_report_is_valid_json_when_a_baseline_value_is_zero():
    report = bc.compare(_metrics(0, 10), _metrics(2.5, 10))
    rendered = json.dumps(report, indent=2)

    def reject_bare_constant(token):
        raise AssertionError(
            f"compare.py emitted the bare token {token!r}, which is not valid JSON"
        )

    json.loads(rendered, parse_constant=reject_bare_constant)


# ---------------------------------------------------------------------------
# BUG-15  compare.py:128-130
#
# quality_gate's docstring says coverage_paths is passed in "so the LOC-delta
# check is config-driven, not hardcoded to one language" -- but main() hands it
# a literal {"production": ["*.py"], "test": ["test_*.py", "*_test.py"]}, read
# from nothing. For any SUT that is not Python, every changed file falls
# outside both glob sets, both deltas stay 0, and coverage_held is always True.
#
# Sparkle is language-agnostic by design, so for most projects the coverage
# half of the quality gate is inert while still reporting PASS.
# ---------------------------------------------------------------------------


def test_quality_gate_is_configured_from_the_sut_not_hardcoded_to_python(tmp_path):
    sut = tmp_path / "sut"
    sut.mkdir()
    _init_repo(sut)
    (sut / ".keep").write_text("")
    _git(["add", "-A"], sut)
    _git(["commit", "-qm", "baseline"], sut)

    # 40 lines of production TypeScript, no tests anywhere.
    (sut / "app.ts").write_text("".join(f"export const v{i} = {i};\n" for i in range(40)))
    _git(["add", "-A"], sut)
    _git(["commit", "-qm", "untested production code"], sut)

    # Driven through main(), because the defect is in what main() PASSES to
    # quality_gate, not in quality_gate itself — calling the function directly
    # with correct globs would test the wrong layer and pass.
    ok = tmp_path / "ok.py"
    ok.write_text("")
    argv = [
        "compare.py",
        str(_write(tmp_path / "base.json", _metrics(1.0, 10))),
        str(_write(tmp_path / "cand.json", _metrics(0.5, 5))),
        "--quality-gate",
        "--sut-dir",
        str(sut),
        "--test-command",
        sys.executable,
        str(ok),
    ]
    buf = io.StringIO()
    with mock.patch.object(sys, "argv", argv), contextlib.redirect_stdout(buf):
        bc.main()
    report = json.loads(buf.getvalue())

    assert not report["quality_gate"]["coverage_held"], (
        "40 lines of untested production TypeScript were added and the coverage "
        "check still held — the globs come from main()'s hardcoded Python literal, "
        "not from the SUT, so the check is inert for every non-Python project"
    )


def _write(path, obj):
    path.write_text(json.dumps(obj))
    return path
