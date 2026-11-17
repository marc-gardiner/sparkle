"""benchmark/smoke.py passes only when the work it drove actually exists.

Found 2026-09-27 on the third Hello World run for 9.2.1: `/sparkle:reflect` was
refused at its own entry check and wrote nothing, `/sparkle:close` then refused
for lack of a reflection, and the smoke check printed SMOKE PASS. A command that
stops politely and explains why is not an error, so `run_lifecycle()` finishing
without raising was never evidence that the lifecycle worked.

`check_end_state()` reads the fixture's git history instead — the facts each
step must leave behind — and these tests build those histories in real git
repositories, one missing fact at a time.
"""

import subprocess
from pathlib import Path

import pytest

import smoke

SLUG = "hello-world-greeting-arg"


def _git(repo, *args):
    subprocess.run(["git", *args], cwd=repo, check=True, capture_output=True)


def _write(repo, rel, text):
    path = Path(repo) / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


SPECIFICATION = (
    "# task\n\n## Specification\n\n### Invocation Method\npython hello.py --shout\n\n"
    "### Acceptance Criteria\n- AC-HAPPY-1: --shout prints the greeting in upper case\n"
)
def _gates(*verdicts):
    """A Trust Ledger with one block per verdict, in phase order."""
    blocks = "".join(
        f"- phase: {n}\n  phase_gate: {{verdict: {v}, by: human, at: 2026-11-12T00:00:00Z}}\n"
        for n, v in enumerate(verdicts, start=1))
    return f"\n## Trust Ledger\n\n```yaml\n{blocks}```\n"


# The fixture's task has two phases (benchmark/smoke.py PHASES), so a finished run has two
# approved gates.
APPROVED_GATE = _gates("approved", "approved")
PENDING_GATE = _gates("approved", "pending")


def make_sut(tmp_path, *, branch=True, task_file=True, specification=True,
             approved=True, implementation=True, capture=True, closeout="task"):
    """A fixture repository in the state a run leaves it, minus whatever is
    switched off."""
    repo = tmp_path / "sut"
    repo.mkdir()
    _git(repo, "init", "-q", "-b", "main")
    _git(repo, "config", "user.email", "t@example.invalid")
    _git(repo, "config", "user.name", "T")
    _git(repo, "config", "commit.gpgsign", "false")
    _write(repo, "hello.py", "def greet():\n    return 'hi'\n")
    _git(repo, "add", "-A")
    _git(repo, "commit", "-qm", "baseline")
    if not branch:
        return repo
    # Every build works in a worktree on feat/<slug>; main stays checked out.
    wt = tmp_path / "wt"
    _git(repo, "worktree", "add", "-q", "-b", f"feat/{SLUG}", str(wt), "main")
    main_repo, repo = repo, wt
    if task_file:
        # The task file as spec leaves it, then build's phase gate fills in the verdict.
        _write(repo, f".sparkle/tasks/{SLUG}.md",
               (SPECIFICATION if specification else "# task\n")
               + (APPROVED_GATE if approved else PENDING_GATE))
        _git(repo, "add", "-A")
        _git(repo, "commit", "-qm", "task file")
    if implementation:
        _write(repo, "hello.py", "def greet(shout=False):\n    return 'HI' if shout else 'hi'\n")
        _git(repo, "add", "-A")
        _git(repo, "commit", "-qm", "implement")
    if capture:
        _write(repo, f".sparkle/reflection/{SLUG}-capture.md", "# capture\n")
        _git(repo, "add", "-A")
        _git(repo, "commit", "-qm", "capture")
    if closeout:
        # Close writes the close-out on the task branch when the bookkeeping is
        # collapsed, else on sparkle/admin (commands/close.md § Route
        # Bookkeeping by Taxonomy Bucket). "admin" puts it on the second.
        if closeout == "admin":
            _git(repo, "checkout", "-q", "-b", "sparkle/admin", "main")
        _write(repo, f".sparkle/completed/{SLUG}-closeout.md", "# close-out\n")
        _git(repo, "add", "-A")
        _git(repo, "commit", "-qm", "close out")
        _git(repo, "checkout", "-q", f"feat/{SLUG}")
    return main_repo


def test_a_complete_run_has_no_failures(tmp_path):
    assert smoke.check_end_state(make_sut(tmp_path), SLUG) == []


def test_no_task_branch_fails_branch_exists(tmp_path):
    failures = smoke.check_end_state(make_sut(tmp_path, branch=False), SLUG)
    assert [f.split(":")[0] for f in failures] == ["branch-exists"]


def test_no_task_file_fails_task_file(tmp_path):
    failures = smoke.check_end_state(make_sut(tmp_path, task_file=False), SLUG)
    assert "task-file" in [f.split(":")[0] for f in failures]


def test_a_task_file_with_no_specification_fails_specification(tmp_path):
    """spec stopped before it wrote its section (or was never run): the task file only
    says the task started. Only specification fails; the phase gate is still recorded."""
    failures = smoke.check_end_state(make_sut(tmp_path, specification=False), SLUG)
    assert [f.split(":")[0] for f in failures] == ["specification"]


def test_a_specification_with_no_acceptance_criteria_fails_specification(tmp_path):
    sut = make_sut(tmp_path, specification=False)
    wt = tmp_path / "wt"
    _write(wt, f".sparkle/tasks/{SLUG}.md",
           "# task\n\n## Specification\n\n### Invocation Method\nx\n" + APPROVED_GATE)
    _git(wt, "add", "-A")
    _git(wt, "commit", "-qm", "spec without criteria")
    assert [f.split(":")[0] for f in smoke.check_end_state(sut, SLUG)] == ["specification"]


