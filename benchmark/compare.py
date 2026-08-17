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


def _pct_change(old: float, new: float) -> float:
    if old == 0:
        return float("inf") if new else 0.0
    return (new - old) / old * 100


def compare(baseline: dict, candidate: dict) -> dict:
    b_totals = baseline["totals"]
    c_totals = candidate["totals"]

    cost_delta_pct = _pct_change(b_totals["cost_usd"], c_totals["cost_usd"])
    turns_delta_pct = _pct_change(b_totals["turns"], c_totals["turns"])
    cost_per_turn_delta_pct = _pct_change(
        b_totals.get("cost_per_turn_usd") or 0, c_totals.get("cost_per_turn_usd") or 0
    )

    def main_loop_share(summary: dict) -> float:
        m = summary["main_loop"]
        s = summary["subagents_aggregate"]
        total = m["turns"] + s["turns"]
        return (m["turns"] / total * 100) if total else 0.0

    return {
        "baseline_label": baseline.get("label"),
        "candidate_label": candidate.get("label"),
        "cost_usd": {"baseline": b_totals["cost_usd"], "candidate": c_totals["cost_usd"], "delta_pct": round(cost_delta_pct, 1)},
        "turns": {"baseline": b_totals["turns"], "candidate": c_totals["turns"], "delta_pct": round(turns_delta_pct, 1)},
        "cost_per_turn_usd": {
            "baseline": b_totals.get("cost_per_turn_usd"),
            "candidate": c_totals.get("cost_per_turn_usd"),
            "delta_pct": round(cost_per_turn_delta_pct, 1),
        },
        "main_loop_cost_share_pct": {
            "baseline": round(main_loop_share(baseline), 1),
            "candidate": round(main_loop_share(candidate), 1),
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
        "verdict": "cheaper" if cost_delta_pct < 0 else ("more_expensive" if cost_delta_pct > 0 else "unchanged"),
    }


def quality_gate(sut_dir: Path, test_command: list, coverage_paths: dict) -> dict:
    """Deterministic checks only — Tier 0/2 per CLAUDE.md's determinism
    ladder. `coverage_paths` maps {"production": [globs], "test": [globs]}
    so the LOC-delta check is config-driven, not hardcoded to one language.
    """
    test_proc = subprocess.run(test_command, cwd=sut_dir, capture_output=True, text=True)
    tests_passed = test_proc.returncode == 0

    diff = subprocess.run(
        ["git", "diff", "--numstat", "HEAD~1"], cwd=sut_dir, capture_output=True, text=True
    )
    production_delta = 0
    test_delta = 0
    for line in diff.stdout.splitlines():
        parts = line.split("\t")
        if len(parts) != 3:
            continue
        added, removed, path = parts
        try:
            net = int(added) - int(removed)
        except ValueError:
            continue
        if any(Path(path).match(g) for g in coverage_paths.get("test", [])):
            test_delta += net
        elif any(Path(path).match(g) for g in coverage_paths.get("production", [])):
            production_delta += net

    coverage_held = not (production_delta > 0 and test_delta <= 0)

    return {
        "tests_passed": tests_passed,
        "test_exit_code": test_proc.returncode,
        "production_loc_delta": production_delta,
        "test_loc_delta": test_delta,
        "coverage_held": coverage_held,
        "gate_passed": tests_passed and coverage_held,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--quality-gate", action="store_true")
    parser.add_argument("--sut-dir", type=Path, help="required with --quality-gate")
    parser.add_argument("--test-command", nargs="+", default=["pytest"])
    args = parser.parse_args()

    baseline = json.loads(args.baseline.read_text())
    candidate = json.loads(args.candidate.read_text())
    report = compare(baseline, candidate)

    if args.quality_gate:
        if not args.sut_dir:
            print("--quality-gate requires --sut-dir", file=sys.stderr)
            return 2
        report["quality_gate"] = quality_gate(
            args.sut_dir, args.test_command,
            {"production": ["*.py"], "test": ["test_*.py", "*_test.py"]},
        )
        if not report["quality_gate"]["gate_passed"]:
            report["verdict"] = "regression (quality gate failed)"

    print(json.dumps(report, indent=2))
    return 0 if report["verdict"] not in ("regression (quality gate failed)",) else 1


if __name__ == "__main__":
    sys.exit(main())
