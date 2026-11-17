#!/usr/bin/env bash
# Tests for scripts/quality-profile.sh, the sparkle profile's rows, text table, gaps and verdict (ROADMAP.md
# Phase 87, Wave 3c items 1a and 2a, and Wave 4's gaps by cost; docs/quality-programme-design.md § The sparkle profile, first part; § The sparkle verdict and § Gaps ordered by cost to close).
#
# The script reads the latest evidence line per dimension from the task files on the metadata
# branch, in commit order, and phase order inside a task, and prints one row per family and per
# chosen dimension: its distance from target, whether its reading is fresh, and what marks it
# carries. Every case runs in a REAL throwaway git repo (tests/lib/assert.sh's mk_repo) with the
# task files committed to a real `dev` branch, and against the REAL registry,
# taxonomy and scripts/quality-topology-check.sh, so nothing about git or the registry is mocked.
#
# The fixture's known shape (three task files, oldest first: task-a, task-b, task-c):
#   functional-correctness  met, from task-c's `phase: -` block (task-c's commit is backdated to
#                           2001, so this also proves order is commit order, not commit date)
#   observability           hollow: its one real reading (task-a) is followed by two tasks that
#                           recorded none, so it is stale
#   api-security            met from task-a: the two later `skipped` lines fall back to it
#   llm-security            skipped in every task: did not apply lately, not counted
#   code-security           measured 1 against an overridden (looser) target of 2: met, marked
#   readability-complexity  advise, overridden to 2, measured 3: 0.66, below, not counted
#   latency                 advise, higher is better: 0.80 against 0.85 is 0.94
#   test-effectiveness      `no` against `yes`: 0.00, below
#   process-integrity       pending in task-c (one miss, not stale), so task-b's yes stands
#   solves-real-problem     advise, human-attested: hollow, no attestation record yet
#   supply-chain            advise, nightly: hollow, no sparkle-readings branch (docs/quality-programme-design.md § Scheduled readings get a home; the readings
#                           branch itself is tests/scripts/readings-branch.test.sh)
#   accessibility           advise only in its family: the family is advise-only
#   privacy                 n/a, listed with its reason
#   fits-surroundings, ai-specific   none chosen

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QP="$REPO_ROOT/scripts/quality-profile.sh"

# run_qp <repo> <args>... -- run from the project root, as /sparkle:go and the trust package do,
# with --as-of: the fixture chooses supply-chain, a nightly dimension, which needs one (docs/quality-programme-design.md § Scheduled readings get a home).
run_qp() { local r="$1"; shift; OUTPUT=$(cd "$r" && bash "$QP" "$@" --as-of 2026-11-07 2>&1); STATUS=$?; }

# row <prefix> -- 0 when OUTPUT holds a line that starts with <prefix> (a tab-separated row).
expect_row() {
  local line
  while IFS= read -r line; do
    case "$line" in "$1"*) _ok; return ;; esac
  done <<< "$OUTPUT"
  _no "expected a row starting with: $(printf '%s' "$1" | tr '\t' '>')" "$OUTPUT"
}

L() { printf '    - %s\n' "$1"; } # one evidence line in a block

ledger_task() { # ledger_task <file> <phase-blocks...>: each block is "N|lines"
  local f="$1" b ph body; shift
  { printf '# Task\n\n## Specification\n\nx\n\n## Trust Ledger\n\n```yaml\n'
    for b in "$@"; do
      ph="${b%%|*}" body="${b#*|}"
      printf -- '- phase: %s\n  quality:   # dimension | mode | checker | measured | threshold | result\n%s\n  phase_gate: {verdict: approved}\n' "$ph" "$body"
    done
    printf '```\n'
  } > "$f"
}

nospec_task() { # nospec_task <file> <lines>: a task that drops spec, its one `phase: -` block
  { printf '# Task\n\n## Trust Ledger\n\n```yaml\n'
    printf -- '- phase: -\n  quality:   # dimension | mode | checker | measured | threshold | result\n%s\n  phase_gate: {verdict: n/a — spec dropped}\n```\n' "$2"
  } > "$1"
}

QUALITY_MD='# Quality

## Topology

```yaml
dimensions:
  - id: code-security
    mode: enforce
    threshold: "2"
  - id: readability-complexity
    mode: advise
    threshold: "2"
  - id: latency
    mode: advise
  - id: solves-real-problem
    mode: advise
  - id: supply-chain
    mode: advise
  - id: accessibility
    mode: advise
  - id: privacy
    mode: "n/a — the product stores no personal data"
```
'

TA="$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass')
$(L 'observability | enforce | context/lenses/observability.md | 0 | 0 | pass')
$(L 'api-security | enforce | context/lenses/api-security.md | 0 | 0 | pass')
$(L 'llm-security | enforce | context/lenses/llm-security.md | - | 0 | skipped — llm-surface: no')
$(L 'process-integrity | enforce | scripts/commit-guard.sh | yes | yes | pass')"

TB1="$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | no | yes | fail')
$(L 'observability | enforce | context/lenses/observability.md | - | 0 | not covered — no standards.observability recorded for this phase')
$(L 'api-security | enforce | context/lenses/api-security.md | - | 0 | skipped — api-surface: no')
$(L 'llm-security | enforce | context/lenses/llm-security.md | - | 0 | skipped — llm-surface: no')
$(L 'process-integrity | enforce | scripts/commit-guard.sh | yes | yes | pass')"

TB2="$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass')
$(L 'test-effectiveness | enforce | scripts/adversarial-guard.sh | yes | yes | pass')"

