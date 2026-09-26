"""Repro test for benchmark/smoke.py. Found by the 2026-09-26 hunt, round 2
(ROADMAP.md Phase 85). Not fixed yet.

`run_lifecycle` is mocked, same convention as tests/python/test_bughunt_harness.py
(a fixture there notes it takes an injected `execute` so nothing spawns a real
`claude` process or spends subscription usage) — here the whole function is
replaced since the defect is in smoke.py's own try/except shape around it,
not in run_lifecycle's internals.
"""

import os
from unittest import mock

import pytest

import smoke

# Applied only to the repro below, not its control.
_bug_gate = pytest.mark.skipif(
    os.environ.get("SPARKLE_BUGHUNT") != "1",
    reason="BUG-54 is not fixed yet — set SPARKLE_BUGHUNT=1 to run this repro",
)


# ---------------------------------------------------------------------------
# BUG-54  benchmark/smoke.py:36-48 (run_smoke)
#
#   try:
#       results = run_lifecycle(config)
#   except HarnessHalt as e:
#       ...
#   teardown(config, keep=not ok)
#
# `teardown()` runs after the try/except, reached only if run_lifecycle()
# either succeeds or raises specifically HarnessHalt. Any OTHER exception
# (a subprocess failure, a timeout, a git/gh error) propagates straight out
# of run_smoke() uncaught, so teardown() — whose whole job is cleaning up
# the run's throwaway worktree/branch — never runs. Every such failure leaks
# that run's worktree and branch instead of being cleaned up.
# ---------------------------------------------------------------------------


@_bug_gate
def test_a_non_harnesshalt_exception_still_calls_teardown():
    teardown_calls = []

    def fake_teardown(config, keep):
        teardown_calls.append((config, keep))

    def fake_run_lifecycle_raises(config):
        raise RuntimeError("a subprocess exploded mid-run")

    with mock.patch.object(smoke, "run_lifecycle", fake_run_lifecycle_raises), mock.patch.object(
        smoke, "teardown", fake_teardown
    ):
        try:
            smoke.run_smoke("test-label")
        except RuntimeError:
            pass  # the defect: this propagates instead of being handled

    assert len(teardown_calls) == 1, (
        f"teardown() was called {len(teardown_calls)} time(s), not 1 — a non-HarnessHalt "
        "exception leaks the run's worktree/branch instead of cleaning it up"
    )


def test_control_a_harnesshalt_exception_calls_teardown():
    """Control: the one exception type the code DOES anticipate still
    reaches teardown() correctly."""
    from harness import HarnessHalt

    teardown_calls = []

    def fake_teardown(config, keep):
        teardown_calls.append((config, keep))

    def fake_run_lifecycle_raises(config):
        raise HarnessHalt("expected halt at the ship gate")

    with mock.patch.object(smoke, "run_lifecycle", fake_run_lifecycle_raises), mock.patch.object(
        smoke, "teardown", fake_teardown
    ):
        smoke.run_smoke("test-label-2")

    assert len(teardown_calls) == 1
