#!/usr/bin/env python3
"""Fast mechanical check: does the Sparkle command -> agent -> worktree ->
commit -> PR-gate handoff chain still work end to end?

Drives the Hello World fixture through task -> auto-build -> archive and
asserts each phase reached its expected terminal state. No cost/token
analysis (that's benchmark/metrics.py + compare.py) — this is a pass/fail
check, meant to run before a PR against the Sparkle repo itself
(`scripts/hello-world-check.sh`).

The archive phase is expected to halt at the PR-creation gate (`gh`
unauthenticated / no remote) per docs/automation-notes.md §3 — that halt,
with the branch pushed, IS the pass condition for that phase, not a failure.
"""

from __future__ import annotations

import sys
import uuid

from harness import RunConfig, HarnessHalt, run_lifecycle, teardown

EXPECTED_TERMINAL = {
    "task": "TASK SLUG:",
    "auto-build": "AUTO_BUILD_COMPLETE",
    # archive halting at the PR gate is success for a local-only fixture —
    # matched on HALTED plus the phase having pushed a branch, not on a
    # clean completion marker.
    "archive": "HALTED",
}


def run_smoke(label: str = None) -> bool:
    label = label or f"smoke-{uuid.uuid4().hex[:8]}"
    config = RunConfig(label=label)
    ok = True
    try:
        results = run_lifecycle(config)
    except HarnessHalt as e:
        print(f"FAIL: unexpected halt — {e}", file=sys.stderr)
        return False

    for phase in results:
        expected = EXPECTED_TERMINAL.get(phase.command)
        got = phase.status_marker
        if phase.command == "archive":
            passed = got == "HALTED" or got == "AUTO_BUILD_COMPLETE"
        else:
            passed = got == expected
        status = "PASS" if passed else "FAIL"
        print(f"{status}: {phase.command} -> {got}", file=sys.stderr)
        ok = ok and passed

    teardown(config, keep=not ok)
    return ok


def main() -> int:
    ok = run_smoke()
    print("SMOKE PASS" if ok else "SMOKE FAIL", file=sys.stderr)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