TC="$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass')
$(L 'observability | enforce | context/lenses/observability.md | - | 0 | not covered — no standards.observability recorded for this task')
$(L 'api-security | enforce | context/lenses/api-security.md | - | 0 | skipped — api-surface: no')
$(L 'llm-security | enforce | context/lenses/llm-security.md | - | 0 | skipped — llm-surface: no')
$(L 'code-security | enforce | context/lenses/code-security.md | 1 | 0 | fail')
$(L 'readability-complexity | advise | context/lenses/readability-complexity.md | 3 | 0 | fail')
$(L 'latency | advise | - | 0.80 | 0.85 | fail')
$(L 'test-effectiveness | enforce | scripts/adversarial-guard.sh | no | yes | fail')
$(L 'process-integrity | enforce | scripts/commit-guard.sh | - | yes | pending')"

# mk_profile_repo -- the fixture: main holds quality.md; dev holds the task files,
# committed oldest first, task-c's commit backdated so commit date and commit order disagree.
mk_profile_repo() {
  local r
  r=$(mk_repo profile)
  mkdir -p "$r/.sparkle/tasks"
  printf '%s' "$QUALITY_MD" > "$r/.sparkle/quality.md"
  git -C "$r" add -A && git -C "$r" commit -qm "quality.md"
  git -C "$r" checkout -q -b dev
  ledger_task "$r/.sparkle/tasks/task-a.md" "1|$TA"
  git -C "$r" add -A && git -C "$r" commit -qm "task-a"
  ledger_task "$r/.sparkle/tasks/task-b.md" "1|$TB1" "2|$TB2"
  git -C "$r" add -A && git -C "$r" commit -qm "task-b"
  nospec_task "$r/.sparkle/tasks/task-c.md" "$TC"
  git -C "$r" add -A
  GIT_COMMITTER_DATE="2001-01-01T00:00:00Z" GIT_AUTHOR_DATE="2001-01-01T00:00:00Z" \
    git -C "$r" commit -qm "task-c"
  git -C "$r" checkout -q -
  rm -rf "$r/.sparkle/tasks"
  printf '%s' "$r"
}

r=$(mk_profile_repo)
TAB=$'\t'

run_qp "$r" --ref dev --rows
ROWS="$OUTPUT"

t "P0: the fixture prints its rows"
expect_exit 0

t "D1: a dimension met by the newest task's reading, which is the newest by commit order"
expect_row "dimension${TAB}behaves-correctly${TAB}functional-correctness${TAB}enforce${TAB}met${TAB}1.00${TAB}yes${TAB}yes${TAB}-${TAB}task-c:task${TAB}"

t "D2: two later tasks with no reading make the last one stale: hollow, no distance"
expect_row "dimension${TAB}stays-up${TAB}observability${TAB}enforce${TAB}hollow${TAB}-${TAB}0${TAB}0${TAB}-${TAB}task-a:phase-1${TAB}stale: 2 later task(s) recorded no reading"

t "D3: skipped lines fall back to the last real reading, which stays fresh"
expect_row "dimension${TAB}protects-people-and-data${TAB}api-security${TAB}enforce${TAB}met${TAB}1.00${TAB}0${TAB}0${TAB}-${TAB}task-a:phase-1${TAB}"

t "D4: skipped in every task: did not apply lately"
expect_row "dimension${TAB}protects-people-and-data${TAB}llm-security${TAB}enforce${TAB}not-applied${TAB}-${TAB}-${TAB}0${TAB}-${TAB}-${TAB}did not apply lately"

t "D5: a looser target than the registry's is marked overridden, and distance uses today's target"
expect_row "dimension${TAB}protects-people-and-data${TAB}code-security${TAB}enforce${TAB}met${TAB}1.00${TAB}1${TAB}2${TAB}overridden:0,threshold-was:0${TAB}task-c:task${TAB}"

t "D6: lower is better, short of target: threshold over measured, cut (not rounded) to two places"
expect_row "dimension${TAB}easy-to-change${TAB}readability-complexity${TAB}advise${TAB}below${TAB}0.66${TAB}3${TAB}2${TAB}advise,overridden:0,threshold-was:0${TAB}task-c:task${TAB}"

t "D7: higher is better, short of target: measured over threshold"
expect_row "dimension${TAB}performs-and-scales${TAB}latency${TAB}advise${TAB}below${TAB}0.94${TAB}0.80${TAB}0.85${TAB}advise${TAB}task-c:task${TAB}"

t "D8: yes/no is 0 or 1"
expect_row "dimension${TAB}evidence-quality${TAB}test-effectiveness${TAB}enforce${TAB}below${TAB}0.00${TAB}no${TAB}yes${TAB}-${TAB}task-c:task${TAB}"

t "D9: one task with no reading (pending) is not stale: the earlier reading stands"
expect_row "dimension${TAB}evidence-quality${TAB}process-integrity${TAB}enforce${TAB}met${TAB}1.00${TAB}yes${TAB}yes${TAB}-${TAB}task-b:phase-1${TAB}"

t "D10: within a task, the later phase's reading wins"
OUTPUT=$(cd "$r" && git checkout -q dev && git rm -q .sparkle/tasks/task-c.md && git commit -qm "drop c" && bash "$QP" --ref dev --rows --as-of 2026-11-07 2>&1; git checkout -q -)
expect_row "dimension${TAB}behaves-correctly${TAB}functional-correctness${TAB}enforce${TAB}met${TAB}1.00${TAB}yes${TAB}yes${TAB}-${TAB}task-b:phase-2${TAB}"
r=$(mk_profile_repo)

OUTPUT="$ROWS"
t "D11: a human-attested dimension stays hollow: no attestation record yet"
expect_row "dimension${TAB}behaves-correctly${TAB}solves-real-problem${TAB}advise${TAB}hollow${TAB}-${TAB}-${TAB}-${TAB}advise,human-attested${TAB}-${TAB}no attestation record yet"

