#!/usr/bin/env bash
# Tests for scripts/commit-guard.sh — the plugin's Tier 0 commit-integrity gate.
#
# The guard's whole claim is that it can be trusted BECAUSE it is a script
# rather than a model judgment. That claim is only worth anything if something
# checks the script. Nothing did, and it has already shipped one regex bug
# (see "REGRESSION" below) that false-failed every commit on a project keeping
# its tests at the repo root.
#
# Everything here is a pure function of filenames and exit codes: build a
# throwaway git repo, commit a known file set, assert the exit code. No
# mocking, no model.
#
# Some cases pin behaviour that is WRONG. They are labelled KNOWN GAP or
# CHARACTERIZATION and say which roadmap item flips them. They exist so the
# change is visible in a diff when someone makes it, not to bless it.
#
# 2026-08-08 (Marc): the guard no longer checks that production code has a
# paired test (the former "C2" check). Sparkle trusts the TDD mandate and the
# quality engineering strategy for that, backed by a human watching the work —
# not a script classifying file types. C1 (clean tree) and C3 (reported files
# present) are untouched; they never needed to know what a file *was*.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

# ---------------------------------------------------------------------------
# Usage and error paths (exit 2)
# ---------------------------------------------------------------------------

t "usage: no arguments exits 2"
  run_guard
  expect_exit 2
  expect_out "usage"

t "error: an unreadable ref exits 2"
  repo=$(mk_repo)
  run_guard "$repo" "does-not-exist"
  expect_exit 2
  expect_out "cannot read commit"

t "error: a non-git worktree exits 2"
  run_guard "$TEST_TMP"
  expect_exit 2

# ---------------------------------------------------------------------------
# The absence of an override (scripts/commit-guard.sh)
#
# An orchestrator was once observed re-running the guard with --test-optional
# to bypass a failing phase. A gate the caller can self-waive is not a gate,
# so every unknown flag must exit 2 — never be ignored, never pass through.
# The check that flag originally targeted (paired tests) is gone by design,
# but the no-override property still governs C1 and C3.
# ---------------------------------------------------------------------------

t "no-override: --test-optional is rejected, not honoured"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  run_guard "$repo" --test-optional
  expect_exit 2
  expect_out "unknown flag"
  expect_no_out "VERDICT: PASS"

# These use a real repo on purpose. Against a non-git path the guard exits 2
# anyway, so exit 2 alone would be over-determined and the case would pass even
# if flag rejection were deleted.
t "no-override: --skip is rejected"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --skip
  expect_exit 2
  expect_out "unknown flag"
  expect_no_out "VERDICT"

t "no-override: --force is rejected"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --force
  expect_exit 2
  expect_out "unknown flag"
  expect_no_out "VERDICT"

t "no-override: a short flag is rejected"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" -f
  expect_exit 2
  expect_out "unknown flag"
  expect_no_out "VERDICT"

t "no-override: the flag is rejected wherever it sits in the argument list"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard --test-optional "$repo"
  expect_exit 2
  expect_out "unknown flag"

# WAS A KNOWN GAP, closed 2026-08-15 (ROADMAP Phase 2). `--expect` used to take
# the next argument unconditionally ("${2:-}"), so a flag placed after it was
# swallowed as a filename and never reached the -*) rejection branch. EXPECT
# then named a nonexistent file, C3 skipped it silently, and the run printed
# PASS — "any unknown flag exits 2" was simply false in this position, which is
# the self-waive the whole no-override design exists to prevent.
t "no-override: a flag in --expect's value position is rejected, not swallowed"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --expect --test-optional
  expect_exit 2
  expect_out "--expect requires a file path"
  expect_no_out "VERDICT: PASS"

t "no-override: a short flag in --expect's value position is rejected too"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --expect -f
  expect_exit 2
  expect_out "--expect requires a file path"
  expect_no_out "VERDICT"

# ---------------------------------------------------------------------------
# C1 — clean tree
# ---------------------------------------------------------------------------

