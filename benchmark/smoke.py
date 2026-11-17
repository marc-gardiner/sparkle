#!/usr/bin/env python3
"""Fast mechanical check: does the Sparkle command -> agent -> worktree ->
commit -> PR-gate handoff chain still work end to end?

Drives the Hello World fixture through `harness.RunConfig`'s default
sequence — spec -> build -> build -> verify -> close. No cost/token analysis (that's
benchmark/metrics.py + compare.py) — this is a pass/fail check, meant to
run before a PR against the Sparkle repo itself
(`scripts/hello-world-check.sh`).

Success takes two things. First, `run_lifecycle()` completes without
raising `HarnessHalt` — `close` is in `expected_halt_commands` below, since
it's expected to halt at the PR-creation gate: the fixture's `origin` is a
local bare repository inside the run folder, not GitHub, so there is no pull
request to open (docs/automation-notes.md § PR CLI must be authenticated, or Sparkle halts). Second,
`check_end_state()` finds in the fixture's git history what each step must
leave behind. The second half exists because the first was never enough: on
2026-09-27 `/sparkle:reflect` refused at its own entry check and wrote
nothing, `/sparkle:close` refused for lack of a reflection (it now wants the
capture `/sparkle:verify` writes, same failure shape), and this printed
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
import subprocess
import sys
import uuid
from pathlib import Path

from harness import RunConfig, HarnessHalt, keep_log, run_lifecycle, teardown

# The phases the fixture's task asks for (its feature file's description) and that
# harness.RunConfig's default sequence builds, one `/sparkle:build` run each.
PHASES = 2


def _git(sut_dir: Path, *args: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        ["git", *args], cwd=sut_dir, capture_output=True,
        text=True, encoding="utf-8", errors="replace",
    )


def _worktree_for(sut_dir: Path, branch: str) -> Path:
    """The worktree that has `branch` checked out (`git worktree list`), or
    sut_dir itself when none does. Every build works in a worktree on
    `feat/<slug>` (the fixture task's type is feat; scripts/worktree-setup.sh); git history is shared, so
    the main checkout can read it too, but the worktree is where the work was
    done and is what we look in."""
    listing = _git(sut_dir, "worktree", "list", "--porcelain").stdout
    path = None
    for line in listing.splitlines():
        if line.startswith("worktree "):
            path = line[len("worktree "):].strip()
        elif line.strip() == f"branch refs/heads/{branch}" and path:
            return Path(path)
    return Path(sut_dir)


def check_end_state(sut_dir: Path, slug: str) -> list:
    """What the spec -> build -> verify -> close run must have left in the fixture,
    read from git rather than from anything a command said about itself.
    Returns one line per missing fact, each led by its check name; [] is a pass.

      fixture-exists        the fixture repository exists at all
      branch-exists         the task's branch, feat/<slug>, exists                   (spec created it)
      task-file             the task file is on it
      specification         the task file has a `## Specification` and its `### Acceptance Criteria`
                                                                   (spec did its job)
      code-committed        a commit on it, not on main, changes something outside .sparkle/
          (build implemented the change, not just its bookkeeping)
      phase-gates-approved  the task file records an approved phase gate for each of the PHASES phases
                                                                   (each build run's phase was approved)
      capture               the capture is on it                         (verify did its job)
      closeout              a commit on some branch adds the task's close-out
          (close reached its close-out; it writes it on the task branch, or on
          sparkle/admin — commands/close.md § Route Bookkeeping)
    """
    if not Path(sut_dir).is_dir():
        return [f"fixture-exists: no fixture repository at {sut_dir}"]
    branch = f"feat/{slug}"
    if _git(sut_dir, "rev-parse", "--verify", "--quiet", f"refs/heads/{branch}").returncode != 0:
        return [f"branch-exists: no branch {branch} — /sparkle:build did not create it"]
    sut_dir = _worktree_for(sut_dir, branch)

    failures = []
    task_path = f".sparkle/tasks/{slug}.md"
    task = _git(sut_dir, "show", f"{branch}:{task_path}")
    if task.returncode != 0:
        failures.append(f"task-file: no {task_path} on {branch}")

    changed = _git(sut_dir, "log", "--name-only", "--format=", f"main..{branch}")
    code = [p for p in changed.stdout.splitlines() if p and not p.startswith(".sparkle/")]
    if not code:
        failures.append(f"code-committed: no commit on {branch} changes anything outside .sparkle/ "
                        "— the build's change was never committed")

    # What /sparkle:spec leaves in the task file (commands/spec.md § Finalize Specification in Task File: the
    # `## Specification` section and its `### Acceptance Criteria`), and what
    # /sparkle:build's phase gate adds, once per phase (commands/build.md § The phase gate: the Trust Ledger's
    # `phase_gate: {verdict: approved`). A task file that only says "started" has neither.
    if task.returncode == 0:
        if "## Specification" not in task.stdout or "### Acceptance Criteria" not in task.stdout:
            failures.append(f"specification: {task_path} on {branch} has no ## Specification with its "
                            "### Acceptance Criteria — /sparkle:spec wrote no specification")
        approved = len(re.findall(r"phase_gate:\s*\{\s*verdict:\s*approved", task.stdout))
        if approved < PHASES:
            failures.append(f"phase-gates-approved: {task_path} on {branch} records {approved} approved phase gate(s), "
                            f"not {PHASES} — /sparkle:build never reached, or never recorded, "
                            "a phase's approval")

    capture = f".sparkle/reflection/{slug}-capture.md"
    if _git(sut_dir, "cat-file", "-e", f"{branch}:{capture}").returncode != 0:
        failures.append(f"capture: no {capture} on {branch} — /sparkle:verify wrote no capture")

    # The file itself, on any branch: close halts at the PR step (the fixture's
    # origin is not GitHub), after the close-out is committed and before anything
    # is merged.
    closeout = f".sparkle/completed/{slug}-closeout.md"
    added = _git(sut_dir, "log", "--all", "--diff-filter=A", "--format=%H", "--", closeout)
    if not added.stdout.strip():
        failures.append(f"closeout: no commit adds {closeout} — /sparkle:close stopped before its close-out")
    return failures


def run_smoke(label: str = None) -> bool:
    label = label or f"smoke-{uuid.uuid4().hex[:8]}"
    config = RunConfig(label=label, expected_halt_commands=frozenset({"close"}))
    # Pessimistic until the run proves otherwise, with teardown() in `finally`.
    # It used to run after a try that caught only HarnessHalt, so any other
    # exception skipped it entirely (BUG-54, Phase 85). Same shape as
    # harness.py's main() after BUG-82: a failed run's dir is kept for
    # post-mortem, whatever the failure was.
    ok = False
    kept = None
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
        # A pass removes its run folder, and with it the only record metrics.py can
        # read the run's sessions from. The log is copied beside the folder first; if
        # that fails, the folder stays.
        keep_dir = not ok
        if ok:
            try:
                kept = keep_log(config)
            except OSError as e:
                print(f"warning: could not keep the harness log — {e}", file=sys.stderr)
                keep_dir = True
        teardown(config, keep=keep_dir)

    for phase in results:
        print(f"phase: {phase.command} -> marker={phase.status_marker} "
              f"turns={phase.num_turns} cost=${phase.cost_usd}", file=sys.stderr)
    if kept is not None:
        print(f"harness log kept: {kept}\n"
              f"  price it: python benchmark/metrics.py --run-dir {kept.parent} --label {label} "
              f"--cwd {config.run_dir() / 'sut'} --out runs/{label}.metrics.json",
              file=sys.stderr)
    return ok


def main() -> int:
    ok = run_smoke()
    print("SMOKE PASS" if ok else "SMOKE FAIL", file=sys.stderr)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
