#!/usr/bin/env python3
"""Fast mechanical check: does the Sparkle command -> agent -> worktree ->
commit -> PR-gate handoff chain still work end to end?

Drives the Hello World fixture through `harness.RunConfig`'s default
sequence — task -> reflect -> ship. No cost/token analysis (that's
benchmark/metrics.py + compare.py) — this is a pass/fail check, meant to
run before a PR against the Sparkle repo itself
(`scripts/hello-world-check.sh`).

Success takes two things. First, `run_lifecycle()` completes without
raising `HarnessHalt` — `ship` is in `expected_halt_commands` below, since
it's expected to halt at the PR-creation gate (`gh` unauthenticated / no
remote, see docs/automation-notes.md §3) on a local-only fixture. Second,
`check_end_state()` finds in the fixture's git history what each step must
leave behind. The second half exists because the first was never enough: on
2026-09-27 `/sparkle:reflect` refused at its own entry check and wrote
nothing, `/sparkle:ship` refused for lack of a reflection, and this printed
SMOKE PASS — a command that stops politely and says why is not an error.

Earlier versions of this script re-matched literal marker text per phase
("TASK SLUG:", "HALTED") independently of run_lifecycle()'s own halt
logic — that duplicated, weaker check produced false FAILs on live runs
that had actually succeeded, because a model's free-form final summary
doesn't reliably echo an exact string. run_lifecycle() already has the
real halt/error detection; trust it instead of re-deriving a worse copy.
"""

from __future__ import annotations

import re
import shutil
import subprocess
import sys
import tempfile
import uuid
from pathlib import Path

from harness import RunConfig, HarnessHalt, run_lifecycle, teardown

PROVENANCE_VALIDATOR = Path(__file__).resolve().parent.parent / "scripts" / "provenance-validator.sh"


def _git(sut_dir: Path, *args: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        ["git", *args], cwd=sut_dir, capture_output=True,
        text=True, encoding="utf-8", errors="replace",
    )


def check_end_state(sut_dir: Path, slug: str) -> list:
    """What the task -> reflect -> ship run must have left in the fixture,
    read from git rather than from anything a command said about itself.
    Returns one line per missing fact, each led by its check id; [] is a pass.

      E0  the fixture repository exists at all
      E1  the task branch exists
      E2  the task file is on it
      E3  a commit on it, not on main, changes something outside .sparkle/
          (task implemented the change, not just its bookkeeping)
      E4  the reflection is on it                      (reflect did its job)
      E5  the task's ledger has an entry for land.pr   (ship reached its PR step)
      E6  scripts/provenance-validator.sh accepts that ledger — the route to
          land.pr was legal, not just the destination reached
    """
    if not Path(sut_dir).is_dir():
        return [f"E0 no fixture repository at {sut_dir}"]
    branch = f"task/{slug}"
    if _git(sut_dir, "rev-parse", "--verify", "--quiet", f"refs/heads/{branch}").returncode != 0:
        return [f"E1 no branch {branch} — /sparkle:task did not create it"]

    failures = []
    task_path = f".sparkle/tasks/{slug}.md"
    task = _git(sut_dir, "show", f"{branch}:{task_path}")
    if task.returncode != 0:
        failures.append(f"E2 no {task_path} on {branch}")

    changed = _git(sut_dir, "log", "--name-only", "--format=", f"main..{branch}")
    code = [p for p in changed.stdout.splitlines() if p and not p.startswith(".sparkle/")]
    if not code:
        failures.append(f"E3 no commit on {branch} changes anything outside .sparkle/ "
                        "— the task's change was never committed")

    reflection = f".sparkle/reflection/{slug}-reflection.md"
    if _git(sut_dir, "cat-file", "-e", f"{branch}:{reflection}").returncode != 0:
        failures.append(f"E4 no {reflection} on {branch} — /sparkle:reflect wrote nothing")

    # A ledger entry, not the id anywhere in the file: prose can name a node
    # the work never reached.
    if task.returncode == 0 and not re.search(r"^\s*- node: land\.pr\s*$", task.stdout, re.M):
        failures.append(f"E5 the ledger in {task_path} never reached land.pr "
                        "— /sparkle:ship stopped before its PR step")
    if task.returncode == 0:
        failures += _check_ledger(task.stdout, task_path)
    return failures


def _check_ledger(task_text: str, task_path: str) -> list:
    """E6: Sparkle's own ledger validator over the task file."""
    # By full path: on Windows a bare "bash" can resolve to WSL's
    # System32\bash.exe, not the Git Bash the rest of the suite uses.
    bash = shutil.which("bash")
    if bash is None:
        return ["E6 cannot validate the ledger — no bash on PATH"]
    with tempfile.TemporaryDirectory() as tmp:
        ledger = Path(tmp) / "task.md"
        ledger.write_text(task_text, encoding="utf-8", newline="\n")
        proc = subprocess.run(
            [bash, PROVENANCE_VALIDATOR.as_posix(), ledger.as_posix()],
            capture_output=True, text=True, encoding="utf-8", errors="replace",
        )
    if proc.returncode == 0:
        return []
    detail = " | ".join(line.strip() for line in proc.stdout.splitlines() if line.strip())
    return [f"E6 the ledger in {task_path} does not validate "
            f"(provenance-validator.sh exit {proc.returncode}): {detail}"]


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
        failures = check_end_state(config.run_dir() / "sut", config.slug)
        for failure in failures:
            print(f"FAIL: {failure}", file=sys.stderr)
        ok = not failures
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
