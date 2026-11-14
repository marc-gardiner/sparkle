#!/usr/bin/env bash
# Repro cases from wave 4 of the 2026-11-13 bug hunt (hunter D, the quality pipeline): the
# topology QT11 check as callers that pass another quality.md see it, and the profile's reading
# of tasks that never build. Not fixed yet. Gated by bug_gate (tests/bug-hunt/gate.sh).
# Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/wave4-quality

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
CI="$ROOT/scripts/quality-ci.sh"
VERDICT="$ROOT/scripts/quality-ci-verdict.sh"
QP="$ROOT/scripts/quality-profile.sh"
TAB=$'\t'

# expect_row <prefix> -- OUTPUT holds a line that starts with <prefix> (a tab-separated row).
expect_row() {
  local line
  while IFS= read -r line; do
    case "$line" in "$1"*) _ok; return ;; esac
  done <<< "$OUTPUT"
  _no "expected a row starting with: $(printf '%s' "$1" | tr '\t' '>')" "$OUTPUT"
}

# q_md <extra entries> -- a quality.md that enforces supply-chain (a nightly dimension), plus
# <extra entries> verbatim.
q_md() { printf '# Quality\n\n```yaml\ndimensions:\n  - id: supply-chain\n    mode: enforce\n%s```\n' "$1"; }

# pr_repo <change> -- R: a project whose main enforces supply-chain, with both generated
# workflows committed (scripts/quality-ci.sh), a metadata branch `dev` with no task file yet, and
# HEAD on a pull request branch `feat` off main. <change> is `topology` (the PR adds an enforced
# code-smells entry to quality.md and regenerates the workflows, as QC4 requires) or `readme`
# (the PR changes a README only).
pr_repo() {
  R=$(mk_repo pr)
  git -C "$R" config core.autocrlf false
  git -C "$R" branch -qM main
  mkdir -p "$R/.sparkle"
  printf '# Sparkle config\n\n```yaml\nmetadata_branch: dev\npr_target: main\n```\n' > "$R/.sparkle/sparkle-config.md"
  printf '# Project profile\n\n## Commands\n### Full Suite\n```bash\ntrue\n```\n' > "$R/.sparkle/profile.md"
  q_md "" > "$R/.sparkle/quality.md"
  (cd "$R" && bash "$CI" > /dev/null 2>&1)
  git -C "$R" add -A && git -C "$R" commit -qm "base: supply-chain enforced, workflows generated"
  git -C "$R" branch -q dev
  git -C "$R" checkout -qb feat
  case "$1" in
    topology)
      q_md $'  - id: code-smells\n    mode: enforce\n' > "$R/.sparkle/quality.md"
      (cd "$R" && bash "$CI" > /dev/null 2>&1) ;;
    readme) printf 'readme\n' > "$R/README.md" ;;
  esac
  git -C "$R" add -A && git -C "$R" commit -qm "pr"
}

run_verdict() { OUTPUT=$(cd "$R" && bash "$VERDICT" --ref dev --base main --as-of 2026-11-13 2>&1); STATUS=$?; }

# ---------------------------------------------------------------------------------------------
# Control (runs always): a pull request that leaves the topology alone reaches the profile, which
# finds nothing measured yet and does not apply the verdict.
# ---------------------------------------------------------------------------------------------
t "control: a PR that changes no topology gets 'nothing measured yet', exit 0"
  pr_repo readme
  run_verdict
  expect_exit 0
t "control: ... the message is the profile's"
  expect_out "nothing measured yet"

# ---------------------------------------------------------------------------------------------
# BUG-460  scripts/quality-topology-check.sh QT11, as run for a caller that passes --quality
#
# QT11 runs `scripts/quality-ci.sh --check --quality <that file>` over the WORKING TREE's
# .github/workflows. The CI verdict (scripts/quality-ci-verdict.sh) passes the BASE branch's
# quality.md (BUG-271's fix), while the checkout holds the PULL REQUEST's workflows. A PR that
# changes the topology must regenerate those workflows (QC4), so their topology-sha256 is the
# PR's, not the base's: QC4 fails, QT11 fails for the base's enforced nightly dimension, and the
# profile stops with "the quality topology does not pass". Every PR that changes quality.md in a
# project that enforces a scheduled dimension gets a red verdict, whatever its evidence says.
# commit-guard C7 (base quality via mb_base_quality) and build Step 10 (the metadata branch's
# quality.md) pass another file the same way.
# ---------------------------------------------------------------------------------------------
t "BUG-460: a PR that changes the topology is not failed by QT11 checking its workflows against the base's rules"
  if bug_gate "BUG-460"; then
    pr_repo topology
    run_verdict
    expect_no_out "QT11"
  fi