t "D12: a nightly dimension is hollow while the project has no sparkle-readings branch"
expect_row "dimension${TAB}protects-people-and-data${TAB}supply-chain${TAB}advise${TAB}hollow${TAB}-${TAB}-${TAB}0${TAB}advise${TAB}-${TAB}no sparkle-readings branch"

t "D13: a chosen dimension no task ever measured is hollow"
expect_row "dimension${TAB}behaves-correctly${TAB}regression-safety${TAB}enforce${TAB}hollow${TAB}-${TAB}-${TAB}0${TAB}-${TAB}-${TAB}no reading"

t "D14: an off dimension is not shown"
expect_no_out "${TAB}migration-safety${TAB}"

t "N1: an n/a dimension is listed with its reason"
expect_row "na${TAB}protects-people-and-data${TAB}privacy${TAB}the product stores no personal data"

t "F1: a family's distance is its weakest counted dimension; advise and not-applied are not counted"
expect_row "family${TAB}protects-people-and-data${TAB}met${TAB}1.00${TAB}code-security"

t "F2: one counted dimension below target puts the family below, decided by it"
expect_row "family${TAB}evidence-quality${TAB}below${TAB}0.00${TAB}test-effectiveness"

t "F3: a hollow counted dimension makes the family hollow, decided by the first hollow one"
expect_row "family${TAB}behaves-correctly${TAB}hollow${TAB}1.00${TAB}functional-completeness"

t "F4: a family with nothing fresh among its counted dimensions has no distance"
expect_row "family${TAB}stays-up${TAB}hollow${TAB}-${TAB}fault-tolerance"

t "F5: a family whose chosen dimensions are all advise is advise-only"
expect_row "family${TAB}usable-by-people${TAB}advise-only${TAB}-${TAB}-"

t "F6: a family with nothing chosen is shown as none chosen"
expect_row "family${TAB}fits-surroundings${TAB}none-chosen${TAB}-${TAB}-"
expect_row "family${TAB}ai-specific${TAB}none-chosen${TAB}-${TAB}-"

t "F7: nine family rows, in registry order"
fams=$(printf '%s\n' "$ROWS" | awk -F'\t' '$1=="family"{printf "%s ", $2}')
if [ "$fams" = "behaves-correctly performs-and-scales stays-up protects-people-and-data usable-by-people fits-surroundings easy-to-change evidence-quality ai-specific " ]; then _ok; else _no "family order: $fams"; fi

t "S1: same input, byte-identical rows"
run_qp "$r" --ref dev --rows
if [ "$OUTPUT" = "$ROWS" ]; then _ok; else _no "second run differs" "$(diff <(printf '%s\n' "$ROWS") <(printf '%s\n' "$OUTPUT"))"; fi

t "S2: no composite score: nothing counts or ranks the dimensions"
expect_no_out "score"
run_qp "$r" --ref dev
expect_no_out "score"
if printf '%s\n' "$OUTPUT" | grep -Eq '[0-9]+ (of|/) [0-9]+'; then _no "a count of dimensions met appears" "$OUTPUT"; else _ok; fi

t "T1: the text table holds the same data"
run_qp "$r" --ref dev
TABLE="$OUTPUT"
expect_exit 0
expect_out "| protects-people-and-data | met | 1.00 | code-security |"
expect_out "| code-security | protects-people-and-data | enforce | 1 | 2 | 1.00 | met | task-c task | overridden: target 2 is looser than the registry's 0; target was 0 when measured |"
expect_out "| observability | stays-up | enforce | 0 | 0 | - | hollow | task-a phase 1 | stale: 2 later task(s) recorded no reading |"
expect_out "| readability-complexity | easy-to-change | advise | 3 | 2 | 0.66 | below | task-c task | advise: shown, not counted; overridden: target 2 is looser than the registry's 0; target was 0 when measured |"
expect_out "| fits-surroundings | none chosen | - | - |"
expect_out "- \`privacy\` — the product stores no personal data"
expect_out "3 task file(s) on dev"

t "T2: the text table is byte-identical across runs"
run_qp "$r" --ref dev
if [ "$OUTPUT" = "$TABLE" ]; then _ok; else _no "second run differs"; fi

t "W1: --task lays the working copy over the branch's copy of that task, as the newest"
w="$r/.sparkle/tasks"; mkdir -p "$w"
nospec_task "$w/task-c.md" "$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | no | yes | fail')"
run_qp "$r" --ref dev --task .sparkle/tasks/task-c.md --rows
expect_row "dimension${TAB}behaves-correctly${TAB}functional-correctness${TAB}enforce${TAB}below${TAB}0.00${TAB}no${TAB}yes${TAB}-${TAB}task-c:task${TAB}"
# task-c's branch copy is replaced, not kept: its code-security reading is gone.
expect_row "dimension${TAB}protects-people-and-data${TAB}code-security${TAB}enforce${TAB}hollow${TAB}"

t "W2: --task with a new slug is the newest task, after every branch task"
nospec_task "$w/task-d.md" "$(L 'test-effectiveness | enforce | scripts/adversarial-guard.sh | yes | yes | pass')"
run_qp "$r" --ref dev --task .sparkle/tasks/task-d.md --rows
expect_row "dimension${TAB}evidence-quality${TAB}test-effectiveness${TAB}enforce${TAB}met${TAB}1.00${TAB}yes${TAB}yes${TAB}-${TAB}task-d:task${TAB}"
run_qp "$r" --ref dev --task .sparkle/tasks/task-d.md
expect_out "3 task file(s) on dev, and the working copy of .sparkle/tasks/task-d.md"
rm -rf "$w"