t "C1: a clean tree passes"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "C1: a modified tracked file fails"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  write_file "$repo" README.md "modified after the commit"
  run_guard "$repo"
  expect_exit 1
  expect_out "C1 clean-tree"

t "C1: a staged-but-uncommitted tracked change fails"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  write_file "$repo" README.md "staged"
  git -C "$repo" add README.md
  run_guard "$repo"
  expect_exit 1
  expect_out "C1 clean-tree"

t "C1: untracked files are ignored on purpose (operator scratch)"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  write_file "$repo" scratch/notes.txt
  run_guard "$repo"
  expect_exit 0
  expect_no_out "C1 clean-tree"

# ---------------------------------------------------------------------------
# Trust model (2026-08-08): the guard does not classify files or require a
# paired test. Untested production code passes — by design, not by gap. Pinned
# so a future change to the guard's shape doesn't silently reintroduce file
# classification without it being a visible, deliberate diff.
# ---------------------------------------------------------------------------

t "trust model: production code with zero tests passes cleanly"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py src/b.rb src/Service.cs
  run_guard "$repo"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "trust model: a test-only commit passes cleanly (unaffected either way)"
  repo=$(mk_repo)
  commit_files "$repo" tests/test_a.py
  run_guard "$repo"
  expect_exit 0

t "trust model: the summary line no longer reports prod/test counts"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  run_guard "$repo"
  expect_no_out "prod="
  expect_no_out "test="

# ---------------------------------------------------------------------------
# C3 — reported files are present in the commit
# ---------------------------------------------------------------------------

t "C3: all expected files present passes"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf 'src/a.py\ntests/test_a.py\n' > "$TEST_TMP/expect1"
  run_guard "$repo" --expect "$TEST_TMP/expect1"
  expect_exit 0

t "C3: an expected file missing from the commit fails"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf 'src/a.py\nsrc/forgotten.py\n' > "$TEST_TMP/expect2"
  run_guard "$repo" --expect "$TEST_TMP/expect2"
  expect_exit 1
  expect_out "C3 reported-present"
  expect_out "src/forgotten.py"

t "C3: matching is exact, not substring (a bare basename does not satisfy it)"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf 'a.py\n' > "$TEST_TMP/expect3"
  run_guard "$repo" --expect "$TEST_TMP/expect3"
  expect_exit 1
  expect_out "C3 reported-present"

t "C3: blank lines in the expect file are ignored"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf '\nsrc/a.py\n\n\n' > "$TEST_TMP/expect4"
  run_guard "$repo" --expect "$TEST_TMP/expect4"
  expect_exit 0

# Changed 2026-08-15 (ROADMAP Phase 2), from "a no-op, not an error". It was
# pinned as harmless when a missing manifest was also a silent no-op; once that
# exits 2, leaving this one passing is incoherent — a caller wanting to skip C3
# would just drop the path and get the override the design refuses to give it.
t "C3: --expect with no file path is an error, not a silent skip"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --expect
  expect_exit 2
  expect_out "--expect requires a file path"
  expect_no_out "VERDICT: PASS"

# WAS A KNOWN GAP, closed 2026-08-15 (ROADMAP Phase 2). C3 compares with
# `grep -Fxq`, a whole-line match that includes the trailing \r a CRLF manifest
# carries, so a manifest written on Windows false-failed EVERY line and blocked
# a phase whose files were all present. Same shape and blast radius as the
# anchor bug this suite exists for: correct code, one invisible character, gate
# fails closed. The \r is stripped now; a genuine miss must still fail.
t "C3: a CRLF manifest whose files are all present passes"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf 'src/a.py\r\ntests/test_a.py\r\n' > "$TEST_TMP/expect-crlf"
  run_guard "$repo" --expect "$TEST_TMP/expect-crlf"
  expect_exit 0
  expect_no_out "C3 reported-present"

