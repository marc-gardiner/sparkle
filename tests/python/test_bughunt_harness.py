"""Regression tests for benchmark/harness.py. See .untracked/bug-hunt-2026-08-28.md.

Each case asserts the correct behaviour of a defect found by the 2026-08-28
bug hunt. BUG-24, BUG-25 and BUG-26 are all fixed (ROADMAP.md Phase 54, PR4),
so the module-level `SPARKLE_BUGHUNT` skip marker that used to gate the whole
file is gone and these run in the ordinary suite.

`run_lifecycle` takes an injected `execute`, so none of this spawns a real
`claude` process or spends any subscription usage.
"""

import json
import types

import pytest

import harness as h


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

    def execute(argv, cwd=None, env=None, capture_output=None, text=None, **kwargs):
        body = bodies[min(len(calls), len(bodies) - 1)]
        calls.append(argv)
        return types.SimpleNamespace(stdout=json.dumps(body), stderr="", returncode=0)

    execute.calls = calls
    return execute


# ---------------------------------------------------------------------------
# BUG-24  benchmark/harness.py — FIXED, kept as a regression test
#
# _find_status_marker used to upper-case the result text and return the first
# entry of STATUS_MARKERS found as a bare SUBSTRING. Two consequences:
#
#   * "HALT" is four letters that occur inside ordinary English. A clean success
#     summary saying the run "did not halt" was classified as a HALT, and
#     run_lifecycle then raised HarnessHalt and aborted a run that succeeded.
#   * A message that named a token in order to DENY it ("BUILD_COMPLETE was
#     never reached") was classified as that token — a false success.
#
# The old comment argued substring matching covers HALT/HALTED/halting without
# predicting the model's tense. It also covered every other word containing
# those letters, which was the part not considered. The matcher is now
# case-sensitive and line-anchored, and skips a marker used as the subject of a
# negated verb.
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


def test_a_labelled_marker_is_not_mistaken_for_a_denial():
    """Control for the denial rule: after a colon the marker is a LABEL and
    what follows is its message, so a negation there belongs to the message
    and is not a denial of the marker."""
    assert h._find_status_marker("ESCALATION: could not proceed") == "ESCALATION"
    assert h._find_status_marker("HALTED: gh not authenticated") == "HALT"


# ---------------------------------------------------------------------------
# BUG-24, second finding — marker precedence. FIXED, kept as a regression test.
#
# Found by reading the function rather than by a failing test, so this case was
# written before the fix. The loop was `for marker in STATUS_MARKERS: if marker
# in upper: return marker`, and STATUS_MARKERS is ordered BUILD_COMPLETE,
# DECISION_NEEDED, HALT, ESCALATION. When a result legitimately carried two
# markers, the winner was decided by the order of a hand-written constant
# rather than by the text — and BUILD_COMPLETE leads that list, so the accident
# always fell in the false-success direction. Line-anchoring alone does not
# settle it: both markers below open their own line, so both anchor.
#
# The last marker in the text is the verdict the phase actually ended on.
# ---------------------------------------------------------------------------


def test_the_last_marker_in_the_text_wins_not_the_first_in_the_constant():
    text = (
        "BUILD_COMPLETE\n"
        "...then the integration verify failed.\n"
        "ESCALATION: the phase could not proceed."
    )
    assert h._find_status_marker(text) == "ESCALATION", (
        "a phase that escalated after printing BUILD_COMPLETE was reported as "
        "complete, because STATUS_MARKERS' hand-written order decided the "
        "winner rather than what the phase actually ended on"
    )


def test_marker_precedence_is_positional_in_both_directions():
    """Control: the rule is 'last in the text', not 'ESCALATION always wins'."""
    text = "ESCALATION: the first attempt could not proceed.\nBUILD_COMPLETE"
    assert h._find_status_marker(text) == "BUILD_COMPLETE"


# ---------------------------------------------------------------------------
# BUG-25  benchmark/harness.py — FIXED, kept as a regression test
#
#     argv2 = build_claude_argv(config, f"resolutions: {resolution}", ...)
#     execute(argv2, cwd=sut_dir, env=child_env, capture_output=True, text=True)
#
# The return value was dropped on the floor. It was never parsed, never checked
# for `is_error`, never appended to `results`, and never written to the harness
# log — so a resolution turn that FAILED was reported as a successful phase,
# and the turn appeared in no phase window in the metrics report.
#
# The report's `cost_usd` was NOT affected, contrary to the hunt's note: the
# re-dispatch resumes the same session_id, so its usage lands in the same
# transcript, and metrics.py sums cost from transcript buckets rather than from
# this log.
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
        f"its turn is missing from the harness log"
    )


def test_the_resolution_turn_gets_a_phase_window_of_its_own(tmp_path):
    """The resolution turn is logged under `<command>:resolution`, not as a
    second phase_end for the command itself.

    metrics.py's phase_windows() keys its `starts` dict by phase name alone, so
    a second phase_end for "task" would emit a second window reusing the FIRST
    turn's start timestamp — two overlapping entries with the same name in the
    report's `phases` array.
    """
    execute = _stub(
        {"result": "DECISION_NEEDED: choose an option", "is_error": False},
        {"result": "resolved, all good", "is_error": False},
    )
    config = _config(tmp_path, resolutions={"task": "pick option A"})
    h.run_lifecycle(config, execute=execute)

    log = config.run_dir() / f"{config.label}.harness.log"
    records = [json.loads(l) for l in log.read_text(encoding="utf-8").splitlines() if l.strip()]

    assert [(r["event"], r["phase"]) for r in records] == [
        ("phase_start", "task"),
        ("phase_end", "task"),
        ("phase_start", "task:resolution"),
        ("phase_end", "task:resolution"),
    ]


# ---------------------------------------------------------------------------
# BUG-26  benchmark/harness.py — FIXED, kept as a regression test
#
# Rate-limit markers were matched as bare substrings of the result text, so a
# task whose own SUBJECT was rate limiting produced a result mentioning "rate
# limit" and the harness aborted with "hit a subscription usage/rate limit —
# not a Sparkle bug". The one thing that message asserts was the one thing that
# was not true, and it sent the reader off to wait for a window that never
# closes.
#
# The feature brief is caller-supplied (RunConfig.feature_brief), so this was
# reachable by writing an ordinary benchmark fixture. The check now only looks
# at a turn that actually failed, and anchors the phrasing to a limit being
# reported.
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


def test_a_real_usage_limit_still_halts_the_run(tmp_path):
    """Control: the condition this check exists to catch is still caught."""
    execute = _stub(
        {"result": "Claude usage limit reached. Your limit will reset at 3:45pm.",
         "is_error": True},
    )
    config = _config(tmp_path)

    with pytest.raises(h.HarnessHalt, match="usage/rate limit"):
        h.run_lifecycle(config, execute=execute)
