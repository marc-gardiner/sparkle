"""benchmark/smoke.py passes only when the work it drove actually exists.

Found 2026-09-27 on the third Hello World run for 9.2.1: `/sparkle:reflect` was
refused at its own entry check and wrote nothing, `/sparkle:ship` then refused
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


TASK_FILE = "# task\n"


def make_sut(tmp_path, *, branch=True, task_file=True, implementation=True,
             reflection=True, closeout="task"):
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
    _git(repo, "checkout", "-q", "-b", f"task/{SLUG}")
    if task_file:
        _write(repo, f".sparkle/tasks/{SLUG}.md", TASK_FILE)
        _git(repo, "add", "-A")
        _git(repo, "commit", "-qm", "task file")
    if implementation:
        _write(repo, "hello.py", "def greet(shout=False):\n    return 'HI' if shout else 'hi'\n")
        _git(repo, "add", "-A")
        _git(repo, "commit", "-qm", "implement")
    if reflection:
        _write(repo, f".sparkle/reflection/{SLUG}-reflection.md", "# reflection\n")
        _git(repo, "add", "-A")
        _git(repo, "commit", "-qm", "reflect")
    if closeout:
        # Ship writes the close-out on the task branch when the bookkeeping is
        # collapsed, else on chore/sparkle-admin (commands/ship.md § Route
        # Bookkeeping by Taxonomy Bucket). "admin" puts it on the second.
        if closeout == "admin":
            _git(repo, "checkout", "-q", "-b", "chore/sparkle-admin", "main")
        _write(repo, f".sparkle/completed/{SLUG}-closeout.md", "# close-out\n")
        _git(repo, "add", "-A")
        _git(repo, "commit", "-qm", "close out")
        _git(repo, "checkout", "-q", f"task/{SLUG}")
    return repo


def test_a_complete_run_has_no_failures(tmp_path):
    assert smoke.check_end_state(make_sut(tmp_path), SLUG) == []


def test_no_task_branch_fails_E1(tmp_path):
    failures = smoke.check_end_state(make_sut(tmp_path, branch=False), SLUG)
    assert [f[:2] for f in failures] == ["E1"]


def test_no_task_file_fails_E2(tmp_path):
    failures = smoke.check_end_state(make_sut(tmp_path, task_file=False), SLUG)
    assert "E2" in [f[:2] for f in failures]


def test_no_implementation_commit_fails_E3(tmp_path):
    """Only .sparkle/ bookkeeping on the branch: task ran but changed no code."""
    failures = smoke.check_end_state(make_sut(tmp_path, implementation=False), SLUG)
    assert [f[:2] for f in failures] == ["E3"]


def test_no_reflection_fails_E4(tmp_path):
    """The third Hello World run: reflect refused and wrote nothing."""
    failures = smoke.check_end_state(make_sut(tmp_path, reflection=False), SLUG)
    assert [f[:2] for f in failures] == ["E4"]


def test_no_closeout_fails_E5(tmp_path):
    """ship stopped before it wrote the close-out."""
    failures = smoke.check_end_state(make_sut(tmp_path, closeout=None), SLUG)
    assert [f[:2] for f in failures] == ["E5"]


def test_a_closeout_on_the_admin_branch_counts(tmp_path):
    """Ship routes the close-out to chore/sparkle-admin when bookkeeping is not
    collapsed onto the task branch; it was still written."""
    assert smoke.check_end_state(make_sut(tmp_path, closeout="admin"), SLUG) == []


def test_a_closeout_merely_named_in_prose_does_not_count(tmp_path):
    """Only the close-out file itself counts, not its path in another file."""
    repo = make_sut(tmp_path, closeout=None)
    _write(repo, ".sparkle/notes.md", f"ship will write .sparkle/completed/{SLUG}-closeout.md\n")
    _git(repo, "add", "-A")
    _git(repo, "commit", "-qm", "note")
    failures = smoke.check_end_state(repo, SLUG)
    assert [f[:2] for f in failures] == ["E5"]


# --- run_smoke: the hollow pass ---------------------------------------------------

def test_run_smoke_fails_when_every_step_returns_but_the_work_is_missing(monkeypatch, capsys):
    """Every step ends without raising — exactly what happened — yet a fact is
    missing. That is a FAIL, and the run's folder is kept for post-mortem."""
    kept = []
    monkeypatch.setattr(smoke, "run_lifecycle", lambda config: [])
    monkeypatch.setattr(smoke, "check_end_state",
                        lambda sut, slug: ["E4 no reflection on task/x"])
    monkeypatch.setattr(smoke, "teardown", lambda config, keep: kept.append(keep))
    assert smoke.run_smoke(label="t") is False
    assert kept == [True]
    assert "E4 no reflection" in capsys.readouterr().err


def test_run_smoke_passes_when_the_work_is_all_there(monkeypatch):
    kept = []
    monkeypatch.setattr(smoke, "run_lifecycle", lambda config: [])
    monkeypatch.setattr(smoke, "check_end_state", lambda sut, slug: [])
    monkeypatch.setattr(smoke, "teardown", lambda config, keep: kept.append(keep))
    assert smoke.run_smoke(label="t") is True
    assert kept == [False]


def test_a_missing_fixture_repository_is_a_failure_not_a_crash(tmp_path):
    failures = smoke.check_end_state(tmp_path / "no-such-sut", SLUG)
    assert [f[:2] for f in failures] == ["E0"]
