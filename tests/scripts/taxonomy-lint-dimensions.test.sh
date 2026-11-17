#!/usr/bin/env bash
# Tests for scripts/taxonomy-lint.sh verification-method's dimension half (ROADMAP.md Phase 87, Wave 2 item 5;
# docs/quality-programme-design.md § A declaration that bites): a dimension the project's quality.md raises to enforce
# needs a criterion in every spec. Kept apart from taxonomy-lint.test.sh so a mutant run over
# this check (tests/mutants/declaration-bites.tsv) runs these cases, not the whole lint suite.
#
# Runs against the REAL canonical-taxonomy.md, quality registry and topology check.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
LINT="${TAXONOMY_LINT:-$ROOT/scripts/taxonomy-lint.sh}"

run_lint() {
  OUTPUT=$(bash "$LINT" "$@" 2>&1)
  STATUS=$?
}

# mk_task <name> <content> — writes a task fixture and sets TASK_PATH.
mk_task() {
  printf '%s\n' "$2" > "$TEST_TMP/$1"
  TASK_PATH="$TEST_TMP/$1"
}

# The same clean specs taxonomy-lint.test.sh starts from, trimmed to what verification-method reads.
clean_nfr() {
  cat <<'SPEC'
---
slug: sample-task
---
## Specification

**Work Item Type**: NFR Infrastructure

### Verification Method
- **Test method**: bash tests/run.sh
- **Success metrics**: all assertions pass
- **Standard**: none — an internal gate, no external standard covers it
- **Observable at**: CI log
- **Verification frequency**: on-deploy

### Acceptance Criteria

#### AC-VERIFY-1: The gate rejects a non-canonical prefix
**Priority**: MUST
**Given** a task file containing a forbidden prefix
**When** the linter runs
**Then** it exits 1
SPEC
}

clean_enduser() {
  cat <<'SPEC'
---
slug: sample-feature
---
## Specification

**Work Item Type**: End-User Feature

### Acceptance Criteria

#### AC-ENTRY-1: User can find the feature
**Priority**: MUST
**Given** the user is signed in
**When** they open settings
**Then** they see the toggle
SPEC
}
# --- verification-method, generalized: a raised dimension needs a criterion (ERROR) -----------
#
# ROADMAP.md Phase 87, Wave 2 item 5; docs/quality-programme-design.md § A declaration that bites. A project's
# quality.md may raise a dimension to enforce above its registry default; then every spec must
# carry an AC block naming it (**Dimension**) and what checks it (**Verified by**). Every case
# names its quality.md with --quality, or runs in an empty directory, so the result never
# depends on a .sparkle/quality.md the test happens to run beside. The dimensions used are
# facts about the shipped registry: accessibility has a checker and defaults to off,
# code-security is enforced by default, latency is off by default (so advise is a raise that needs no criterion),
# privacy defaults to off.

# mk_quality <entries> -- a quality.md whose dimensions: list holds <entries>. Sets QF.
mk_quality() {
  QF="$TEST_TMP/quality-$RANDOM$RANDOM.md"
  printf '# Quality\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$QF"
}
RAISE_A11Y='  - id: accessibility
    mode: enforce'

# crit <prefix-n> <dimension> <verified-by line, or "" for none> -- one dimension criterion.
crit() {
  printf '\n#### %s: a quality criterion\n**Priority**: MUST\n**Dimension**: %s\n' "$1" "$2"
  [ -n "$3" ] && printf '%s\n' "$3"
  printf '**Given** the page\n**When** it is checked\n**Then** it meets the threshold in the quality topology\n'
}

t "verification-method dims: --quality with no path exits 2"
  mk_task "q-nopath.md" "$(clean_enduser)"
  run_lint --quality
  expect_exit 2
  expect_out "--quality takes"

t "verification-method dims: a --quality file that does not exist exits 2, never a pass with no topology"
  mk_task "q-missing.md" "$(clean_enduser)"
  run_lint --quality "$TEST_TMP/no-such-quality.md" "$TASK_PATH"
  expect_exit 2
  expect_out "not found"

