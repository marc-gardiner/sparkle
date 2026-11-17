"""Regression test for benchmark/compare.py. Found by the 2026-09-26 hunt
(ROADMAP.md Phase 85); fixed in 9.1.7, so it runs in the ordinary suite.
"""

import subprocess
import sys

import compare as bc


def _git(args, cwd):
    subprocess.run(["git"] + args, cwd=cwd, capture_output=True, check=True)


def _init_repo(path):
    _git(["init", "-q", "-b", "main"], path)
    _git(["config", "user.email", "test@example.invalid"], path)
    _git(["config", "user.name", "Sparkle Test"], path)
    _git(["config", "commit.gpgsign", "false"], path)


# ---------------------------------------------------------------------------
# BUG-40  benchmark/compare.py:170-182 (quality_gate)
#
# `git diff --numstat` renders a rename git detects as similar enough with
# git's compact "{old => new}" syntax in the third (path) field, e.g.
#   15  0   src/util/{helpers.py => helper.py}
# quality_gate split that line on tab (still exactly 3 fields, so it was not
# skipped) and matched the path against each glob with `Path(path).match(g)`.
# Because the path's final path component ends in "}" rather than a real
# extension, `Path("src/util/{helpers.py => helper.py}").match("*.py")` is
# False -- the line matched neither production_globs nor test_globs, so its
# net LOC delta was silently dropped from BOTH buckets. A production file
# renamed and grown, with no paired test change, left production_delta == 0
# and coverage_held == True: the exact case this gate exists to catch.
# Fixed by diffing with --no-renames: old path -20, new path +35, net +15.
# ---------------------------------------------------------------------------


def test_a_renamed_and_grown_production_file_is_not_dropped_from_the_loc_delta(tmp_path):
    sut = tmp_path / "sut"
    sut.mkdir()
    _init_repo(sut)
    src = sut / "src" / "util"
    src.mkdir(parents=True)
    (src / "helpers.py").write_text("\n".join(f"line {n}" for n in range(20)) + "\n")
    _git(["add", "-A"], sut)
    _git(["commit", "-qm", "baseline"], sut)

    # Sanity: git actually renders this as a compact rename line, not two
    # separate full add/delete lines -- otherwise this fixture proves nothing.
    _git(["mv", "src/util/helpers.py", "src/util/helper.py"], sut)
    with (src / "helper.py").open("a") as f:
        for n in range(20, 35):
            f.write(f"line {n}\n")
    _git(["add", "-A"], sut)
    _git(["commit", "-qm", "rename and grow"], sut)

    numstat = subprocess.run(
        ["git", "diff", "--numstat", "HEAD~1", "HEAD"], cwd=sut, capture_output=True, text=True
    ).stdout
    assert "=>" in numstat, "fixture no longer reproduces git's compact rename syntax"

    result = bc.quality_gate(
        sut, [sys.executable, "-c", "pass"], {"production": ["src/**/*.py"], "test": ["test_*.py"]}
    )

    assert result["production_loc_delta"] == 15, (
        "a renamed-and-grown production file's +15 lines were dropped from the "
        "LOC delta entirely (production_loc_delta stayed 0), so the gate "
        f"passed vacuously: {result}"
    )
    assert not result["coverage_held"], (
        "production grew by 15 lines with no paired test change, yet "
        f"coverage_held reported True: {result}"
    )


def test_control_a_renamed_and_grown_production_file_WITHOUT_the_rename_syntax_is_caught(tmp_path):
    """Same shape, but the file is edited in place (no `git mv`) so the
    numstat path is a plain path with no rename syntax to defeat the glob."""
    sut = tmp_path / "sut"
    sut.mkdir()
    _init_repo(sut)
    src = sut / "src" / "util"
    src.mkdir(parents=True)
    (src / "helper.py").write_text("\n".join(f"line {n}" for n in range(20)) + "\n")
    _git(["add", "-A"], sut)
    _git(["commit", "-qm", "baseline"], sut)

    with (src / "helper.py").open("a") as f:
        for n in range(20, 35):
            f.write(f"line {n}\n")
    _git(["add", "-A"], sut)
    _git(["commit", "-qm", "grow in place"], sut)

    result = bc.quality_gate(
        sut, [sys.executable, "-c", "pass"], {"production": ["src/**/*.py"], "test": ["test_*.py"]}
    )
    assert result["production_loc_delta"] > 0
    assert not result["coverage_held"]