t "BUG-460: ... the verdict is the profile's own ('nothing measured yet', exit 0), not a topology failure"
  if bug_gate "BUG-460"; then
    expect_exit 0
    expect_out "nothing measured yet"
  fi

# ---------------------------------------------------------------------------------------------
# The profile's task walk.
# ---------------------------------------------------------------------------------------------
L() { printf '    - %s\n' "$1"; }

# ledger_task <file> <lines> -- a task with one phase block holding <lines>.
ledger_task() {
  { printf '# Task\n\n## Specification\n\nx\n\n## Trust Ledger\n\n```yaml\n'
    printf -- '- phase: 1\n  quality:   # dimension | mode | checker | measured | threshold | result\n%s\n  phase_gate: {verdict: approved}\n```\n' "$2"
  } > "$1"
}

# design_task <file> -- a task Scout made for an open design question: `steps: [spec, close]`,
# build and verify dropped ("a decision, no code", context/scout.md). Build never runs, so its
# file has no Trust Ledger block and no evidence line.
design_task() {
  printf '# Task\n\n## Specification\n\nWhich queue do we use?\n\n## Decision\n\nRedis streams.\n\n## Trust Ledger\n\n' > "$1"
}

TA="$(L 'code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass')
$(L 'llm-security | enforce | context/lenses/llm-security.md | - | 0 | skipped — llm-surface: no')"
TB="$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass')"

# prof_repo <kind> <kind>... -- R: a repo whose `dev` holds task-a (code-security measured 0,
# llm-security skipped), then one task per <kind>, committed in order: `design` (no evidence
# line at all) or `other` (lines, but none for code-security or llm-security).
prof_repo() {
  local k n=0
  R=$(mk_repo prof)
  git -C "$R" checkout -qb dev
  mkdir -p "$R/.sparkle/tasks"
  ledger_task "$R/.sparkle/tasks/task-a.md" "$TA"
  git -C "$R" add -A && git -C "$R" commit -qm "task-a"
  for k in "$@"; do
    n=$((n + 1))
    case "$k" in
      design) design_task "$R/.sparkle/tasks/later-$n.md" ;;
      other) ledger_task "$R/.sparkle/tasks/later-$n.md" "$TB" ;;
    esac
    git -C "$R" add -A && git -C "$R" commit -qm "later-$n"
  done
  git -C "$R" checkout -q -   # back on the default branch, which holds no task file
}

run_rows() { OUTPUT=$(cd "$R" && bash "$QP" --ref dev --rows 2>&1); STATUS=$?; }

# Control (runs always): two later tasks that measured other dimensions but not code-security
# make its reading stale (§ 22 D2's miss rule, which stays).
t "control: two later BUILT tasks with no code-security line make it hollow (stale)"
  prof_repo other other
  run_rows
  expect_row "dimension${TAB}protects-people-and-data${TAB}code-security${TAB}enforce${TAB}hollow${TAB}"

# ---------------------------------------------------------------------------------------------
# BUG-461  scripts/quality-profile.sh, the walk back over tasks (`misses`, about lines 385-395)
#
# A task with no line for a dimension counts as a miss (§ 22 D2), meant for a task that ran and
# did not measure it. A task that never builds has no evidence line at all: Scout's design-
# question tasks (`steps: [spec, close]`) and every task file put on the metadata branch before
# its build. Each is counted as a miss for EVERY chosen dimension. One such task turns a
# dimension that "did not apply lately" (llm-security skipped) into hollow, "no reading"; two
# make every per-phase reading stale. --verdict then fails every pull request until another
# built task lands, though nothing got worse.
# ---------------------------------------------------------------------------------------------
t "BUG-461: two later design tasks (no evidence line at all) leave code-security's reading fresh"
  if bug_gate "BUG-461"; then
    prof_repo design design
    run_rows
    expect_exit 0
    expect_row "dimension${TAB}protects-people-and-data${TAB}code-security${TAB}enforce${TAB}met${TAB}1.00${TAB}"
  fi
