#!/usr/bin/env bash
# Bug-hunt repros, 2026-11-06 area C: Scout and the plan --
# scripts/scout-measure.sh, scripts/scout-graph-check.sh, scripts/scout-ready.sh,
# scripts/closeout-usage.sh and scripts/lib/metadata-branch.sh.
# Gated: see gate.sh. Each case asserts the CORRECT behaviour.

# shellcheck source=gate.sh
. "$(dirname "${BASH_SOURCE[0]}")/gate.sh"

MEASURE="$BUGHUNT_ROOT/scripts/scout-measure.sh"
GRAPHCHECK="$BUGHUNT_ROOT/scripts/scout-graph-check.sh"
READY="$BUGHUNT_ROOT/scripts/scout-ready.sh"
USAGE="$BUGHUNT_ROOT/scripts/closeout-usage.sh"

# expect_nonzero -- the run did not exit 0 (a FAIL verdict or a refusal both count).
expect_nonzero() {
  if [ "$STATUS" != 0 ]; then _ok; else _no "expected a non-zero exit, got 0" "$OUTPUT"; fi
}

# total_tokens -- the tokens column of scout-measure's total line in $OUTPUT.
total_tokens() { printf '%s\n' "$OUTPUT" | awk -F '\t' '$1 == "total" { print $2 }'; }

# mk_scout_project -- a repo with a source file (about 1000 bytes), a caller and a test.
mk_scout_project() {
  local r i
  r=$(mk_repo scout)
  mkdir -p "$r/src/auth" "$r/tests" "$r/.sparkle/roadmap"
  for i in $(seq 1 50); do printf 'export const x%s = 1;\n' "$i"; done > "$r/src/auth/login.ts"
  printf '%s\n' "import { x1 } from './auth/login'" > "$r/src/app.ts"
  printf '%s\n' "import { x1 } from '../src/auth/login'" > "$r/tests/login.test.ts"
  git -C "$r" add -A && git -C "$r" commit -qm "project"
  printf '%s' "$r"
}

# one_task_graph <repo> <files-value> <tokens> <deps> <tests> [model] [est] -- a one-task
# graph keeping every step, its measured fields as given.
one_task_graph() {
  local r="$1" f="$1/.sparkle/roadmap/feat.md"
  {
    printf -- '---\nversion: next\ntasks:\n'
    printf '  - slug: login\n    goal: g\n    blocked_by: []\n'
    printf '    steps: [spec, design, build, tests-first, verifier, standards, adversarial, verify, close]\n'
    printf '    dropped: []\n    model: %s\n    effort: medium\n    est_context_tokens: %s\n' "${6:-sonnet}" "${7:-50000}"
    printf '    files: %s\n    measured_tokens: %s\n    dependents: %s\n    covering_tests: %s\n' "$2" "$3" "$4" "$5"
    printf '    design_questions: 0\n---\n'
  } > "$f"
  printf '%s' "$f"
}

# --- BUG-200 ---------------------------------------------------------------------------
# scout-measure.sh tests each path with `[ -f ]`. A directory is not a regular file, so an
# existing directory is reported as state "new" with 0 tokens, as if the task were creating
# it. Scout's `files:` is a list of paths and nothing stops a directory being one; the gate
# then copies 0 into measured_tokens, G10 agrees with itself, and G9's floor (the estimate
# must be at least what the files measure) is 0. Correct: refuse the directory (exit 2) or
# measure the tracked files under it -- never call an existing directory "new" and 0.

r200=$(mk_scout_project)

t "BUG-200: an existing directory is not measured as a new, empty file"
if ! bug_gate BUG-200; then
  run_cmd bash "$MEASURE" --root "$r200" src/auth
  if [ "$STATUS" = 2 ]; then
    _ok
  else
    expect_no_out "	new"
    tok=$(total_tokens)
    if [ "${tok:-0}" -gt 0 ]; then _ok; else _no "an existing directory measured ${tok:-?} tokens" "$OUTPUT"; fi
  fi
fi

t "BUG-200 control: a file inside the directory measures its size"
  run_cmd bash "$MEASURE" --root "$r200" src/auth/login.ts
  expect_exit 0
  expect_out "src/auth/login.ts	"
  expect_out "	exists"

