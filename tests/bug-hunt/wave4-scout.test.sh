#!/usr/bin/env bash
# Repro cases from wave 4 of the 2026-11-13 bug hunt (hunter C): Scout's graph gate, its shared
# parser, scout-measure and the plan view. Not fixed yet. Gated by bug_gate (tests/bug-hunt/gate.sh).
# Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/wave4-scout

. "$(dirname "$0")/gate.sh"

ROOT_DIR=$(cd "$(dirname "$ASSERT")/../.." && pwd)
GATE="$ROOT_DIR/scripts/scout-graph-check.sh"
READY="$ROOT_DIR/scripts/scout-ready.sh"
MEASURE="$ROOT_DIR/scripts/scout-measure.sh"

# --- fixtures, copied from tests/scripts/scout-graph-check.test.sh -----------------------------

# mk_project -- a repo with source files and a test, so measurements are real.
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

measured() {
  local r="$1"; shift
  bash "$MEASURE" --root "$r" "$@" | awk -F '\t' '$1 == "total" { print $2, $3, $4 }'
}

# task <slug> <blocked_by> <files> <repo> -- one well-formed entry with real measured fields.
# T_STEPS, T_DROPPED and T_COVERS change the step list and covers.
ALL_STEPS='spec, build, tests-first, verifier, standards, adversarial, verify, close'
task() {
  local slug="$1" blocked="$2" files="$3" r="$4"
  local list=() t d c
  IFS=',' read -r -a list <<< "$(printf '%s' "$files" | tr -d '[] ')"
  read -r t d c < <(measured "$r" "${list[@]}")
  printf '  - slug: %s\n    type: feat\n    goal: do the %s thing\n    covers: %s\n    blocked_by: %s\n' "$slug" "$slug" "${T_COVERS:-[]}" "$blocked"
  printf '    steps: %s\n    dropped: %s\n' "${T_STEPS:-[$ALL_STEPS]}" "${T_DROPPED:-[]}"
  printf '    model: sonnet\n    effort: medium\n    est_context_tokens: 50000\n    files: %s\n' "$files"
  printf '    measured_tokens: %s\n    dependents: %s\n    covering_tests: %s\n    design_questions: 0\n' "$t" "$d" "$c"
}

# graph <repo> <frontmatter body after `tasks:`> -- writes the feature file, prints its path.
# G_SC_BEFORE is a block placed before `tasks:`.
graph() {
  local f="$1/.sparkle/roadmap/sign-in.md"
  { printf -- '---\nversion: next\n'; printf '%s' "${G_SC_BEFORE:-}"; printf 'tasks:\n'; printf '%s' "$2"; printf -- 'created: 2026-10-29\n---\n\n# Sign in\n'; } > "$f"
  printf '%s' "$f"
}

r=$(mk_project)
A=$(task a-task '[]' '[src/login.ts]' "$r")
B=$(task b-task '[]' '[src/session.ts]' "$r")