t "verification-method dims: with no quality.md the defaults raise nothing, and a spec is CLEAN"
  mk_task "q-none.md" "$(clean_enduser)"
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  OUTPUT=$(cd "$d" && bash "$LINT" "$TASK_PATH" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "TAXONOMY LINT CLEAN"

t "verification-method dims: the default topology's .sparkle/quality.md in the current directory is read"
  mk_quality "$RAISE_A11Y"
  mk_task "q-cwd.md" "$(clean_enduser)"
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX"); mkdir -p "$d/.sparkle"; cp "$QF" "$d/.sparkle/quality.md"
  OUTPUT=$(cd "$d" && bash "$LINT" "$TASK_PATH" 2>&1); STATUS=$?
  expect_exit 1
  expect_out "no criterion for accessibility"

t "verification-method dims: a raised dimension with no criterion is an ERROR naming it"
  mk_quality "$RAISE_A11Y"
  mk_task "q-raised.md" "$(clean_enduser)"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "| verification-method"
  expect_out "no criterion for accessibility, which quality.md raises to enforce"
  expect_out "AC-PERF for a performs-and-scales dimension, otherwise AC-VERIFY"

t "verification-method dims: a criterion naming it, with what checks it, makes it CLEAN"
  mk_quality "$RAISE_A11Y"
  mk_task "q-ok.md" "$(clean_enduser; crit AC-VERIFY-1 accessibility '**Verified by**: agents/e2e-runner-agent.md')"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 0
  expect_out "TAXONOMY LINT CLEAN"

t "verification-method dims: n/a with a reason satisfies a raised dimension the task does not touch"
  mk_quality "$RAISE_A11Y"
  mk_task "q-na.md" "$(clean_enduser; crit AC-VERIFY-1 accessibility '**Verified by**: n/a — this change has no UI')"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 0

t "verification-method dims: an NFR spec needs the criterion too"
  mk_quality "$RAISE_A11Y"
  mk_task "q-nfr.md" "$(clean_nfr)"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "no criterion for accessibility"

t "verification-method dims: a bare n/a is an ERROR, and so is n/a — with no reason"
  mk_quality "$RAISE_A11Y"
  mk_task "q-bare.md" "$(clean_enduser; crit AC-VERIFY-1 accessibility '**Verified by**: n/a')"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "**Verified by**: n/a"
  expect_out "a bare n/a hides the reason"
  mk_task "q-bare2.md" "$(clean_enduser; crit AC-VERIFY-1 accessibility '**Verified by**: n/a —')"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "a bare n/a hides the reason"

t "verification-method dims: a criterion with no Verified by line, or an empty one, is an ERROR"
  mk_quality "$RAISE_A11Y"
  mk_task "q-novb.md" "$(clean_enduser; crit AC-VERIFY-1 accessibility '')"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "no **Verified by** for accessibility"
  mk_task "q-emptyvb.md" "$(clean_enduser; crit AC-VERIFY-1 accessibility '**Verified by**:')"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "no **Verified by** for accessibility"

t "verification-method dims: a criterion naming an unknown dimension is an ERROR"
  mk_quality "$RAISE_A11Y"
  mk_task "q-unknown.md" "$(clean_enduser; crit AC-VERIFY-1 accessibility '**Verified by**: x'; crit AC-VERIFY-2 speed '**Verified by**: x')"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "**Dimension**: speed (not a dimension id)"

t "verification-method dims: an empty Dimension line is an ERROR"
  mk_task "q-emptydim.md" "$(clean_enduser; crit AC-VERIFY-1 '' '**Verified by**: x')"
  mk_quality "$RAISE_A11Y"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "**Dimension**: (empty)"

t "verification-method dims: a criterion naming an off dimension, or an n/a one, is an ERROR"
  mk_quality '  - id: llm-security
    mode: "n/a — no model calls"'
  mk_task "q-off.md" "$(clean_enduser; crit AC-VERIFY-1 privacy '**Verified by**: x'; crit AC-VERIFY-2 llm-security '**Verified by**: x')"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "**Dimension**: privacy (it is off in the topology)"
  expect_out "**Dimension**: llm-security (it is n/a — no model calls in the topology)"

t "verification-method dims: an advise dimension may have a criterion, and is never required"
  mk_quality '  - id: latency
    mode: advise'
  mk_task "q-advise.md" "$(clean_enduser)"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 0
  mk_task "q-advise2.md" "$(clean_enduser; crit AC-PERF-1 latency '**Verified by**: not measured until /sparkle:verify reads Core Web Vitals')"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 0
  expect_no_out "| verification-method"

t "verification-method dims: a dimension enforced by default is not raised, even when quality.md names it"
  mk_quality '  - id: code-security
    mode: enforce'
  mk_task "q-default.md" "$(clean_enduser)"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 0
  expect_no_out "| verification-method"

t "verification-method dims: a Dimension line outside an AC block does not count as a criterion"
  mk_quality "$RAISE_A11Y"
  mk_task "q-outside.md" "$(clean_enduser)
### Scope Boundaries
**Dimension**: accessibility
**Verified by**: agents/e2e-runner-agent.md"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "no criterion for accessibility"

t "verification-method dims: a file with no ## Specification (a task that drops spec) is not asked for criteria"
  mk_quality "$RAISE_A11Y"
  mk_task "q-nospec.md" $'---\nslug: quick-fix\n---\n## Task Description\n\nA small fix.\n'
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 0
  expect_no_out "| verification-method"

t "verification-method dims: ... but a criterion it does carry is still checked"
  mk_quality "$RAISE_A11Y"
  mk_task "q-nospec2.md" "$(printf -- '---\nslug: quick-fix\n---\n## Task Description\n'; crit AC-VERIFY-1 privacy '**Verified by**: x')"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "privacy (it is off in the topology)"
  expect_no_out "no criterion for accessibility"

t "verification-method dims: a quality.md that fails its own check fails the lint, never passes it"
  mk_quality '  - id: speed
    mode: enforce'
  mk_task "q-badtopo.md" "$(clean_enduser)"
  run_lint --quality "$QF" "$TASK_PATH"
  expect_exit 1
  expect_out "fails scripts/quality-topology-check.sh"

# === Bug-hunt regression cases ============================================
# Bug hunt 2026-11-06, area B. Each BUG-id was a defect, fixed and recorded in CHANGELOG.md;
# each case keeps the control beside it.

# --- BUG-155 ---------------------------------------------------------------------------
# verification-method: a dimension quality.md raises to enforce needs a criterion whose **Verified by** names
# its checker, or says `n/a — <reason>`. The bare-n/a check was a case-sensitive regex, so `N/A`
# passed as if it were a checker's name, and so did `TBD`. It now lowercases the value, takes
# off surrounding bold, backticks, quotes and a trailing full stop, and refuses a placeholder.

A11Y_Q="$TEST_TMP/q-a11y-155.md"
printf 'dimensions:\n  - id: accessibility\n    mode: enforce\n' > "$A11Y_Q"

# a11y_task <verified-by value> -- a spec task carrying one accessibility criterion.
a11y_task() {
  local f
  f=$(mktemp "$TEST_TMP/t155.XXXXXX")
  printf '# t\n\n## Specification\n\n**Work Item Type**: End-User Feature\n\n### Acceptance Criteria\n\n#### AC-VERIFY-1: pages are accessible\n- **Priority**: MUST\n- **Dimension**: accessibility\n- **Verified by**: %s\n- **Given** a page\n- **When** it loads\n- **Then** the axe pass reports no violation\n' "$1" > "$f"
  printf '%s' "$f"
}

for vb in 'N/A' 'TBD' 'todo' '`n/a`' '**N/A**' 'none.' '?'; do
  t "BUG-155: '**Verified by**: $vb' fails verification-method like a bare n/a"
    run_cmd bash "$LINT" --quality "$A11Y_Q" "$(a11y_task "$vb")"
    expect_exit 1
    expect_out "| verification-method"
done

t "BUG-155 control: a bare lowercase n/a fails verification-method"
  run_cmd bash "$LINT" --quality "$A11Y_Q" "$(a11y_task "n/a")"
  expect_exit 1
  expect_out "| verification-method"

t "BUG-155 control: a named checker passes verification-method"
  run_cmd bash "$LINT" --quality "$A11Y_Q" "$(a11y_task "agents/e2e-runner-agent.md, its axe pass during /sparkle:verify")"
  expect_exit 0

t "BUG-155 control: 'N/A — <reason>' passes verification-method, in capitals"
  run_cmd bash "$LINT" --quality "$A11Y_Q" "$(a11y_task "N/A — no page changes in this task")"
  expect_exit 0
