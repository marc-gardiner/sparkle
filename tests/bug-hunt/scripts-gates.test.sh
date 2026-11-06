#!/usr/bin/env bash
# Bug hunt 2026-11-06, area A: repros for the commit, phase and PR gates
# (scripts/commit-guard.sh, scripts/step-dropped.sh, scripts/lib/approved-graph.sh,
# scripts/worktree-setup.sh, scripts/pr-body-guard.sh, scripts/adversarial-guard.sh,
# scripts/investigation-guard.sh). See .untracked/bug-hunt-2026-11-06-a.md.
#
# Each case asserts the gate's DOCUMENTED invariant, so it fails while the bug
# is unfixed and becomes a regression test the moment it is. Gated: see gate.sh.

# shellcheck source=gate.sh
. "$(dirname "$0")/gate.sh"

CG="$BUGHUNT_ROOT/scripts/commit-guard.sh"
STEP_DROPPED="$BUGHUNT_ROOT/scripts/step-dropped.sh"
WS="$BUGHUNT_ROOT/scripts/worktree-setup.sh"
PRG="$BUGHUNT_ROOT/scripts/pr-body-guard.sh"
AVG="$BUGHUNT_ROOT/scripts/adversarial-guard.sh"
IVG="$BUGHUNT_ROOT/scripts/investigation-guard.sh"

# ---------------------------------------------------------------------------
# BUG-104  scripts/lib/approved-graph.sh:74-93 (ag_approved_field), read by
#          scripts/commit-guard.sh:234-249 (C6) and scripts/step-dropped.sh:35   ⚑
#
# Scout's approved graph is looked up first in "the checked commit's own tree".
# That tree is the commit under check, so the commit can carry its own waiver:
# a no-spec phase commit that also edits .sparkle/roadmap/<feature>.md to say
# `dropped: [build: <any reason>]` makes C6 demand no worker at all, and
# commit-guard prints PASS with no dispatch log. step-dropped.sh reads the same
# lookup, so the same edit drops `verify` for /sparkle:close and /sparkle:verify.
# The graph is only ever written through the chore/sparkle-admin PR
# (context/scout.md "Write it through the admin PR"), so a task branch's own
# commit changing it is never the approved graph.
# ---------------------------------------------------------------------------

# mk_waiver_repo <dropped-in-commit> -- the metadata branch (the repo's first branch)
# carries an approved graph where task `demo` drops nothing. task/demo then makes ONE
# commit that adds the task file and some code, and rewrites the graph entry's dropped
# list to <dropped-in-commit> ("" leaves the graph untouched).
mk_waiver_repo() {
  local d b
  d=$(mk_repo)
  b=$(git -C "$d" symbolic-ref --short HEAD)
  mkdir -p "$d/.sparkle/roadmap"
  printf 'metadata_branch: %s\nprotected_branches: [%s]\n' "$b" "$b" > "$d/.sparkle/sparkle-config.md"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: demo\n    dropped: []\n---\n\n# Feature\n' \
    > "$d/.sparkle/roadmap/feat-x.md"
  git -C "$d" add -A; git -C "$d" commit -qm "approved graph"
  git -C "$d" checkout -qb task/demo
  mkdir -p "$d/.sparkle/tasks" "$d/src"
  printf -- '---\nslug: demo\nfeature: feat-x\nstatus: INITIALIZED\n---\n\n# t\n\n## Task Description\n\nGreet.\n' \
    > "$d/.sparkle/tasks/demo.md"
  printf 'echo hi\n' > "$d/src/greet.sh"
  if [ -n "$1" ]; then
    printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: demo\n    dropped: %s\n---\n\n# Feature\n' "$1" \
      > "$d/.sparkle/roadmap/feat-x.md"
  fi
  git -C "$d" add -A; git -C "$d" commit -qm "task(demo): implement"
  printf '%s' "$d"
}

t "BUG-104: a phase commit that rewrites its own graph entry to drop 'build' does not pass C6"
if ! bug_gate BUG-104; then
  R=$(mk_waiver_repo "[build: trivial change]")
  run_cmd bash "$CG" "$R"
  expect_exit 1
  expect_out "C6 workers-dispatched"
fi

t "BUG-104: a phase commit that rewrites its own graph entry to drop 'verify' does not drop verify"
if ! bug_gate BUG-104; then
  R=$(mk_waiver_repo "[verify: nothing to run]")
  run_cmd bash "$STEP_DROPPED" "$R" demo verify
  expect_exit 1