# ---------------------------------------------------------------------------------------------
# Controls (run always)
# ---------------------------------------------------------------------------------------------
t "control: a two-task graph needs approval for the split"
  f=$(graph "$r" "$A
$B
")
  run_cmd bash "$GATE" --root "$r" "$f"
  expect_out "approval  required  2 tasks"
t "control: an indented comment between tasks changes nothing"
  f=$(graph "$r" "$A
  # the second task
$B
")
  run_cmd bash "$GATE" --root "$r" "$f"
  expect_out "approval  required  2 tasks"
t "control: a two-space success criterion that no task covers fails G17"
  f=$(G_SC_BEFORE=$'success_criteria:\n  - SC-1: A visitor can sign in\n' graph "$r" "$A
")
  run_cmd bash "$GATE" --root "$r" "$f"
  expect_out "SC-1 is not covered by any task"
t "control: scout-measure measures an existing file by its size"
  run_cmd bash "$MEASURE" --root "$r" src/login.ts
  expect_out $'src/login.ts\t11\t'

# ---------------------------------------------------------------------------------------------
# BUG-440  scripts/lib/scout-graph-parse.awk, the rule `/^[^[:space:]]/ { sect = ""; next }`
#
# A YAML comment may start in column 0 anywhere. The parser treats every column-0 line as "the
# next top-level key", and that rule runs before the comment rule, so a column-0 `# ...` inside
# `tasks:` ends the list: every task after it is dropped without a word. The gate then sees one
# task, prints `approval  silent`, and the graph is saved with no human seeing it; scout-ready
# never lists the dropped tasks, so nobody builds them. Inside `success_criteria:` the criteria
# after the comment vanish, and G17 never asks that they be covered.
# ---------------------------------------------------------------------------------------------
t "BUG-440: a column-0 comment between two tasks does not make the graph one silent task"
  if bug_gate "BUG-440"; then
    f=$(graph "$r" "$A
# the second task, added after review
$B
")
    run_cmd bash "$GATE" --root "$r" "$f"
    case "$OUTPUT" in
      *"approval  silent"*|*"ok    1 task(s)"*) _no "the second task was dropped: the gate read one task" "$OUTPUT" ;;
      *) _ok ;;
    esac
  fi
t "BUG-440: scout-ready lists the task after a column-0 comment (or refuses the file)"
  if bug_gate "BUG-440"; then
    run_cmd bash "$READY" --root "$r" "$f"
    if [ "$STATUS" = 0 ]; then expect_out $'b-task\t'; else _ok; fi
  fi
t "BUG-440: a criterion after a column-0 comment in success_criteria must still be covered"
  if bug_gate "BUG-440"; then
    f=$(G_SC_BEFORE=$'success_criteria:\n  - SC-1: A visitor can sign in\n# added later\n  - SC-2: A wrong password shows one error\n' \
      graph "$r" "$(T_COVERS='[SC-1]' task a-task '[]' '[src/login.ts]' "$r")
")
    run_cmd bash "$GATE" --root "$r" "$f"
    expect_exit 1
  fi

# ---------------------------------------------------------------------------------------------
# BUG-441  scripts/lib/scout-graph-parse.awk, the same rule, for a block sequence at column 0
#
# YAML lets a list sit at its key's indent: `success_criteria:` then `- SC-1: ...`. The first
# `- SC-1` line ends the section, so the file reads as having no criteria at all. When every task
# says `covers: []` (the case G17 exists for: criteria nobody will build), the gate passes, and a
# one-task graph is approved silently. Wave 3 noted the column-0 shape here as failing loudly; it
# does only when some `covers` names a criterion.
# ---------------------------------------------------------------------------------------------
t "BUG-441: column-0 success criteria with every covers [] fail the gate"
  if bug_gate "BUG-441"; then
    f=$(G_SC_BEFORE=$'success_criteria:\n- SC-1: A visitor can sign in\n- SC-2: A wrong password shows one error\n' graph "$r" "$A
")
    run_cmd bash "$GATE" --root "$r" "$f"
    expect_exit 1
  fi
t "BUG-441: column-0 success criteria are never approved silently"
  if bug_gate "BUG-441"; then
    expect_no_out "approval  silent"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-442  scripts/scout-measure.sh, the `[ -f "$ROOT/$f" ]` test (lines 108-116)
#
# Any path that is not a file is "new", 0 tokens. BUG-200 closed that for a directory; two more
# shapes that name real files get the same 0: a glob (`src/*.ts`) and an absolute path (what a
# Glob tool returns). The gate's G10 compares the graph to the same 0, so `measured_tokens: 0`
# passes, G9's floor is 0, and a one-task graph is approved silently with its real size unmeasured.
# ---------------------------------------------------------------------------------------------
t "BUG-442: a glob in files is not measured as a new, empty file"
  if bug_gate "BUG-442"; then
    run_cmd bash "$MEASURE" --root "$r" 'src/*.ts'
    case "$STATUS:$OUTPUT" in
      0:*$'\t0\t'*$'\tnew'*) _no "src/*.ts names three real files but measured 0 tokens, state new" "$OUTPUT" ;;
      *) _ok ;;
    esac
  fi
t "BUG-442: an absolute path to a real file is not measured as a new, empty file"
  if bug_gate "BUG-442"; then
    run_cmd bash "$MEASURE" --root "$r" "$r/src/login.ts"
    case "$STATUS:$OUTPUT" in
      0:*$'\t0\t'*$'\tnew'*) _no "an absolute path to src/login.ts measured 0 tokens, state new" "$OUTPUT" ;;
      *) _ok ;;
    esac
  fi