t "BUG-200 control: a path that does not exist yet is new and 0"
  run_cmd bash "$MEASURE" --root "$r200" src/auth/logout.ts
  expect_exit 0
  expect_out "src/auth/logout.ts	0	"
  expect_out "	new"

# --- BUG-201 ---------------------------------------------------------------------------
# `files: ["src/a.ts"]` -- YAML's quoted spelling of the same list. scout-graph-check's
# list_items() does not unquote items, so each path reaches scout-measure.sh with its quotes.
# `[ -f '"src/a.ts"' ]` is false, so the file measures as "new" with 0 tokens -- but its stem is
# still found (`login.ts"` minus its extension is `login`), so dependents and tests come out
# real. G10 compares the graph to that same output, so a graph recording measured_tokens 0 for
# a real 1000-byte file PASSES, and G9's floor (the estimate must be at least what the files
# measure) is 0. The other lists are not let through this way: a quoted `steps` item fails G11
# and a quoted `blocked_by` item fails G6. Correct: unquote the items (G10 then sees the real
# size and fails this graph) or refuse quoted items (G4). Either way this graph does not pass.

r201=$(mk_scout_project)
read -r t201 d201 c201 < <(bash "$MEASURE" --root "$r201" src/auth/login.ts | awk -F '\t' '$1 == "total" { print $2, $3, $4 }')

t "BUG-201: quoted file paths cannot pass G10 with measured_tokens 0"
if ! bug_gate BUG-201; then
  f=$(one_task_graph "$r201" '["src/auth/login.ts"]' 0 "$d201" "$c201")
  run_cmd bash "$GRAPHCHECK" --root "$r201" "$f"
  expect_exit 1
  expect_no_out "VERDICT: PASS"
fi

t "BUG-201 control: the same graph unquoted, with the real measurements, passes"
  f=$(one_task_graph "$r201" '[src/auth/login.ts]' "$t201" "$d201" "$c201")
  run_cmd bash "$GRAPHCHECK" --root "$r201" "$f"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "BUG-201 control: unquoted paths with measured_tokens 0 fail G10"
  f=$(one_task_graph "$r201" '[src/auth/login.ts]' 0 "$d201" "$c201")
  run_cmd bash "$GRAPHCHECK" --root "$r201" "$f"
  expect_exit 1
  expect_out "G10 measured"

# --- BUG-202 ---------------------------------------------------------------------------
# G8's budget comes from config_budget(), which keeps the value only when it is all digits
# and otherwise falls back to the default 400000 without a word. A project that lowered its
# budget and wrote it the way people write numbers -- `200,000`, or YAML-quoted "200000" --
# gets the default, so a 300000-token sonnet task passes a gate set to 200000. The
# metadata-branch helper (scripts/lib/metadata-branch.sh mb_config_key) already strips quotes
# from the same file's keys. scripts/scout-misses.sh budget_of() is a pinned copy of this
# reader with the same fallback. Correct: a budget that is set must be read (quotes and
# separators removed) or refused (exit 2); it must never silently become the default.

r202=$(mk_scout_project)
read -r t202 d202 c202 < <(bash "$MEASURE" --root "$r202" src/auth/login.ts | awk -F '\t' '$1 == "total" { print $2, $3, $4 }')
g202=$(one_task_graph "$r202" '[src/auth/login.ts]' "$t202" "$d202" "$c202" sonnet 300000)

t "BUG-202: a budget written 200,000 is not replaced by the 400000 default"
if ! bug_gate BUG-202; then
  printf -- '## Scout\n\n- **context_budget_sonnet**: 200,000\n' > "$TEST_TMP/cfg-comma.md"
  run_cmd bash "$GRAPHCHECK" --root "$r202" --config "$TEST_TMP/cfg-comma.md" "$g202"
  expect_nonzero
  expect_no_out "VERDICT: PASS"
fi

t "BUG-202: a quoted budget \"200000\" is read, not replaced by the default"
if ! bug_gate BUG-202; then
  printf -- '## Scout\n\n- **context_budget_sonnet**: "200000"\n' > "$TEST_TMP/cfg-quoted.md"
  run_cmd bash "$GRAPHCHECK" --root "$r202" --config "$TEST_TMP/cfg-quoted.md" "$g202"
  expect_nonzero
  expect_no_out "VERDICT: PASS"