t "C3: a CRLF manifest still fails on a genuinely missing file"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  printf 'src/a.py\r\nsrc/forgotten.py\r\n' > "$TEST_TMP/expect-crlf-miss"
  run_guard "$repo" --expect "$TEST_TMP/expect-crlf-miss"
  expect_exit 1
  expect_out "src/forgotten.py"

# A manifest with no trailing newline used to drop its last line entirely —
# the same disappearing-check failure as the missing-manifest case below, one
# line at a time, and the line most likely to be dropped is the last file the
# phase wrote.
t "C3: a manifest with no trailing newline still checks its last line"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  printf 'src/a.py\nsrc/forgotten.py' > "$TEST_TMP/expect-no-eol"
  run_guard "$repo" --expect "$TEST_TMP/expect-no-eol"
  expect_exit 1
  expect_out "src/forgotten.py"

# WAS A CHARACTERIZATION, closed 2026-08-15 (ROADMAP Phase 2). A missing
# --expect file was skipped silently ([ -f "$EXPECT" ]), so a caller that wrote
# its manifest to the wrong path got a PASS with C3 never having run — the
# check disappearing rather than failing.
t "C3: a nonexistent expect file exits 2, it does not disappear"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --expect "$TEST_TMP/no-such-manifest"
  expect_exit 2
  expect_out "--expect file not found"
  expect_no_out "VERDICT: PASS"

# ---------------------------------------------------------------------------
# Merge commits (ROADMAP.md Phase 2)
#
# `git diff-tree <merge>` prints NO files for a merge commit, so the guard used
# to see an empty file list for one: an --expect manifest failed every entry,
# and with no manifest C3 checked nothing at all. Sparkle lands work through PR
# merges, so this is normal operation, not an edge case. The fix diffs a merge
# against its FIRST parent — the files the merge brought in. Merges are built
# with raw git here because the shape of the history IS what is under test.
# ---------------------------------------------------------------------------

# mk_merge <repo> — commits src/side.py on a side branch, src/main.py on the
# default branch, and merges the side branch back with --no-ff.
mk_merge() {
  local repo="$1" base
  base=$(git -C "$repo" rev-parse --abbrev-ref HEAD)
  git -C "$repo" checkout -q -b side
  commit_files "$repo" src/side.py
  git -C "$repo" checkout -q "$base"
  commit_files "$repo" src/main.py
  git -C "$repo" merge --no-ff -q side -m "merge side"
}

t "merge: an --expect file the merge brought in is seen, not reported missing"
  repo=$(mk_repo)
  mk_merge "$repo"
  printf 'src/side.py\n' > "$TEST_TMP/expect-merge"
  run_guard "$repo" --expect "$TEST_TMP/expect-merge"
  expect_exit 0
  expect_no_out "C3 reported-present"

t "merge: an --expect file absent from the merge still fails"
  repo=$(mk_repo)
  mk_merge "$repo"
  printf 'src/side.py\nsrc/forgotten.py\n' > "$TEST_TMP/expect-merge-miss"
  run_guard "$repo" --expect "$TEST_TMP/expect-merge-miss"
  expect_exit 1
  expect_out "C3 reported-present"
  expect_out "src/forgotten.py"

# The first-parent diff, specifically — not `diff-tree -m`, which prints the
# union of the diffs against every parent. Under -m, src/main.py (already on
# the base branch before the merge) would read as a file the merge landed, so a
# manifest naming it would wrongly pass.
t "merge: the diff is against the first parent, not the union of all parents"
  repo=$(mk_repo)
  mk_merge "$repo"
  printf 'src/main.py\n' > "$TEST_TMP/expect-merge-union"
  run_guard "$repo" --expect "$TEST_TMP/expect-merge-union"
  expect_exit 1
  expect_out "C3 reported-present"
  expect_out "src/main.py"

t "merge: C1 and C5 still apply to a merge commit"
  repo=$(mk_repo)
  mk_merge "$repo"
  write_file "$repo" src/main.py "modified after the merge"
  run_guard "$repo"
  expect_exit 1
  expect_out "C1 clean-tree"

