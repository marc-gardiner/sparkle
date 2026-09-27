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


# A valid Level 1 ledger: the fast path, reflection, and ship stopped at its PR
# step (land.pr open) — what a local-only fixture with no remote ends on.
LEDGER_TO_PR = """# task

## Workflow Provenance

```yaml
provenance:
  - node: spec.intake
    entered: 2026-09-27T21:45:39Z
    completed: 2026-09-27T21:45:39Z
    input: {class: state, result: created}
    next: spec.complexity-fork
  - node: spec.complexity-fork
    entered: 2026-09-27T21:45:55Z
    completed: 2026-09-27T21:45:55Z
    input: {class: observed, result: level_1}
    next: build.fast-path
  - node: build.fast-path
    entered: 2026-09-27T21:45:55Z
    completed: 2026-09-27T21:46:33Z
    input: {class: state, result: committed}
    next: learn.reflect
  - node: learn.reflect
    entered: 2026-09-27T21:52:00Z
    completed: 2026-09-27T21:55:00Z
    input: {class: state, result: written}
    next: learn.rules-extract
  - node: learn.rules-extract
    entered: 2026-09-27T21:56:00Z
    completed: 2026-09-27T21:56:30Z
    input: {class: state, result: none}
    next: land.archive
  - node: land.archive
    entered: 2026-09-27T21:57:00Z
    completed: 2026-09-27T21:58:00Z
    input: {class: state, result: archived}
    next: land.pr
  - node: land.pr
    entered: 2026-09-27T21:58:30Z
```
"""

LEDGER_STOPS_AT_INTAKE = """# task

## Workflow Provenance

```yaml
provenance:
  - node: spec.intake
    entered: 2026-09-27T21:45:39Z
    completed: 2026-09-27T21:45:39Z
    input: {class: state, result: created}
    next: spec.complexity-fork
```
"""

# Reaches land.pr, but jumps from spec.intake straight to learn.reflect — the
# fork and the fast path were never recorded. Every fact E1-E5 reads is there.
LEDGER_ILLEGAL_ROUTE = """# task

## Workflow Provenance

```yaml
provenance:
  - node: spec.intake
    entered: 2026-09-27T21:45:39Z
    completed: 2026-09-27T21:45:39Z
    input: {class: state, result: created}
    next: learn.reflect
  - node: learn.reflect
    entered: 2026-09-27T21:52:00Z
    completed: 2026-09-27T21:55:00Z
    input: {class: state, result: written}
    next: learn.rules-extract
  - node: learn.rules-extract
    entered: 2026-09-27T21:56:00Z
    completed: 2026-09-27T21:56:30Z
    input: {class: state, result: none}
    next: land.archive
  - node: land.archive
    entered: 2026-09-27T21:57:00Z
    completed: 2026-09-27T21:58:00Z
    input: {class: state, result: archived}
    next: land.pr
  - node: land.pr
    entered: 2026-09-27T21:58:30Z
```
"""


def make_sut(tmp_path, *, branch=True, task_file=True, implementation=True,
             reflection=True, ledger=LEDGER_TO_PR):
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
        _write(repo, f".sparkle/tasks/{SLUG}.md", ledger)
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


def test_ledger_short_of_the_pr_step_fails_E5(tmp_path):
    """ship stopped before it reached its PR step."""
    failures = smoke.check_end_state(
        make_sut(tmp_path, ledger=LEDGER_STOPS_AT_INTAKE), SLUG)
    assert [f[:2] for f in failures] == ["E5"]


def test_a_node_merely_named_in_prose_does_not_count_as_reached(tmp_path):
    """Only a ledger entry (`- node: land.pr`) counts, not the id in a sentence."""
    ledger = LEDGER_STOPS_AT_INTAKE + "\nship will enter land.pr next.\n"
    failures = smoke.check_end_state(make_sut(tmp_path, ledger=ledger), SLUG)
    assert [f[:2] for f in failures] == ["E5"]


def test_a_ledger_that_reaches_the_pr_step_by_an_illegal_route_fails_E6(tmp_path):
    """E5 only asks whether land.pr was reached; E6 asks Sparkle's own ledger
    validator whether the route there was legal."""
    failures = smoke.check_end_state(
        make_sut(tmp_path, ledger=LEDGER_ILLEGAL_ROUTE), SLUG)
    assert [f[:2] for f in failures] == ["E6"]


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