t "E1: a malformed evidence line on the branch fails (exit 1), naming the file"
r2=$(mk_profile_repo)
git -C "$r2" checkout -q dev
nospec_task "$r2/.sparkle/tasks/task-e.md" "$(L 'functional-correctness | enforce | yes | pass')"
git -C "$r2" add -A && git -C "$r2" commit -qm "task-e"
git -C "$r2" checkout -q -
run_qp "$r2" --ref dev
expect_exit 1
expect_out "task-e.md"
expect_out "shape     "

t "E2: a topology that fails its check fails the profile (exit 1)"
printf '# Quality\n\n```yaml\ndimensions:\n  - id: no-such-dimension\n    mode: enforce\n```\n' > "$r2/.sparkle/quality.md"
git -C "$r2" checkout -q dev && git -C "$r2" rm -q .sparkle/tasks/task-e.md && git -C "$r2" commit -qm "drop e" && git -C "$r2" checkout -q -
run_qp "$r2" --ref dev
expect_exit 1
expect_out "id        "

t "U1: no --ref is a usage error (exit 2)"
run_qp "$r"
expect_exit 2
expect_out "usage"

t "U2: a ref that does not exist is an error (exit 2)"
run_qp "$r" --ref no-such-branch
expect_exit 2
expect_out "no-such-branch"

t "BUG-521: a slashed branch name as --ref reads its task files (Git Bash would rewrite feat/x:path)"
git -C "$r" branch feat/dev dev
run_qp "$r" --ref feat/dev --rows
expect_exit 0
[ "$OUTPUT" = "$ROWS" ] && _ok || _no "rows from feat/dev differ from the rows from dev" "$OUTPUT"

t "U3: there is no override flag"
run_qp "$r" --ref dev --force
expect_exit 2
expect_out "no override"

t "U4: a --task file that does not exist is an error (exit 2)"
run_qp "$r" --ref dev --task nope.md
expect_exit 2
expect_out "nope.md"

t "B1: a branch with no task files: every chosen dimension is hollow, and it still prints"
r3=$(mk_repo empty)
git -C "$r3" branch -q dev
run_qp "$r3" --ref dev --rows
expect_exit 0
expect_row "dimension${TAB}behaves-correctly${TAB}functional-correctness${TAB}enforce${TAB}hollow${TAB}-${TAB}-${TAB}yes${TAB}-${TAB}-${TAB}no reading"

# --- --verdict (ROADMAP.md Phase 87 Wave 3c item 2a; docs/quality-programme-design.md § The sparkle verdict) ---
# Exit 0 when every counted dimension (enforce, and not "did not apply lately") is met; exit 1
# otherwise, with one FAIL line per counted dimension that is below or hollow.

r=$(mk_profile_repo)
run_qp "$r" --ref dev --verdict
VERDICT="$OUTPUT"

t "V1: the fixture does not sparkle: exit 1"
expect_exit 1
expect_out "does not sparkle"

t "V2: one FAIL line per counted dimension that is below or hollow: family, id, state, distance, note"
expect_row "FAIL${TAB}stays-up${TAB}observability${TAB}hollow${TAB}-${TAB}stale: 2 later task(s) recorded no reading"
expect_row "FAIL${TAB}behaves-correctly${TAB}regression-safety${TAB}hollow${TAB}-${TAB}no reading"
expect_row "FAIL${TAB}evidence-quality${TAB}test-effectiveness${TAB}below${TAB}0.00${TAB}measured no, target yes"

t "V3: advise is not counted, even below target or hollow"
expect_no_out "${TAB}readability-complexity${TAB}"
expect_no_out "${TAB}supply-chain${TAB}"
expect_no_out "${TAB}solves-real-problem${TAB}"

t "V4: a dimension that did not apply lately is not counted"
expect_no_out "${TAB}llm-security${TAB}"

t "V5: a met dimension is not listed, and nothing is counted or scored"
expect_no_out "${TAB}code-security${TAB}"
expect_no_out "${TAB}functional-correctness${TAB}"
expect_no_out "score"
if printf '%s\n' "$OUTPUT" | grep -Eq '[0-9]+ (of|/) [0-9]+'; then _no "a count of dimensions appears" "$OUTPUT"; else _ok; fi

t "V6: the verdict prints only its own lines: no rows, no table"
expect_no_out "SPARKLE PROFILE"
expect_no_out "family${TAB}"
expect_no_out "dimension${TAB}"

t "V7: the same input gives the same verdict, byte for byte"
run_qp "$r" --ref dev --verdict
if [ "$OUTPUT" = "$VERDICT" ]; then _ok; else _no "second run differs"; fi

t "V8: without --verdict the exit stays 0 on a project that does not sparkle (1c reads exit 1 as bad evidence)"
run_qp "$r" --ref dev
expect_exit 0
run_qp "$r" --ref dev --rows
expect_exit 0

# A topology whose only chosen dimension is functional-correctness, in <mode>: every other
# dimension enforced or advised by default is turned off.
only_fc_quality() { # only_fc_quality <file> <mode> [extra entry lines]
  local id
  { printf '# Quality\n\n```yaml\ndimensions:\n'
    for id in functional-completeness regression-safety resource-use fault-tolerance observability \
              operability code-security api-security llm-security structure-drift \
              documentation-accuracy naming-glossary test-effectiveness process-integrity \
              readability-complexity code-smells testability; do
      printf '  - id: %s\n    mode: off\n' "$id"
    done
    printf '  - id: functional-correctness\n    mode: %s\n' "$2"
    [ -z "${3:-}" ] || printf '%s\n' "$3"
    printf '```\n'
  } > "$1"
}

t "V9: every counted dimension met and fresh: sparkles, exit 0"
only_fc_quality "$r/.sparkle/quality.md" enforce
run_qp "$r" --ref dev --verdict
expect_exit 0
expect_out "sparkles"
expect_no_out "FAIL"

