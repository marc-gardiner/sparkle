"""Repro tests for benchmark/harness.py. See .untracked/bug-hunt-2026-08-28.md.

Gated behind SPARKLE_BUGHUNT=1, like tests/python/test_bughunt_compare.py:

    SPARKLE_BUGHUNT=1 bash tests/run.sh python

`run_lifecycle` takes an injected `execute`, so none of this spawns a real
`claude` process or spends any subscription usage.
"""

import json
import os
import types

import pytest

import harness as h

pytestmark = pytest.mark.skipif(
    os.environ.get("SPARKLE_BUGHUNT") != "1",
    reason="bug-hunt repro; set SPARKLE_BUGHUNT=1 to run",
)


@pytest.fixture(autouse=True)
def _no_api_key(monkeypatch):
    """harness refuses to run with a metered key present; tests must not
    depend on the developer's ambient environment either way."""
    for var in h.API_KEY_ENV_VARS:
        monkeypatch.delenv(var, raising=False)


def _config(tmp_path, **overrides):
    kwargs = dict(
        label="probe",
        slug="demo",
        fixture_dir=h.REPO_ROOT / "benchmark" / "fixtures" / "hello-world",
        scratch_root=tmp_path,
        plugin_dir=h.REPO_ROOT,
        commands=[("task", "{slug}")],
    )
    kwargs.update(overrides)
    return h.RunConfig(**kwargs)


def _stub(*bodies):
    """An `execute` that returns each body in turn, recording every call."""
    calls = []

    def execute(argv, cwd=None, env=None, capture_output=None, text=None):
        body = bodies[min(len(calls), len(bodies) - 1)]
        calls.append(argv)
        return types.SimpleNamespace(stdout=json.dumps(body), stderr="", returncode=0)

    execute.calls = calls
    return execute


# ---------------------------------------------------------------------------
# BUG-24  harness.py:349-355
#
# _find_status_marker upper-cases the result text and returns the first entry of
# STATUS_MARKERS found as a bare SUBSTRING. Two consequences:
#
#   * "HALT" is four letters that occur inside ordinary English. A clean success
#     summary saying the run "did not halt" is classified as a HALT, and
#     run_lifecycle then raises HarnessHalt and aborts a run that succeeded.
#   * A message that names a token in order to DENY it ("BUILD_COMPLETE was
#     never reached") is classified as that token — a false success.
#
# The comment at :62-77 argues substring matching covers HALT/HALTED/halting
# without predicting the model's tense. It also covers every other word that
# contains those letters, which is the part not considered.
# ---------------------------------------------------------------------------


def test_ordinary_prose_containing_halt_is_not_a_halt_marker():
    text = (
        "Phase 3 finished cleanly; nothing required an escalation "
        "and the run did not halt."
    )
    assert h._find_status_marker(text) is None, (
        "a successful summary was classified as a status marker because the "
        "words 'halt'/'escalation' appear in ordinary prose"
    )


def test_a_denied_marker_is_not_read_as_that_marker():
    text = "BUILD_COMPLETE was never reached; the phase failed."
    assert h._find_status_marker(text) != "BUILD_COMPLETE", (
        "text explicitly denying BUILD_COMPLETE was classified as BUILD_COMPLETE"
    )


def test_a_real_marker_is_still_found():
    """Control: the tokens this exists to find are still found."""
    assert h._find_status_marker("...\nBUILD_COMPLETE\n") == "BUILD_COMPLETE"
    assert h._find_status_marker("DECISION_NEEDED: pick one") == "DECISION_NEEDED"


# ---------------------------------------------------------------------------
# BUG-25  harness.py:436-437
#
#     argv2 = build_claude_argv(config, f"resolutions: {resolution}", ...)
#     execute(argv2, cwd=sut_dir, env=child_env, capture_output=True, text=True)
#
# The return value is dropped on the floor. It is never parsed, never checked
# for `is_error`, never appended to `results`, and never written to the harness
# log. So:
#
#   * a resolution turn that FAILS is reported as a successful phase, and
#   * its cost and turns vanish from the measurement entirely.
#
# The second is the serious one: this module exists to measure cost, and
# metrics.py builds its per-phase windows from this log. Every DECISION_NEEDED
# phase is therefore under-reported by a whole turn.
# ---------------------------------------------------------------------------


def test_a_failing_resolution_turn_fails_the_run(tmp_path):
    execute = _stub(
        {"result": "DECISION_NEEDED: choose an option", "is_error": False,
         "total_cost_usd": 1.00, "num_turns": 10},
        {"result": "the resolution turn failed hard", "is_error": True,
         "total_cost_usd": 4.00, "num_turns": 40},
    )
    config = _config(tmp_path, resolutions={"task": "pick option A"})

    with pytest.raises(h.HarnessHalt):
        h.run_lifecycle(config, execute=execute)


def test_the_resolution_turn_is_recorded_in_the_harness_log(tmp_path):
    execute = _stub(
        {"result": "DECISION_NEEDED: choose an option", "is_error": False,
         "total_cost_usd": 1.00, "num_turns": 10},
        {"result": "resolved, all good", "is_error": False,
         "total_cost_usd": 4.00, "num_turns": 40},
    )
    config = _config(tmp_path, resolutions={"task": "pick option A"})
    h.run_lifecycle(config, execute=execute)

    log = config.run_dir() / f"{config.label}.harness.log"
    records = [json.loads(l) for l in log.read_text(encoding="utf-8").splitlines() if l.strip()]
    logged_cost = sum(
        r.get("cost_usd") or 0 for r in records if r.get("event") == "phase_end"
    )

    assert len(execute.calls) == 2, "fixture no longer exercises the re-dispatch"
    assert logged_cost == pytest.approx(5.00), (
        f"the harness spent 5.00 across 2 `claude` invocations but logged "
        f"{logged_cost} — the DECISION_NEEDED resolution turn is discarded, so "
        f"metrics.py under-reports every phase that hits one"
    )


# ---------------------------------------------------------------------------
# BUG-26  harness.py:60, 423-427
#
# RATE_LIMIT_MARKERS are matched as bare substrings of the result text, so a
# task whose own SUBJECT is rate limiting produces a result mentioning "rate
# limit" and the harness aborts with "hit a subscription usage/rate limit — not
# a Sparkle bug". The one thing this message asserts is the one thing that is
# not true, and it sends the reader off to wait for a window that never closes.
#
# The feature brief is caller-supplied (RunConfig.feature_brief), so this is
# reachable by writing an ordinary benchmark fixture.
# ---------------------------------------------------------------------------


def test_a_task_about_rate_limiting_is_not_mistaken_for_a_rate_limit(tmp_path):
    execute = _stub(
        {"result": "Implemented the rate limit middleware; all tests pass. BUILD_COMPLETE",
         "is_error": False, "total_cost_usd": 1.00, "num_turns": 10},
    )
    config = _config(tmp_path, feature_brief="add a rate limit to the API")

    # Must complete. A HarnessHalt here tells the operator to wait out a
    # subscription window that was never hit.
    results = h.run_lifecycle(config, execute=execute)
    assert len(results) == 1
