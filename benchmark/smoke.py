#!/usr/bin/env python3
"""Fast mechanical check: does the Sparkle command -> agent -> worktree ->
commit -> PR-gate handoff chain still work end to end?

Drives the Hello World fixture through `harness.RunConfig`'s default
sequence — task -> reflect -> ship. No cost/token analysis (that's
benchmark/metrics.py + compare.py) — this is a pass/fail check, meant to
run before a PR against the Sparkle repo itself
(`scripts/hello-world-check.sh`).

Success is `run_lifecycle()` completing without raising `HarnessHalt` —
`ship` is in `expected_halt_commands` below, since it's expected to halt
at the PR-creation gate (`gh` unauthenticated / no remote, see
docs/automation-notes.md §3) on a local-only fixture. That halt, with the
branch pushed, IS the pass condition for that phase, not a failure.

Earlier versions of this script re-matched literal marker text per phase
("TASK SLUG:", "HALTED") independently of run_lifecycle()'s own halt
logic — that duplicated, weaker check produced false FAILs on live runs
that had actually succeeded, because a model's free-form final summary
doesn't reliably echo an exact string. run_lifecycle() already has the
real halt/error detection; trust it instead of re-deriving a worse copy.
"""

from __future__ import annotations

import sys
import uuid

from harness import RunConfig, HarnessHalt, run_lifecycle, teardown


def run_smoke(label: str = None) -> bool:
    label = label or f"smoke-{uuid.uuid4().hex[:8]}"
    config = RunConfig(label=label, expected_halt_commands=frozenset({"ship"}))
    # Pessimistic until the run proves otherwise, with teardown() in `finally`.
    # It used to run after a try that caught only HarnessHalt, so any other
    # exception skipped it entirely (BUG-54, Phase 85). Same shape as
    # harness.py's main() after BUG-82: a failed run's dir is kept for
    # post-mortem, whatever the failure was.
    ok = False
    try:
        results = run_lifecycle(config)
        ok = True
    except HarnessHalt as e:
        print(f"FAIL: unexpected halt — {e}", file=sys.stderr)
        results = []
    finally:
        teardown(config, keep=not ok)

    for phase in results:
        print(f"phase: {phase.command} -> marker={phase.status_marker} "
              f"turns={phase.num_turns} cost=${phase.cost_usd}", file=sys.stderr)
    return ok


def main() -> int:
    ok = run_smoke()
    print("SMOKE PASS" if ok else "SMOKE FAIL", file=sys.stderr)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
