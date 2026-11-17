#!/usr/bin/env bash
# Tests for scripts/sparkle-findings.sh (ROADMAP.md Phase 55): the findings file /sparkle:close
# writes about Sparkle itself, from records on disk.
#
# The properties pinned hardest, because each is a way the file could say something nobody
# recorded:
#   1. Every finding carries the running plugin's version, read from .claude-plugin/plugin.json.
#   2. Model-written text (a Guard & Recovery Log entry's prose) is never copied; only the
#      phase number, check ids and ladder rung are read from it.
#   3. A count is judged only against what is expected of it: once per phase for the four build
#      workers, once per task for spec-writer and reflection. Another task's dispatches do not count.
#   4. A kept step is read from Scout's approved graph; a step dropped with a reason, or a dropped
#      `build`, owes no dispatch.
#   5. A source that is missing is listed under "Not checked", never read as "nothing found".

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT="$(cd "$(dirname "$ASSERT")/../.." && pwd)"
GUARD="${SPARKLE_FINDINGS:-$REPO_ROOT/scripts/sparkle-findings.sh}"
VERSION=$(sed -nE 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' "$REPO_ROOT/.claude-plugin/plugin.json" | head -1)

WORKERS="build-tdd-agent build-verifier-agent build-standards-agent build-adversarial-verifier-agent"

# meta_repo <dropped> -- a repo whose checked-out branch is the metadata branch (origin/HEAD,
# with sparkle-config.md naming it) and holds feature `feat`'s graph: task t1, model sonnet,
# the given `dropped:` value. Sets R.
meta_repo() {
  local b
  R=$(mk_repo)
  b=$(git -C "$R" symbolic-ref --short HEAD)
  mkdir -p "$R/.sparkle/roadmap"
  printf -- '---\nmetadata_branch: %s\n---\n' "$b" > "$R/.sparkle/sparkle-config.md"
  printf -- '---\nversion: next\ntasks:\n  - slug: t1\n    model: sonnet\n    dropped: %s\n---\n' "$1" \
    > "$R/.sparkle/roadmap/feat.md"
  git -C "$R" add -A && git -C "$R" commit -qm graph
  set_origin_head "$R" "$b"
}

# task_file <phases> [<guard-log-lines>] -- a task t1 of feature feat with <phases> approved Trust
# Ledger blocks (0: no ledger, a task that skipped build). Sets TASK.
task_file() {
  local i
  TASK="$TEST_TMP/t1.$RANDOM.md"
  { printf -- '---\nfeature: feat\n---\n# Task: t1\n'
    if [ "$1" -gt 0 ]; then
      printf '\n## Trust Ledger\n\n```yaml\n'
      for ((i = 1; i <= $1; i++)); do printf -- '- phase: %s\n  phase_gate: {verdict: approved}\n' "$i"; done
      printf '```\n'
    fi
    [ -z "${2:-}" ] || printf '\n## Guard & Recovery Log\n%s\n' "$2"
  } > "$TASK"
}

# dispatch <agent> [<times>] [<slug>] -- appends dispatch-log lines in the hook's format.
dispatch() {
  local i
  for ((i = 0; i < ${2:-1}; i++)); do
    printf '1700000000\t%s\t%s\tsess1\n' "$1" "${3:-t1}" >> "$R/.git/sparkle-dispatches.log"
  done
}

# workers [<n>] -- each build worker dispatched <n> times (default once).
workers() { local w; for w in $WORKERS; do dispatch "$w" "${1:-1}"; done; }

run_f() { run_guard --root "$R" "$@"; }

# --- usage (exit 2) ------------------------------------------------------------------------

t "usage: no argument exits 2"
  run_guard
  expect_exit 2
  expect_out "usage"

t "usage: a missing task file exits 2"
  run_guard t1 "$TEST_TMP/nope.md"
  expect_exit 2
  expect_out "task file not found"

t "usage: a slug with a capital or a slash exits 2"
  task_file 1
  run_guard T1 "$TASK"
  expect_exit 2
  expect_out "not a task slug"

t "usage: an unknown flag exits 2"
  run_guard --force t1 "$TASK"
  expect_exit 2

t "usage: a close-out that does not exist exits 2"
  run_guard --closeout "$TEST_TMP/nope-closeout.md" t1 "$TASK"
  expect_exit 2
  expect_out "close-out not found"

# --- a clean task --------------------------------------------------------------------------

t "clean: no findings writes the file with a none line, and exits 0"
  meta_repo '[]'; task_file 1; workers; mkdir -p "$R/.sparkle/.test-logs"
  run_f t1 "$TASK"
  expect_exit 0
  expect_out "# Sparkle findings: t1"
  expect_out "- none: no guard failure, check failure, fix, re-dispatch, skipped step or Scout miss is on record for t1."
  expect_out "sparkle-findings: 0 finding(s) for t1"

t "version: the header names the plugin.json version"
  expect_out "Sparkle $VERSION. Written by scripts/sparkle-findings.sh"

t "clean control: a missing close-out is listed as not checked, not as nothing found"
  expect_out "## Not checked"
  expect_out "Scout's estimate and budget: no close-out given"

# --- guard-fail ----------------------------------------------------------------------------

t "guard-fail: a commit-guard FAIL names the check, the phase, the rung and the version"
  meta_repo '[]'; task_file 3 '- Phase 3: guard FAIL clean-tree (files written outside worktree) → ladder rung 1: located and moved → PASS'
  workers 3
  run_f t1 "$TASK"
  expect_out "- sparkle $VERSION | scripts/commit-guard.sh clean-tree | guard-fail | phase 3: commit-guard clean-tree failed, recovery ladder rung 1"
  expect_out "sparkle-findings: 1 finding(s)"

t "guard-fail control: the entry's own prose is not copied"
  expect_no_out "outside worktree"
  expect_no_out "located and moved"

t "guard-fail: two checks failing in one entry are both named"
  meta_repo '[]'; task_file 2 '- Phase 2: guard FAIL workers-dispatched and guard FAIL clean-tree → PASS'
  workers 2
  run_f t1 "$TASK"
  expect_out "scripts/commit-guard.sh clean-tree, workers-dispatched | guard-fail | phase 2: commit-guard clean-tree, workers-dispatched failed"

t "guard-fail: a ladder firing with no check id names the Recovery Ladder"
  meta_repo '[]'; task_file 2 '- Phase 2: ladder rung 2: re-dispatched the TDD agent for one file'
  workers 2
  run_f t1 "$TASK"
  expect_out "commands/build.md § Recovery Ladder | guard-fail | phase 2: recovery ladder rung 2 fired"

t "guard-fail: an entry of another shape is counted, and its text is not copied"
  meta_repo '[]'; task_file 1 '- something odd happened here'
  workers
  run_f t1 "$TASK"
  expect_out "task file § Guard & Recovery Log | guard-fail | phase ?: an entry in a shape this script does not read"
  expect_no_out "something odd"

# --- fix-loop ------------------------------------------------------------------------------

t "fix-loop: a loop that applied a fix is a finding, with the step its Trigger names"
  meta_repo '[]'; task_file 2; workers 2
  mkdir -p "$R/.sparkle/.test-logs"
  printf 'Trigger: verifier regression\nFix Applied: yes\nRoot Cause: x\n' > "$R/.sparkle/.test-logs/tdd-p1-iter-1.md"
  printf 'Trigger: verifier regression\nFix Applied: no\n'                   > "$R/.sparkle/.test-logs/tdd-p1-iter-2.md"
  printf 'Fix Applied: no\n'                                              > "$R/.sparkle/.test-logs/tdd-p2-iter-1.md"
  run_f t1 "$TASK"
  expect_out "| build verifier fix loop (context/iron-law.md) | fix-loop | loop tdd-p1: 2 iteration log(s), 1 with a fix applied"

t "fix-loop control: a loop with no fix applied is not a finding"
  expect_no_out "loop tdd-p2"

t "fix-loop: fixes under two triggers name both steps"
  meta_repo '[]'; task_file 1; workers
  mkdir -p "$R/.sparkle/.test-logs"
  printf 'Trigger: verifier build\nFix Applied: yes\n'           > "$R/.sparkle/.test-logs/tdd-a-iter-1.md"
  printf 'Trigger: review finding\nFix Applied: yes\n'         > "$R/.sparkle/.test-logs/tdd-a-iter-2.md"
  run_f t1 "$TASK"
  expect_out "build verifier and review finding fix loop"
  expect_out "loop tdd-a: 2 iteration log(s), 2 with a fix applied"

t "fix-loop: no log folder is listed as not checked"
  meta_repo '[]'; task_file 1; workers
  run_f t1 "$TASK"
  expect_out "fix loops: no .sparkle/.test-logs folder"
  expect_no_out "| fix-loop |"

# --- re-dispatch ---------------------------------------------------------------------------

t "re-dispatch: a worker dispatched more than once per phase is a finding"
  meta_repo '[]'; task_file 2; workers 2; dispatch build-standards-agent
  run_f t1 "$TASK"
  expect_out "| build standards (agents/build-standards-agent.md) | re-dispatch | build-standards-agent dispatched 3 times for 2 phase(s): 1 more than once per phase"

t "re-dispatch control: a worker dispatched exactly once per phase is not"
  expect_no_out "build-verifier-agent dispatched"
  expect_no_out "build-tdd-agent dispatched"

t "re-dispatch control: another task's dispatches are not counted"
  meta_repo '[]'; task_file 1; workers; dispatch build-tdd-agent 3 t2
  run_f t1 "$TASK"
  expect_no_out "| re-dispatch |"

t "re-dispatch: a task with no Trust Ledger expects each worker once"
  meta_repo '[]'; task_file 0; workers; dispatch build-tdd-agent
  run_f t1 "$TASK"
  expect_out "build-tdd-agent dispatched 2 times for 1 phase(s): 1 more than once per phase"

t "re-dispatch: the spec writer dispatched twice is a finding"
  meta_repo '[]'; task_file 1; workers; dispatch spec-writer-agent 2
  run_f t1 "$TASK"
  expect_out "| /sparkle:spec (agents/spec-writer-agent.md) | re-dispatch | spec-writer-agent dispatched 2 times: 1 more than once per task"

t "re-dispatch control: the spec writer dispatched once is not"
  meta_repo '[]'; task_file 1; workers; dispatch spec-writer-agent
  run_f t1 "$TASK"
  expect_no_out "| re-dispatch |"

t "re-dispatch control: a fan-out agent is not judged"
  meta_repo '[]'; task_file 1; workers; dispatch e2e-runner-agent 5
  run_f t1 "$TASK"
  expect_no_out "e2e-runner-agent"

t "re-dispatch: no dispatch log is listed as not checked"
  meta_repo '[]'; task_file 1
  run_f t1 "$TASK"
  expect_out "re-dispatches and skipped steps: no dispatch log"
  expect_no_out "| step-skipped |"

# --- step-skipped --------------------------------------------------------------------------

t "step-skipped: a kept quality step with no dispatch is a finding"
  meta_repo '[]'; task_file 1
  dispatch build-tdd-agent; dispatch build-verifier-agent; dispatch build-standards-agent
  run_f t1 "$TASK"
  expect_out "| build adversarial (agents/build-adversarial-verifier-agent.md) | step-skipped | the task keeps adversarial, and no dispatch of build-adversarial-verifier-agent is recorded for it"

t "step-skipped control: the steps that were dispatched are not findings"
  expect_no_out "the task keeps standards"
  expect_no_out "the task keeps tests-first"

t "step-skipped control: a step Scout's graph dropped with a reason owes no dispatch"
  meta_repo '[adversarial: a rename, nothing to mutate]'; task_file 1
  dispatch build-tdd-agent; dispatch build-verifier-agent; dispatch build-standards-agent
  run_f t1 "$TASK"
  expect_no_out "| step-skipped |"

t "step-skipped: a step named with no reason is still owed"
  meta_repo '[adversarial: ]'; task_file 1
  dispatch build-tdd-agent; dispatch build-verifier-agent; dispatch build-standards-agent
  run_f t1 "$TASK"
  expect_out "the task keeps adversarial"

t "step-skipped control: a dropped build owes none of its quality steps"
  meta_repo '[build: docs only, nothing to build]'; task_file 0
  dispatch spec-writer-agent
  run_f t1 "$TASK"
  expect_no_out "| step-skipped |"

t "step-skipped: an unreadable graph is listed as not checked"
  meta_repo '[]'; task_file 1; workers
  git -C "$R" symbolic-ref --delete refs/remotes/origin/HEAD
  run_f t1 "$TASK"
  expect_out "skipped steps: Scout's graph was not read: origin/HEAD is not set"

# --- scout-miss ----------------------------------------------------------------------------

# closeout <peak> <estimate> -- a close-out for t1 with closeout-usage.sh's lines. Sets CO.
closeout() {
  CO="$TEST_TMP/co.$RANDOM/t1-closeout.md"; mkdir -p "${CO%/*}"
  { printf -- '# Close-out\n\n## Metadata\n- Task: t1\n- Feature: feat\n'
    printf -- '- Peak context: %s\n- Scout estimate: %s (peak context 1.00x the estimate)\n- Scout measured: 4200\n' "$1" "$2"
    printf -- '- Tokens source: sessions s1 (this session: s1); not found: none. Counts the sessions.\n'
  } > "$CO"
}

t "scout-miss: an under-estimate from scout-misses.sh is a finding, as printed"
  meta_repo '[]'; task_file 1; workers; closeout 300000 100000
  run_f --closeout "$CO" t1 "$TASK"
  expect_out "| Scout's estimate (context/scout.md) | scout-miss | t1 used more than Scout estimated: peak context 300000 is 3.00x the estimate of 100000."

t "scout-miss: over budget is a finding"
  meta_repo '[]'; task_file 1; workers; closeout 500000 400000
  run_f --closeout "$CO" t1 "$TASK"
  expect_out "| scout-miss | t1 went over budget: peak context 500000 is 100000 over the 400000 budget for sonnet."

t "scout-miss control: within limits is not a finding, and the close-out is checked"
  meta_repo '[]'; task_file 1; workers; closeout 150000 100000
  run_f --closeout "$CO" t1 "$TASK"
  expect_no_out "| scout-miss |"
  expect_no_out "re-plan"
  expect_no_out "Scout's estimate and budget: no close-out"

# --- check-fail: the three checks' own failure log ------------------------------------------

t "check-fail: each failed check is a finding with its run count and rule names; another task's lines are not read"
  meta_repo '[]'; task_file 1; workers
  { printf '1700000000\tstandards-report-check\tt1\tparse,enforce\n'
    printf '1700000001\tstandards-report-check\tt1\tparse\n'
    printf '1700000002\tinvestigation-guard\tt1\troot-cause\n'
    printf '1700000003\tadversarial-guard\tother\tcandidates\n'
  } > "$R/.git/sparkle-check-failures.log"
  run_f t1 "$TASK"
  expect_exit 0
  expect_out "| scripts/standards-report-check.sh | check-fail | failed 2 run(s) for this task: parse, enforce"
  expect_out "| scripts/investigation-guard.sh | check-fail | failed 1 run(s) for this task: root-cause"
  expect_no_out "adversarial-guard"

t "check-fail control: no failure log, or one with no line for the task, is no finding"
  meta_repo '[]'; task_file 1; workers
  run_f t1 "$TASK"
  expect_no_out "check-fail"
  printf '1700000003\tadversarial-guard\tother\tcandidates\n' > "$R/.git/sparkle-check-failures.log"
  run_f t1 "$TASK"
  expect_no_out "check-fail"
