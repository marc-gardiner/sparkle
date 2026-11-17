#!/usr/bin/env bash
# Tests for scripts/scout-graph-check.sh (ROADMAP.md Phase 89 — the gate on Scout's graph).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT_DIR="$(cd "$(dirname "$ASSERT")/../.." && pwd)"
GUARD="$ROOT_DIR/scripts/scout-graph-check.sh"
MEASURE="$ROOT_DIR/scripts/scout-measure.sh"

# mk_project — a repo with two source files and a test, so measurements are real.
mk_project() {
  local r
  r=$(mk_repo)
  mkdir -p "$r/src" "$r/tests" "$r/.sparkle/roadmap"
  printf '%s\n' "export function login() {}" > "$r/src/login.ts"
  printf '%s\n' "import { login } from './login'" > "$r/src/app.ts"
  printf '%s\n' "import { login } from '../src/login'" > "$r/tests/login.test.ts"
  printf '%s\n' "export function session() {}" > "$r/src/session.ts"
  git -C "$r" add -A && git -C "$r" commit -qm "project"
  printf '%s' "$r"
}

# measured <repo> <file>... — "tokens dependents tests" the way the gate will see them.
measured() {
  local r="$1"; shift
  bash "$MEASURE" --root "$r" "$@" | awk -F '\t' '$1 == "total" { print $2, $3, $4 }'
}

# task <slug> <blocked_by> <files> <repo> [model] [est] — one well-formed entry
# whose measured fields are the real ones. It keeps every step and drops none, with
# spec kept. A case changes that with T_STEPS and T_DROPPED set in front of
# the call: T_DROPPED='[spec: tiny]' T_STEPS='[...]' task ... T_REPRO adds a `repro:` line.
ALL_STEPS='spec, build, tests-first, verifier, standards, adversarial, verify, close'
task() {
  local slug="$1" blocked="$2" files="$3" r="$4" model="${5:-sonnet}" est="${6:-50000}"
  local list=() t d c
  IFS=',' read -r -a list <<< "$(printf '%s' "$files" | tr -d '[] ')"
  read -r t d c < <(measured "$r" "${list[@]}")
  printf '  - slug: %s\n    type: %s\n    goal: do the %s thing\n    covers: %s\n    blocked_by: %s\n' "$slug" "${T_TYPE:-feat}" "$slug" "${T_COVERS:-[]}" "$blocked"
  printf '    steps: %s\n    dropped: %s\n' "${T_STEPS:-[$ALL_STEPS]}" "${T_DROPPED:-[]}"
  printf '    model: %s\n    effort: medium\n    est_context_tokens: %s\n    files: %s\n' "$model" "$est" "$files"
  printf '    measured_tokens: %s\n    dependents: %s\n    covering_tests: %s\n    design_questions: 0\n' "$t" "$d" "$c"
  [ -z "${T_REPRO:-}" ] || printf '    repro: %s\n' "$T_REPRO"
}

# graph <repo> <body> — writes the feature file and prints its path. G_SC_BEFORE and G_SC_AFTER
# are the text of a `success_criteria:` block placed before or after `tasks:` (none by default).
graph() {
  local f="$1/.sparkle/roadmap/sign-in.md"
  { printf -- '---\nversion: next\nstatus: planned\n'; printf '%s' "${G_SC_BEFORE:-}"; printf 'tasks:\n'; printf '%s' "$2"; printf '%s' "${G_SC_AFTER:-}"; printf -- 'created: 2026-10-29\n---\n\n# Sign in\n'; } > "$f"
  printf '%s' "$f"
}

r=$(mk_project)
GOOD="$(task login-form '[]' '[src/login.ts]' "$r")
$(task session-store '[login-form]' '[src/session.ts, src/app.ts]' "$r")
"

t "a well-formed two-task graph passes"
f=$(graph "$r" "$GOOD")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "VERDICT: PASS"

t "tasks: a file with no tasks list fails"
f=$(graph "$r" "")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  tasks"