fi

t "BUG-202 control: a plain 200000 budget fails the 300000 task at G8"
  printf -- '## Scout\n\n- **context_budget_sonnet**: 200000\n' > "$TEST_TMP/cfg-plain.md"
  run_cmd bash "$GRAPHCHECK" --root "$r202" --config "$TEST_TMP/cfg-plain.md" "$g202"
  expect_exit 1
  expect_out "G8 budget"

t "BUG-202 control: no budget line means the 400000 default, and the task passes"
  printf -- '## Scout\n\nnothing set\n' > "$TEST_TMP/cfg-none.md"
  run_cmd bash "$GRAPHCHECK" --root "$r202" --config "$TEST_TMP/cfg-none.md" "$g202"
  expect_exit 0

# --- BUG-203 ---------------------------------------------------------------------------
# scout-ready's design rule asks whether .sparkle/design/ holds a file whose name STARTS with
# "<slug>-". Task `login`'s check is therefore satisfied by task `login-form`'s design
# document (`login-form-sso-architecture.md`), which is on login's branch once login-form has
# merged. The plan view then sends `login` past its open design straight to build. The same
# script matches close-outs exactly for this reason (its header: "a prefix match would count
# `login` done the moment `login-form` closed out"). Same shape as area B's BUG-154 (journey
# designs) and it shares that ruling on how a design file is tied to its task.
# Correct: a design file that belongs to another task in the graph (the longest matching slug
# wins, or whatever BUG-154 rules) does not count for this one.

mk_design_repo() {
  local r
  r=$(mk_repo design)
  mkdir -p "$r/.sparkle/roadmap"
  {
    printf -- '---\nversion: next\ntasks:\n'
    printf '  - slug: login\n    goal: g\n    blocked_by: []\n    dropped: []\n'
    printf '  - slug: login-form\n    goal: g\n    blocked_by: []\n    dropped: []\n'
    printf -- '---\n'
  } > "$r/.sparkle/roadmap/feat.md"
  git -C "$r" add -A && git -C "$r" commit -qm "graph"
  git -C "$r" checkout -q -b feature/login
  mkdir -p "$r/.sparkle/tasks" "$r/.sparkle/design"
  printf '# login\n\n## Implementation Roadmap\n\n### Phases\n- [ ] Phase 1: parse\n- [ ] Phase 2: render\n\n## Design Decisions\n\n- [ ] Architecture design → pending\n\n## Trust Ledger\n\n' \
    > "$r/.sparkle/tasks/login.md"
  git -C "$r" add -A && git -C "$r" commit -qm "login task"
  git -C "$r" checkout -q -
  printf '%s' "$r"
}

t "BUG-203: another task's design document (login-form-*) does not close login's design"
if ! bug_gate BUG-203; then
  r=$(mk_design_repo)
  git -C "$r" checkout -q feature/login
  printf '# design\n' > "$r/.sparkle/design/login-form-sso-architecture.md"
  git -C "$r" add -A && git -C "$r" commit -qm "login-form's design, merged in"
  git -C "$r" checkout -q -
  run_cmd bash "$READY" --root "$r" "$r/.sparkle/roadmap/feat.md"
  expect_exit 0
  expect_out "login	in-progress	spec	-	feature/login	"
  expect_out "	design	"
fi

t "BUG-203 control: login's own design document moves it to its first phase"
  r=$(mk_design_repo)
  git -C "$r" checkout -q feature/login
  printf '# design\n' > "$r/.sparkle/design/login-sso-architecture.md"
  git -C "$r" add -A && git -C "$r" commit -qm "login's design"
  git -C "$r" checkout -q -
  run_cmd bash "$READY" --root "$r" "$r/.sparkle/roadmap/feat.md"
  expect_exit 0
  expect_out "	build phase 1/2	"

t "BUG-203 control: with no design document, login is at design"
  r=$(mk_design_repo)
  run_cmd bash "$READY" --root "$r" "$r/.sparkle/roadmap/feat.md"
  expect_out "	design	"