t "BUG-442: a graph whose files is a glob cannot pass the gate with measured_tokens 0"
  if bug_gate "BUG-442"; then
    G=$(task a-task '[]' '[src/*.ts]' "$r")
    f=$(graph "$r" "$G
")
    run_cmd bash "$GATE" --root "$r" "$f"
    case "$G" in
      *"measured_tokens: 0"*) ;;
      *) _no "fixture: expected the glob task to record measured_tokens 0" "$G" ;;
    esac
    expect_exit 1
  fi

# ---------------------------------------------------------------------------------------------
# BUG-443  scripts/scout-graph-check.sh, the approval line (lines 568-581) and G11-G15
#
# `close` is in the step set, and nothing stops a task dropping it. A task is done only when its
# close-out is on the metadata branch, and only /sparkle:close writes one, so a task that drops
# close can never be done: every task blocked by it stays blocked, and its work never gets a
# pull request. scout-ready still names `close` as its step, against its header's "a step the
# task dropped is never the next step". The gate approves such a one-task graph silently.
# ---------------------------------------------------------------------------------------------
t "BUG-443: a graph that drops close is never approved silently"
  if bug_gate "BUG-443"; then
    f=$(graph "$r" "$(T_STEPS='[spec, build, tests-first, verifier, standards, adversarial, verify]' \
      T_DROPPED='[close: no pull request needed]' task a-task '[]' '[src/login.ts]' "$r")
")
    run_cmd bash "$GATE" --root "$r" "$f"
    expect_no_out "approval  silent"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-444  scripts/scout-ready.sh `has_design_doc` / `longer_slugs` (lines 343-365)
#
# context/slug-rules.md § Journey and design files: a design file belongs to the longest task
# slug that prefixes its name, where the longer slug is "a file .sparkle/tasks/<longer>.md, or
# another entry in the same Scout graph". scout-ready checks only the graph. Task `login` (this
# feature, design still open) and task `login-form` (another feature, done and merged, so its
# task file and `login-form-sso-architecture.md` are on login's branch): login reads as having
# its design, and the plan view sends it to `build phase 1/2` instead of `spec`.
# ---------------------------------------------------------------------------------------------
t "BUG-444: another feature's task design (login-form-*, with its task file) does not close login's design"
  if bug_gate "BUG-444"; then
    d=$(mk_repo)
    mkdir -p "$d/.sparkle/roadmap" "$d/.sparkle/tasks" "$d/.sparkle/design"
    {
      printf -- '---\nversion: next\ntasks:\n'
      printf '  - slug: login\n    goal: g\n    covers: []\n    blocked_by: []\n    dropped: []\n'
      printf -- '---\n'
    } > "$d/.sparkle/roadmap/feat.md"
    printf '# login-form\n' > "$d/.sparkle/tasks/login-form.md"
    printf '# design\n' > "$d/.sparkle/design/login-form-sso-architecture.md"
    git -C "$d" add -A && git -C "$d" commit -qm "graph, and another feature's merged task"
    git -C "$d" checkout -q -b feat/login
    printf '# login\n\n## Implementation Roadmap\n\n### Phases\n- [ ] Phase 1: parse\n- [ ] Phase 2: render\n\n## Design Decisions\n\n- [ ] Architecture design → pending\n\n## Trust Ledger\n\n' \
      > "$d/.sparkle/tasks/login.md"
    git -C "$d" add -A && git -C "$d" commit -qm "login task"
    git -C "$d" checkout -q -
    run_cmd bash "$READY" --root "$d" "$d/.sparkle/roadmap/feat.md"
    expect_no_out "build phase"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-445 ⚑  scripts/scout-ready.sh, the `together` grouping (lines 603-622)
#
# max_parallel is "how many tasks may be built at the same time" (G18, context/scout.md,
# docs/user-guide.md: "the most tasks Sparkle suggests building at the same time"). scout-ready
# caps each `together` group at max_parallel but never counts the tasks already in progress. With
# max_parallel 2, one task in progress and two disjoint ready tasks, it prints `together a,b`,
# and /sparkle:go shows that line as "the most the plan allows": three tasks at once.
# ---------------------------------------------------------------------------------------------
t "BUG-445: with max_parallel 2 and one task in progress, no together line suggests two more"
  if bug_gate "BUG-445"; then
    p=$(mk_repo)
    mkdir -p "$p/.sparkle/roadmap" "$p/.sparkle/completed"
    {
      printf -- '---\nversion: next\nmax_parallel: 2\ntasks:\n'
      for s in x-task:x.md a-task:a.md b-task:b.md; do
        printf '  - slug: %s\n    goal: g\n    covers: []\n    blocked_by: []\n    files: [%s]\n    dropped: []\n' "${s%%:*}" "${s#*:}"
      done
      printf -- '---\n'
    } > "$p/.sparkle/roadmap/feat.md"
    git -C "$p" add -A && git -C "$p" commit -qm "graph"
    git -C "$p" branch -q feat/x-task
    run_cmd bash "$READY" --root "$p" "$p/.sparkle/roadmap/feat.md"
    case "$OUTPUT" in
      *"x-task	in-progress"*) ;;
      *) _no "fixture: expected x-task in progress" "$OUTPUT" ;;
    esac
    expect_no_out $'together\ta-task,b-task'
  fi