# ---------------------------------------------------------------------------
# Argument handling and ref selection
# ---------------------------------------------------------------------------

t "args: the second positional selects the ref to check"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  good=$(git -C "$repo" rev-parse HEAD)
  commit_files "$repo" src/b.py
  run_guard "$repo" "$good"
  expect_exit 0
  expect_out "ref=$good"

t "args: --expect may precede the ref"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  head=$(git -C "$repo" rev-parse HEAD)
  printf 'src/a.py\n' > "$TEST_TMP/expect5"
  run_guard "$repo" --expect "$TEST_TMP/expect5" "$head"
  expect_exit 0
  expect_out "ref=$head"

t "args: the default ref is HEAD — the latest commit, not the baseline"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  commit_files "$repo" src/a.py
  run_guard "$repo"
  expect_out "ref=HEAD"
  expect_exit 0

t "args: a branch name is accepted as the ref"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  branch=$(git -C "$repo" rev-parse --abbrev-ref HEAD)
  run_guard "$repo" "$branch"
  expect_exit 0

# WAS A CHARACTERIZATION, closed 2026-08-15 (ROADMAP Phase 2). The *) branch
# reassigned REF on every positional after the first, so a caller passing one
# argument too many checked a commit it never named — and, unlike this fixture,
# silently PASSED whenever that extra argument happened to be a valid ref.
t "args: a third positional is rejected, not treated as the ref"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  good=$(git -C "$repo" rev-parse HEAD)
  run_guard "$repo" "$good" "no-such-ref"
  expect_exit 2
  expect_out "unexpected extra argument"

# The case the old behaviour hid: both refs valid, so nothing looked wrong. The
# guard reported on the SECOND ref while the caller believed it had checked the
# first — a green verdict about the wrong commit.
t "args: a third positional that is itself a valid ref is still rejected"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  first=$(git -C "$repo" rev-parse HEAD)
  commit_files "$repo" src/b.py
  second=$(git -C "$repo" rev-parse HEAD)
  run_guard "$repo" "$first" "$second"
  expect_exit 2
  expect_out "unexpected extra argument"
  expect_no_out "VERDICT: PASS"

t "worktree: a path containing a space is handled"
  repo=$(mk_repo_spacey)
  commit_files "$repo" README.md
  write_file "$repo" README.md "modified after the commit"
  run_guard "$repo"
  expect_exit 1
  expect_out "C1 clean-tree"

# ---------------------------------------------------------------------------
# Combined failures
# ---------------------------------------------------------------------------

t "C1 and C3 can both fail on one run, and both are reported"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  write_file "$repo" src/a.py "modified after the commit"
  printf 'src/a.py\nsrc/forgotten.py\n' > "$TEST_TMP/expect-combined"
  run_guard "$repo" --expect "$TEST_TMP/expect-combined"
  expect_exit 1
  expect_out "C1 clean-tree"
  expect_out "C3 reported-present"
  expect_out "VERDICT: FAIL"

# ---------------------------------------------------------------------------
# C5: no leaked account-gated session link in the commit message
# (ROADMAP.md Phase 2 -- pairs with scripts/pr-body-guard.sh B2, which only
# checks PR bodies; a commit message is more permanent, baked into history.)
# ---------------------------------------------------------------------------

t "C5: a session link in the commit message subject fails"
  repo=$(mk_repo)
  printf 'content\n' > "$repo/a.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "fix: close the gap https://claude.ai/code/session_abc123"
  run_guard "$repo"
  expect_exit 1
  expect_out "C5 no-session-link"

t "C5: a session link in a trailer (not the subject) still fails"
  repo=$(mk_repo)
  printf 'content\n' > "$repo/a.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "$(printf 'fix: close the gap\n\nClaude-Session: https://claude.ai/code/session_abc123\n')"
  run_guard "$repo"
  expect_exit 1
  expect_out "C5 no-session-link"