fi

t "BUG-104 control: with the approved graph untouched, C6 demands all four workers"
  R=$(mk_waiver_repo "")
  run_cmd bash "$CG" "$R"
  expect_exit 1
  expect_out "build-adversarial-verifier-agent"

t "BUG-104 control: with the approved graph untouched, verify is owed"
  R=$(mk_waiver_repo "")
  run_cmd bash "$STEP_DROPPED" "$R" demo verify
  expect_exit 1

# ---------------------------------------------------------------------------
# BUG-109  scripts/worktree-setup.sh:88-109
#
# The worktree root is used two ways: `[ -e ]` and `mkdir -p` resolve it
# against the CALLER's directory, while `git -C <repo> worktree add` resolves
# it against <repo>. A root that is not absolute -- including a literal `~/...`,
# which is what commands/build.md Step 0.5b's `"<worktree_root>"` produces when
# the config default `~/sparkle-wt/<repo-slug>/` is pasted inside double quotes --
# creates the worktree under <repo>/~/..., an empty directory under the
# caller's cwd, and prints a WORKTREE_PATH that names neither. Either expanding
# `~` and absolutising the root, or refusing a non-absolute root (exit 2), is a
# correct fix; what is wrong is exit 0 with a path that is not the worktree.
# ---------------------------------------------------------------------------

# ws_from <cwd> <args>... -- runs worktree-setup.sh from <cwd> with HOME pointed
# into the scratch dir, so a fix that expands `~` never writes into the real HOME.
ws_from() {
  local cwd="$1"; shift
  OUTPUT=$(cd "$cwd" && HOME="$TEST_TMP/home" bash "$WS" "$@" 2>&1)
  STATUS=$?
}

# expect_usable_worktree <branch> -- exit 2 (refused) passes; exit 0 must print a
# WORKTREE_PATH that, read from the caller's directory, is a checkout of <branch>.
expect_usable_worktree() {
  local wp got
  if [ "$STATUS" -eq 2 ]; then expect_exit 2; return; fi
  expect_exit 0
  wp=$(printf '%s\n' "$OUTPUT" | sed -n 's/^WORKTREE_PATH=//p')
  got=$(cd "$CALLER" && git -C "$wp" branch --show-current 2>/dev/null)
  STATUS=0 OUTPUT="WORKTREE_PATH=$wp is on branch '${got:-<not a worktree>}'"
  expect_out "is on branch '$1'"
}

t "BUG-109: a literal '~/' worktree root yields a WORKTREE_PATH that is the worktree (or is refused)"
if ! bug_gate BUG-109; then
  R=$(mk_repo); git -C "$R" branch feature/x
  CALLER=$(mktemp -d "$TEST_TMP/caller.XXXXXX"); mkdir -p "$TEST_TMP/home"
  # shellcheck disable=SC2088  # the literal tilde IS the input under test
  ws_from "$CALLER" "$R" '~/sparkle-wt/demo' feature/x
  expect_usable_worktree feature/x
fi

t "BUG-109: a relative worktree root yields a WORKTREE_PATH that is the worktree (or is refused)"
if ! bug_gate BUG-109; then
  R=$(mk_repo); git -C "$R" branch feature/x
  CALLER=$(mktemp -d "$TEST_TMP/caller.XXXXXX"); mkdir -p "$TEST_TMP/home"
  ws_from "$CALLER" "$R" wt feature/x
  expect_usable_worktree feature/x
fi

t "BUG-109 control: an absolute worktree root yields the worktree"
  R=$(mk_repo); git -C "$R" branch feature/x
  CALLER=$(mktemp -d "$TEST_TMP/caller.XXXXXX"); mkdir -p "$TEST_TMP/home"
  ws_from "$CALLER" "$R" "$TEST_TMP/wt-abs" feature/x
  expect_usable_worktree feature/x

# ---------------------------------------------------------------------------
# BUG-110  scripts/pr-body-guard.sh:217
#
# B3 fires only on the literal `**breaking**` (case-insensitive). The
# convention asks for "one bolded sentence" saying the change is breaking
# (context/pr-conventions.md § 1.2), and the common bold spellings
# `**Breaking:** ...` (colon inside the bold) and `**Breaking change**: ...`
# do not contain `**breaking**`, so a breaking claim with no version bump PASSES.
# ---------------------------------------------------------------------------

