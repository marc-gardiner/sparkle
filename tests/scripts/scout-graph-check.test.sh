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
# whose measured fields are the real ones.
task() {
  local slug="$1" blocked="$2" files="$3" r="$4" model="${5:-sonnet}" est="${6:-50000}"
  local list=() t d c
  IFS=',' read -r -a list <<< "$(printf '%s' "$files" | tr -d '[] ')"
  read -r t d c < <(measured "$r" "${list[@]}")
  printf '  - slug: %s\n    goal: do the %s thing\n    blocked_by: %s\n    route: full\n' "$slug" "$slug" "$blocked"
  printf '    model: %s\n    effort: medium\n    est_context_tokens: %s\n    files: %s\n' "$model" "$est" "$files"
  printf '    measured_tokens: %s\n    dependents: %s\n    covering_tests: %s\n    design_questions: 0\n' "$t" "$d" "$c"
}

# graph <repo> <body> — writes the feature file and prints its path.
graph() {
  local f="$1/.sparkle/roadmap/sign-in.md"
  { printf -- '---\nversion: next\nstatus: planned\ntasks:\n'; printf '%s' "$2"; printf -- 'created: 2026-10-29\n---\n\n# Sign in\n'; } > "$f"
  printf '%s' "$f"
}

r=$(mk_project)
GOOD="$(task login-form '[]' '[src/login.ts]' "$r")
$(task session-store '[login-form]' '[src/session.ts, src/app.ts]' "$r")
"

t "P1: a well-formed two-task graph passes"
f=$(graph "$r" "$GOOD")
run_guard --root "$r" "$f"
expect_exit 0
expect_out "VERDICT: PASS"

t "G1: a file with no tasks list fails"
f=$(graph "$r" "")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "G1 tasks"

t "G2: an unreadable line inside the list fails"
f=$(graph "$r" "$GOOD      stray indentation
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "G2 shape"

t "G3: a missing field fails and names the field"
f=$(graph "$r" "$(printf '%s\n' "$GOOD" | grep -v 'design_questions' )
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "missing 'design_questions'"

t "G3: an unknown field fails (a typo is not silently ignored)"
f=$(graph "$r" "$GOOD    complexity: 3
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "unknown field 'complexity'"

t "G4: haiku is not a legal model"
f=$(graph "$r" "$(printf '%s' "$GOOD" | awk '!d && sub(/model: sonnet/, "model: haiku") { d = 1 } 1')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "model 'haiku' is not one of: sonnet, opus"

t "G4: a non-numeric estimate fails"
f=$(graph "$r" "$(printf '%s' "$GOOD" | awk '!d && sub(/est_context_tokens: 50000/, "est_context_tokens: lots") { d = 1 } 1')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "est_context_tokens 'lots' is not a whole number"

t "G4: an uppercase slug fails"
f=$(graph "$r" "$(printf '%s' "$GOOD" | sed 's/slug: login-form/slug: Login-Form/')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "slug 'Login-Form' must be [a-z0-9-]"

t "G5: two tasks with one slug fail"
f=$(graph "$r" "$GOOD$(task login-form '[]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "G5 slugs"

t "G6: blocked_by naming a task not in the file fails"
f=$(graph "$r" "$(task login-form '[ghost-task]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "'ghost-task', which is not a task in this file"

t "G7: a task blocked by itself fails"
f=$(graph "$r" "$(task login-form '[login-form]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "blocked by itself"

t "G7: a three-task loop fails and names every task on it"
f=$(graph "$r" "$(task a-task '[c-task]' '[src/login.ts]' "$r")
$(task b-task '[a-task]' '[src/login.ts]' "$r")
$(task c-task '[b-task]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "G7 loop"
for s in a-task b-task c-task; do
  t "G7: the loop report names $s"
  expect_out "$s"
done

t "G7: a diamond (two paths to one task) is not a loop"
f=$(graph "$r" "$(task a-task '[]' '[src/login.ts]' "$r")
$(task b-task '[a-task]' '[src/login.ts]' "$r")
$(task c-task '[a-task]' '[src/login.ts]' "$r")
$(task d-task '[b-task, c-task]' '[src/login.ts]' "$r")
")
run_guard --root "$r" "$f"
expect_exit 0

t "G8: an estimate over the default 400000 budget fails"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" sonnet 400001)
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "over the sonnet budget of 400000"

t "G8: an estimate of exactly 400000 passes"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" sonnet 400000)
")
run_guard --root "$r" "$f"
expect_exit 0

t "G8: context_budget_opus in sparkle-config.md sets the opus budget"
printf '%s\n' "## Scout" "" "- **context_budget_opus**: 100000" > "$r/.sparkle/sparkle-config.md"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" opus 150000)
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "over the opus budget of 100000"
t "G8: the opus key leaves the sonnet budget at its default"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" sonnet 150000)
")
run_guard --root "$r" "$f"
expect_exit 0
rm -f "$r/.sparkle/sparkle-config.md"

t "G9: an estimate under the measured size fails"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" sonnet 1)
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "G9 floor"

t "G10: a hand-typed measurement fails"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r" | sed 's/measured_tokens: .*/measured_tokens: 7/')
")
run_guard --root "$r" "$f"
expect_exit 1
expect_out "measured_tokens is 7, but scout-measure.sh reports"

t "G10: a file that grew after Scout measured it fails"
f=$(graph "$r" "$(task login-form '[]' '[src/login.ts]' "$r")
")
printf '%s\n' "// a much longer file now, well past the old size of the original line" >> "$r/src/login.ts"
run_guard --root "$r" "$f"
expect_exit 1
expect_out "G10 measured"

t "D1: --drift reports the change and still exits 0"
run_guard --root "$r" --drift login-form "$f"
expect_exit 0
expect_out "drift: login-form"
expect_out "report only"

t "D2: --drift with an unknown slug is a usage error"
run_guard --root "$r" --drift nobody "$f"
expect_exit 2

t "U1: there is no override flag"
run_guard --root "$r" --force "$f"
expect_exit 2
expect_out "no override flags"

t "U2: a missing graph file is a usage error"
run_guard --root "$r" "$r/.sparkle/roadmap/none.md"
expect_exit 2