t "V10: a dimension hollow by design still fails, with its reason (a nightly cadence on an enforced one)"
only_fc_quality "$r/.sparkle/quality.md" enforce "    cadence: nightly"
run_qp "$r" --ref dev --verdict
expect_exit 1
expect_row "FAIL${TAB}behaves-correctly${TAB}functional-correctness${TAB}hollow${TAB}-${TAB}no sparkle-readings branch"

t "V11: nothing enforced applies: it sparkles, and says nothing was counted"
only_fc_quality "$r/.sparkle/quality.md" advise
run_qp "$r" --ref dev --verdict
expect_exit 0
expect_out "no enforced dimension"

t "V12: malformed evidence under --verdict: exit 1, with the FAIL line that names it"
r4=$(mk_profile_repo)
git -C "$r4" checkout -q dev
nospec_task "$r4/.sparkle/tasks/task-e.md" "$(L 'functional-correctness | enforce | yes | pass')"
git -C "$r4" add -A && git -C "$r4" commit -qm "task-e"
git -C "$r4" checkout -q -
run_qp "$r4" --ref dev --verdict
expect_exit 1
expect_out "shape     "
expect_out "task-e.md"

t "V13: --verdict and --rows are two different questions: usage error (exit 2)"
run_qp "$r4" --ref dev --verdict --rows
expect_exit 2
expect_out "--verdict"

# --- nothing measured yet (docs/quality-programme-design.md § The verdict in the generated CI) ---------------------------
# When neither the metadata branch nor the --task file holds an evidence line, of any result,
# the verdict is not applied: exit 0, no FAIL line, and its own closing line. That is not
# V11's "nothing was counted", which is a project that has lines but no enforced dimension
# that applies.

t "V14: a branch with no task files and no --task: nothing measured yet, exit 0, no FAIL line"
r5=$(mk_repo empty-verdict)
git -C "$r5" branch -q dev
run_qp "$r5" --ref dev --verdict
expect_exit 0
expect_out "quality-profile: nothing measured yet — verdict not applied"
expect_no_out "FAIL"
expect_no_out "sparkles"

t "V15: task files on the branch that hold no evidence line are still nothing measured, even with an enforced dimension hollow by design"
git -C "$r5" checkout -q dev
mkdir -p "$r5/.sparkle/tasks"
printf '# Task\n\n## Specification\n\nx\n' > "$r5/.sparkle/tasks/task-x.md"
git -C "$r5" add -A && git -C "$r5" commit -qm "task-x"
git -C "$r5" checkout -q -
# .sparkle/ exists only on dev; without this the write below fails and the default topology runs.
mkdir -p "$r5/.sparkle"
only_fc_quality "$r5/.sparkle/quality.md" enforce "    cadence: nightly"
if [ -s "$r5/.sparkle/quality.md" ]; then _ok; else _no "quality.md was not written"; fi
run_qp "$r5" --ref dev --verdict
expect_exit 0
expect_out "nothing measured yet — verdict not applied"
expect_no_out "FAIL"
rm -f "$r5/.sparkle/quality.md"

t "V16: a --task file's line is a measurement: the verdict applies (exit 1, FAIL lines)"
nospec_task "$r5/pr-task.md" "$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass')"
run_qp "$r5" --ref dev --task pr-task.md --verdict
expect_exit 1
expect_out "does not sparkle"
expect_row "FAIL${TAB}behaves-correctly${TAB}regression-safety${TAB}hollow"
expect_no_out "nothing measured"

t "V17: a skipped line is an evidence line too: the verdict applies"
nospec_task "$r5/pr-task.md" "$(L 'llm-security | enforce | context/lenses/llm-security.md | - | 0 | skipped — llm-surface: no')"
run_qp "$r5" --ref dev --task pr-task.md --verdict
expect_exit 1
expect_out "does not sparkle"
expect_no_out "nothing measured"

# === Bug-hunt regression cases ============================================
# Bug hunt 2026-11-06, area B. Each BUG-id was a defect, fixed and recorded in CHANGELOG.md;
# each case keeps the control beside it.

# --- BUG-152 ---------------------------------------------------------------------------
# The profile orders the metadata branch's task files by the newest commit that touched each,
# and used to give any file the log did not show the NEWEST rank. In a shallow clone
# (actions/checkout's default fetch-depth is 1) the log has one grafted root commit listing
# every file, so every task tied and the path decided: the alphabetically last task became
# "the newest reading". Here the really-newest task, a-new, failed regression-safety and the
# older z-old passed it: a full clone says below, a shallow one said met, and --verdict would
# have said the project sparkles. The script now refuses a shallow history (exit 2) and says
# how to fetch it in full.

mk_shallow_src() {
  local d s m r spec
  d=$(mk_repo profile-shallow)
  git -C "$d" branch -M meta
  mkdir -p "$d/.sparkle/tasks"
  for spec in "z-old 0 pass" "a-new 3 fail"; do
    read -r s m r <<< "$spec"
    printf '# %s\n\n## Trust Ledger\n\n- phase: 1\n  quality:   # dimension | mode | checker | measured | threshold | result\n    - regression-safety | enforce | agents/build-verifier-agent.md | %s | 0 | %s\n  quality_off_by_default: 36\n  phase_gate: {verdict: approved}\n' \
      "$s" "$m" "$r" > "$d/.sparkle/tasks/$s.md"
    { git -C "$d" add -A; git -C "$d" commit -qm "close $s"; } >/dev/null 2>&1
  done
  printf '%s' "$d"
}