t "C5: a commit message with no session link passes"
  repo=$(mk_repo)
  printf 'content\n' > "$repo/a.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "fix: close the gap, no link here"
  run_guard "$repo"
  expect_exit 0

t "C5: an ordinary claude.ai link with no session_ path segment passes"
  repo=$(mk_repo)
  printf 'content\n' > "$repo/a.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "docs: see https://claude.ai/code for background"
  run_guard "$repo"
  expect_exit 0

t "C5 and C1 can both fail on one run, and both are reported"
  repo=$(mk_repo)
  printf 'content\n' > "$repo/a.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "fix: leaked link https://claude.ai/code/session_xyz"
  write_file "$repo" a.txt "modified after the commit"
  run_guard "$repo"
  expect_exit 1
  expect_out "C1 clean-tree"
  expect_out "C5 no-session-link"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86): ENH-03, set lookup for C3 -----

t "ENH-03: exactly the one missing name among many is reported"
  R03=$(mk_repo)
  for i in $(seq 1 40); do mkdir -p "$R03/d"; printf '%s\n' "$i" > "$R03/d/f$i.txt"; done
  git -C "$R03" add -A; git -C "$R03" commit -qm many
  { for i in $(seq 1 40); do printf 'd/f%s.txt\n' "$i"; done; printf 'd/f41.txt\n'; } > "$TEST_TMP/e03.txt"
  run_guard "$R03" --expect "$TEST_TMP/e03.txt"
  expect_exit 1
  expect_out "expected file not in commit: d/f41.txt"
  expect_no_out "d/f40.txt"

t "ENH-03: glob and bracket characters in a name are matched literally"
  R03b=$(mk_repo)
  commit_files "$R03b" 'lit/[a]*.md'
  # Windows cannot store `*` in a filename: Git Bash writes U+F02A in its place, so
  # git records a different name and there is no literal `*` left to look up. Skip
  # only where the name did not survive — CI (Linux) runs the case in full.
  if [ "$(git -C "$R03b" -c core.quotepath=false ls-tree -r --name-only HEAD lit/)" != 'lit/[a]*.md' ]; then
    printf '  skip  %s (filesystem cannot store * in a name)\n' "$_current"
  else
    printf 'lit/[a]*.md\n' > "$TEST_TMP/e03b.txt"
    run_guard "$R03b" --expect "$TEST_TMP/e03b.txt"
    expect_exit 0
    printf 'lit/a.md\n' > "$TEST_TMP/e03c.txt"
    run_guard "$R03b" --expect "$TEST_TMP/e03c.txt"
    expect_exit 1
  fi

t "ENH-03: a name that is a PREFIX of a committed name is not present"
  R03d=$(mk_repo)
  commit_files "$R03d" src/app.ts.bak
  printf 'src/app.ts\n' > "$TEST_TMP/e03d.txt"
  run_guard "$R03d" --expect "$TEST_TMP/e03d.txt"
  expect_exit 1

# --- C6 workers-dispatched (ROADMAP.md Phase 96) ---------------------------------
#
# The first live `/sparkle:task --full` run had the build orchestrator do the TDD,
# verify, standards and adversarial steps itself and write a ledger saying they ran.
# The ledger validator accepted it: it checks the ledger's shape, not that work was done.
# C6 asks the dispatch log hooks/dispatch-record.sh keeps, one line per agent that ran.
# It judges a full task, one whose task file has an Implementation Roadmap; it reads no
# workflow ledger (ROADMAP.md Phase 97).

WORKERS6="build-tdd-agent build-verifier-agent build-standards-agent build-adversarial-verifier-agent"

# mk_build <branch> — a repo on <branch> whose task file is a full task's: it has an
# Implementation Roadmap, the phase list /sparkle:build works through.
mk_build() {
  local repo slug="${1#*/}"
  repo=$(mk_repo)
  git -C "$repo" checkout -qb "$1"
  mkdir -p "$repo/.sparkle/tasks"
  printf '# t\n\n## Implementation Roadmap\n\n- [ ] Phase 1: greet\n' > "$repo/.sparkle/tasks/$slug.md"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "build($slug): phase 1"
  printf '%s' "$repo"
}