# pr_repo -- a repo on a branch off the baseline, with one unrelated commit; prints the repo.
pr_repo() {
  local d
  d=$(mk_repo)
  git -C "$d" branch base
  git -C "$d" checkout -qb feature/x
  printf 'x\n' > "$d/x.txt"; git -C "$d" add -A; git -C "$d" commit -qm x
  printf '%s' "$d"
}

# pr_body <repo> <intent-line> -- writes body.md (outside the repo) and runs the guard against base.
pr_body() {
  local body="$TEST_TMP/body.$RANDOM.md"
  printf '## Intent\n\n%s\n\n## Story\n\nA beat.\n\n## Verification\n\nRan it.\n' "$2" > "$body"
  OUTPUT=$(cd "$1" && bash "$PRG" "$body" base 2>&1)
  STATUS=$?
}

t "BUG-110: '**Breaking:** ...' with no version bump fails B3"
if ! bug_gate BUG-110; then
  R=$(pr_repo)
  pr_body "$R" "**Breaking:** existing installs must re-run ignite after this merges."
  expect_exit 1
  expect_out "FAIL  B3"
fi

t "BUG-110: '**Breaking change**: ...' with no version bump fails B3"
if ! bug_gate BUG-110; then
  R=$(pr_repo)
  pr_body "$R" "**Breaking change**: existing installs must re-run ignite after this merges."
  expect_exit 1
  expect_out "FAIL  B3"
fi

t "BUG-110 control: '**Breaking**: ...' with no version bump fails B3"
  R=$(pr_repo)
  pr_body "$R" "**Breaking**: existing installs must re-run ignite after this merges."
  expect_exit 1
  expect_out "FAIL  B3"

t "BUG-110 control: prose that says a change is not breaking passes"
  R=$(pr_repo)
  pr_body "$R" "Nothing here is a breaking change for existing installs."
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-114  scripts/pr-body-guard.sh:179-187 (B4)
#
# B4 must find a non-empty `### Not covered` IN the `## Trust package` section
# (its own message: "'## Trust package' has no non-empty '### Not covered'
# subsection"). The loop walks the whole of VISIBLE instead of $tp, so a
# `### Not covered` under any other `## ` heading satisfies it, and a trust
# package that lists only green passes.
# ---------------------------------------------------------------------------

t "BUG-114: a '### Not covered' outside the trust package does not satisfy B4"
if ! bug_gate BUG-114; then
  R=$(pr_repo)
  body="$TEST_TMP/b4.md"
  printf '## Intent\n\nI.\n\n## Story\n\nS.\n\n## Trust package\n\n- tests: 12/12 pass\n\n## Verification\n\nRan it.\n\n### Not covered\n\n- nothing about performance\n' > "$body"
  OUTPUT=$(cd "$R" && bash "$PRG" --require-trust-package "$body" base 2>&1); STATUS=$?
  expect_exit 1
  expect_out "FAIL  B4"
fi

t "BUG-114 control: a '### Not covered' inside the trust package satisfies B4"
  R=$(pr_repo)
  body="$TEST_TMP/b4ok.md"
  printf '## Intent\n\nI.\n\n## Story\n\nS.\n\n## Trust package\n\n- tests: 12/12 pass\n\n### Not covered\n\n- performance\n\n## Verification\n\nRan it.\n' > "$body"
  OUTPUT=$(cd "$R" && bash "$PRG" --require-trust-package "$body" base 2>&1); STATUS=$?
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-111  scripts/adversarial-guard.sh:84-94 (AV1) vs :141-158 (AV6)
#
# AV6 refuses a placeholder in any field of a candidate block, but the one line
# that lets the verifier skip every block -- `NO CANDIDATES: <reason>` -- is
# only checked for a non-blank reason. `NO CANDIDATES: n/a` and
# `NO CANDIDATES: TBD` PASS, so "attacked nothing, said nothing" passes the gate
# whose header says it must not look like "attacked nothing for a reason".
# ---------------------------------------------------------------------------

t "BUG-111: 'NO CANDIDATES: n/a' fails"
if ! bug_gate BUG-111; then
  f="$TEST_TMP/adv-na.log"; printf 'NO CANDIDATES: n/a\n' > "$f"
  run_cmd bash "$AVG" "$f"
  expect_exit 1