t "BUG-152: a shallow clone is refused (exit 2), saying the metadata branch's full history is needed"
  src=$(mk_shallow_src)
  shallow=$(mktemp -d "$TEST_TMP/shallow.XXXXXX")
  git -C "$shallow" init -q
  git -C "$shallow" fetch -q --depth 1 "$src" meta:meta 2>/dev/null
  if [ "$(git -C "$shallow" rev-parse --is-shallow-repository)" != true ]; then
    STATUS=1 OUTPUT="fixture: the fetch did not make a shallow repository"; expect_exit 0
  fi
  run_qp "$shallow" --ref meta --rows
  expect_exit 2
  expect_out "full history of the metadata branch"
  expect_out "git fetch --unshallow"
  expect_no_out "z-old:phase-1"

t "BUG-152 control: with the full history the newest task's reading counts"
  src=$(mk_shallow_src)
  run_qp "$src" --ref meta --rows
  expect_exit 0
  expect_out "regression-safety${TAB}enforce${TAB}below${TAB}0.00${TAB}3${TAB}0${TAB}-${TAB}a-new:phase-1"

# === Gaps, cheapest to close first (ROADMAP.md Phase 87 Wave 4; design record docs/quality-programme-design.md § Gaps ordered by cost to close) ========
# Every chosen dimension that is below or hollow gets a gap row, after the family blocks, in
# the order closing it costs: rerun (hollow, a checker exists) < fix (below on a count or a
# yes/no; fewest findings first) < raise (below on a ratio) < build (nothing can read it: no
# checker, or hollow by design). Inside a rung: fewest findings, then the higher distance, then
# id. The fixture below puts two or more dimensions on every rung, so each tie-break decides
# something; met and not-applied dimensions are its controls.

gap_quality() { # gap_quality <file> -- the gap fixture's topology; the rest of the defaults off
  local id
  { printf '# Quality\n\n```yaml\ndimensions:\n'
    for id in functional-completeness resource-use fault-tolerance operability structure-drift \
              documentation-accuracy process-integrity testability; do
      printf '  - id: %s\n    mode: off\n' "$id"
    done
    printf '  - id: readability-complexity\n    mode: advise\n    threshold: "2"\n'
    printf '  - id: code-smells\n    mode: advise\n    threshold: "4"\n'
    printf '  - id: latency\n    mode: advise\n'
    printf '  - id: diff-coverage\n    mode: advise\n'
    printf '  - id: naming-glossary\n    mode: advise\n    cadence: release\n'
    printf '  - id: usability\n    mode: advise\n'
    printf '```\n'
  } > "$1"
}

GT="$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass')
$(L 'llm-security | enforce | context/lenses/llm-security.md | - | 0 | skipped — llm-surface: no')
$(L 'readability-complexity | advise | context/lenses/readability-complexity.md | 3 | 0 | fail')
$(L 'api-security | enforce | context/lenses/api-security.md | 1 | 0 | fail')
$(L 'code-security | enforce | context/lenses/code-security.md | 1 | 0 | fail')
$(L 'test-effectiveness | enforce | scripts/adversarial-guard.sh | no | yes | fail')
$(L 'code-smells | advise | context/lenses/code-smells.md | 9 | 0 | fail')
$(L 'latency | advise | scripts/latency-apdex.sh | 0.80 | 0.85 | fail')
$(L 'diff-coverage | advise | scripts/diff-coverage.sh | 0.40 | 0.8 | fail')"

rg=$(mk_repo gaps)
mkdir -p "$rg/.sparkle"
gap_quality "$rg/.sparkle/quality.md"
git -C "$rg" add -A && git -C "$rg" commit -qm "quality.md"
git -C "$rg" checkout -q -b dev
mkdir -p "$rg/.sparkle/tasks"
nospec_task "$rg/.sparkle/tasks/task-g.md" "$GT"
git -C "$rg" add -A && git -C "$rg" commit -qm "task-g"
git -C "$rg" checkout -q -
run_qp "$rg" --ref dev --rows
GROWS="$OUTPUT"
gap_ids() { printf '%s\n' "$OUTPUT" | awk -F'\t' '$1=="gap"{printf "%s ", $3}'; }

t "G0: the gap fixture prints, and its gap rows come after every family block"
expect_exit 0
last_other=$(printf '%s\n' "$GROWS" | awk -F'\t' '$1!="gap"{n=NR} END{print n}')
first_gap=$(printf '%s\n' "$GROWS" | awk -F'\t' '$1=="gap"{print NR; exit}')
if [ -n "$first_gap" ] && [ "$first_gap" -gt "$last_other" ]; then _ok; else _no "gap rows are not after the family blocks" "$GROWS"; fi

t "G1: the whole order: rerun, then fix (fewest findings, then nearest, then id), then raise (nearest first), then build (by id)"
GORDER="observability regression-safety readability-complexity api-security code-security test-effectiveness code-smells latency diff-coverage naming-glossary usability "
if [ "$(gap_ids)" = "$GORDER" ]; then _ok; else _no "gap order: $(gap_ids)" "$GROWS"; fi

t "G2 rerun: a hollow dimension whose checker exists is re-run, with no findings and no distance"
expect_row "gap${TAB}stays-up${TAB}observability${TAB}enforce${TAB}hollow${TAB}rerun${TAB}-${TAB}-"
expect_row "gap${TAB}behaves-correctly${TAB}regression-safety${TAB}enforce${TAB}hollow${TAB}rerun${TAB}-${TAB}-"

t "G3 fix: a below count names its findings over today's target (9 against 4 is 5); a yes/no is one"
expect_row "gap${TAB}easy-to-change${TAB}code-smells${TAB}advise${TAB}below${TAB}fix${TAB}5${TAB}0.44"
expect_row "gap${TAB}easy-to-change${TAB}readability-complexity${TAB}advise${TAB}below${TAB}fix${TAB}1${TAB}0.66"
expect_row "gap${TAB}evidence-quality${TAB}test-effectiveness${TAB}enforce${TAB}below${TAB}fix${TAB}1${TAB}0.00"