# log_dispatch <repo> <agent> <slug> — what the hook writes.
log_dispatch() {
  printf '1\t%s\t%s\n' "$2" "$3" >> "$1/.git/sparkle-dispatches.log"
}

t "C6: a build whose workers were never dispatched fails, naming each worker"
  R6=$(mk_build task/demo)
  run_guard "$R6"
  expect_exit 1
  expect_out "C6 workers-dispatched"
  expect_out "build-tdd-agent"
  expect_out "build-adversarial-verifier-agent"

t "C6: with all four workers logged for the item, it passes"
  R6b=$(mk_build task/demo)
  for w in $WORKERS6; do log_dispatch "$R6b" "$w" demo; done
  run_guard "$R6b"
  expect_exit 0

t "C6: a feature/ branch is judged the same as a task/ one"
  R6c=$(mk_build feature/demo)
  run_guard "$R6c"
  expect_exit 1
  expect_out "C6 workers-dispatched"

t "C6: one missing worker fails and names only that worker"
  R6d=$(mk_build task/demo)
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$R6d" "$w" demo; done
  run_guard "$R6d"
  expect_exit 1
  expect_out "build-adversarial-verifier-agent"
  expect_no_out "no dispatch of build-tdd-agent"

t "C6: workers logged for a DIFFERENT item do not count"
  R6e=$(mk_build task/demo)
  for w in $WORKERS6; do log_dispatch "$R6e" "$w" other-item; done
  run_guard "$R6e"
  expect_exit 1

t "C6: a dispatch logged with no slug counts for nothing"
  R6f=$(mk_build task/demo)
  for w in $WORKERS6; do log_dispatch "$R6f" "$w" ""; done
  run_guard "$R6f"
  expect_exit 1

t "C6: a branch that is not feature/ or task/ is untouched"
  R6g=$(mk_repo)
  commit_files "$R6g" src/a.py
  run_guard "$R6g"
  expect_exit 0

t "C6: a task branch whose task file has no Implementation Roadmap is untouched"
  # A fast task's file has no Implementation Roadmap (commands/task.md Step 4.2), and it runs no build phase.
  R6h=$(mk_repo)
  git -C "$R6h" checkout -qb task/demo
  mkdir -p "$R6h/.sparkle/tasks"
  printf '# t\n\n## Task Description\n\nGreet by name.\n\n## Implementation Notes\n\nOne line.\n' > "$R6h/.sparkle/tasks/demo.md"
  git -C "$R6h" add -A; git -C "$R6h" commit -qm task
  run_guard "$R6h"
  expect_exit 0

t "C6: Implementation Roadmap named only in prose or a deeper heading does not count"
  R6m=$(mk_repo)
  git -C "$R6m" checkout -qb task/demo
  mkdir -p "$R6m/.sparkle/tasks"
  printf '# t\n\nSee ## Implementation Roadmap later.\n\n### Implementation Roadmap notes\n' > "$R6m/.sparkle/tasks/demo.md"
  git -C "$R6m" add -A; git -C "$R6m" commit -qm task
  run_guard "$R6m"
  expect_exit 0

t "C6: a CRLF task file is still recognised as a full task"
  R6i=$(mk_build task/demo)
  sed -i 's/$/\r/' "$R6i/.sparkle/tasks/demo.md"
  git -C "$R6i" add -A; git -C "$R6i" commit -qm crlf
  run_guard "$R6i"
  expect_exit 1
  expect_out "C6 workers-dispatched"

t "C6: with no dispatch log at all it fails closed and says why"
  R6j=$(mk_build task/demo)
  run_guard "$R6j"
  expect_exit 1
  expect_out "no dispatch log"

t "C6: it has no override — --skip-workers is rejected, not honoured"
  R6k=$(mk_build task/demo)
  run_guard "$R6k" --skip-workers
  expect_exit 2