def test_a_phase_gate_still_pending_fails_phase_gates_approved(tmp_path):
    """The second build run stopped at its phase gate and nobody approved it: verify would
    have run on a phase the human never approved."""
    failures = smoke.check_end_state(make_sut(tmp_path, approved=False), SLUG)
    assert [f.split(":")[0] for f in failures] == ["phase-gates-approved"]


def test_one_approved_phase_of_two_fails_phase_gates_approved(tmp_path):
    """Only the first build run happened: the task has two phases, so one approval is short."""
    sut = make_sut(tmp_path)
    wt = tmp_path / "wt"
    _write(wt, f".sparkle/tasks/{SLUG}.md", SPECIFICATION + _gates("approved"))
    _git(wt, "add", "-A")
    _git(wt, "commit", "-qm", "one phase")
    failures = smoke.check_end_state(sut, SLUG)
    assert [f.split(":")[0] for f in failures] == ["phase-gates-approved"]
    assert "1 approved" in failures[0]


def test_a_changes_requested_gate_is_not_approval(tmp_path):
    sut = make_sut(tmp_path, approved=False)
    wt = tmp_path / "wt"
    _write(wt, f".sparkle/tasks/{SLUG}.md",
           SPECIFICATION + _gates("approved", "changes-requested"))
    _git(wt, "add", "-A")
    _git(wt, "commit", "-qm", "changes requested")
    assert [f.split(":")[0] for f in smoke.check_end_state(sut, SLUG)] == ["phase-gates-approved"]


def test_no_implementation_commit_fails_code_committed(tmp_path):
    """Only .sparkle/ bookkeeping on the branch: task ran but changed no code."""
    failures = smoke.check_end_state(make_sut(tmp_path, implementation=False), SLUG)
    assert [f.split(":")[0] for f in failures] == ["code-committed"]


def test_no_capture_fails_capture(tmp_path):
    """The third Hello World run's shape: the step before close wrote nothing."""
    failures = smoke.check_end_state(make_sut(tmp_path, capture=False), SLUG)
    assert [f.split(":")[0] for f in failures] == ["capture"]


def test_no_closeout_fails_closeout(tmp_path):
    """close stopped before it wrote the close-out."""
    failures = smoke.check_end_state(make_sut(tmp_path, closeout=None), SLUG)
    assert [f.split(":")[0] for f in failures] == ["closeout"]


def test_a_closeout_on_the_admin_branch_counts(tmp_path):
    """Close routes the close-out to sparkle/admin when bookkeeping is not
    collapsed onto the task branch; it was still written."""
    assert smoke.check_end_state(make_sut(tmp_path, closeout="admin"), SLUG) == []


def test_a_closeout_merely_named_in_prose_does_not_count(tmp_path):
    """Only the close-out file itself counts, not its path in another file."""
    repo = make_sut(tmp_path, closeout=None)
    _write(repo, ".sparkle/notes.md", f"close will write .sparkle/completed/{SLUG}-closeout.md\n")
    _git(repo, "add", "-A")
    _git(repo, "commit", "-qm", "note")
    failures = smoke.check_end_state(repo, SLUG)
    assert [f.split(":")[0] for f in failures] == ["closeout"]


# --- run_smoke: the hollow pass ---------------------------------------------------

def test_run_smoke_fails_when_every_step_returns_but_the_work_is_missing(monkeypatch, capsys):
    """Every step ends without raising — exactly what happened — yet a fact is
    missing. That is a FAIL, and the run's folder is kept for post-mortem."""
    kept = []
    monkeypatch.setattr(smoke, "run_lifecycle", lambda config: [])
    monkeypatch.setattr(smoke, "check_end_state",
                        lambda sut, slug: ["capture: no capture on feat/x"])
    monkeypatch.setattr(smoke, "teardown", lambda config, keep: kept.append(keep))
    assert smoke.run_smoke(label="t") is False
    assert kept == [True]
    assert "capture: no capture" in capsys.readouterr().err


def test_run_smoke_passes_when_the_work_is_all_there(monkeypatch):
    kept = []
    monkeypatch.setattr(smoke, "run_lifecycle", lambda config: [])
    monkeypatch.setattr(smoke, "check_end_state", lambda sut, slug: [])
    monkeypatch.setattr(smoke, "teardown", lambda config, keep: kept.append(keep))
    assert smoke.run_smoke(label="t") is True
    assert kept == [False]


def test_a_missing_fixture_repository_is_a_failure_not_a_crash(tmp_path):
    failures = smoke.check_end_state(tmp_path / "no-such-sut", SLUG)
    assert [f.split(":")[0] for f in failures] == ["fixture-exists"]


def test_the_work_is_found_on_feature_slug_in_its_worktree(tmp_path):
    """The branch is feat/<slug>, checked out in a worktree beside main; the
    check finds that worktree and passes from there."""
    sut = make_sut(tmp_path)
    wt = smoke._worktree_for(sut, f"feat/{SLUG}")
    assert wt.resolve() == (tmp_path / "wt").resolve()
    assert smoke.check_end_state(sut, SLUG) == []


def test_a_task_branch_is_not_the_branch_any_more(tmp_path):
    """The old task/<slug> prefix is gone: work on it is branch-exists."""
    sut = make_sut(tmp_path, branch=False)
    _git(sut, "branch", f"task/{SLUG}")
    assert [f.split(":")[0] for f in smoke.check_end_state(sut, SLUG)] == ["branch-exists"]