t "shape: an unreadable line inside the list fails"
f=$(graph "$r" "$GOOD      stray indentation
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  shape"

t "fields: a missing field fails and names the field"
f=$(graph "$r" "$(printf '%s\n' "$GOOD" | grep -v 'design_questions' )
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "missing 'design_questions'"

t "fields: an unknown field fails (a typo is not silently ignored)"
f=$(graph "$r" "$GOOD    complexity: 3
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "unknown field 'complexity'"

t "values: haiku is not a legal model"
f=$(graph "$r" "$(printf '%s' "$GOOD" | awk '!d && sub(/model: sonnet/, "model: haiku") { d = 1 } 1')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "model 'haiku' is not one of: sonnet, opus"

t "values: a non-numeric estimate fails"
f=$(graph "$r" "$(printf '%s' "$GOOD" | awk '!d && sub(/est_context_tokens: 50000/, "est_context_tokens: lots") { d = 1 } 1')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "est_context_tokens 'lots' is not a whole number"

t "values: an uppercase slug fails"
f=$(graph "$r" "$(printf '%s' "$GOOD" | sed 's/slug: login-form/slug: Login-Form/')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "slug 'Login-Form' must be [a-z0-9-]"

t "fields: a task with no type fails and names the field (an old graph written before item 9)"
f=$(graph "$r" "$(printf '%s\n' "$GOOD" | grep -v '    type: ')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "missing 'type'"

t "values: a type outside the set fails, naming the set (feature is not a type: it named the old branch)"
f=$(graph "$r" "$(printf '%s' "$GOOD" | awk '!d && sub(/type: feat/, "type: feature") { d = 1 } 1')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "type 'feature' is not one of: feat, fix, refactor, perf, docs, test, build, ci, chore"

t "values: every word in the set is a legal type (control)"
for ty in feat fix refactor perf docs test build ci chore; do
  f=$(graph "$r" "$(T_TYPE=$ty task login-form '[]' '[src/login.ts]' "$r")
")
  run_guard --root "$r" "$f"
  expect_exit 0
done

t "tasks (INFO-C2): a graph saved with CRLF line endings reads as the same graph"
f=$(graph "$r" "$GOOD")
sed -i 's/$/\r/' "$f"
run_guard --root "$r" "$f"
expect_exit 0
expect_out "VERDICT: PASS"
expect_no_out "no frontmatter"

t "slugs: two tasks with one slug fail"
f=$(graph "$r" "$GOOD$(task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  slugs"

t "blocked-by: blocked_by naming a task not in the file fails"
f=$(graph "$r" "$(task login-form '[ghost-task]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "'ghost-task', which is not a task in this file"

t "loop: a task blocked by itself fails"
f=$(graph "$r" "$(task login-form '[login-form]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "blocked by itself"

t "loop: a three-task loop fails and names every task on it"
f=$(graph "$r" "$(task a-task '[c-task]' '[src/login.ts]' "$r")
$(task b-task '[a-task]' '[src/login.ts]' "$r")
$(task c-task '[b-task]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  loop"
for s in a-task b-task c-task; do
  t "loop: the loop report names $s"
  expect_out "$s"
done

t "loop: a diamond (two paths to one task) is not a loop"
f=$(graph "$r" "$(task a-task '[]' '[src/login.ts]' "$r")
$(task b-task '[a-task]' '[src/login.ts]' "$r")
$(task c-task '[a-task]' '[src/login.ts]' "$r")
$(task d-task '[b-task, c-task]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 0

t "budget: an estimate over the default 400000 budget fails"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" sonnet 400001)
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "over the sonnet budget of 400000"

t "budget: an estimate of exactly 400000 passes"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" sonnet 400000)
")
run_guard --root "$r" "$f"
expect_exit 0

# origin_cfg <repo> <config-line>... -- commits a .sparkle/sparkle-config.md holding the lines on
# the checked-out branch and makes that branch origin/HEAD, where the budget check reads its budgets (docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD).
origin_cfg() {
  local r="$1"; shift
  mkdir -p "$r/.sparkle"
  printf '%s\n' "$@" > "$r/.sparkle/sparkle-config.md"
  git -C "$r" add .sparkle/sparkle-config.md && git -C "$r" commit -qm "config"
  set_origin_head "$r" "$(git -C "$r" symbolic-ref --short HEAD)"
}

t "budget: context_budget_opus in origin/HEAD's sparkle-config.md sets the opus budget"
rb=$(mk_project)
origin_cfg "$rb" "## Scout" "" "- **context_budget_opus**: 100000"
f=$(graph "$rb" "$(task login-form '[]' '[src/login.ts]' "$rb" opus 150000)
")
run_guard --root "$rb" "$f"
expect_exit 1
expect_out "over the opus budget of 100000"
t "budget: the opus key leaves the sonnet budget at its default"
f=$(graph "$rb" "$(task login-form '[]' '[src/login.ts]' "$rb" sonnet 150000)
")
run_guard --root "$rb" "$f"
expect_exit 0

t "floor: an estimate under the measured size fails"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" sonnet 1)
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  floor"

t "measured: a hand-typed measurement fails"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" | sed 's/measured_tokens: .*/measured_tokens: 7/')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "measured_tokens is 7, but scout-measure.sh reports"

t "measured: a file that grew after Scout measured it fails"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r")
")
printf '%s\n' "// a much longer file now, well past the old size of the original line" >> "$r/src/login.ts"
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  measured"

t "measured: numbers from scout-measure.sh for a new file under a golden-tested folder pass, and a typed 0 fails"
rg=$(mk_repo)
mkdir -p "$rg/src/render" "$rg/tests" "$rg/.sparkle/roadmap"
printf '%s
' "export const a = 1" > "$rg/src/render/alpha.ts"
printf '%s
' "// golden: every file under src/render" > "$rg/tests/golden.test.ts"
git -C "$rg" add -A && git -C "$rg" commit -qm "golden fixture"
f=$(graph "$rg" "$(task login-form '[]' '[src/render/beta.ts]' "$rg")
")
run_guard --root "$rg" "$f"
expect_exit 0
f=$(graph "$rg" "$(task login-form '[]' '[src/render/beta.ts]' "$rg" | sed 's/covering_tests: .*/covering_tests: 0/')
")
run_guard --root "$rg" "$f"
expect_exit 1
expect_out "covering_tests is 0, but scout-measure.sh reports 1"

t "--drift reports the change and still exits 0"
run_guard --root "$r" --drift login-form "$f"
expect_exit 0
expect_out "drift: login-form"
expect_out "report only"

t "--drift with an unknown slug is a usage error"
run_guard --root "$r" --drift nobody "$f"
expect_exit 2

t "there is no override flag"
run_guard --root "$r" --force "$f"
expect_exit 2
expect_out "no override flags"

t "a missing graph file is a usage error"
run_guard --root "$r" "$r/.sparkle/roadmap/none.md"
expect_exit 2

# --- the step list (ROADMAP.md Phase 100) ---
#
# Each case below is a regression test: take the rule it names out of the script and
# the case goes red. That was checked by hand when the rules were added (each rule's
# fail line turned into a no-op in a throwaway copy, one at a time, and the cases run).

# one <entry> — a graph holding just that entry.
one() { graph "$r" "$1
"; }

# without <step>... — ALL_STEPS minus the named steps, as an inline list.
without() {
  local out="" s drop
  for s in ${ALL_STEPS//,/ }; do
    for drop in "$@"; do [ "$s" = "$drop" ] && continue 2; done
    out="${out:+$out, }$s"
  done
  printf '[%s]' "$out"
}

t "a one-task graph that keeps every step and drops none passes (the shape a request with no graph gets)"
f=$(one "$(task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "VERDICT: PASS"

t "a task that drops spec, with a reason, passes"
f=$(one "$(T_STEPS="$(without spec)" T_DROPPED='[spec: one file, no open question]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_no_out "DROPPED QUALITY STEP"

t "a reason may contain commas"
f=$(one "$(T_STEPS="$(without spec)" T_DROPPED='[spec: tiny, one file, no new behaviour]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0

t "fields: a task with no steps field fails and names the field (an old graph written before Phase 100)"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" | grep -v '^    steps:')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "missing 'steps'"

t "fields: a task with no dropped field fails and names the field"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" | grep -v '^    dropped:')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "missing 'dropped'"

t "steps: a step outside the closed set fails (steps)"
f=$(one "$(T_STEPS='[spec, build, tests-first, verifier, standards, adversarial, verify, close, deploy]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  steps"
expect_out "'deploy', which is not a step"

t "steps: a step outside the closed set fails (dropped)"
f=$(one "$(T_STEPS="$(without verify)" T_DROPPED='[verify: no UI; deploy: not needed]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "dropped has 'deploy', which is not a step"

t "steps: a step listed twice fails"
f=$(one "$(T_STEPS='[spec, spec, build, tests-first, verifier, standards, adversarial, verify, close]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "'spec' is listed twice"

t "steps: a step both kept and dropped fails"
f=$(one "$(T_DROPPED='[verify: not needed]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "'verify' is both kept"

t "steps: steps that is not an inline list fails"
f=$(one "$(T_STEPS='spec, build' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "steps must be an inline list"

t "reason: a dropped step with no reason fails and names the step"
f=$(one "$(T_STEPS="$(without spec verify)" T_DROPPED='[spec: tiny; verify]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  reason"
expect_out "drops 'verify' with no reason"

t "reason: an empty reason after the colon is no reason"
f=$(one "$(T_STEPS="$(without spec verify)" T_DROPPED='[spec: tiny; verify:   ]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "drops 'verify' with no reason"

t "quality-reason: a dropped quality step with no reason fails as the quality-reason check, not the reason check"
f=$(one "$(T_STEPS="$(without adversarial)" T_DROPPED='[adversarial]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  quality-reason"
expect_out "drops the quality step 'adversarial' with no reason"
expect_no_out "FAIL  reason"

t "quality-reason: every quality step is covered, not only the first"
for q in tests-first verifier standards adversarial; do
  f=$(one "$(T_STEPS="$(without $q)" T_DROPPED="[$q:]" task login-form '[]' '[src/login.ts]' "$r")")
  run_guard --root "$r" "$f"
  expect_exit 1
  expect_out "quality step '$q' with no reason"
done

t "quality-reason: a dropped quality step WITH a reason passes, and the gate prints it as a note to approve"
f=$(one "$(T_STEPS="$(without adversarial)" T_DROPPED='[adversarial: a rename, nothing to mutate]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "note  DROPPED QUALITY STEP  login-form  adversarial  a rename, nothing to mutate"

t "quality-reason: a failing graph prints no approval note (a failing graph is never shown)"
f=$(one "$(T_STEPS="$(without adversarial verifier)" T_DROPPED='[adversarial: a rename; verifier]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_no_out "DROPPED QUALITY STEP"

t "accounted: a step in neither list fails (a silent drop)"
f=$(one "$(T_STEPS="$(without verifier)" task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  accounted"
expect_out "'verifier' is in neither steps nor dropped"

t "accounted: dropped entries joined with commas swallow the second one, and the gate says so"
f=$(one "$(T_STEPS="$(without spec verify)" T_DROPPED='[spec: tiny, verify: none]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "'verify' is in neither steps nor dropped"
expect_out "not ','"

t "needs-build: a quality step kept while build is dropped fails"
f=$(one "$(T_STEPS="$(without spec build)" T_DROPPED='[spec: docs only; build: docs only]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  needs-build"
expect_out "keeps the quality step 'tests-first' but drops build"

t "needs-build: dropping build takes the quality steps with it, with no reasons of their own"
f=$(one "$(T_STEPS='[verify, close]' T_DROPPED='[spec: docs only; build: docs only]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_no_out "DROPPED QUALITY STEP"

t "needs-build: build dropped with no reason is still the reason check"
f=$(one "$(T_STEPS='[verify, close]' T_DROPPED='[spec: docs only; build]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "drops 'build' with no reason"

t "needs-build: with build dropped, a quality step listed in dropped without a reason is not a second failure"
f=$(one "$(T_STEPS='[verify, close]' T_DROPPED='[spec: docs only; build: docs only; verifier]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0

# The criteria check: every success criterion is covered, and every `covers` names a real one. The feature
# file's `success_criteria:` list sits before or after `tasks:`; with no list, every covers is [].
SC2=$'success_criteria:\n  - SC-1: A visitor can sign in\n  - SC-2: A wrong password shows one error\n'

t "criteria: every criterion covered by some task passes"
f=$(G_SC_BEFORE="$SC2" graph "$r" "$(T_COVERS='[SC-1]' task login-form '[]' '[src/login.ts]' "$r")
$(T_COVERS='[SC-2]' task session-store '[login-form]' '[src/session.ts, src/app.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "VERDICT: PASS"
expect_no_out "FAIL  criteria "

t "criteria: the list after tasks: reads the same as the list before it"
f=$(G_SC_AFTER="$SC2" graph "$r" "$(T_COVERS='[SC-1, SC-2]' task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "VERDICT: PASS"

t "criteria: two tasks covering one criterion is allowed"
f=$(G_SC_BEFORE="$SC2" graph "$r" "$(T_COVERS='[SC-1, SC-2]' task login-form '[]' '[src/login.ts]' "$r")
$(T_COVERS='[SC-2]' task session-store '[login-form]' '[src/session.ts, src/app.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 0

t "criteria: a criterion no task covers fails and names it"
f=$(G_SC_BEFORE="$SC2" graph "$r" "$(T_COVERS='[SC-1]' task login-form '[]' '[src/login.ts]' "$r")
$(task session-store '[login-form]' '[src/session.ts, src/app.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  criteria        SC-2 is not covered by any task"
expect_no_out "SC-1 is not covered"

t "criteria: covers [] on every task, with a list in the file, leaves every criterion uncovered"
f=$(G_SC_BEFORE="$SC2" graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "SC-1 is not covered by any task"
expect_out "SC-2 is not covered by any task"

t "criteria: a covers entry that names no criterion fails and names the task and the id"
f=$(G_SC_BEFORE="$SC2" graph "$r" "$(T_COVERS='[SC-1, SC-2, SC-9]' task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  criteria        login-form: covers names 'SC-9', which is not in success_criteria"

t "criteria: a duplicate criterion id fails"
f=$(G_SC_BEFORE=$'success_criteria:\n  - SC-1: A visitor can sign in\n  - SC-1: Another sentence\n' graph "$r" "$(T_COVERS='[SC-1]' task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  criteria        SC-1 is listed twice in success_criteria"

t "criteria: covers naming a criterion, with no success_criteria in the file, fails"
f=$(graph "$r" "$(T_COVERS='[SC-1]' task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  criteria        login-form: covers names 'SC-1', but the file has no success_criteria"

t "criteria: covers [] with no success_criteria passes"
f=$(graph "$r" "$(T_COVERS='[]' task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "VERDICT: PASS"

t "criteria: a criterion line the gate cannot read fails"
f=$(G_SC_BEFORE=$'success_criteria:\n  - SC-1: A visitor can sign in\n  - a visitor can sign out\n' graph "$r" "$(T_COVERS='[SC-1]' task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  criteria        success_criteria line"
expect_out "cannot read '  - a visitor can sign out'"

t "criteria: a criterion with no text fails"
f=$(G_SC_BEFORE=$'success_criteria:\n  - SC-1:\n' graph "$r" "$(T_COVERS='[SC-1]' task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  criteria        SC-1 (line"
expect_out "has no text"

t "values: covers that is not an inline list fails"
f=$(graph "$r" "$(T_COVERS='SC-1' task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "covers must be an inline list"

t "fields: a task with no covers field fails and names the field"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" | grep -v '^    covers:')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "login-form: missing 'covers'"

t "steps: design is not a step any more, kept or dropped"
f=$(one "$(T_STEPS='[spec, design, build, tests-first, verifier, standards, adversarial, verify, close]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "steps has 'design', which is not a step"
f=$(one "$(T_STEPS="$(without spec)" T_DROPPED='[spec: tiny; design: no question]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "dropped has 'design', which is not a step"

t "fields: a task that still carries a route field fails (Phase 100 removed it; steps say which command starts the task)"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" | awk '{ print } /^    blocked_by:/ { print "    route: full" }')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "unknown field 'route'"

t "each task's dropped quality steps get their own note line"
f=$(graph "$r" "$(T_STEPS="$(without standards)" T_DROPPED='[standards: generated file only]' task login-form '[]' '[src/login.ts]' "$r")
$(T_STEPS="$(without verifier adversarial)" T_DROPPED='[verifier: no runnable surface; adversarial: nothing to mutate]' task session-store '[login-form]' '[src/session.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "DROPPED QUALITY STEP  login-form  standards  generated file only"
expect_out "DROPPED QUALITY STEP  session-store  verifier  no runnable surface"
expect_out "DROPPED QUALITY STEP  session-store  adversarial  nothing to mutate"

# --- the parallel check: max_parallel, how many tasks may be built at the same time ---------------------------
# A column-0 key beside `tasks:`: a positive whole number, written once; absent means 1.
# TWO is measured now: earlier cases changed files that $GOOD was measured against.

TWO="$(task login-form '[]' '[src/login.ts]' "$r")
$(task session-store '[login-form]' '[src/session.ts]' "$r")
"

t "parallel: no max_parallel passes and reads as 1, one task at a time"
f=$(one "$(task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "parallel  max_parallel 1 (not set: one task at a time)"
expect_no_out "FAIL  parallel "

t "parallel: max_parallel 3 passes and the gate says what it read"
f=$(G_SC_BEFORE=$'max_parallel: 3\n' graph "$r" "$TWO")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "parallel  max_parallel 3 (set in the file)"
expect_out "VERDICT: PASS"

t "parallel: the key reads the same after tasks: as before it"
f=$(G_SC_AFTER=$'max_parallel: 2\n' graph "$r" "$TWO")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "max_parallel 2 (set in the file)"

t "parallel: max_parallel 1 written out passes"
f=$(G_SC_BEFORE=$'max_parallel: 1\n' graph "$r" "$TWO")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "max_parallel 1 (set in the file)"

for bad in 0 -1 2.5 two 03 +2 ""; do
  t "parallel: max_parallel '$bad' is not a positive whole number and fails, naming the value"
  f=$(G_SC_BEFORE="max_parallel: $bad"$'\n' graph "$r" "$TWO")
  run_guard --root "$r" "$f"
  expect_exit 1
  expect_out "FAIL  parallel        max_parallel '$bad'"
  expect_no_out "approval  "
done

t "parallel: max_parallel written twice fails and names both lines"
f=$(G_SC_BEFORE=$'max_parallel: 2\n' G_SC_AFTER=$'max_parallel: 3\n' graph "$r" "$TWO")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  parallel        max_parallel is written 2 times"

t "parallel: max_parallel inside a task is an unknown field (it belongs to the graph, not a task)"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r")
    max_parallel: 2
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "unknown field 'max_parallel'"

# N2: a plan that allows several tasks at once is the human's to approve, even when nothing else
# needs a question. At 1 the silent-approval rule is what it was.

t "one task at max_parallel 2 needs approval, and the line says why"
f=$(G_SC_BEFORE=$'max_parallel: 2\n' one "$(task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "approval  required  max_parallel is 2"
expect_no_out "approval  silent"

t "one task at max_parallel 1 stays silent"
f=$(G_SC_BEFORE=$'max_parallel: 1\n' one "$(task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "approval  silent  one task, every quality step kept"

# --- the approval line (Phase 100, D4): is there anything left for a human to approve? ---

t "one task that keeps every step is silent -- nothing to approve"
f=$(one "$(task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "approval  silent  one task, every quality step kept"
expect_no_out "approval  required"

t "one task that drops spec (not quality steps) is still silent"
f=$(one "$(T_STEPS="$(without spec)" T_DROPPED='[spec: touches at most 3 files]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "approval  silent"

for q in tests-first verifier standards adversarial; do
  t "one task that drops the quality step '$q' needs approval, and its marked note is still printed"
  f=$(one "$(T_STEPS="$(without "$q")" T_DROPPED="[$q: for the test]" task login-form '[]' '[src/login.ts]' "$r")")
  run_guard --root "$r" "$f"
  expect_exit 0
  expect_out "approval  required  a quality step is dropped"
  expect_out "DROPPED QUALITY STEP  login-form  $q  for the test"
  expect_no_out "approval  silent"
done

t "one task that drops build takes the quality steps with it, so it needs approval"
f=$(one "$(T_STEPS='[verify, close]' T_DROPPED='[spec: docs only; build: docs only]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "approval  required  a quality step is dropped"

t "a graph of two tasks needs approval even when nothing is dropped"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r")
$(task session-store '[login-form]' '[src/session.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "approval  required  2 tasks"
expect_no_out "approval  silent"

t "the approval line appears once, after the notes and before the verdict"
f=$(one "$(T_STEPS="$(without adversarial)" T_DROPPED='[adversarial: a rename]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
n=$(printf '%s\n' "$OUTPUT" | grep -c '^approval  ')
if [ "$n" = 1 ]; then _ok; else _no "expected one approval line, got $n"; fi
ord=$(printf '%s\n' "$OUTPUT" | grep '^note \|^approval \|^VERDICT' | cut -c1-4 | tr '\n' ' ')
case "$ord" in "note appr VERD ") _ok ;; *) _no "wrong order: $ord" ;; esac

t "a failing graph prints no approval line (a failing graph is never shown, so there is nothing to approve or skip)"
f=$(one "$(T_STEPS="$(without verifier)" task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_no_out "approval  "

# --- a dropped verify needs the human too (ROADMAP.md Phase 101) ---
# /sparkle:close accepts the graph's reason for a dropped verify in place of a verify report,
# so the model that wrote the graph must not be able to waive it silently.

t "one task that drops verify needs approval, with a marked note carrying the reason"
f=$(one "$(T_STEPS="$(without verify)" T_DROPPED='[verify: docs only, nothing to run]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "approval  required  verify is dropped"
expect_out "DROPPED VERIFY  login-form  docs only, nothing to run"
expect_no_out "approval  silent"

t "a dropped verify with no reason fails (the reason check), and prints no approval line"
f=$(one "$(T_STEPS="$(without verify)" T_DROPPED='[verify]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  reason"
expect_no_out "approval  "

t "verify and a quality step both dropped -> required, and both notes are printed"
f=$(one "$(T_STEPS="$(without verify adversarial)" T_DROPPED='[verify: docs only; adversarial: a rename]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "approval  required"
expect_out "DROPPED VERIFY  login-form  docs only"
expect_out "DROPPED QUALITY STEP  login-form  adversarial  a rename"

t "dropping build does not drop verify; a task that drops both still prints the verify note"
f=$(one "$(T_STEPS='[close]' T_DROPPED='[spec: docs only; build: docs only; verify: nothing to run]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "DROPPED VERIFY  login-form  nothing to run"

t "a task that drops spec but keeps verify is still silent"
f=$(one "$(T_STEPS="$(without spec)" T_DROPPED='[spec: touches at most 3 files]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "approval  silent"
expect_no_out "DROPPED VERIFY"

t "two tasks, one dropping verify: the note names the task that dropped it"
f=$(graph "$r" "$(T_STEPS="$(without verify)" T_DROPPED='[verify: docs only]' task login-form '[]' '[src/login.ts]' "$r")
$(task session-store '[login-form]' '[src/session.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "DROPPED VERIFY  login-form  docs only"
expect_no_out "DROPPED VERIFY  session-store"

# --- the repro check: a failing test defines done (context/scout.md § Steps) ------------------------
# A task drops spec when a test that fails today defines done. It names the test in `repro:`,
# and keeps tests-first, whose failing-then-passing run commit-guard's tests-proven check checks. The 3-file
# reason stays ungated, and a task that keeps spec may carry repro: too.

REPRO_REASON='[spec: a failing test defines done, no open design question]'

t "a task that drops spec because a failing test defines done, naming the test, passes silently"
f=$(one "$(T_STEPS="$(without spec)" T_DROPPED="$REPRO_REASON" T_REPRO='[tests/login.test.ts]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "approval  silent"
expect_no_out "FAIL  repro "

t "the same reason with no repro: fails, naming the field to write"
f=$(one "$(T_STEPS="$(without spec)" T_DROPPED="$REPRO_REASON" task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  repro           login-form: drops spec because a failing test defines done, but names no test"
expect_no_out "approval"

t "the same reason with repro: [] fails -- an empty list names no test"
f=$(one "$(T_STEPS="$(without spec)" T_DROPPED="$REPRO_REASON" T_REPRO='[]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  repro           login-form: drops spec because a failing test defines done, but names no test"

t "the same reason with tests-first dropped fails -- tests-proven proves the test only when tests-first is kept"
f=$(one "$(T_STEPS="$(without spec tests-first)" T_DROPPED='[spec: a failing test defines done; tests-first: the test exists]' T_REPRO='[tests/login.test.ts]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  repro           login-form: drops spec because a failing test defines done, but drops tests-first"

t "a task that keeps spec may carry repro: anyway"
f=$(one "$(T_REPRO='[tests/login.test.ts]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_no_out "FAIL  repro "
expect_no_out "unknown field"

t "the 3-file reason stays ungated: no repro: needed"
f=$(one "$(T_STEPS="$(without spec)" T_DROPPED='[spec: touches at most 3 files, no open design question]' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 0
expect_no_out "FAIL  repro "

t "repro that is not an inline list fails the values check"
f=$(one "$(T_STEPS="$(without spec)" T_DROPPED="$REPRO_REASON" T_REPRO='tests/login.test.ts' task login-form '[]' '[src/login.ts]' "$r")")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "FAIL  values          login-form: repro must be an inline list"

t "an unknown field's message lists repro among the fields a task may carry"
f=$(one "$(task login-form '[]' '[src/login.ts]' "$r")
    complexity: 3")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "design_questions, repro"

# --- the quality check: the project's quality topology (ROADMAP.md Phase 87, Wave 2 item 7) ------------
# tests/quality/fixture-topologies.test.sh runs it on the Hello World fixture's two topologies.
# the quality check reads the quality.md on origin/HEAD, never the working tree's or the task branch's own
# copy (docs/quality-programme-design.md § Scout's G16 reads), as the budget check reads the budgets (docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD).

# qyaml <entries> -- a quality.md's text holding <entries> under `dimensions:`.
qyaml() { printf '# Quality\n\n```yaml\ndimensions:\n%s\n```\n' "$1"; }

# quality_repo <origin-entries|-> -- a fresh project whose branch is origin/HEAD, with a quality.md
# holding <origin-entries> committed there (none for -); then a task branch is checked out.
# Sets RQ and GQ, the task branch's one-task graph.
quality_repo() {
  RQ=$(mk_project)
  if [ "$1" != - ]; then
    qyaml "$1" > "$RQ/.sparkle/quality.md"
    git -C "$RQ" add .sparkle/quality.md && git -C "$RQ" commit -qm "quality"
  fi
  set_origin_head "$RQ" "$(git -C "$RQ" symbolic-ref --short HEAD)"
  git -C "$RQ" checkout -qb feat/login
  GQ=$(graph "$RQ" "$(task login-form '[]' '[src/login.ts]' "$RQ")
")
}

# branch_quality <repo> <entries> -- the task branch's own quality.md, committed there.
branch_quality() {
  qyaml "$2" > "$1/.sparkle/quality.md"
  git -C "$1" add .sparkle/quality.md && git -C "$1" commit -qm "my own quality.md"
}

ENF='  - id: availability-slo
    mode: enforce'
OFF='  - id: availability-slo
    mode: off'

t "quality: origin/HEAD's quality.md that passes its own check passes the gate"
  quality_repo "$OFF"
  run_guard --root "$RQ" "$GQ"
  expect_exit 0
  expect_no_out "FAIL  quality "
  expect_out "quality   read from origin/HEAD ("

t "quality: a dimension enforced with no checker fails the plan, with the topology check's `enforce` reason"
  quality_repo "$ENF"
  run_guard --root "$RQ" "$GQ"
  expect_exit 1
  expect_out "FAIL  quality         origin/HEAD ("
  expect_out "'s .sparkle/quality.md: enforce "
  expect_out "availability-slo"
  expect_out "not the graph"

t "quality: every problem in quality.md is its own `quality` line"
  quality_repo "$ENF
  - id: no-such-dimension
    mode: off"
  run_guard --root "$RQ" "$GQ"
  expect_exit 1
  expect_out "VERDICT: FAIL (2 problem(s))"

t "origin/HEAD's quality.md: a task branch that switches an enforced dimension off is judged by origin/HEAD's copy"
  quality_repo "$ENF"
  branch_quality "$RQ" "$OFF"
  qyaml "$OFF" > "$RQ/.sparkle/quality.md"
  run_guard --root "$RQ" "$GQ"
  expect_exit 1
  expect_out "quality.md: enforce "
  expect_out "availability-slo"
  expect_out "quality   read from origin/HEAD ("
  expect_no_out "VERDICT: PASS"

t "origin/HEAD's quality.md, control: the working tree's failing quality.md is not read when origin/HEAD's passes"
  quality_repo "$OFF"
  branch_quality "$RQ" "$ENF"
  qyaml "$ENF" > "$RQ/.sparkle/quality.md"
  run_guard --root "$RQ" "$GQ"
  expect_exit 0
  expect_no_out "FAIL  quality "
  expect_out "VERDICT: PASS"

t "origin/HEAD's quality.md: no quality.md on origin/HEAD is nothing to check, whatever the branch's copy says"
  quality_repo -
  branch_quality "$RQ" "$ENF"
  run_guard --root "$RQ" "$GQ"
  expect_exit 0
  expect_no_out "FAIL  quality         "
  expect_out "quality   none: origin/HEAD ("
  expect_out "has no .sparkle/quality.md, so the `quality` check has nothing to check"

t "origin/HEAD's quality.md: with no origin remote, the working tree's quality.md is read, as commit-guard's lenses-delivered check does"
  r2=$(mk_project)
  qyaml "$ENF" > "$r2/.sparkle/quality.md"
  run_guard --root "$r2" "$(graph "$r2" "$(task login-form '[]' '[src/login.ts]' "$r2")
")"
  expect_exit 1
  expect_out "FAIL  quality         $r2/.sparkle/quality.md: enforce "
  expect_out "availability-slo"
  expect_out "quality   the working tree's $r2/.sparkle/quality.md: there is no origin remote"

t "origin/HEAD's quality.md: with no origin remote and no quality.md, there is nothing to check"
  r2=$(mk_project)
  run_guard --root "$r2" "$(graph "$r2" "$(task login-form '[]' '[src/login.ts]' "$r2")
")"
  expect_exit 0
  expect_out "quality   none: there is no origin remote, and the working tree has no .sparkle/quality.md"

# An origin remote with no origin/HEAD. The task's model is not one the budget check knows, so the budget check reads no
# budget (and does not stop first): the exit 2 here is the quality check's own.
rnh=$(mk_project)
git -C "$rnh" remote add origin "https://example.invalid/project.git"
qyaml "$OFF" > "$rnh/.sparkle/quality.md"
GNH=$(graph "$rnh" "$(task login-form '[]' '[src/login.ts]' "$rnh" gpt)
")

t "origin/HEAD's quality.md: an origin remote with no origin/HEAD stops the quality check with exit 2 and the fix"
  run_guard --root "$rnh" "$GNH"
  expect_exit 2
  expect_out "origin/HEAD is not set, so the quality rules cannot be read from the default branch"
  expect_out "git remote set-head origin --auto"
  expect_no_out "VERDICT"

t "quality: drift mode does not read the topology"
  run_guard --root "$rnh" --drift login-form "$GNH"
  expect_exit 0
  expect_no_out "FAIL  quality "
  expect_no_out "quality   "

t "origin/HEAD's quality.md: a real clone of a bare origin: origin/HEAD's copy is read, not the working tree's"
  rsrc=$(mk_project)
  qyaml "$ENF" > "$rsrc/.sparkle/quality.md"
  git -C "$rsrc" add .sparkle/quality.md && git -C "$rsrc" commit -qm "quality"
  bare=$(mktemp -d "$TEST_TMP/origin.XXXXXX")
  git clone -q --bare "$rsrc" "$bare/project.git"
  rcl=$(mktemp -d "$TEST_TMP/clone.XXXXXX")
  git clone -q "$bare/project.git" "$rcl/work"
  rcl="$rcl/work"
  mkdir -p "$rcl/.sparkle/roadmap"
  git -C "$rcl" checkout -qb feat/login
  qyaml "$OFF" > "$rcl/.sparkle/quality.md"
  run_guard --root "$rcl" "$(graph "$rcl" "$(task login-form '[]' '[src/login.ts]' "$rcl")
")"
  expect_exit 1
  expect_out "quality.md: enforce "
  expect_out "availability-slo"
  expect_out "quality   read from origin/HEAD ("

t "origin/HEAD's quality.md: the temp file origin/HEAD's quality.md is written to is removed when the gate exits"
  quality_repo "$ENF"
  qtmp=$(mktemp -d "$TEST_TMP/qtmp.XXXXXX")
  run_cmd env TMPDIR="$qtmp" bash "$GUARD" --root "$RQ" "$GQ"
  expect_exit 1
  expect_out "quality.md: enforce "
  expect_out "availability-slo"
  OUTPUT=$(ls -A "$qtmp"); STATUS=0
  expect_no_out "scout-graph-quality"

t "origin/HEAD's quality.md: --quality is gone, so a caller cannot hand the quality check a file of its own"
  quality_repo "$ENF"
  qyaml "$OFF" > "$TEST_TMP/quality-own.md"
  run_guard --root "$RQ" --quality "$TEST_TMP/quality-own.md" "$GQ"
  expect_exit 2
  expect_out "unknown flag '--quality'"
  expect_no_out "VERDICT"

# --- who runs the gate ---------------------------------------------------------
#
# the measured check compares the graph with the code as it is now. That is true when Scout writes the
# graph and false once a task has started: the task changes the very files Scout measured.
# A Hello World close session (2026-11-04, ui-api) re-ran the gate after setting the
# feature's `status` and got `measured ... dependents is 6, but scout-measure.sh reports 8`.
# Nothing told it to; these cases keep it that way and keep the instructions saying so.

t "Scout's graph-writing step is the only instruction that runs the gate"
OUTPUT=$(grep -rn 'bash .*scripts/scout-graph-check\.sh' "$ROOT_DIR/commands" "$ROOT_DIR/agents" "$ROOT_DIR/context" \
  | sed "s|^$ROOT_DIR/||")
STATUS=0
expect_out "context/scout.md:"
if [ "$(printf '%s\n' "$OUTPUT" | grep -c .)" = 1 ]; then _ok; else _no "expected exactly one line that runs the gate" "$OUTPUT"; fi

# section <file> <start-pattern> <stop-pattern> — the lines from the first match of
# start up to, not including, the next line matching stop.
section() {
  awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on' "$1"
}

t "Scout's graph-writing step says the gate runs when Scout writes the graph and nowhere else"
OUTPUT=$(section "$ROOT_DIR/context/scout.md" '^### Write the graph and gate it' '^### Approval')
expect_out "and nowhere else"
expect_out "\`/sparkle:close\`"

t "close's roadmap-status step says not to run the gate, nor rewrite the numbers"
OUTPUT=$(section "$ROOT_DIR/commands/close.md" "Update the Roadmap Feature's Status" '^#### ')
expect_out "Do not run \`scripts/scout-graph-check.sh\`"
expect_out "leave the measured numbers as Scout wrote them"

# --- bug hunt 2026-11-06 (area C) ---------------------------------------------------------

# bh_project -- a repo with a source file (about 1000 bytes), a caller and a test.
bh_project() {
  local r i
  r=$(mk_repo scout)
  mkdir -p "$r/src/auth" "$r/tests" "$r/.sparkle/roadmap"
  for i in $(seq 1 50); do printf 'export const x%s = 1;\n' "$i"; done > "$r/src/auth/login.ts"
  printf '%s\n' "import { x1 } from './auth/login'" > "$r/src/app.ts"
  printf '%s\n' "import { x1 } from '../src/auth/login'" > "$r/tests/login.test.ts"
  git -C "$r" add -A && git -C "$r" commit -qm "project"
  printf '%s' "$r"
}

# bh_graph <repo> <files-value> <tokens> <deps> <tests> [model] [est] [blocked_by] [steps] -- a
# one-task graph keeping every step, its measured fields as given.
bh_graph() {
  local f="$1/.sparkle/roadmap/feat.md"
  {
    printf -- '---\nversion: next\ntasks:\n'
    printf '  - slug: login\n    type: fix\n    goal: g\n    covers: []\n    blocked_by: %s\n' "${8:-[]}"
    printf '    steps: %s\n' "${9:-[$ALL_STEPS]}"
    printf '    dropped: []\n    model: %s\n    effort: medium\n    est_context_tokens: %s\n' "${6:-sonnet}" "${7:-50000}"
    printf '    files: %s\n    measured_tokens: %s\n    dependents: %s\n    covering_tests: %s\n' "$2" "$3" "$4" "$5"
    printf '    design_questions: 0\n---\n'
  } > "$f"
  printf '%s' "$f"
}

# BUG-201: list items were not unquoted, so `files: ["src/auth/login.ts"]` reached
# scout-measure.sh with its quotes, measured as a new 0-token file, and a graph recording
# measured_tokens 0 for a real file passed the measured check (approval silent).
r201=$(bh_project)
read -r t201 d201 c201 < <(measured "$r201" src/auth/login.ts)

t "BUG-201: quoted file paths cannot pass the measured check with measured_tokens 0"
  f=$(bh_graph "$r201" '["src/auth/login.ts"]' 0 "$d201" "$c201")
  run_guard --root "$r201" "$f"
  expect_exit 1
  expect_out "FAIL  measured"
  expect_no_out "VERDICT: PASS"

t "BUG-201: quoted file paths with the real measurements pass, as unquoted ones do"
  f=$(bh_graph "$r201" "['src/auth/login.ts']" "$t201" "$d201" "$c201")
  run_guard --root "$r201" "$f"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "BUG-201: quoted steps are read as the steps they name"
  f=$(bh_graph "$r201" '[src/auth/login.ts]' "$t201" "$d201" "$c201" sonnet 50000 '[]' \
    '["spec", "build", "tests-first", "verifier", "standards", "adversarial", "verify", "close"]')
  run_guard --root "$r201" "$f"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "BUG-201 control: the same graph unquoted, with the real measurements, passes"
  f=$(bh_graph "$r201" '[src/auth/login.ts]' "$t201" "$d201" "$c201")
  run_guard --root "$r201" "$f"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "BUG-201 control: unquoted paths with measured_tokens 0 fail the measured check"
  f=$(bh_graph "$r201" '[src/auth/login.ts]' 0 "$d201" "$c201")
  run_guard --root "$r201" "$f"
  expect_exit 1
  expect_out "FAIL  measured"

# BUG-200, the gate's side: scout-measure.sh refuses a directory, and the measured check says it could not
# measure rather than comparing against nothing.
t "BUG-200: a directory in files fails the measured check as a measurement that could not be made"
  f=$(bh_graph "$r201" '[src/auth]' 0 0 0)
  run_guard --root "$r201" "$f"
  expect_exit 1
  expect_out "FAIL  measured        login: scout-measure.sh could not measure its files"
  expect_no_out "VERDICT: PASS"

# BUG-202: config_budget kept the value only when it was all digits and otherwise fell back
# to the 400000 default without a word, so `200,000` or a quoted "200000" let a 300000-token
# sonnet task through a gate set to 200000. A set budget is now read (quotes, comment and
# digit separators allowed) or refused with exit 2. The budget is origin/HEAD's (docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD), so
# each case commits its config there.
r202=$(bh_project)
read -r t202 d202 c202 < <(measured "$r202" src/auth/login.ts)
g202=$(bh_graph "$r202" '[src/auth/login.ts]' "$t202" "$d202" "$c202" sonnet 300000)

t "BUG-202: a budget written 200,000 is read, and the 300000 task fails the budget check"
  origin_cfg "$r202" '## Scout' '' '- **context_budget_sonnet**: 200,000'
  run_guard --root "$r202" "$g202"
  expect_exit 1
  expect_out "FAIL  budget          login: est_context_tokens 300000 is over the sonnet budget of 200000"

t "BUG-202: a quoted budget \"200000\" with a comment is read, and the task fails the budget check"
  origin_cfg "$r202" '## Scout' '' '- **context_budget_sonnet**: "200000"   # lowered'
  run_guard --root "$r202" "$g202"
  expect_exit 1
  expect_out "over the sonnet budget of 200000"

t "BUG-202: a budget that is set but not a whole number is refused, not the default"
  origin_cfg "$r202" '## Scout' '' '- **context_budget_sonnet**: lots'
  run_guard --root "$r202" "$g202"
  expect_exit 2
  expect_out "context_budget_sonnet in origin/HEAD's .sparkle/sparkle-config.md is set but is not a whole number"
  expect_no_out "VERDICT: PASS"

t "BUG-202 control: a plain 200000 budget fails the 300000 task at the budget check"
  origin_cfg "$r202" '## Scout' '' '- **context_budget_sonnet**: 200000'
  run_guard --root "$r202" "$g202"
  expect_exit 1
  expect_out "FAIL  budget"

t "BUG-202 control: no budget line means the 400000 default, and the task passes"
  origin_cfg "$r202" '## Scout' '' 'nothing set'
  run_guard --root "$r202" "$g202"
  expect_exit 0

# --- origin/HEAD sets the budget: the budget comes from origin/HEAD ----------------------------------------------
# the budget check read context_budget_<model> from the working tree's sparkle-config.md, so a task branch
# could raise its own budget and pass a graph the project's budget refuses. It now reads the
# config on origin/HEAD, the remote's default branch (docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD).

# b38 <est> -- a fresh project and a one-task sonnet graph estimated at <est>. Sets R38, G38.
b38() {
  local t d c
  R38=$(bh_project)
  read -r t d c < <(measured "$R38" src/auth/login.ts)
  G38=$(bh_graph "$R38" '[src/auth/login.ts]' "$t" "$d" "$c" sonnet "$1")
}

t "origin/HEAD sets the budget: a task branch that raises its own budget does not raise it"
  b38 300000
  origin_cfg "$R38" '- **context_budget_sonnet**: 200000'
  git -C "$R38" checkout -qb feat/login
  printf -- '- **context_budget_sonnet**: 900000\n' > "$R38/.sparkle/sparkle-config.md"
  git -C "$R38" commit -qam "raise my own budget"
  printf -- '- **context_budget_sonnet**: 950000\n' > "$R38/.sparkle/sparkle-config.md"
  run_guard --root "$R38" "$G38"
  expect_exit 1
  expect_out "FAIL  budget          login: est_context_tokens 300000 is over the sonnet budget of 200000"
  expect_out "budgets   read from origin/HEAD ("
  expect_no_out "900000"
  expect_no_out "950000"

t "origin/HEAD sets the budget: with no config on origin/HEAD, a branch's raised budget is still the default"
  b38 500000
  set_origin_head "$R38" "$(git -C "$R38" symbolic-ref --short HEAD)"
  git -C "$R38" checkout -qb feat/login
  mkdir -p "$R38/.sparkle"
  printf -- '- **context_budget_sonnet**: 900000\n' > "$R38/.sparkle/sparkle-config.md"
  git -C "$R38" add .sparkle/sparkle-config.md && git -C "$R38" commit -qm "raise my own budget"
  run_guard --root "$R38" "$G38"
  expect_exit 1
  expect_out "over the sonnet budget of 400000"
  expect_out "budgets   the default 400000: origin/HEAD ("
  expect_out "has no .sparkle/sparkle-config.md"

t "origin/HEAD sets the budget: origin/HEAD's budget is used, one token over fails"
  b38 250001
  origin_cfg "$R38" 'context_budget_sonnet: 250000'
  run_guard --root "$R38" "$G38"
  expect_exit 1
  expect_out "over the sonnet budget of 250000"

t "origin/HEAD sets the budget, control: origin/HEAD's budget is used, exactly on it passes"
  b38 250000
  origin_cfg "$R38" 'context_budget_sonnet: 250000'
  run_guard --root "$R38" "$G38"
  expect_exit 0
  expect_out "budgets   read from origin/HEAD ("
  expect_out "VERDICT: PASS"

t "origin/HEAD sets the budget: a key origin/HEAD's config does not set is the default"
  b38 400001
  origin_cfg "$R38" 'context_budget_opus: 900000'
  run_guard --root "$R38" "$G38"
  expect_exit 1
  expect_out "over the sonnet budget of 400000"

t "origin/HEAD sets the budget: the working tree cannot lower the budget either; only origin/HEAD sets it"
  b38 150000
  origin_cfg "$R38" 'pr_target: main'
  printf -- 'context_budget_sonnet: 100000\n' > "$R38/.sparkle/sparkle-config.md"
  run_guard --root "$R38" "$G38"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "origin/HEAD sets the budget: an origin remote with no origin/HEAD is exit 2, with the fix"
  b38 50000
  git -C "$R38" remote add origin "https://example.invalid/project.git"
  run_guard --root "$R38" "$G38"
  expect_exit 2
  # The budget check's own words: since docs/quality-programme-design.md § Scout's G16 reads, the quality check also stops with exit 2 here, so exit 2 alone is not the budget check's.
  expect_out "origin/HEAD is not set, so the context budgets cannot be read from the default branch"
  expect_out "git remote set-head origin --auto"
  expect_no_out "VERDICT"

t "origin/HEAD sets the budget: no origin remote at all is the default budget, and the gate says so"
  b38 400000
  run_guard --root "$R38" "$G38"
  expect_exit 0
  expect_out "budgets   the default 400000: there is no origin remote"
  b38 400001
  run_guard --root "$R38" "$G38"
  expect_exit 1
  expect_out "over the sonnet budget of 400000"

t "origin/HEAD sets the budget: --config is gone, so a caller cannot hand the gate the working tree's file"
  b38 50000
  printf -- 'context_budget_sonnet: 900000\n' > "$TEST_TMP/cfg-wt.md"
  run_guard --root "$R38" --config "$TEST_TMP/cfg-wt.md" "$G38"
  expect_exit 2
  expect_out "unknown flag '--config'"
  expect_no_out 'VERDICT'

# --- bug hunt 2026-11-13 (hunter C): the parser's column-0 lines, a glob in files, a dropped close ---

SECOND="$(task session-store '[]' '[src/session.ts]' "$r")"
FIRST="$(task login-form '[]' '[src/login.ts]' "$r")"

t "BUG-440: a column-0 comment between two tasks does not hide the second task"
  f=$(graph "$r" "$FIRST
# the second task, added after review
$SECOND
")
  run_guard --root "$r" "$f"
  expect_exit 0
  expect_out "ok    2 task(s)"
  expect_out "approval  required  2 tasks"

t "BUG-440: a criterion after a column-0 comment in success_criteria is still read, so it must be covered"
  f=$(G_SC_BEFORE=$'success_criteria:\n  - SC-1: A visitor can sign in\n# added later\n  - SC-2: A wrong password shows one error\n' \
    graph "$r" "$(T_COVERS='[SC-1]' task login-form '[]' '[src/login.ts]' "$r")
")
  run_guard --root "$r" "$f"
  expect_exit 1
  expect_out "SC-2 is not covered by any task"

t "BUG-441: success criteria written at column 0 are refused, with the fix named"
  f=$(G_SC_BEFORE=$'success_criteria:\n- SC-1: A visitor can sign in\n- SC-2: A wrong password shows one error\n' graph "$r" "$FIRST
")
  run_guard --root "$r" "$f"
  expect_exit 1
  expect_out "FAIL  criteria        success_criteria line"
  expect_out "cannot read '- SC-1: A visitor can sign in'"
  expect_out "indent the list two spaces under 'success_criteria:'"
  expect_no_out "approval  silent"

t "BUG-441: a task list written at column 0 is refused, with the fix named"
  f=$(graph "$r" "- slug: login-form
")
  run_guard --root "$r" "$f"
  expect_exit 1
  expect_out "FAIL  shape"
  expect_out "indent the list two spaces under 'tasks:'"

t "BUG-442: a task whose files is a glob and whose measured_tokens is 0 does not pass"
  g=$(task login-form '[]' '[src/login.ts]' "$r" | sed 's#files: .*#files: [src/*.ts]#; s#measured_tokens: .*#measured_tokens: 0#')
  f=$(graph "$r" "$g
")
  run_guard --root "$r" "$f"
  expect_exit 1
  expect_no_out "approval  silent"

t "BUG-443: a task that drops close fails the accounted check, never approved silently"
  f=$(one "$(T_STEPS="$(without close)" T_DROPPED='[close: no pull request needed]' task login-form '[]' '[src/login.ts]' "$r")")
  run_guard --root "$r" "$f"
  expect_exit 1
  expect_out "FAIL  accounted"
  expect_out "drops 'close'"
  expect_no_out "approval  silent"

# --- (11): a value that starts with a YAML indicator must be quoted ---
#
# A goal or criterion that opens with a backtick is plain text to the awk readers and a syntax
# error to a YAML parser. The gate refuses it unquoted; a quoted one reads as the same text.

PARSER="$ROOT_DIR/scripts/lib/scout-graph-parse.awk"

t "shape: an unquoted goal that starts with a backtick fails and says to quote it"
  g=$(task login-form '[]' '[src/login.ts]' "$r" | sed 's#goal: .*#goal: `login()` returns a session#')
  f=$(graph "$r" "$g
")
  run_guard --root "$r" "$f"
  expect_exit 1
  expect_out "FAIL  shape"
  expect_out "double quotes"
  expect_no_out "approval  silent"

t "shape: the same goal in double quotes passes"
  g=$(task login-form '[]' '[src/login.ts]' "$r" | sed 's#goal: .*#goal: "`login()` returns a session"#')
  f=$(graph "$r" "$g
")
  run_guard --root "$r" "$f"
  expect_exit 0
  expect_no_out "FAIL  shape"

t "shape: every indicator character fails unquoted, and a backtick in the middle of a value does not"
  for ch in '`' '@' '%' '!' '&' '*' '|' '>'; do
    g=$(task login-form '[]' '[src/login.ts]' "$r" | awk -v c="$ch" '/^    goal: /{ print "    goal: " c "word"; next } { print }')
    f=$(graph "$r" "$g
")
    run_guard --root "$r" "$f"
    expect_exit 1
    expect_out "FAIL  shape"
  done
  g=$(task login-form '[]' '[src/login.ts]' "$r" | sed 's#goal: .*#goal: returns `login()` first#')
  f=$(graph "$r" "$g
")
  run_guard --root "$r" "$f"
  expect_exit 0

t "shape: an unquoted success criterion that starts with a backtick fails; quoted passes"
  G_SC_BEFORE='success_criteria:
  - SC-1: `login()` works
'
  g=$(task login-form '[]' '[src/login.ts]' "$r" | sed 's#covers: .*#covers: [SC-1]#')
  f=$(graph "$r" "$g
")
  run_guard --root "$r" "$f"
  expect_exit 1
  expect_out "FAIL  shape"
  G_SC_BEFORE='success_criteria:
  - SC-1: "`login()` works"
'
  f=$(graph "$r" "$g
")
  run_guard --root "$r" "$f"
  expect_exit 0
  unset G_SC_BEFORE

t "shape: a quoted value reads as the same text in the shared parser every reader uses"
  printf -- '---\ntasks:\n  - slug: a\n    goal: "`x` works"\n  - slug: b\n    goal: `x` works\nsuccess_criteria:\n  - SC-1: "`y` works"\n---\n' > "$TEST_TMP/q.md"
  OUTPUT=$(awk -f "$PARSER" "$TEST_TMP/q.md"); STATUS=$?
  expect_out "$(printf 'F\t1\t3\tslug\ta')"
  expect_out "$(printf 'F\t1\t4\tgoal\t`x` works')"
  expect_out "$(printf 'F\t2\t6\tgoal\t`x` works')"
  expect_out "$(printf 'SC\t8\tSC-1\t`y` works')"
  expect_out "$(printf 'BARE\t6\t')"
  expect_no_out "$(printf 'BARE\t4\t')"
  expect_no_out "$(printf 'BARE\t8\t')"
