"""Regression test for benchmark/smoke.py. Found by the 2026-09-26 hunt,
round 2 (ROADMAP.md Phase 85); fixed in 9.1.7, so it runs in the ordinary suite.

`run_lifecycle` is mocked, same convention as tests/python/test_benchmark_harness_halts.py
(a fixture there notes it takes an injected `execute` so nothing spawns a real
`claude` process or spends subscription usage) — here the whole function is
replaced since the defect is in smoke.py's own try/except shape around it,
not in run_lifecycle's internals.
"""

from unittest import mock

import pytest

import smoke


# ---------------------------------------------------------------------------
# BUG-54  benchmark/smoke.py:36-48 (run_smoke)
#
#   try:
#       results = run_lifecycle(config)
#   except HarnessHalt as e:
#       ...
#   teardown(config, keep=not ok)
#
# `teardown()` ran after the try/except, reached only if run_lifecycle()
# either succeeded or raised specifically HarnessHalt. Any OTHER exception
# (a subprocess failure, a timeout, a git/gh error) propagated straight out
# of run_smoke(), so teardown() never ran. Fixed by moving it into `finally`,
# the shape harness.py's main() took for BUG-82: the exception still
# propagates, teardown() runs first, and a failed run is kept for post-mortem.
# ---------------------------------------------------------------------------


def test_a_non_harnesshalt_exception_still_calls_teardown():
    teardown_calls = []

    def fake_teardown(config, keep):
        teardown_calls.append((config, keep))

    def fake_run_lifecycle_raises(config):
        raise RuntimeError("a subprocess exploded mid-run")

    with mock.patch.object(smoke, "run_lifecycle", fake_run_lifecycle_raises), mock.patch.object(
        smoke, "teardown", fake_teardown
    ):
        with pytest.raises(RuntimeError):
            smoke.run_smoke("test-label")  # still propagates; it is not swallowed

    assert len(teardown_calls) == 1, (
        f"teardown() was called {len(teardown_calls)} time(s), not 1 — a non-HarnessHalt "
        "exception leaks the run's worktree/branch instead of cleaning it up"
    )
    assert teardown_calls[0][1] is True, "a failed run must be kept for post-mortem (keep=True)"


def test_control_a_harnesshalt_exception_calls_teardown():
    """Control: the one exception type the code DOES anticipate still
    reaches teardown() correctly."""
    from harness import HarnessHalt

    teardown_calls = []

    def fake_teardown(config, keep):
        teardown_calls.append((config, keep))

    def fake_run_lifecycle_raises(config):
        raise HarnessHalt("expected halt at the close gate")

    with mock.patch.object(smoke, "run_lifecycle", fake_run_lifecycle_raises), mock.patch.object(
        smoke, "teardown", fake_teardown
    ):
        smoke.run_smoke("test-label-2")

    assert len(teardown_calls) == 1


def test_control_a_successful_run_is_torn_down():
    """Control: moving teardown() into `finally` must not keep a run that
    passed — only a failed one is kept."""
    teardown_calls = []

    def fake_teardown(config, keep):
        teardown_calls.append((config, keep))

    # A passing run is now two things: run_lifecycle() returns, and the work
    # it drove is in the fixture (check_end_state, test_benchmark_smoke.py).
    with mock.patch.object(smoke, "run_lifecycle", lambda config: []), mock.patch.object(
        smoke, "check_end_state", lambda sut, slug: []
    ), mock.patch.object(smoke, "teardown", fake_teardown):
        assert smoke.run_smoke("test-label-3") is True

    assert [keep for _, keep in teardown_calls] == [False]
