#!/usr/bin/env python3
"""Diff two benchmark/metrics.py outputs and render a verdict
(ROADMAP.md Phase 14).

Cost/turns only, same as the original design's split: `--quality-gate` runs
the deterministic checks separately (Tier 0/2 per CLAUDE.md's determinism
ladder — a test-suite exit code and a config-driven LOC-delta check, no
model judgment) rather than the manual checklist the surviving
`skills/benchmark-compare/SKILL.md` currently describes.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path
from typing import Optional


def _pct_change(old: float, new: float) -> Optional[float]:
    """Percentage change, or None when the baseline is 0 and there is
    therefore no percentage to express.

    This used to return `float("inf")`, which `json.dumps` renders as a bare
    `Infinity` token. RFC 8259 has no such literal, so the report this tool
    exists to produce was not JSON: every strict parser rejects it, as does
    any consumer that is not Python. A baseline cost of 0 is reachable — it
    is what an unpriced or fully cache-read run produces.

    None serialises as `null`, which is the honest claim: going from 0 to
    2.5 is undefined as a percentage, not infinitely worse. The verdict is
    rendered from the raw costs instead (see `compare`), so a zero baseline
    still gets a direction.
    """
    if old == 0:
        return None if new else 0.0
    return (new - old) / old * 100


def _rounded(value: Optional[float], digits: int = 1) -> Optional[float]:
    """round() that passes None through — `round(None, 1)` is a TypeError,
    and _pct_change returns None on a zero baseline."""
    return None if value is None else round(value, digits)


def compare(baseline: dict, candidate: dict) -> dict:
    b_totals = baseline["totals"]
    c_totals = candidate["totals"]

    cost_delta_pct = _pct_change(b_totals["cost_usd"], c_totals["cost_usd"])
    turns_delta_pct = _pct_change(b_totals["turns"], c_totals["turns"])
    cost_per_turn_delta_pct = _pct_change(
        b_totals.get("cost_per_turn_usd") or 0, c_totals.get("cost_per_turn_usd") or 0
    )

    # Share of TURNS, not of cost: metrics.py records turns per bucket but not
    # cost per bucket. This key was called main_loop_cost_share_pct until 9.1.6,
    # a name the arithmetic never matched (decision 9 in
    # docs/bug-hunt-2026-09-27-decisions.md).
    def main_loop_turn_share(summary: dict) -> float:
        m = summary["main_loop"]
        s = summary["subagents_aggregate"]
        total = m["turns"] + s["turns"]
        return (m["turns"] / total * 100) if total else 0.0

    return {
        "baseline_label": baseline.get("label"),
        "candidate_label": candidate.get("label"),
        "cost_usd": {"baseline": b_totals["cost_usd"], "candidate": c_totals["cost_usd"], "delta_pct": _rounded(cost_delta_pct)},
        "turns": {"baseline": b_totals["turns"], "candidate": c_totals["turns"], "delta_pct": _rounded(turns_delta_pct)},
        "cost_per_turn_usd": {
            "baseline": b_totals.get("cost_per_turn_usd"),
            "candidate": c_totals.get("cost_per_turn_usd"),
            "delta_pct": _rounded(cost_per_turn_delta_pct),
        },
        "main_loop_turn_share_pct": {
            "baseline": round(main_loop_turn_share(baseline), 1),
            "candidate": round(main_loop_turn_share(candidate), 1),
        },
        "rates_verified": baseline.get("rates_verified", False) and candidate.get("rates_verified", False),
        # ±25-35% single-run noise floor (Part 8). A single comparison can't
        # resolve anything smaller than that — this is a reminder embedded
        # in the output, not a statistical correction, since we don't have
        # a paired/repeated-run design wired up yet.
        "noise_floor_warning": (
            "N=1 comparison — Part 8 measured ±25-35% single-run variance from "
            "planner/topology nondeterminism. Repeat before trusting a delta this size."
        ),
        # Rendered from the raw costs, not from cost_delta_pct, which is None
        # when the baseline is 0 (and `None < 0` is a TypeError in Python 3).
        # The direction is still knowable there — 0 -> 2.5 is more expensive —
        # even though the percentage is not.
        "verdict": (
            "cheaper" if c_totals["cost_usd"] < b_totals["cost_usd"]
            else ("more_expensive" if c_totals["cost_usd"] > b_totals["cost_usd"] else "unchanged")
        ),
    }


# Git's canonical empty tree. A single-commit repository has no earlier commit
# to diff against, and diffing a root commit against the empty tree is what
# "everything here is new" means.
EMPTY_TREE = "4b825dc642cb6eb9a060e54bf8d69288fbee4904"


def _git_rev(sut_dir: Path, *args: str) -> str | None:
    proc = subprocess.run(
        ["git", *args], cwd=sut_dir, capture_output=True, text=True,
        encoding="utf-8", errors="replace",
    )
    out = proc.stdout.strip()
    return out.splitlines()[0] if proc.returncode == 0 and out else None


def _base_ref(sut_dir: Path) -> str | None:
    """The ref the LOC delta is measured against, or None if git could not
    answer. This is the fixture's root commit, so the delta covers everything
    the run did. It used to be HEAD~1, which a real run turns into its
    close-out commit: that touches no code, so both deltas read 0 and the
    coverage check passed having measured nothing."""
    head = _git_rev(sut_dir, "rev-parse", "--verify", "--quiet", "HEAD")
    if head is None:
        return None
    root = _git_rev(sut_dir, "rev-list", "--max-parents=0", "HEAD")
    return EMPTY_TREE if root is None or root == head else root


def quality_gate(sut_dir: Path, test_command: list, coverage_paths: dict) -> dict:
    """Deterministic checks only — Tier 0/2 per CLAUDE.md's determinism
    ladder. `coverage_paths` maps {"production": [globs], "test": [globs]}
    so the LOC-delta check is config-driven, not hardcoded to one language;
    it comes from the benchmark config's `coverage_paths` field (see
    benchmark/config.example.json).

    The coverage half of this gate fails CLOSED. `coverage_measured` says
    whether the LOC delta was actually computed — False when the project
    supplied no globs, and False when git could not produce the diff — and
    `coverage_held` can only be True when we looked. This gate exists so a
    token win cannot hide a quality loss, which makes "measured nothing" the
    one outcome it must never render as a pass; every sibling gate in this
    repo fails closed on an unusable input the same way (commit-guard.sh
    exits 2 on a missing --expect manifest rather than skipping C3).
    """
    # Every subprocess here reads as UTF-8, never the platform code page
    # (cp1252 on Windows) — the same fix as harness.py's _dispatch_turn.
    test_proc = subprocess.run(
        test_command, cwd=sut_dir, capture_output=True,
        text=True, encoding="utf-8", errors="replace",
    )
    tests_passed = test_proc.returncode == 0

    production_globs = coverage_paths.get("production") or []
    test_globs = coverage_paths.get("test") or []

    production_delta = 0
    test_delta = 0
    coverage_measured = False
    coverage_note = None

    if not production_globs and not test_globs:
        coverage_note = (
            "no coverage_paths configured — set `coverage_paths` in the benchmark "
            "config (see benchmark/config.example.json) so the LOC-delta check knows "
            "what production and test files look like in this project"
        )
    else:
        base = _base_ref(sut_dir)
        if base is None:
            coverage_note = f"no commit to diff against in {sut_dir}"
        else:
            # --no-renames: a detected rename is otherwise printed as one line
            # with a "{old => new}" path that matches no glob, so a renamed and
            # grown file dropped out of both deltas (BUG-40, Phase 85). Without
            # rename detection it is a delete of the old path plus an add of the
            # new one; each lands in its own bucket and the net change is kept.
            # -z and quotePath=false: under the default core.quotePath a path
            # with a non-ASCII byte is printed quoted ("h\303\251llo.py"), ends
            # in `"` and matched no glob, so its lines dropped out of both deltas
            # (bug hunt 2026-11-06, BUG-265). With -z each record is
            # `added<TAB>removed<TAB>path<NUL>`, the path written as it is.
            diff = subprocess.run(
                ["git", "-c", "core.quotePath=false", "diff", "--numstat", "--no-renames", "-z", base],
                cwd=sut_dir, capture_output=True, text=True, encoding="utf-8", errors="replace",
            )
            if diff.returncode != 0:
                coverage_note = (
                    f"`git diff --numstat --no-renames {base}` failed (exit {diff.returncode}): "
                    f"{diff.stderr.strip()}"
                )
            else:
                coverage_measured = True
                for record in diff.stdout.split("\0"):
                    parts = record.split("\t", 2)
                    if len(parts) != 3:
                        continue
                    added, removed, path = parts
                    try:
                        net = int(added) - int(removed)
                    except ValueError:
                        continue
                    if any(Path(path).match(g) for g in test_globs):
                        test_delta += net
                    elif any(Path(path).match(g) for g in production_globs):
                        production_delta += net

    coverage_held = coverage_measured and not (production_delta > 0 and test_delta <= 0)

    result = {
        "tests_passed": tests_passed,
        "test_exit_code": test_proc.returncode,
        "production_loc_delta": production_delta,
        "test_loc_delta": test_delta,
        "coverage_measured": coverage_measured,
        "coverage_held": coverage_held,
        "gate_passed": tests_passed and coverage_measured and coverage_held,
    }
    if coverage_note:
        result["coverage_note"] = coverage_note
    return result


def _coverage_paths(config_path: Path | None) -> dict:
    """The `coverage_paths` globs from the benchmark config, or {} when there
    is no config or the field is absent.

    Deliberately NOT defaulted to Python's globs. main() used to hand
    quality_gate a literal {"production": ["*.py"], "test": [...]} whatever the
    SUT was written in, so for every non-Python project each changed file fell
    outside both glob sets, both deltas stayed 0, and the coverage check held
    on nothing. Sparkle is language-agnostic, so that was most projects.
    Returning {} makes the state visible instead: quality_gate reports
    coverage_measured: false and the gate fails.
    """
    if config_path is None:
        return {}
    data = json.loads(Path(config_path).read_text(encoding="utf-8"))
    paths = data.get("coverage_paths") or {}
    return paths if isinstance(paths, dict) else {}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--quality-gate", action="store_true")
    parser.add_argument("--sut-dir", type=Path, help="required with --quality-gate")
    parser.add_argument("--test-command", nargs="+", default=["pytest"])
    parser.add_argument(
        "--config", type=Path,
        help="benchmark config JSON (see benchmark/config.example.json); supplies "
             "`coverage_paths` for --quality-gate. Without it the coverage check "
             "reports coverage_measured: false and the gate fails.",
    )
    args = parser.parse_args()

    baseline = json.loads(args.baseline.read_text())
    candidate = json.loads(args.candidate.read_text())
    report = compare(baseline, candidate)

    if args.quality_gate:
        if not args.sut_dir:
            print("--quality-gate requires --sut-dir", file=sys.stderr)
            return 2
        report["quality_gate"] = quality_gate(
            args.sut_dir, args.test_command, _coverage_paths(args.config),
        )
        if not report["quality_gate"]["gate_passed"]:
            report["verdict"] = "regression (quality gate failed)"

    print(json.dumps(report, indent=2))
    return 0 if report["verdict"] not in ("regression (quality gate failed)",) else 1


if __name__ == "__main__":
    sys.exit(main())