t "G4 raise: a below ratio is raised, with its distance and no count"
expect_row "gap${TAB}performs-and-scales${TAB}latency${TAB}advise${TAB}below${TAB}raise${TAB}-${TAB}0.94"
expect_row "gap${TAB}evidence-quality${TAB}diff-coverage${TAB}advise${TAB}below${TAB}raise${TAB}-${TAB}0.50"

t "G5 build: no checker in the registry, or hollow by design (a release cadence), is built first"
expect_row "gap${TAB}usable-by-people${TAB}usability${TAB}advise${TAB}hollow${TAB}build${TAB}-${TAB}-"
expect_row "gap${TAB}easy-to-change${TAB}naming-glossary${TAB}advise${TAB}hollow${TAB}build${TAB}-${TAB}-"

t "G6 tie-break: fewer findings beat a higher distance (code-smells, 5 at 0.44, after api-security, 1 at 0.00)"
case "$(gap_ids)" in *"api-security code-security test-effectiveness code-smells "*) _ok ;; *) _no "code-smells is not after the 1-finding gaps: $(gap_ids)" ;; esac

t "G7 tie-break: on equal findings, the nearer target first (readability-complexity at 0.66 before api-security at 0.00)"
case "$(gap_ids)" in *"readability-complexity api-security "*) _ok ;; *) _no "the distance tie-break: $(gap_ids)" ;; esac

t "G8 tie-break: on equal findings and distance, by id (api-security, code-security, test-effectiveness)"
case "$(gap_ids)" in *"api-security code-security test-effectiveness "*) _ok ;; *) _no "the id tie-break: $(gap_ids)" ;; esac

t "G9 controls: a met dimension and one that did not apply lately are not gaps"
expect_no_out "gap${TAB}behaves-correctly${TAB}functional-correctness${TAB}"
expect_no_out "gap${TAB}protects-people-and-data${TAB}llm-security${TAB}"

t "G10: same input, byte-identical gap rows"
run_qp "$rg" --ref dev --rows
if [ "$OUTPUT" = "$GROWS" ]; then _ok; else _no "second run differs"; fi

t "G11: the text table lists the gaps in the same order, in words"
run_qp "$rg" --ref dev
expect_exit 0
expect_out "GAPS, CHEAPEST TO CLOSE FIRST"
expect_out "| observability | stays-up | enforce | hollow | re-run its checker | - | no reading |"
expect_out "| code-smells | easy-to-change | advise | below | fix 5 finding(s) over the target | 0.44 | measured 9, target 4 |"
expect_out "| test-effectiveness | evidence-quality | enforce | below | fix the one failing check | 0.00 | measured no, target yes |"
expect_out "| latency | performs-and-scales | advise | below | raise it to the target | 0.94 | measured 0.80, target 0.85 |"
expect_out "| usability | usable-by-people | advise | hollow | build a checker: nothing reads it yet | - | no reading |"
tids=$(printf '%s\n' "$OUTPUT" | awk '/^GAPS, CHEAPEST/{g=1; next} /^DOES NOT APPLY/{g=0} g && /^\| [a-z]/{printf "%s ", $2}')
if [ "$tids" = "$GORDER" ]; then _ok; else _no "text gap order: $tids" "$OUTPUT"; fi
if printf '%s\n' "$OUTPUT" | grep -Eq '[0-9]+ (of|/) [0-9]+'; then _no "a count of dimensions appears" "$OUTPUT"; else _ok; fi

t "G12 control: --verdict is unchanged by the gap order: exit 1, its FAIL lines in registry order"
run_qp "$rg" --ref dev --verdict
expect_exit 1
vids=$(printf '%s\n' "$OUTPUT" | awk -F'\t' '$1=="FAIL"{printf "%s ", $3}')
rids=$(printf '%s\n' "$GROWS" | awk -F'\t' '$1=="dimension" && $4=="enforce" && ($5=="below" || $5=="hollow"){printf "%s ", $3}')
if [ -n "$vids" ] && [ "$vids" = "$rids" ]; then _ok; else _no "verdict order '$vids' is not registry order '$rids'"; fi
expect_no_out "gap${TAB}"
expect_no_out "GAPS"

t "G13 control: gaps on advise dimensions only leave the verdict at 0, and the table still lists them"
only_fc_quality "$rg/.sparkle/quality.md" enforce "  - id: usability
    mode: advise"
run_qp "$rg" --ref dev --verdict
expect_exit 0
expect_out "sparkles"
run_qp "$rg" --ref dev
expect_out "| usability | usable-by-people | advise | hollow | build a checker: nothing reads it yet | - | no reading |"

t "G14: no gap at all says so"
only_fc_quality "$rg/.sparkle/quality.md" enforce
run_qp "$rg" --ref dev
expect_out "No gaps: every chosen dimension that applies is at its target, with a fresh reading."
run_qp "$rg" --ref dev --rows
expect_no_out "gap${TAB}"

# CR-460 (bug hunt 2026-11-13): rung 1 (rerun) went to any hollow dimension whose registry lists a
# checker, but accessibility has no row in quality-evidence.sh's table, so re-running cannot close
# its gap. "Can be read" now comes from quality-evidence.sh --reads.
t "CR-460: a hollow dimension with a checker but no evidence row (accessibility) costs build, not rerun"
only_fc_quality "$rg/.sparkle/quality.md" enforce "  - id: accessibility
    mode: advise"
run_qp "$rg" --ref dev --rows
expect_row "gap${TAB}usable-by-people${TAB}accessibility${TAB}advise${TAB}hollow${TAB}build${TAB}-${TAB}-"
expect_no_out "${TAB}accessibility${TAB}advise${TAB}hollow${TAB}rerun"