# --- BUG-204 ---------------------------------------------------------------------------
# closeout-usage.sh picks `python3` whenever `command -v python3` finds one, and only checks
# that `python` really is Python 3. On Windows `python3` is often the Microsoft Store alias
# (tests/README.md, "Platforms"): with no Store Python installed it prints "Python was not
# found" and exits 9009. The script then prints NONE of the six usage lines, so the close-out's
# ## Metadata has no Models / Tokens used / Peak context, scout-ready shows - and scout-misses
# reads "no Peak context line". Correct: check that the interpreter runs (as the `python`
# branch already does) and fall through to `python`, or to the "unknown" lines.

mk_usage_repo() {
  local r
  r=$(mk_repo usage)
  mkdir -p "$r/.sparkle/roadmap"
  printf -- '---\ntasks:\n  - slug: a-task\n    est_context_tokens: 50000\n    measured_tokens: 400\n---\n' > "$r/.sparkle/roadmap/feat.md"
  printf '%s' "$r"
}

# stub_bin <dir> <name> <body> -- an executable shell script <dir>/<name>.
stub_bin() {
  mkdir -p "$1"
  printf '#!/usr/bin/env bash\n%s\n' "$3" > "$1/$2"
  chmod +x "$1/$2"
}

t "BUG-204: a python3 that is the Store alias still yields the usage lines"
if ! bug_gate BUG-204; then
  r=$(mk_usage_repo)
  sb="$TEST_TMP/storealias"
  stub_bin "$sb" python3 'echo "Python was not found; run without arguments to install from the Microsoft Store" >&2; exit 9009'
  OUTPUT=$(cd "$r" && PATH="$sb:$PATH" bash "$USAGE" --root "$r" a-task "$r/.sparkle/roadmap/feat.md" 2>&1)
  STATUS=$?
  expect_out "- Tokens used:"
  expect_out "- Scout estimate:"
fi

t "BUG-204 control: with a working interpreter the usage lines print"
  r=$(mk_usage_repo)
  run_cmd bash "$USAGE" --root "$r" a-task "$r/.sparkle/roadmap/feat.md"
  expect_exit 0
  expect_out "- Tokens used:"
  expect_out "- Scout estimate: 50000"

# --- BUG-205 ---------------------------------------------------------------------------
# scripts/lib/metadata-branch.sh mb_name() takes the second awk field of `metadata_branch:`
# and refuses any value carrying a quote, so `metadata_branch: "dev"` (legal YAML) reads as no
# metadata branch at all. The same file's mb_config_key() strips quotes. Through
# ag_approved_field (scripts/lib/approved-graph.sh) the graph lookup then skips the metadata
# branch: scripts/task-model.sh finds no model (the task runs at the agent's default),
# scripts/step-dropped.sh says verify was not dropped, scout-misses skips the budget, and
# commit-guard C6 demands every quality step. Correct: `"dev"` and `'dev'` read as dev.

t "BUG-205: a quoted metadata_branch is read"
if ! bug_gate BUG-205; then
  r=$(mk_repo mb)
  mkdir -p "$r/.sparkle"
  printf 'metadata_branch: "dev"            # canonical branch for project state\n' > "$r/.sparkle/sparkle-config.md"
  git -C "$r" add -A && git -C "$r" commit -qm cfg
  OUTPUT=$(. "$BUGHUNT_ROOT/scripts/lib/metadata-branch.sh"; mb_name "$r" HEAD 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out "dev"
  expect_no_out '"'
fi

t "BUG-205 control: the template's unquoted spelling is read"
  r=$(mk_repo mb)
  mkdir -p "$r/.sparkle"
  printf 'metadata_branch: dev            # canonical branch for project state\n' > "$r/.sparkle/sparkle-config.md"
  git -C "$r" add -A && git -C "$r" commit -qm cfg
  OUTPUT=$(. "$BUGHUNT_ROOT/scripts/lib/metadata-branch.sh"; mb_name "$r" HEAD 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out "dev"

t "BUG-205 control: a value with a space or a shell character is still refused"
  r=$(mk_repo mb)
  mkdir -p "$r/.sparkle"
  printf 'metadata_branch: dev;rm\n' > "$r/.sparkle/sparkle-config.md"
  git -C "$r" add -A && git -C "$r" commit -qm cfg
  OUTPUT=$(. "$BUGHUNT_ROOT/scripts/lib/metadata-branch.sh"; mb_name "$r" HEAD 2>&1)
  STATUS=$?
  expect_exit 1