t "BUG-461: one later design task leaves llm-security 'did not apply lately'"
  if bug_gate "BUG-461"; then
    prof_repo design
    run_rows
    expect_row "dimension${TAB}protects-people-and-data${TAB}llm-security${TAB}enforce${TAB}not-applied${TAB}"
  fi

# The same root, at commit-guard C7: it lists the owed lenses with scripts/quality-lenses.sh
# --quality <origin/HEAD's quality.md> (mb_base_quality), in the task's checkout, which holds the
# regenerated workflows. The loader runs --effective, so QT11 fails there too, and C7 refuses
# every phase commit of a task that changes the topology.
t "BUG-460: quality-lenses (commit-guard C7's lens list) runs with the base's quality.md in a checkout whose workflows the PR regenerated"
  if bug_gate "BUG-460"; then
    pr_repo topology
    git -C "$R" show main:.sparkle/quality.md > "$TEST_TMP/base-quality.md"
    run_cmd bash -c 'cd "$1" && bash "$2" --quality "$3"' _ "$R" "$ROOT/scripts/quality-lenses.sh" "$TEST_TMP/base-quality.md"
    expect_exit 0
    expect_no_out "QT11"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-462  scripts/quality-profile.sh distance() (about line 278), against QT6's ratio rule
#
# QT6 (scripts/quality-topology-check.sh) accepts a ratio threshold written `.8`: its rule is
# ^(0(\.[0-9]+)?|\.[0-9]+|1(\.0+)?)$. quality-evidence compares it with awk (+0), so the line
# reads `0.92 | .8 | pass`. The profile's distance() only takes ^[0-9]+([.][0-9]+)?$ for the
# target, so `.8` is ERR: the dimension is hollow with the note "the reading '0.92' is not a
# number", a met diff-coverage fails --verdict on every pull request, and the note blames the
# reading, not the target.
# ---------------------------------------------------------------------------------------------
# dc_repo <threshold> -- R: quality.md enforces diff-coverage at <threshold>; dev holds one task
# whose line measured 0.92 and passed.
dc_repo() {
  R=$(mk_repo dc)
  mkdir -p "$R/.sparkle"
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: diff-coverage\n    mode: enforce\n    threshold: "%s"\n```\n' "$1" > "$R/.sparkle/quality.md"
  git -C "$R" checkout -qb dev
  mkdir -p "$R/.sparkle/tasks"
  ledger_task "$R/.sparkle/tasks/t.md" "$(L "diff-coverage | enforce | scripts/diff-coverage.sh | 0.92 | $1 | pass")"
  git -C "$R" add .sparkle/tasks && git -C "$R" commit -qm "t"
  git -C "$R" checkout -q -
}

t "control: threshold 0.8 passes QT6, and 0.92 against it is met"
  dc_repo 0.8
  run_rows
  expect_row "dimension${TAB}evidence-quality${TAB}diff-coverage${TAB}enforce${TAB}met${TAB}1.00${TAB}0.92${TAB}"
t "control: threshold .8 passes QT6 (the form the profile then misreads)"
  run_cmd bash -c 'cd "$1" && printf "%s" "$2" > .sparkle/quality.md && bash "$3"' _ "$R" "$(printf '# Quality\n\n```yaml\ndimensions:\n  - id: diff-coverage\n    mode: enforce\n    threshold: ".8"\n```\n')" "$ROOT/scripts/quality-topology-check.sh"
  expect_exit 0

t "BUG-462: a ratio target QT6 accepts as '.8' is read as a number: 0.92 against it is met"
  if bug_gate "BUG-462"; then
    dc_repo .8
    run_rows
    expect_row "dimension${TAB}evidence-quality${TAB}diff-coverage${TAB}enforce${TAB}met${TAB}1.00${TAB}0.92${TAB}"
  fi