# ---------------------------------------------------------------------------------------------
# BUG-446  scripts/scout-ready.sh `list_of` / `share_keys` (lines 525-569)
#
# scout-measure.sh takes `./` off a path (line 104), so the gate measures `./src/a.ts` and
# `src/a.ts` as one file. scout-ready compares the raw strings, so two unordered tasks listing the
# same file as `./x.md` and `x.md` get no overlap warning and are printed `together`, the line
# docs/user-guide.md says "cannot collide when they merge".
# ---------------------------------------------------------------------------------------------
t "BUG-446: ./x.md and x.md are the same file for the overlap warning"
  if bug_gate "BUG-446"; then
    w=$(mk_repo)
    mkdir -p "$w/.sparkle/roadmap"
    {
      printf -- '---\nversion: next\nmax_parallel: 2\ntasks:\n'
      printf '  - slug: a-task\n    goal: g\n    covers: []\n    blocked_by: []\n    files: [./x.md]\n    dropped: []\n'
      printf '  - slug: b-task\n    goal: g\n    covers: []\n    blocked_by: []\n    files: [x.md]\n    dropped: []\n'
      printf -- '---\n'
    } > "$w/.sparkle/roadmap/feat.md"
    git -C "$w" add -A && git -C "$w" commit -qm "graph"
    run_cmd bash "$READY" --root "$w" "$w/.sparkle/roadmap/feat.md"
    expect_out "warning: a-task and b-task share"
  fi
t "BUG-446: ./x.md and x.md are never printed together"
  if bug_gate "BUG-446"; then
    expect_no_out $'together\ta-task,b-task'
  fi