t "CR-460 control: a hollow dimension the evidence table reads (interoperability) is still re-run"
only_fc_quality "$rg/.sparkle/quality.md" enforce "  - id: interoperability
    mode: advise"
run_qp "$rg" --ref dev --rows
expect_out "${TAB}interoperability${TAB}advise${TAB}hollow${TAB}rerun${TAB}-${TAB}-"

# === Bug hunt 2026-11-13 ======================================================================

# BUG-461: a task with no evidence line at all (a Scout design task, `steps: [spec, close]`, or a
# task file put on the branch before its build) counted as a miss for every dimension. Two of
# them made every reading stale, and one turned a dimension that did not apply lately hollow.
# It is now passed over, as an all-skipped task is.
BH_TA="$(L 'code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass')
$(L 'llm-security | enforce | context/lenses/llm-security.md | - | 0 | skipped — llm-surface: no')"
BH_TB="$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass')"

# bh_repo <kind>... -- R461: dev holds task-a (code-security 0, llm-security skipped), then one
# task per <kind>: `design` (no evidence line at all) or `other` (lines, none for those two).
bh_repo() {
  local k n=0
  R461=$(mk_repo bh461)
  git -C "$R461" checkout -qb dev
  mkdir -p "$R461/.sparkle/tasks"
  ledger_task "$R461/.sparkle/tasks/task-a.md" "1|$BH_TA"
  git -C "$R461" add -A && git -C "$R461" commit -qm "task-a"
  for k in "$@"; do
    n=$((n + 1))
    case "$k" in
      design) printf '# Task\n\n## Specification\n\nWhich queue?\n\n## Decision\n\nRedis streams.\n\n## Trust Ledger\n\n' \
                > "$R461/.sparkle/tasks/later-$n.md" ;;
      other) ledger_task "$R461/.sparkle/tasks/later-$n.md" "1|$BH_TB" ;;
    esac
    git -C "$R461" add -A && git -C "$R461" commit -qm "later-$n"
  done
  git -C "$R461" checkout -q -
}

t "BUG-461: two later design tasks (no evidence line at all) leave code-security's reading fresh"
bh_repo design design
OUTPUT=$(cd "$R461" && bash "$QP" --ref dev --rows 2>&1); STATUS=$?
expect_exit 0
expect_row "dimension${TAB}protects-people-and-data${TAB}code-security${TAB}enforce${TAB}met${TAB}1.00${TAB}"

t "BUG-461: one later design task leaves llm-security 'did not apply lately'"
bh_repo design
OUTPUT=$(cd "$R461" && bash "$QP" --ref dev --rows 2>&1); STATUS=$?
expect_row "dimension${TAB}protects-people-and-data${TAB}llm-security${TAB}enforce${TAB}not-applied${TAB}"

t "BUG-461 control: two later BUILT tasks with no code-security line still make it stale"
bh_repo other other
OUTPUT=$(cd "$R461" && bash "$QP" --ref dev --rows 2>&1); STATUS=$?
expect_row "dimension${TAB}protects-people-and-data${TAB}code-security${TAB}enforce${TAB}hollow${TAB}"
expect_out "stale: 2 later task(s) recorded no reading"

# BUG-462: the `threshold` check accepts a ratio target written `.8`, and quality-evidence compares it as a number,
# but the profile's distance() took only ^[0-9]+([.][0-9]+)?$ and read the met dimension as
# hollow, "the reading '0.92' is not a number".
# dc_repo <threshold> <measured> -- R462: quality.md enforces diff-coverage at <threshold>; dev
# holds one task whose line measured <measured> and passed.
dc_repo() {
  R462=$(mk_repo bh462)
  mkdir -p "$R462/.sparkle"
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: diff-coverage\n    mode: enforce\n    threshold: "%s"\n```\n' "$1" > "$R462/.sparkle/quality.md"
  git -C "$R462" checkout -qb dev
  mkdir -p "$R462/.sparkle/tasks"
  ledger_task "$R462/.sparkle/tasks/t.md" "1|$(L "diff-coverage | enforce | scripts/diff-coverage.sh | $2 | $1 | pass")"
  git -C "$R462" add .sparkle/tasks && git -C "$R462" commit -qm "t"
  git -C "$R462" checkout -q -
}

t "BUG-462: a ratio target the threshold check accepts as '.8' is read as a number: 0.92 against it is met"
dc_repo .8 0.92
OUTPUT=$(cd "$R462" && bash "$QP" --ref dev --rows 2>&1); STATUS=$?
expect_row "dimension${TAB}evidence-quality${TAB}diff-coverage${TAB}enforce${TAB}met${TAB}1.00${TAB}0.92${TAB}"

t "BUG-462: every ratio form the threshold check accepts gives distance 1.00 for a reading equal to it"
for thr in 0 0.8 .8 1 1.0 0.85; do
  dc_repo "$thr" "$thr"
  run_cmd bash "$REPO_ROOT/scripts/quality-topology-check.sh" "$R462/.sparkle/quality.md"
  expect_exit 0
  OUTPUT=$(cd "$R462" && bash "$QP" --ref dev --rows 2>&1); STATUS=$?
  expect_row "dimension${TAB}evidence-quality${TAB}diff-coverage${TAB}enforce${TAB}met${TAB}1.00${TAB}"
done

t "BUG-462 control: threshold 0.8 with 0.92 is met, as before"
dc_repo 0.8 0.92
OUTPUT=$(cd "$R462" && bash "$QP" --ref dev --rows 2>&1); STATUS=$?
expect_row "dimension${TAB}evidence-quality${TAB}diff-coverage${TAB}enforce${TAB}met${TAB}1.00${TAB}0.92${TAB}"