fi

t "BUG-111: 'NO CANDIDATES: TBD' fails"
if ! bug_gate BUG-111; then
  f="$TEST_TMP/adv-tbd.log"; printf 'NO CANDIDATES: TBD\n' > "$f"
  run_cmd bash "$AVG" "$f"
  expect_exit 1
fi

t "BUG-111 control: 'NO CANDIDATES: <a real reason>' passes"
  f="$TEST_TMP/adv-ok.log"; printf 'NO CANDIDATES: docs-only phase, no production code changed\n' > "$f"
  run_cmd bash "$AVG" "$f"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-115  scripts/investigation-guard.sh:157 (EVASIVE_RE)
#
# I4 matches a placeholder only as the WHOLE value, `^(n/?a|none|unknown|tbd|...)$`.
# The same placeholder with a trailing full stop -- `Root Cause: N/A.`,
# `Falsifying Observation: TBD.` -- is not matched, so a fix with no recorded
# cause passes I2-I4. Trailing punctuation (and surrounding `**`/backticks)
# should be stripped before the whole-value test.
# ---------------------------------------------------------------------------

# ivlog <name> <root-cause> -- a Step 7 fix log with every field filled except as given.
ivlog() {
  local f="$TEST_TMP/$1"
  printf 'Trigger: Step 7 affected tests\nFix Applied: yes\nReproduction: bash tests/run.sh greet\nRoot Cause: %s\nFalsifying Observation: the fixture path was absolute in the failing run\nFix: made it relative\n' "$2" > "$f"
  printf '%s' "$f"
}

t "BUG-115: 'Root Cause: N/A.' fails I4"
if ! bug_gate BUG-115; then
  run_cmd bash "$IVG" "$(ivlog tdd-p1-iter-1.md 'N/A.')"
  expect_exit 1
  expect_out "I4"
fi

t "BUG-115: 'Root Cause: TBD.' fails I4"
if ! bug_gate BUG-115; then
  run_cmd bash "$IVG" "$(ivlog tdd-p2-iter-1.md 'TBD.')"
  expect_exit 1
  expect_out "I4"
fi

t "BUG-115 control: 'Root Cause: N/A' fails I4"
  run_cmd bash "$IVG" "$(ivlog tdd-p3-iter-1.md 'N/A')"
  expect_exit 1
  expect_out "I4"

t "BUG-115 control: a real root cause that ends in a full stop passes"
  run_cmd bash "$IVG" "$(ivlog tdd-p4-iter-1.md 'the fixture resolved paths against the wrong cwd.')"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-118  scripts/pr-body-guard.sh:218 (B3)
#
# The same porcelain-diff trap as BUG-107, on the blocking side: B3 reads
# `git diff <base>...HEAD -- .claude-plugin/plugin.json | grep '^\+.*"version"'`.
# With `color.ui = always` every added line starts with an ANSI escape, the
# grep never matches, and a breaking PR that DID bump the version fails B3 --
# on a gate with no override. `--no-color` makes the read independent of config.
# ---------------------------------------------------------------------------

# bump_repo -- pr_repo plus a committed version bump in .claude-plugin/plugin.json.
bump_repo() {
  local d
  d=$(mk_repo)
  mkdir -p "$d/.claude-plugin"
  printf '{\n  "name": "x",\n  "version": "1.0.0"\n}\n' > "$d/.claude-plugin/plugin.json"
  git -C "$d" add -A; git -C "$d" commit -qm "plugin"
  git -C "$d" branch base
  git -C "$d" checkout -qb feature/x
  printf '{\n  "name": "x",\n  "version": "2.0.0"\n}\n' > "$d/.claude-plugin/plugin.json"
  git -C "$d" add -A; git -C "$d" commit -qm "bump"
  printf '%s' "$d"
}

t "BUG-118: a breaking PR with a real version bump passes B3 when the repo sets color.ui=always"
if ! bug_gate BUG-118; then
  R=$(bump_repo)
  git -C "$R" config color.ui always
  pr_body "$R" "**Breaking**: existing installs must re-run ignite after this merges."
  expect_exit 0
fi

t "BUG-118 control: the same PR passes B3 with default colour settings"
  R=$(bump_repo)
  pr_body "$R" "**Breaking**: existing installs must re-run ignite after this merges."
  expect_exit 0
