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
# paired test (a removed check). Sparkle trusts the TDD mandate and the
# quality engineering strategy for that, backed by a human watching the work —
# not a script classifying file types. clean-tree and reported-present
# are untouched; they never needed to know what a file *was*.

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
# but the no-override property still governs clean-tree and reported-present.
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
# then named a nonexistent file, reported-present skipped it silently, and the run printed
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
# clean-tree — clean tree
# ---------------------------------------------------------------------------

t "clean-tree: a clean tree passes"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "clean-tree: a modified tracked file fails"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  write_file "$repo" README.md "modified after the commit"
  run_guard "$repo"
  expect_exit 1
  expect_out "clean-tree"

t "clean-tree: a staged-but-uncommitted tracked change fails"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  write_file "$repo" README.md "staged"
  git -C "$repo" add README.md
  run_guard "$repo"
  expect_exit 1
  expect_out "clean-tree"

t "clean-tree: untracked files are ignored on purpose (operator scratch)"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  write_file "$repo" scratch/notes.txt
  run_guard "$repo"
  expect_exit 0
  expect_no_out "clean-tree"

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
# reported-present — reported files are present in the commit
# ---------------------------------------------------------------------------

t "reported-present: all expected files present passes"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf 'src/a.py\ntests/test_a.py\n' > "$TEST_TMP/expect1"
  run_guard "$repo" --expect "$TEST_TMP/expect1"
  expect_exit 0

t "reported-present: an expected file missing from the commit fails"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf 'src/a.py\nsrc/forgotten.py\n' > "$TEST_TMP/expect2"
  run_guard "$repo" --expect "$TEST_TMP/expect2"
  expect_exit 1
  expect_out "reported-present"
  expect_out "src/forgotten.py"

t "reported-present: matching is exact, not substring (a bare basename does not satisfy it)"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf 'a.py\n' > "$TEST_TMP/expect3"
  run_guard "$repo" --expect "$TEST_TMP/expect3"
  expect_exit 1
  expect_out "reported-present"

t "reported-present: blank lines in the expect file are ignored"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf '\nsrc/a.py\n\n\n' > "$TEST_TMP/expect4"
  run_guard "$repo" --expect "$TEST_TMP/expect4"
  expect_exit 0

# Changed 2026-08-15 (ROADMAP Phase 2), from "a no-op, not an error". It was
# pinned as harmless when a missing manifest was also a silent no-op; once that
# exits 2, leaving this one passing is incoherent — a caller wanting to skip reported-present
# would just drop the path and get the override the design refuses to give it.
t "reported-present: --expect with no file path is an error, not a silent skip"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --expect
  expect_exit 2
  expect_out "--expect requires a file path"
  expect_no_out "VERDICT: PASS"

# WAS A KNOWN GAP, closed 2026-08-15 (ROADMAP Phase 2). reported-present compares with
# `grep -Fxq`, a whole-line match that includes the trailing \r a CRLF manifest
# carries, so a manifest written on Windows false-failed EVERY line and blocked
# a phase whose files were all present. Same shape and blast radius as the
# anchor bug this suite exists for: correct code, one invisible character, gate
# fails closed. The \r is stripped now; a genuine miss must still fail.
t "reported-present: a CRLF manifest whose files are all present passes"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf 'src/a.py\r\ntests/test_a.py\r\n' > "$TEST_TMP/expect-crlf"
  run_guard "$repo" --expect "$TEST_TMP/expect-crlf"
  expect_exit 0
  expect_no_out "reported-present"

t "reported-present: a CRLF manifest still fails on a genuinely missing file"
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
t "reported-present: a manifest with no trailing newline still checks its last line"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  printf 'src/a.py\nsrc/forgotten.py' > "$TEST_TMP/expect-no-eol"
  run_guard "$repo" --expect "$TEST_TMP/expect-no-eol"
  expect_exit 1
  expect_out "src/forgotten.py"

# WAS A CHARACTERIZATION, closed 2026-08-15 (ROADMAP Phase 2). A missing
# --expect file was skipped silently ([ -f "$EXPECT" ]), so a caller that wrote
# its manifest to the wrong path got a PASS with reported-present never having run — the
# check disappearing rather than failing.
t "reported-present: a nonexistent expect file exits 2, it does not disappear"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --expect "$TEST_TMP/no-such-manifest"
  expect_exit 2
  expect_out "--expect file not found"
  expect_no_out "VERDICT: PASS"

# A relative --expect path is read from the worktree being checked, not from the shell's
# directory (run log item 27). The twin: a relative path with no such file in the worktree is
# still the exit-2 "not found", and the same names still fail reported-present when the commit lacks one.
t "reported-present: a relative manifest path is read from the worktree, not the shell directory"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  printf 'src/a.py\n' > "$repo/phase-files.txt"
  run_guard "$repo" --expect phase-files.txt
  expect_exit 0
  expect_out "VERDICT: PASS"

t "reported-present: a relative manifest path with no such file in the worktree exits 2"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  printf 'src/a.py\n' > "$TEST_TMP/outside-manifest.txt"
  run_guard "$repo" --expect outside-manifest.txt
  expect_exit 2
  expect_out "--expect file not found"

t "reported-present: a relative manifest that names a file missing from the commit still fails"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  printf 'src/a.py\nsrc/forgotten.py\n' > "$repo/phase-files.txt"
  run_guard "$repo" --expect phase-files.txt
  expect_exit 1
  expect_out "src/forgotten.py"

# A source file passed as the manifest used to be read line by line as paths: one reported-present failure
# per code line (36 KB in the run). It is refused once, at the first line that cannot be a path.
t "reported-present: a manifest that is a source file exits 2 with one short message, not a flood of reported-present lines"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  {
    printf 'import os\n\n'
    printf 'def main():\n'
    printf '    print("hello")\n'
  } > "$TEST_TMP/source-as-manifest.py"
  run_guard "$repo" --expect "$TEST_TMP/source-as-manifest.py"
  expect_exit 2
  expect_out "is not a repo path"
  expect_no_out "reported-present"
  expect_no_out "VERDICT"

t "reported-present: an indented line, a brace, an absolute path and a .. path each make the manifest unusable"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  for bad in '    src/a.py' 'x = {1}' '/etc/passwd' '../outside.py' 'C:/Users/x.py' '# comment' 'a;b.py'; do
    printf 'src/a.py\n%s\n' "$bad" > "$TEST_TMP/bad-manifest"
    run_guard "$repo" --expect "$TEST_TMP/bad-manifest"
    expect_exit 2
    expect_out "line 2 is not a repo path"
  done

t "reported-present: real repo paths with a space, brackets, parentheses or non-ASCII letters are still read as paths"
  repo=$(mk_repo)
  commit_files "$repo" "src/my file.py" "app/(auth)/[id]/page.tsx" "docs/caf$(printf '\303\251').md" src/a.py
  printf 'src/my file.py\napp/(auth)/[id]/page.tsx\ndocs/caf\303\251.md\nsrc/a.py\n' > "$TEST_TMP/odd-manifest"
  run_guard "$repo" --expect "$TEST_TMP/odd-manifest"
  expect_exit 0
  expect_out "VERDICT: PASS"

# ---------------------------------------------------------------------------
# Merge commits (ROADMAP.md Phase 2)
#
# `git diff-tree <merge>` prints NO files for a merge commit, so the guard used
# to see an empty file list for one: an --expect manifest failed every entry,
# and with no manifest reported-present checked nothing at all. Sparkle lands work through PR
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
  expect_no_out "reported-present"

t "merge: an --expect file absent from the merge still fails"
  repo=$(mk_repo)
  mk_merge "$repo"
  printf 'src/side.py\nsrc/forgotten.py\n' > "$TEST_TMP/expect-merge-miss"
  run_guard "$repo" --expect "$TEST_TMP/expect-merge-miss"
  expect_exit 1
  expect_out "reported-present"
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
  expect_out "reported-present"
  expect_out "src/main.py"

t "merge: clean-tree and no-session-link still apply to a merge commit"
  repo=$(mk_repo)
  mk_merge "$repo"
  write_file "$repo" src/main.py "modified after the merge"
  run_guard "$repo"
  expect_exit 1
  expect_out "clean-tree"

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
  expect_out "clean-tree"

# ---------------------------------------------------------------------------
# Combined failures
# ---------------------------------------------------------------------------

t "clean-tree and reported-present can both fail on one run, and both are reported"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  write_file "$repo" src/a.py "modified after the commit"
  printf 'src/a.py\nsrc/forgotten.py\n' > "$TEST_TMP/expect-combined"
  run_guard "$repo" --expect "$TEST_TMP/expect-combined"
  expect_exit 1
  expect_out "clean-tree"
  expect_out "reported-present"
  expect_out "VERDICT: FAIL"

# ---------------------------------------------------------------------------
# no-session-link: no leaked account-gated session link in the commit message
# (ROADMAP.md Phase 2 -- pairs with scripts/pr-body-guard.sh's no-session-link, which only
# checks PR bodies; a commit message is more permanent, baked into history.)
# ---------------------------------------------------------------------------

t "no-session-link: a session link in the commit message subject fails"
  repo=$(mk_repo)
  printf 'content\n' > "$repo/a.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "fix: close the gap https://claude.ai/code/session_abc123"
  run_guard "$repo"
  expect_exit 1
  expect_out "no-session-link"

t "no-session-link: a session link in a trailer (not the subject) still fails"
  repo=$(mk_repo)
  printf 'content\n' > "$repo/a.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "$(printf 'fix: close the gap\n\nClaude-Session: https://claude.ai/code/session_abc123\n')"
  run_guard "$repo"
  expect_exit 1
  expect_out "no-session-link"

t "no-session-link: a commit message with no session link passes"
  repo=$(mk_repo)
  printf 'content\n' > "$repo/a.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "fix: close the gap, no link here"
  run_guard "$repo"
  expect_exit 0

t "no-session-link: an ordinary claude.ai link with no session_ path segment passes"
  repo=$(mk_repo)
  printf 'content\n' > "$repo/a.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "docs: see https://claude.ai/code for background"
  run_guard "$repo"
  expect_exit 0

t "no-session-link and clean-tree can both fail on one run, and both are reported"
  repo=$(mk_repo)
  printf 'content\n' > "$repo/a.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "fix: leaked link https://claude.ai/code/session_xyz"
  write_file "$repo" a.txt "modified after the commit"
  run_guard "$repo"
  expect_exit 1
  expect_out "clean-tree"
  expect_out "no-session-link"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86): ENH-03, set lookup for reported-present -----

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
    # shellcheck disable=SC2154  # _current is set by t() in tests/lib/assert.sh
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

# --- workers-dispatched (ROADMAP.md Phase 96) ---------------------------------
#
# The first live full-pipeline run had the build orchestrator do the TDD,
# verify, standards and adversarial steps itself and write a ledger saying they ran.
# The ledger validator accepted it: it checks the ledger's shape, not that work was done.
# workers-dispatched asks the dispatch log hooks/dispatch-record.sh keeps, one line per agent that ran.
# It judges a spec task, one whose task file has an Implementation Roadmap; it reads no
# workflow ledger (ROADMAP.md Phase 97).

WORKERS6="build-tdd-agent build-verifier-agent build-standards-agent build-adversarial-verifier-agent"

# mk_build <branch> — a repo on <branch> whose task file is a spec task's: it has an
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

# log_dispatch <repo> <agent> <slug> [epoch] — what the hook writes. The epoch defaults to
# now, which is after every fixture commit, so it falls inside the phase being checked. A
# standards dispatch also carries every lens file, unedited, as a normal run's does (lenses-delivered below),
# and the standards and TDD dispatches carry the empty rules block, as a normal run's does in a
# project with no agent rules (rules-delivered below).
CG_ROOT=$(cd "$(dirname "$GUARD")/.." && pwd)
# shellcheck source=../../scripts/lib/lens-block.sh
. "$CG_ROOT/scripts/lib/lens-block.sh"
# lens_field_except <id>... -- the lenses= field the hook writes when every lens file was
# pasted unedited, leaving out the ids named.
lens_field_except() {
  local f id out="" skip=" $* "
  for f in "$CG_ROOT"/context/lenses/*.md; do
    id="${f##*/}"; id="${id%.md}"
    case "$skip" in *" $id "*) continue ;; esac
    out="${out:+$out,}$id:$(lens_hash_file "$f"):ok"
  done
  printf 'lenses=%s' "$out"
}
# clean_results <id>... -- the `Lens results:` entries of a report that found nothing under those
# lenses: pass, or 0 for a lens that counts (the two advise-by-default lenses are among those).
clean_results() {
  local id out=""
  for id in "$@"; do
    case "$id" in
      readability-complexity|code-smells|process-integrity|naming-glossary) out="${out:+$out, }${id//-/_}: 0" ;;
      *) out="${out:+$out, }${id//-/_}: pass" ;;
    esac
  done
  printf '%s' "$out"
}
# std_report <repo> <slug> <lenses= field> -- keep a clean report for a dispatch that carried those
# lenses, where hooks/dispatch-record.sh keeps one, and print the report= field (report-agrees below).
std_report() {
  local rid="std$RANDOM$RANDOM" ids
  ids=$(printf '%s' "${3#lenses=}" | tr ',' '\n' | cut -d: -f1 | tr '\n' ' ')
  mkdir -p "$1/.git/sparkle-reports/$2"
  # shellcheck disable=SC2086  # one lens id per word
  printf 'STANDARDS AGENT COMPLETE: PASS\n\n- Lens results: {%s}\n' "$(clean_results $ids)" > "$1/.git/sparkle-reports/$2/$rid.md"
  write_reads "$1" "$2" "$rid"
  printf 'report=%s' "$rid"
}
# write_reads <repo> <slug> <id> -- the list hooks/dispatch-record.sh files beside a report: every
# file the repo holds, opened (standards-report-check reads). Its own rule has its own tests.
write_reads() {
  git -C "$1" ls-files --cached --others --exclude-standard | sed "s#^#$(git -C "$1" rev-parse --show-toplevel)/#" \
    > "$1/.git/sparkle-reports/$2/$3.reads"
}
# log_tests <repo> <slug> [epoch] -- what hooks/test-run-record.sh writes for a phase whose tests
# failed and then passed on the code HEAD holds (tests-proven, below): a fail line, then a pass line with
# HEAD's code hash. log_dispatch writes it with every TDD dispatch, as a real TDD agent's runs come
# with its dispatch, so the workers-dispatched to rules-delivered cases are not about tests-proven.
# shellcheck source=../../scripts/lib/code-hash.sh
. "$CG_ROOT/scripts/lib/code-hash.sh"
log_tests() {
  local t="${3:-$(date +%s)}" h
  h=$(code_hash_tree "$1" HEAD)
  printf '%s\tbuild-tdd-agent\t%s\tfail\t%s\tnpm test\n%s\tmain\t%s\tpass\t%s\tnpm test\n' \
    "$t" "$2" "$h" "$t" "$2" "$h" >> "$1/.git/sparkle-test-runs.log"
}
log_dispatch() {
  [ "$2" != build-tdd-agent ] || log_tests "$1" "$3" "${4:-}"
  if [ "$2" = build-standards-agent ]; then
    printf '%s\t%s\t%s\t\t%s\t%s\trules=none\n' "${4:-$(date +%s)}" "$2" "$3" "$(lens_field_except)" "$(std_report "$1" "$3" "$(lens_field_except)")" >> "$1/.git/sparkle-dispatches.log"
  elif [ "$2" = build-tdd-agent ]; then
    printf '%s\t%s\t%s\t\trules=none\n' "${4:-$(date +%s)}" "$2" "$3" >> "$1/.git/sparkle-dispatches.log"
  else
    printf '%s\t%s\t%s\n' "${4:-$(date +%s)}" "$2" "$3" >> "$1/.git/sparkle-dispatches.log"
  fi
}

# mk_fast <slug> <dropped-line> — a repo on feat/<slug> whose task file is a task that drops
# spec's (context/build-steps/spec-dropped.md): no Implementation Roadmap. <dropped-line> is the
# `dropped:` value /sparkle:build copies from Scout's graph entry into the task file's frontmatter;
# "" writes no line. The repo has NO graph, so workers-dispatched owes all four workers except what that line excuses.
# The repo's first branch is origin/HEAD, and its sparkle-config.md names itself as the metadata
# branch (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD:
# the name is read there, not from the task branch).
mk_fast() {
  local repo base
  repo=$(mk_repo)
  base=$(git -C "$repo" symbolic-ref --short HEAD)
  mkdir -p "$repo/.sparkle"
  printf 'metadata_branch: %s\n' "$base" > "$repo/.sparkle/sparkle-config.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm config
  set_origin_head "$repo" "$base"
  git -C "$repo" checkout -qb "feat/$1"
  mkdir -p "$repo/.sparkle/tasks"
  { printf -- '---\nslug: %s\nfeature: feat-x\nstatus: INITIALIZED\n' "$1"
    if [ -n "$2" ]; then printf 'dropped: %s\n' "$2"; fi
    printf -- '---\n\n# t\n\n## Task Description\n\nGreet by name.\n'; } > "$repo/.sparkle/tasks/$1.md"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "build($1): implement"
  printf '%s' "$repo"
}

t "workers-dispatched: a build whose workers were never dispatched fails, naming each worker"
  R6=$(mk_build feat/demo)
  run_guard "$R6"
  expect_exit 1
  expect_out "workers-dispatched"
  expect_out "build-tdd-agent"
  expect_out "build-adversarial-verifier-agent"

t "workers-dispatched: with all four workers logged for the item, it passes"
  R6b=$(mk_build feat/demo)
  for w in $WORKERS6; do log_dispatch "$R6b" "$w" demo; done
  run_guard "$R6b"
  expect_exit 0

t "workers-dispatched: a prefix outside scripts/lib/task-branch.sh's set is untouched (task/, wip/, and the old feature/)"
  for pfx in task wip feature; do
    R6c=$(mk_build "$pfx/demo")
    run_guard "$R6c"
    expect_exit 0
    expect_no_out "workers-dispatched"
  done

t "workers-dispatched: every task-branch prefix is judged: fix/, refactor/, docs/, chore/ ... fail with no workers"
  for pfx in $(bash -c '. "$1"; tb_types' _ "$(dirname "$GUARD")/lib/task-branch.sh"); do
    R6t=$(mk_build "$pfx/demo")
    run_guard "$R6t"
    expect_exit 1
    expect_out "no dispatch log"
  done

t "workers-dispatched on fix/<slug>: a spec build missing its standards and TDD dispatches fails, naming them"
  R6fx=$(mk_build fix/demo)
  for w in build-verifier-agent build-adversarial-verifier-agent; do log_dispatch "$R6fx" "$w" demo; done
  run_guard "$R6fx"
  expect_exit 1
  expect_out "no dispatch of build-tdd-agent"
  expect_out "no dispatch of build-standards-agent"

t "workers-dispatched to rules-delivered on fix/<slug>: all four workers, with their lenses, report and rules, pass (control)"
  R6fy=$(mk_build fix/demo)
  for w in $WORKERS6; do log_dispatch "$R6fy" "$w" demo; done
  run_guard "$R6fy"
  expect_exit 0

t "workers-dispatched: the admin branches are not task branches: sparkle is not a type"
  for b in sparkle/admin sparkle/ignite; do
    R6ad=$(mk_build "$b")
    run_guard "$R6ad"
    expect_exit 0
    expect_no_out "workers-dispatched"
  done

t "workers-dispatched: one missing worker fails and names only that worker"
  R6d=$(mk_build feat/demo)
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$R6d" "$w" demo; done
  run_guard "$R6d"
  expect_exit 1
  expect_out "build-adversarial-verifier-agent"
  expect_no_out "no dispatch of build-tdd-agent"

t "workers-dispatched: workers logged for a DIFFERENT item do not count"
  R6e=$(mk_build feat/demo)
  for w in $WORKERS6; do log_dispatch "$R6e" "$w" other-item; done
  run_guard "$R6e"
  expect_exit 1

t "workers-dispatched: a dispatch logged with no slug counts for nothing"
  R6f=$(mk_build feat/demo)
  for w in $WORKERS6; do log_dispatch "$R6f" "$w" ""; done
  run_guard "$R6f"
  expect_exit 1

# workers-dispatched is per phase (v16.5.0): a dispatch counts only at or after the committer time of the
# commit the checked one is built on. mk_phases makes that timeline explicit: the previous
# phase's commit at T1, this phase's commit at T3, so a dispatch at T2 is in this phase and
# one at T0 belongs to an earlier one.
T0=1700000000; T1=1700000100; T2=1700000200; T3=1700000300
# mk_phases <branch> — a spec task on <branch>: phase 1's commit at T1, phase 2's at T3.
mk_phases() {
  local repo slug="${1#*/}"
  repo=$(mk_repo)
  git -C "$repo" checkout -qb "$1"
  mkdir -p "$repo/.sparkle/tasks"
  printf '# t\n\n## Implementation Roadmap\n\n- [x] Phase 1: greet\n- [ ] Phase 2: wave\n' > "$repo/.sparkle/tasks/$slug.md"
  git -C "$repo" add -A
  GIT_COMMITTER_DATE="@$T1 +0000" git -C "$repo" commit -qm "Phase 1: greet"
  printf 'x\n' > "$repo/wave.py"
  git -C "$repo" add -A
  GIT_COMMITTER_DATE="@$T3 +0000" git -C "$repo" commit -qm "Phase 2: wave"
  printf '%s' "$repo"
}

t "workers-dispatched per phase: four workers dispatched during this phase pass"
  P1=$(mk_phases feat/demo)
  for w in $WORKERS6; do log_dispatch "$P1" "$w" demo "$T2"; done
  run_guard "$P1"
  expect_exit 0

t "workers-dispatched per phase: phase 1's dispatches do not cover phase 2 (a skipped worker fails)"
  P2=$(mk_phases feat/demo)
  for w in $WORKERS6; do log_dispatch "$P2" "$w" demo "$T0"; done
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$P2" "$w" demo "$T2"; done
  run_guard "$P2"
  expect_exit 1
  expect_out "build-adversarial-verifier-agent was dispatched for demo only before this phase began"
  expect_no_out "build-tdd-agent was dispatched"

t "workers-dispatched per phase: a dispatch in the same second as the phase's base commit counts"
  P3=$(mk_phases feat/demo)
  for w in $WORKERS6; do log_dispatch "$P3" "$w" demo "$T1"; done
  run_guard "$P3"
  expect_exit 0

t "workers-dispatched per phase: the boundary is the parent commit, not the checked commit itself"
  P4=$(mk_phases feat/demo)
  for w in $WORKERS6; do log_dispatch "$P4" "$w" demo "$T2"; done
  run_guard "$P4"
  expect_exit 0
  expect_no_out "only before this phase began"

t "workers-dispatched per phase: a root commit has no boundary, so every logged dispatch counts"
  P5=$(mktemp -d "$TEST_TMP/root.XXXXXX")
  _init_repo "$P5"
  git -C "$P5" checkout -qb feat/demo
  mkdir -p "$P5/.sparkle/tasks"
  printf '# t\n\n## Implementation Roadmap\n\n- [ ] Phase 1: greet\n' > "$P5/.sparkle/tasks/demo.md"
  git -C "$P5" add -A
  git -C "$P5" commit -qm "Phase 1: greet"
  for w in $WORKERS6; do log_dispatch "$P5" "$w" demo 1; done
  run_guard "$P5"
  expect_exit 0

# workers-dispatched and a background dispatch. Claude Code starts a subagent in the background by
# default, and the Agent call returns when it starts. hooks/dispatch-record.sh writes the line
# only when SubagentStop reports that agent id finished. These cases run the real hook on the
# two payloads a probe on Claude Code 2.1.325 saw: the launch, then the finish.
# bg_launch <repo> <agent> <agentId> / bg_finish <repo> <agent> <agentId> -- the hook, fired.
bg_launch() {
  (cd "$1" && jq -cn --arg a "sparkle:$2" --arg id "$3" \
    '{hook_event_name:"PostToolUse", tool_name:"Agent", tool_input:{subagent_type:$a, prompt:"slug: demo", run_in_background:true},
      tool_response:{isAsync:true, status:"async_launched", agentId:$id}}' | bash "$CG_ROOT/hooks/dispatch-record.sh")
}
bg_finish() {
  (cd "$1" && jq -cn --arg a "sparkle:$2" --arg id "$3" \
    '{hook_event_name:"SubagentStop", stop_hook_active:false, agent_id:$id, agent_type:$a}' | bash "$CG_ROOT/hooks/dispatch-record.sh")
}

t "workers-dispatched background: a worker launched with no finish on record fails, named as launched"
  R6bg=$(mk_build feat/demo)
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$R6bg" "$w" demo; done
  bg_launch "$R6bg" build-adversarial-verifier-agent abg1
  run_guard "$R6bg"
  expect_exit 1
  expect_out "workers-dispatched: build-adversarial-verifier-agent was launched for demo (agent abg1) but its finish is not on record"

t "workers-dispatched background: the same launch, once its finish is on record, passes (twin)"
  bg_finish "$R6bg" build-adversarial-verifier-agent abg1
  run_guard "$R6bg"
  expect_exit 0
  expect_no_out "workers-dispatched"

t "workers-dispatched background: a finish for another agent id does not finish this launch"
  R6bh=$(mk_build feat/demo)
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$R6bh" "$w" demo; done
  bg_launch "$R6bh" build-adversarial-verifier-agent abg1
  bg_finish "$R6bh" build-adversarial-verifier-agent abg2
  run_guard "$R6bh"
  expect_exit 1
  expect_out "build-adversarial-verifier-agent was launched for demo (agent abg1)"

t "workers-dispatched background: a launch for another task does not excuse this one"
  R6bi=$(mk_build feat/demo)
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$R6bi" "$w" demo; done
  (cd "$R6bi" && jq -cn '{hook_event_name:"PostToolUse", tool_name:"Agent", tool_input:{subagent_type:"sparkle:build-adversarial-verifier-agent", prompt:"slug: other"},
    tool_response:{status:"async_launched", agentId:"abg3"}}' | bash "$CG_ROOT/hooks/dispatch-record.sh")
  run_guard "$R6bi"
  expect_exit 1
  expect_out "no dispatch of build-adversarial-verifier-agent is recorded for demo"

t "workers-dispatched: a branch that is not a task branch is untouched"
  R6g=$(mk_repo)
  commit_files "$R6g" src/a.py
  run_guard "$R6g"
  expect_exit 0

t "workers-dispatched: a task branch with no task file is untouched"
  R6h=$(mk_repo)
  git -C "$R6h" checkout -qb feat/demo
  commit_files "$R6h" src/a.py
  run_guard "$R6h"
  expect_exit 0

t "workers-dispatched: Implementation Roadmap named only in prose or a deeper heading does not make a spec task"
  # It is a task that drops spec: the rule for one applies (it demands the agents it keeps), the spec rule does not.
  R6m=$(mk_fast demo "[build: no code]")
  printf '\nSee ## Implementation Roadmap later.\n\n### Implementation Roadmap notes\n' >> "$R6m/.sparkle/tasks/demo.md"
  git -C "$R6m" add -A; git -C "$R6m" commit -qm task
  run_guard "$R6m"
  expect_exit 0

t "workers-dispatched: a CRLF task file is still recognised as a spec task"
  R6i=$(mk_build feat/demo)
  sed -i 's/$/\r/' "$R6i/.sparkle/tasks/demo.md"
  git -C "$R6i" add -A; git -C "$R6i" commit -qm crlf
  run_guard "$R6i"
  expect_exit 1
  expect_out "workers-dispatched"

t "workers-dispatched: with no dispatch log at all it fails closed and says why"
  R6j=$(mk_build feat/demo)
  run_guard "$R6j"
  expect_exit 1
  expect_out "no dispatch log"

t "workers-dispatched: it has no override — --skip-workers is rejected, not honoured"
  R6k=$(mk_build feat/demo)
  run_guard "$R6k" --skip-workers
  expect_exit 2

# --- workers-dispatched on a task that drops spec (ROADMAP.md Phases 100 and 110) -----------------------
#
# A task that drops spec has no Implementation Roadmap and never reaches build's phase commit, so workers-dispatched used to
# skip it: the quality steps its Scout graph entry says it keeps were not checked at all.
# Now the same dispatch log must show an agent for each quality step the task KEEPS. A step
# dropped with a reason is not demanded; a step dropped with no reason is.

t "workers-dispatched spec dropped: a task that drops spec with no agent dispatched fails, naming each quality step's agent"
  F1=$(mk_fast demo "")
  log_dispatch "$F1" other-agent other-item
  run_guard "$F1"
  expect_exit 1
  expect_out "workers-dispatched"
  expect_out "no dispatch of build-tdd-agent"
  expect_out "no dispatch of build-verifier-agent"
  expect_out "no dispatch of build-standards-agent"
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched spec dropped: with all four agents logged for the item it passes"
  F2=$(mk_fast demo "")
  for w in $WORKERS6; do log_dispatch "$F2" "$w" demo; done
  run_guard "$F2"
  expect_exit 0

t "workers-dispatched spec dropped: only the TDD agent logged (what the old inline path did) fails on the other three"
  F3=$(mk_fast demo "[]")
  log_dispatch "$F3" build-tdd-agent demo
  run_guard "$F3"
  expect_exit 1
  expect_no_out "no dispatch of build-tdd-agent"
  expect_out "no dispatch of build-verifier-agent"
  expect_out "no dispatch of build-standards-agent"
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched spec dropped: a step dropped WITH a reason is not demanded"
  F4=$(mk_fast demo "[spec: touches 1 file; adversarial: a rename, nothing to mutate]")
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$F4" "$w" demo; done
  run_guard "$F4"
  expect_exit 0

t "workers-dispatched spec dropped: dropping one step demands the others -- the dropped step excuses only itself"
  F5=$(mk_fast demo "[adversarial: a rename, nothing to mutate]")
  log_dispatch "$F5" build-tdd-agent demo
  run_guard "$F5"
  expect_exit 1
  expect_out "no dispatch of build-verifier-agent"
  expect_out "no dispatch of build-standards-agent"
  expect_no_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched spec dropped: a quality step named in dropped with NO reason is still demanded"
  F6=$(mk_fast demo "[adversarial:; verifier: ]")
  for w in build-tdd-agent build-standards-agent; do log_dispatch "$F6" "$w" demo; done
  run_guard "$F6"
  expect_exit 1
  expect_out "no dispatch of build-verifier-agent"
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched spec dropped: a dropped list that is not step: reason entries excuses nothing"
  F7=$(mk_fast demo "[verifier, standards, adversarial]")
  log_dispatch "$F7" build-tdd-agent demo
  run_guard "$F7"
  expect_exit 1
  expect_out "no dispatch of build-verifier-agent"

t "workers-dispatched spec dropped: build dropped with a reason drops the quality steps with it"
  F8=$(mk_fast demo "[build: docs only, no code to test]")
  run_guard "$F8"
  expect_exit 0

t "workers-dispatched spec dropped: agents logged for a DIFFERENT item do not count"
  F9=$(mk_fast demo "")
  for w in $WORKERS6; do log_dispatch "$F9" "$w" other-item; done
  run_guard "$F9"
  expect_exit 1

t "workers-dispatched spec dropped: with no dispatch log at all it fails closed and says why"
  F10=$(mk_fast demo "")
  run_guard "$F10"
  expect_exit 1
  expect_out "no dispatch log"

t "workers-dispatched spec dropped: a CRLF task file still reads its dropped line"
  F11=$(mk_fast demo "[adversarial: a rename, nothing to mutate]")
  sed -i 's/$/\r/' "$F11/.sparkle/tasks/demo.md"
  git -C "$F11" add -A; git -C "$F11" commit -qm crlf
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$F11" "$w" demo; done
  run_guard "$F11"
  expect_exit 0

# The task file is written by the model, so where Scout's approved graph has the task's entry
# it wins: a task file cannot waive a step the human did not approve dropping. The graph sits on
# the metadata branch (here the repo's first branch, named in origin/HEAD's sparkle-config.md),
# never in the task branch's own tree (bug hunt 2026-11-06, BUG-104).

# meta_graph <repo> -- stdin: a feat-x graph. Commits it on the metadata branch mk_fast set up
# (the repo's first branch), then returns to the task branch.
meta_graph() {
  local cur base
  cur=$(git -C "$1" rev-parse --abbrev-ref HEAD)
  base=$(awk '/^metadata_branch:/ { print $2; exit }' "$1/.sparkle/sparkle-config.md")
  git -C "$1" checkout -q "$base"
  mkdir -p "$1/.sparkle/roadmap"
  cat > "$1/.sparkle/roadmap/feat-x.md"
  git -C "$1" add -A; git -C "$1" commit -qm graph
  git -C "$1" checkout -q "$cur"
}

t "workers-dispatched spec dropped: the approved graph's entry wins over a task file that claims more was dropped"
  F12=$(mk_fast demo "[verifier: skip; standards: skip; adversarial: skip]")
  meta_graph "$F12" <<'GRAPH'
---
version: next
status: planned
tasks:
  - slug: other
    dropped: [verifier: not mine]
  - slug: demo
    dropped: []
---

# Feature
GRAPH
  log_dispatch "$F12" build-tdd-agent demo
  run_guard "$F12"
  expect_exit 1
  expect_out "no dispatch of build-verifier-agent"
  expect_out "no dispatch of build-standards-agent"
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched spec dropped: the graph entry's own dropped list excuses a step"
  F13=$(mk_fast demo "")
  meta_graph "$F13" <<'GRAPH'
---
version: next
status: planned
tasks:
  - slug: demo
    dropped: [spec: a one-file fix; adversarial: a rename, nothing to mutate]
---

# Feature
GRAPH
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$F13" "$w" demo; done
  run_guard "$F13"
  expect_exit 0

# A graph still waiting on the admin PR is not in the task branch's tree. The task file is
# written by the model, so workers-dispatched reads Scout's approved graph where the other readers do -- the
# metadata branch, then the sparkle/admin tip -- and trusts the task file's copy only when
# no graph has the entry (context/scout.md § Commit).

# default_config <repo> <text> -- commits <text> as the sparkle-config.md on origin/HEAD's branch,
# where the metadata branch's name is read
# (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD), then returns to the branch it was on.
default_config() {
  local cur def
  cur=$(git -C "$1" rev-parse --abbrev-ref HEAD)
  def=$(git -C "$1" symbolic-ref --short refs/remotes/origin/HEAD)
  git -C "$1" checkout -q "$def"
  printf '%s\n' "$2" > "$1/.sparkle/sparkle-config.md"
  git -C "$1" add -A; git -C "$1" commit -qm "default config"
  git -C "$1" checkout -q "$cur"
}

# graph_on_branch <repo> <branch> <dropped-line> [<slug>] -- cuts <branch> from the commit before
# the task branch's tip and commits a feat-x graph there with one entry (slug default: demo),
# then returns to the task branch.
graph_on_branch() {
  local repo="$1" branch="$2" dropped="$3" slug="${4:-demo}" cur
  cur=$(git -C "$repo" rev-parse --abbrev-ref HEAD)
  git -C "$repo" checkout -qb "$branch" "$cur~1"
  mkdir -p "$repo/.sparkle/roadmap"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: %s\n    dropped: %s\n---\n\n# Feature\n' \
    "$slug" "$dropped" > "$repo/.sparkle/roadmap/feat-x.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm "graph on $branch"
  git -C "$repo" checkout -q "$cur"
}

t "workers-dispatched spec dropped: a graph only on the admin branch waives MORE than the task file claims -> the claim is ignored"
  F15=$(mk_fast demo "[verifier: skip; standards: skip; adversarial: skip]")
  graph_on_branch "$F15" sparkle/admin "[]"
  log_dispatch "$F15" build-tdd-agent demo
  run_guard "$F15"
  expect_exit 1
  expect_out "no dispatch of build-verifier-agent"
  expect_out "no dispatch of build-standards-agent"
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched spec dropped: a graph only on the admin branch waives LESS than the task file claims -> its own drop is honoured"
  F16=$(mk_fast demo "")
  graph_on_branch "$F16" sparkle/admin "[spec: a one-file fix; adversarial: a rename, nothing to mutate]"
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$F16" "$w" demo; done
  run_guard "$F16"
  expect_exit 0

t "workers-dispatched spec dropped: the remote-tracking admin ref is read too"
  F17=$(mk_fast demo "[verifier: skip; standards: skip; adversarial: skip]")
  graph_on_branch "$F17" sparkle/admin "[]"
  git -C "$F17" update-ref refs/remotes/origin/sparkle/admin sparkle/admin
  git -C "$F17" branch -q -D sparkle/admin
  log_dispatch "$F17" build-tdd-agent demo
  run_guard "$F17"
  expect_exit 1
  expect_out "no dispatch of build-verifier-agent"

t "workers-dispatched spec dropped: a graph only on the metadata branch (named in origin/HEAD's sparkle-config.md) is read"
  F18=$(mk_fast demo "[verifier: skip; standards: skip; adversarial: skip]")
  default_config "$F18" 'metadata_branch: dev    # truth lives here'
  graph_on_branch "$F18" dev "[]"
  log_dispatch "$F18" build-tdd-agent demo
  run_guard "$F18"
  expect_exit 1
  expect_out "no dispatch of build-standards-agent"

t "workers-dispatched spec dropped: the metadata branch is looked at before the admin tip"
  F19=$(mk_fast demo "")
  default_config "$F19" 'metadata_branch: dev'
  graph_on_branch "$F19" dev "[spec: a one-file fix; adversarial: a rename, nothing to mutate]"
  git -C "$F19" checkout -q feat/demo
  graph_on_branch "$F19" sparkle/admin "[]"
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$F19" "$w" demo; done
  run_guard "$F19"
  expect_exit 0

t "workers-dispatched spec dropped: a graph on another branch with no entry for this task is not an answer -> the task file's copy is the fallback"
  F20=$(mk_fast demo "[adversarial: a rename, nothing to mutate]")
  graph_on_branch "$F20" sparkle/admin "[]" some-other-task
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$F20" "$w" demo; done
  run_guard "$F20"
  expect_exit 0

t "workers-dispatched spec dropped: found nowhere, the fallback still needs a reason for each dropped step"
  F21=$(mk_fast demo "[adversarial:; verifier: ]")
  graph_on_branch "$F21" sparkle/admin "[]" some-other-task
  for w in build-tdd-agent build-standards-agent; do log_dispatch "$F21" "$w" demo; done
  run_guard "$F21"
  expect_exit 1
  expect_out "no dispatch of build-verifier-agent"
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched spec dropped: found nowhere and no dropped line at all demands all four"
  F22=$(mk_fast demo "")
  graph_on_branch "$F22" sparkle/admin "[]" some-other-task
  run_guard "$F22"
  expect_exit 1
  expect_out "no dispatch of build-tdd-agent"
  expect_out "no dispatch of build-adversarial-verifier-agent"

# docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD:
# the metadata branch's name is read from origin/HEAD's sparkle-config.md, never the commit
# under check's. A task commit could otherwise point it at a branch holding a graph it made.

t "metadata branch from origin/HEAD: a task commit that points metadata_branch at a branch it made does not excuse a step"
  F23=$(mk_fast demo "")
  meta_graph "$F23" <<'GRAPH'
---
version: next
status: planned
tasks:
  - slug: demo
    dropped: []
---

# Feature
GRAPH
  graph_on_branch "$F23" evil "[build: trivial change]"
  printf 'metadata_branch: evil\n' > "$F23/.sparkle/sparkle-config.md"
  git -C "$F23" add -A; git -C "$F23" commit -qm "build(demo): repoint"
  run_guard "$F23"
  expect_exit 1
  expect_out "no dispatch of build-tdd-agent"
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "metadata branch from origin/HEAD: with no origin/HEAD the task file's dropped line excuses nothing, and the fix is printed"
  F24=$(mk_fast demo "[adversarial: a rename, nothing to mutate]")
  git -C "$F24" symbolic-ref --delete refs/remotes/origin/HEAD
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$F24" "$w" demo; done
  run_guard "$F24"
  expect_exit 1
  expect_out "no dispatch of build-adversarial-verifier-agent"
  expect_out "Scout's graph was not read"
  expect_out "git remote set-head origin --auto"

t "metadata branch from origin/HEAD, control: with no origin/HEAD and all four agents dispatched, workers-dispatched passes"
  F25=$(mk_fast demo "[adversarial: a rename, nothing to mutate]")
  git -C "$F25" symbolic-ref --delete refs/remotes/origin/HEAD
  for w in $WORKERS6; do log_dispatch "$F25" "$w" demo; done
  run_guard "$F25"
  expect_exit 0

t "metadata branch from origin/HEAD, control: a task with no feature: key still reads its own dropped line, origin/HEAD or not"
  F26=$(mk_fast demo "[adversarial: a rename, nothing to mutate]")
  sed '/^feature: /d' "$F26/.sparkle/tasks/demo.md" > "$F26/t.tmp"; mv "$F26/t.tmp" "$F26/.sparkle/tasks/demo.md"
  git -C "$F26" add -A; git -C "$F26" commit -qm "no feature"
  # The phase commit is built on a task file with no feature: key (workers-dispatched reads the parent's, BUG-400).
  printf 'def greet(): pass\n' > "$F26/greet.py"
  git -C "$F26" add -A; git -C "$F26" commit -qm "build(demo): implement"
  git -C "$F26" symbolic-ref --delete refs/remotes/origin/HEAD
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$F26" "$w" demo; done
  run_guard "$F26"
  expect_exit 0

# Every task is on <type>/<slug>, and the type says nothing about whether
# the task drops spec. Two things do: the task file's Implementation Roadmap, and Scout's approved
# graph (read through scripts/lib/approved-graph.sh, never from the commit under check).

t "workers-dispatched one prefix: a feat/ task whose graph entry drops spec owes the four workers"
  F14=$(mk_fast demo "")
  meta_graph "$F14" <<'GRAPH'
---
version: next
status: planned
tasks:
  - slug: demo
    dropped: [spec: a one-file fix]
---

# Feature
GRAPH
  run_guard "$F14"
  expect_exit 1
  expect_out "no dispatch of build-tdd-agent"
  expect_out "no dispatch of build-verifier-agent"
  expect_out "no dispatch of build-standards-agent"
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched one prefix: that task passes when the four workers were dispatched"
  F14b=$(mk_fast demo "")
  meta_graph "$F14b" <<'GRAPH'
---
version: next
status: planned
tasks:
  - slug: demo
    dropped: [spec: a one-file fix]
---

# Feature
GRAPH
  for w in $WORKERS6; do log_dispatch "$F14b" "$w" demo; done
  run_guard "$F14b"
  expect_exit 0

t "workers-dispatched one prefix: a branch outside the set is no proof: the same task on task/ is not judged"
  F14c=$(mk_fast demo "")
  meta_graph "$F14c" <<'GRAPH'
---
version: next
status: planned
tasks:
  - slug: demo
    dropped: [spec: a one-file fix]
---

# Feature
GRAPH
  git -C "$F14c" branch -m feat/demo task/demo
  run_guard "$F14c"
  expect_exit 0
  expect_no_out "workers-dispatched"

t "workers-dispatched one prefix: no graph at all owes all four workers, whatever the branch is called"
  F14d=$(mk_repo)
  git -C "$F14d" checkout -qb feat/demo
  mkdir -p "$F14d/.sparkle/tasks"
  printf '# t\n\n## Task Description\n\nGreet.\n' > "$F14d/.sparkle/tasks/demo.md"
  git -C "$F14d" add -A; git -C "$F14d" commit -qm t
  run_guard "$F14d"
  expect_exit 1
  expect_out "no dispatch log"
  log_dispatch "$F14d" other-agent other-item
  run_guard "$F14d"
  expect_exit 1
  expect_out "no dispatch of build-tdd-agent"
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched one prefix: a graph that KEEPS spec makes it a spec task even with no Implementation Roadmap"
  F14e=$(mk_fast demo "[spec: the task file says spec was dropped; adversarial: so says the file]")
  meta_graph "$F14e" <<'GRAPH'
---
version: next
status: planned
tasks:
  - slug: demo
    dropped: []
---

# Feature
GRAPH
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$F14e" "$w" demo; done
  run_guard "$F14e"
  expect_exit 1
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched one prefix: a graph that keeps spec and drops only a quality step still owes all four (a spec task excuses none)"
  F14g=$(mk_fast demo "")
  meta_graph "$F14g" <<'GRAPH'
---
version: next
status: planned
tasks:
  - slug: demo
    dropped: [adversarial: a rename, nothing to mutate]
---

# Feature
GRAPH
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$F14g" "$w" demo; done
  run_guard "$F14g"
  expect_exit 1
  expect_out "no dispatch of build-adversarial-verifier-agent"

t "workers-dispatched one prefix: a task file that claims spec was dropped is not proof when the graph keeps it"
  F14f=$(mk_fast demo "[spec: claimed in the task file]")
  meta_graph "$F14f" <<'GRAPH'
---
version: next
status: planned
tasks:
  - slug: demo
    dropped: []
---

# Feature
GRAPH
  run_guard "$F14f"
  expect_exit 1
  expect_out "no dispatch of build-tdd-agent"

# --- lenses-delivered (docs/quality-programme-design.md § The lenses are pasted) ------------
#
# The standards agent used to be told to read its lens files; on the stock prompt, none of six
# dispatches read every one, and its report still said `pass` for each. Now the session pastes
# `scripts/quality-lenses.sh --inject` into the dispatch, hooks/dispatch-record.sh records each
# pasted lens's hash, and lenses-delivered refuses the phase commit unless the LAST standards dispatch of the
# phase carried every lens the loader lists as `load`, at the hash of the file on disk.

# log_raw <repo> <agent> <slug> <epoch> <fifth field> -- one hook line, written as given, with a
# clean report for the lenses it carried (report-agrees below) and the empty rules block (rules-delivered below): lenses-delivered's
# cases are about the lenses alone.
log_raw() { printf '%s\t%s\t%s\t\t%s\t%s\trules=none\n' "$4" "$2" "$3" "$5" "$(std_report "$1" "$3" "$5")" >> "$1/.git/sparkle-dispatches.log"; }
# log_others <repo> <slug> -- the three workers other than standards, now.
log_others() {
  local w
  for w in build-tdd-agent build-verifier-agent build-adversarial-verifier-agent; do log_dispatch "$1" "$w" "$2"; done
}

t "lenses-delivered: a standards dispatch that carried no lens text fails, naming each lens and the fix"
  L1=$(mk_build feat/demo)
  log_others "$L1" demo
  log_raw "$L1" build-standards-agent demo "$(date +%s)" ""
  run_guard "$L1"
  expect_exit 1
  expect_out "lenses-delivered: lens code-security (context/lenses/code-security.md) was not in the last standards dispatch recorded for demo in this phase"
  expect_out "lens resource-use"
  expect_out "paste the output of scripts/quality-lenses.sh --inject into the standards prompt"
  expect_no_out "workers-dispatched"

t "lenses-delivered: with every lens pasted at its file's hash, it passes"
  L2=$(mk_build feat/demo)
  for w in $WORKERS6; do log_dispatch "$L2" "$w" demo; done
  run_guard "$L2"
  expect_exit 0
  expect_no_out "lenses-delivered"

t "lenses-delivered: one lens left out fails and names only that lens"
  L3=$(mk_build feat/demo)
  log_others "$L3" demo
  log_raw "$L3" build-standards-agent demo "$(date +%s)" "$(lens_field_except resource-use)"
  run_guard "$L3"
  expect_exit 1
  expect_out "lenses-delivered: lens resource-use "
  expect_no_out "lens code-security"

t "lenses-delivered: a lens pasted with different text fails, and says the text differs"
  L4=$(mk_build feat/demo)
  log_others "$L4" demo
  log_raw "$L4" build-standards-agent demo "$(date +%s)" "$(lens_field_except resource-use),resource-use:$(printf 'edited\n' | lens_canon | _lens_sha256):altered"
  run_guard "$L4"
  expect_exit 1
  expect_out "lenses-delivered: lens resource-use reached the last standards dispatch for demo with different text"
  expect_out "paste scripts/quality-lenses.sh --inject's output unedited"

t "lenses-delivered: the last standards dispatch counts -- an earlier one that carried the lenses does not cover it"
  L5=$(mk_build feat/demo)
  log_others "$L5" demo
  now=$(date +%s)
  log_raw "$L5" build-standards-agent demo "$now" "$(lens_field_except)"
  log_raw "$L5" build-standards-agent demo "$now" ""
  run_guard "$L5"
  expect_exit 1
  expect_out "lenses-delivered: lens code-security "

t "lenses-delivered: lenses pasted before this phase began do not count"
  L6=$(mk_phases feat/demo)
  for w in build-tdd-agent build-verifier-agent build-adversarial-verifier-agent; do log_dispatch "$L6" "$w" demo "$T2"; done
  log_raw "$L6" build-standards-agent demo "$T0" "$(lens_field_except)"
  log_raw "$L6" build-standards-agent demo "$T2" ""
  run_guard "$L6"
  expect_exit 1
  expect_out "lenses-delivered: lens code-security "

t "lenses-delivered: a standards dispatch from an earlier phase is not judged -- workers-dispatched refuses, lenses-delivered adds nothing"
  # Only this phase's standards dispatch can be judged. Phase 1's, here with no lenses, is
  # outside the phase; lenses-delivered must not reach back to it.
  L6b=$(mk_phases feat/demo)
  for w in build-tdd-agent build-verifier-agent build-adversarial-verifier-agent; do log_dispatch "$L6b" "$w" demo "$T2"; done
  log_raw "$L6b" build-standards-agent demo "$T0" ""
  run_guard "$L6b"
  expect_exit 1
  expect_out "build-standards-agent was dispatched for demo only before this phase began"
  expect_no_out "lenses-delivered"

t "lenses-delivered: a lens the project's quality.md turns off is not demanded"
  L7=$(mk_build feat/demo)
  mkdir -p "$L7/.sparkle"
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: resource-use\n    mode: off\n```\n' > "$L7/.sparkle/quality.md"
  git -C "$L7" add -A; git -C "$L7" commit -qm "phase 1: quality"
  log_others "$L7" demo
  log_raw "$L7" build-standards-agent demo "$(date +%s)" "$(lens_field_except resource-use)"
  run_guard "$L7"
  expect_exit 0

t "lenses-delivered: the phase's own files reach the loader -- an API schema demands the API lens"
  L8=$(mk_build feat/demo)
  printf 'openapi: 3.0.0\n' > "$L8/openapi.yaml"
  git -C "$L8" add -A; git -C "$L8" commit -qm "phase 2: api"
  log_others "$L8" demo
  log_raw "$L8" build-standards-agent demo "$(date +%s)" "$(lens_field_except api-security)"
  run_guard "$L8"
  expect_exit 1
  expect_out "lenses-delivered: lens api-security "
  # control: the same phase with no API file does not ask for it
  L8b=$(mk_build feat/demo)
  printf 'x\n' > "$L8b/notes.txt"
  git -C "$L8b" add -A; git -C "$L8b" commit -qm "phase 2: notes"
  log_others "$L8b" demo
  log_raw "$L8b" build-standards-agent demo "$(date +%s)" "$(lens_field_except api-security llm-security)"
  run_guard "$L8b"
  expect_exit 0

t "lenses-delivered: a request handler in the phase demands the service lenses, and a CLI file does not"
  L8c=$(mk_build feat/demo)
  printf 'from flask import Flask\napp = Flask(__name__)\n\n@app.route("/")\ndef index():\n    return "ok"\n' > "$L8c/app.py"
  git -C "$L8c" add -A; git -C "$L8c" commit -qm "phase 2: handler"
  log_others "$L8c" demo
  log_raw "$L8c" build-standards-agent demo "$(date +%s)" "$(lens_field_except operability)"
  run_guard "$L8c"
  expect_exit 1
  expect_out "lenses-delivered: lens operability "
  L8d=$(mk_build feat/demo)
  printf 'import sys\nprint(sys.argv)\n' > "$L8d/cli.py"
  git -C "$L8d" add -A; git -C "$L8d" commit -qm "phase 2: cli"
  log_others "$L8d" demo
  log_raw "$L8d" build-standards-agent demo "$(date +%s)" "$(lens_field_except operability observability)"
  run_guard "$L8d"
  expect_exit 0

t "lenses-delivered: a lens the loader rules out (no journey design, no API) is not owed -- and is once its condition holds"
  # docs/quality-programme-design.md § Lenses decide their own n/a: the loader, not the agent, decides that these two
  # lenses do not apply, and lenses-delivered owes only what it loads.
  L8c=$(mk_build feat/demo)
  log_others "$L8c" demo
  log_raw "$L8c" build-standards-agent demo "$(date +%s)" "$(lens_field_except functional-completeness documentation-accuracy api-security llm-security)"
  run_guard "$L8c"
  expect_exit 0
  expect_no_out "lenses-delivered"
  # control: a journey design for the task, committed in the phase, makes functional-completeness owed
  L8d=$(mk_build feat/demo)
  mkdir -p "$L8d/.sparkle/design"
  printf '# Journey\n' > "$L8d/.sparkle/design/demo-flow-user-journey.md"
  git -C "$L8d" add -A; git -C "$L8d" commit -qm "phase 2: journey"
  log_others "$L8d" demo
  log_raw "$L8d" build-standards-agent demo "$(date +%s)" "$(lens_field_except functional-completeness documentation-accuracy api-security llm-security)"
  run_guard "$L8d"
  expect_exit 1
  expect_out "lenses-delivered: lens functional-completeness "
  expect_no_out "lens documentation-accuracy"

t "lenses-delivered: with no standards dispatch in the phase, workers-dispatched refuses it and lenses-delivered adds nothing"
  L9=$(mk_build feat/demo)
  log_others "$L9" demo
  run_guard "$L9"
  expect_exit 1
  expect_out "no dispatch of build-standards-agent"
  expect_no_out "lenses-delivered"

t "lenses-delivered: a quality.md that fails its own check refuses, with the fix"
  L10=$(mk_build feat/demo)
  mkdir -p "$L10/.sparkle"
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: speed\n    mode: enforce\n```\n' > "$L10/.sparkle/quality.md"
  git -C "$L10" add -A; git -C "$L10" commit -qm "phase 1: quality"
  for w in $WORKERS6; do log_dispatch "$L10" "$w" demo; done
  run_guard "$L10"
  expect_exit 1
  expect_out "lenses-delivered: scripts/quality-lenses.sh could not list this phase's lenses (exit 1"

# --- lenses-delivered and the fill line (docs/quality-programme-design.md § The lenses are pasted, "The hook fills the blocks") --
#
# The session writes `=== FILL LENSES ...` and hooks/dispatch-fill.sh puts the loader's output in
# its place before the agent starts; hooks/dispatch-record.sh then re-hashes the prompt that was
# sent. These cases run both real hooks, in the order Claude Code runs them, so each case is what
# lenses-delivered makes of one way a standards prompt can reach the agent. Twins: a filled line passes and an
# unfilled one fails; a hand paste passes and a hand paste with one changed line fails.

# std_send <repo> <prompt file> -- one standards dispatch: dispatch-fill.sh on PreToolUse (when it
# allows, its updatedInput prompt is the one sent; otherwise the prompt goes out as written, as when
# the hook could not run), then dispatch-record.sh on PostToolUse for a completed call whose report
# is clean for every lens the sent prompt carried. Sets FILL_DECISION.
std_send() {
  local repo="$1" pf="$2" rid="std$RANDOM$RANDOM" out ids report
  out=$(cd "$repo" && jq -cn --rawfile p "$pf" --arg c "$repo" \
    '{hook_event_name:"PreToolUse", tool_name:"Agent", cwd:$c, tool_input:{subagent_type:"sparkle:build-standards-agent", description:"SL · Standards check", prompt:$p}}' \
    | bash "$CG_ROOT/hooks/dispatch-fill.sh" 2>/dev/null)
  FILL_DECISION=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecision // "none"' 2>/dev/null)
  FILL_DECISION=${FILL_DECISION:-none}
  if [ "$FILL_DECISION" = allow ]; then printf '%s' "$out" | jq -j '.hookSpecificOutput.updatedInput.prompt' > "$pf.sent"
  else cp "$pf" "$pf.sent"; fi
  ids=$(tr -d '\r' < "$pf.sent" | awk '/^=== LENS / { print $3 }' | tr '\n' ' ')
  # shellcheck disable=SC2086  # one lens id per word
  report=$(printf 'STANDARDS AGENT COMPLETE: PASS\n\n- Lens results: {%s}\n' "$(clean_results $ids)")
  (cd "$repo" && jq -cn --rawfile p "$pf.sent" --arg c "$repo" --arg id "$rid" --arg r "$report" \
    '{hook_event_name:"PostToolUse", tool_name:"Agent", cwd:$c, tool_input:{subagent_type:"sparkle:build-standards-agent", prompt:$p},
      tool_response:{status:"completed", agentId:$id, content:[{type:"text", text:$r}]}}' \
    | bash "$CG_ROOT/hooks/dispatch-record.sh")
  [ -f "$repo/.git/sparkle-reports/demo/$rid.md" ] && write_reads "$repo" demo "$rid"
}
# fill_prompt <repo> <lens part> -- a standards prompt for demo whose Lenses section is <lens part>
# and whose Agent Rules section is the empty block, in a file outside <repo> (so it is not a file
# of the phase); prints the path.
fill_prompt() {
  local f
  f=$(mktemp "$TEST_TMP/prompt.XXXXXX")
  printf 'slug: demo\n\n## Lenses\n%s\n\n## Agent Rules\n=== RULES 0 ===\n=== END RULES ===\n' "$2" > "$f"
  printf '%s' "$f"
}
# phase_files <repo> -- the files the phase commit changed, space-separated, as lenses-delivered gives the loader.
phase_files() { git -C "$1" diff --name-only HEAD~1 HEAD | tr '\n' ' '; }

t "lenses-delivered fill: a fill line the hook filled passes lenses-delivered, and the whole guard"
  F1=$(mk_build feat/demo)
  log_others "$F1" demo
  pf=$(fill_prompt "$F1" "=== FILL LENSES dir=$F1 task=.sparkle/tasks/demo.md $(phase_files "$F1")===")
  std_send "$F1" "$pf"
  OUTPUT=$FILL_DECISION; STATUS=0; expect_out allow
  run_guard "$F1"
  expect_exit 0
  expect_no_out "lenses-delivered"

t "lenses-delivered fill: a fill line the hook could not fill fails lenses-delivered: the dispatch carried no lens"
  F2=$(mk_build feat/demo)
  log_others "$F2" demo
  pf=$(fill_prompt "$F2" "=== FILL LENSES dir=$F2 task=\$(touch pwned) $(phase_files "$F2")===")
  std_send "$F2" "$pf"
  OUTPUT=$FILL_DECISION; STATUS=0; expect_out deny
  run_guard "$F2"
  expect_exit 1
  expect_out "lenses-delivered: lens code-security (context/lenses/code-security.md) was not in the last standards dispatch recorded for demo in this phase"

t "lenses-delivered fill: a hand paste of the loader's output still passes"
  F3=$(mk_build feat/demo)
  log_others "$F3" demo
  # shellcheck disable=SC2046  # one file per word
  pasted=$(cd "$F3" && bash "$CG_ROOT/scripts/quality-lenses.sh" --inject --task .sparkle/tasks/demo.md $(phase_files "$F3") 2>/dev/null)
  pf=$(fill_prompt "$F3" "$pasted")
  std_send "$F3" "$pf"
  OUTPUT=$FILL_DECISION; STATUS=0; expect_out none
  run_guard "$F3"
  expect_exit 0
  expect_no_out "lenses-delivered"

t "lenses-delivered fill: a hand paste with one line changed is still recorded altered, and fails"
  F4=$(mk_build feat/demo)
  log_others "$F4" demo
  # shellcheck disable=SC2046  # one file per word
  pasted=$(cd "$F4" && bash "$CG_ROOT/scripts/quality-lenses.sh" --inject --task .sparkle/tasks/demo.md $(phase_files "$F4") 2>/dev/null)
  # One line of the code-security lens's text, after its header, changed.
  pasted=$(printf '%s\n' "$pasted" | awk '/^=== LENS code-security / { n = NR } n && NR == n + 1 { print "# edited by hand"; next } { print }')
  pf=$(fill_prompt "$F4" "$pasted")
  std_send "$F4" "$pf"
  OUTPUT=$(tr -d '\r' < "$F4/.git/sparkle-dispatches.log"); STATUS=0
  expect_out ":altered"
  run_guard "$F4"
  expect_exit 1
  expect_out "lenses-delivered: lens code-security reached the last standards dispatch for demo with different text"

t "lenses-delivered spec dropped: a kept standards step demands the lenses"
  L11=$(mk_fast demo "")
  log_others "$L11" demo
  log_raw "$L11" build-standards-agent demo "$(date +%s)" ""
  run_guard "$L11"
  expect_exit 1
  expect_out "lenses-delivered: lens code-security "

t "lenses-delivered spec dropped: standards dropped with a reason demands no lenses, even if it was dispatched"
  L12=$(mk_fast demo "[standards: a docs-only change]")
  log_others "$L12" demo
  log_raw "$L12" build-standards-agent demo "$(date +%s)" ""
  run_guard "$L12"
  expect_exit 0

t "lenses-delivered: the real hook, sent the real loader's --inject output, records what lenses-delivered accepts"
  if ! command -v jq >/dev/null 2>&1; then _ok; else
    L13=$(mk_build feat/demo)
    log_others "$L13" demo
    { printf 'slug: demo\n\n## Files Changed\n.sparkle/tasks/demo.md\n\n'
      (cd "$L13" && bash "$CG_ROOT/scripts/quality-lenses.sh" --inject --task .sparkle/tasks/demo.md .sparkle/tasks/demo.md)
      # ...and the rules block, empty here: the fixture has no agent rules (rules-delivered).
      (cd "$L13" && bash "$CG_ROOT/scripts/agent-rules-select.sh" --inject --task .sparkle/tasks/demo.md .sparkle/tasks/demo.md 2>/dev/null); } > "$TEST_TMP/l13-prompt.txt"
    # The agent's result: a clean report with a value for each lens it was handed (report-agrees).
    l13_ids=$(cd "$L13" && bash "$CG_ROOT/scripts/quality-lenses.sh" --task .sparkle/tasks/demo.md .sparkle/tasks/demo.md \
      | awk -F'\t' '$1 == "load" { n = $2; sub(/^.*\//, "", n); sub(/\.md$/, "", n); print n }' | tr '\n' ' ')
    # shellcheck disable=SC2086  # one lens id per word
    printf 'STANDARDS AGENT COMPLETE: PASS\n\n- Lens results: {%s}\n' "$(clean_results $l13_ids)" > "$TEST_TMP/l13-report.txt"
    jq -cn --rawfile p "$TEST_TMP/l13-prompt.txt" --rawfile r "$TEST_TMP/l13-report.txt" --arg c "$L13" \
      '{hook_event_name:"PostToolUse", tool_name:"Agent", cwd:$c, tool_input:{subagent_type:"sparkle:build-standards-agent", prompt:$p}, tool_response:{agentId:"l13", content:[{type:"text", text:$r}]}}' \
      | (cd "$L13" && bash "$CG_ROOT/hooks/dispatch-record.sh")
    run_guard "$L13"
    expect_exit 0
    expect_no_out "lenses-delivered"
    expect_no_out "report-agrees"
  fi

t "lenses-delivered: it has no override -- --skip-lenses is rejected, not honoured"
  run_guard "$L1" --skip-lenses
  expect_exit 2

# --- lenses-delivered under a bash too old for the loader --------------------------------------------------
# The guard itself is written for macOS's bash 3.2 (see reported-present), but lenses-delivered's loader,
# scripts/quality-lenses.sh, uses associative arrays, which need bash 4. Under bash 3.2 the
# loader used to print nothing and exit 0, so lenses-delivered owed no lens and passed a standards dispatch
# that carried none. The loader now refuses with exit 2; lenses-delivered must fail on that, with the loader's
# reason and without the quality.md advice that fits exit 1. The first case stands in a `bash`
# on PATH whose loader run says what a 3.2 loader now says; the second uses a real old bash
# when SPARKLE_OLD_BASH names one (e.g. docker's bash:3.2 image).

t "lenses-delivered: a loader that cannot run (exit 2: bash too old) fails lenses-delivered with its reason, not the quality.md fix"
  L14=$(mk_build feat/demo)
  for w in $WORKERS6; do log_dispatch "$L14" "$w" demo; done
  OLD14="$TEST_TMP/oldbash-stub"; mkdir -p "$OLD14"
  real_bash=$(command -v bash)
  { printf '#!%s\n' "$real_bash"
    printf 'case "${1:-}" in\n'
    printf '  */quality-lenses.sh) echo "quality-lenses: needs bash 4 or later, and this is bash 3.2.57(1)-release" >&2; exit 2 ;;\n'
    printf 'esac\n'
    printf 'exec "%s" "$@"\n' "$real_bash"; } > "$OLD14/bash"
  chmod +x "$OLD14/bash"
  OUTPUT=$(PATH="$OLD14:$PATH" "$real_bash" "$GUARD" "$L14" 2>&1); STATUS=$?
  expect_exit 1
  expect_out "lenses-delivered: scripts/quality-lenses.sh could not list this phase's lenses (exit 2: quality-lenses: needs bash 4 or later"
  expect_out "report-agrees: readable: scripts/quality-lenses.sh could not give the lenses' modes (exit 2"
  expect_out "then run the guard again"
  expect_no_out "fix .sparkle/quality.md"
  expect_no_out "VERDICT: PASS"

t "lenses-delivered under a real bash older than 4 (SPARKLE_OLD_BASH): a dispatch with no lenses fails, never passes"
  if [ -z "${SPARKLE_OLD_BASH:-}" ]; then
    # shellcheck disable=SC2154  # _current is set by t() in tests/lib/assert.sh
    printf '  skip  %s -- set SPARKLE_OLD_BASH to a bash older than 4 to run it\n' "$_current"
  else
    L15=$(mk_build feat/demo)
    log_others "$L15" demo
    log_raw "$L15" build-standards-agent demo "$(date +%s)" ""
    OLD15="$TEST_TMP/oldbash-real"; mkdir -p "$OLD15"; ln -s "$SPARKLE_OLD_BASH" "$OLD15/bash"
    OUTPUT=$(PATH="$OLD15:$PATH" "$SPARKLE_OLD_BASH" "$GUARD" "$L15" 2>&1); STATUS=$?
    expect_exit 1
    expect_out "lenses-delivered: scripts/quality-lenses.sh could not list this phase's lenses (exit 2: quality-lenses: needs bash 4 or later"
    expect_no_out "VERDICT: PASS"
  fi

# --- report-agrees (docs/quality-programme-design.md § The standards report is kept, and
# § The standards report check) ---------------------------------------------------------------
#
# On the Item 7b small-cli run the standards agent filed a Major under a lens and wrote `pass` for
# it. The hook keeps the report; report-agrees runs scripts/standards-report-check.sh on the LAST standards
# dispatch of the phase, wherever lenses-delivered runs. Its rules have their own tests
# (tests/scripts/standards-report-check.test.sh); these pin the wiring.

ALL_LENSES=$(for f in "$CG_ROOT"/context/lenses/*.md; do n="${f##*/}"; printf '%s ' "${n%.md}"; done)
# log_report <repo> <slug> <findings> -- a standards dispatch carrying every lens, now, whose kept
# report has <findings> above a clean `Lens results:` line.
log_report() {
  mkdir -p "$1/.git/sparkle-reports/$2"
  # shellcheck disable=SC2086  # one lens id per word
  printf '%s\n\n- Lens results: {%s}\n' "$3" "$(clean_results $ALL_LENSES)" > "$1/.git/sparkle-reports/$2/r8.md"
  write_reads "$1" "$2" r8
  printf '%s\tbuild-standards-agent\t%s\t\t%s\treport=r8\trules=none\n' "$(date +%s)" "$2" "$(lens_field_except)" >> "$1/.git/sparkle-dispatches.log"
}

t "report-agrees: a report whose Lens results contradict its findings fails the commit, naming the rule"
  C8a=$(mk_build feat/demo)
  log_others "$C8a" demo
  log_report "$C8a" demo '### Blocker · code-security · src/a.py:1 — eval on input'
  run_guard "$C8a"
  expect_exit 1
  expect_out "report-agrees: enforce: code_security is pass, and 1 Blocker(s) carry the code-security tag -- dispatch the standards agent again"
  expect_no_out "lenses-delivered"

t "report-agrees control: the same report with the Blocker counted passes"
  C8b=$(mk_build feat/demo)
  log_others "$C8b" demo
  log_report "$C8b" demo '### Major · code-security · src/a.py:1 — a Major leaves it pass'
  run_guard "$C8b"
  expect_exit 0
  expect_no_out "report-agrees"

t "report-agrees: a standards dispatch that kept no report fails closed"
  C8c=$(mk_build feat/demo)
  log_others "$C8c" demo
  printf '%s\tbuild-standards-agent\tdemo\t\t%s\n' "$(date +%s)" "$(lens_field_except)" >> "$C8c/.git/sparkle-dispatches.log"
  run_guard "$C8c"
  expect_exit 1
  expect_out "report-agrees: readable: the last standards dispatch for demo kept no report"

t "report-agrees: only the last standards dispatch's report is judged"
  C8d=$(mk_build feat/demo)
  log_others "$C8d" demo
  log_report "$C8d" demo '### Blocker · code-security · src/a.py:1 — eval on input'
  log_dispatch "$C8d" build-standards-agent demo
  run_guard "$C8d"
  expect_exit 0

t "report-agrees: with no standards dispatch in the phase, workers-dispatched refuses it and report-agrees adds nothing"
  C8e=$(mk_build feat/demo)
  log_others "$C8e" demo
  run_guard "$C8e"
  expect_exit 1
  expect_no_out "report-agrees"

t "report-agrees spec dropped: a kept standards step has its report checked"
  C8f=$(mk_fast demo "")
  log_others "$C8f" demo
  log_report "$C8f" demo '### Blocker · code-security · src/a.py:1 — eval on input'
  run_guard "$C8f"
  expect_exit 1
  expect_out "report-agrees: enforce: code_security is pass"

t "report-agrees spec dropped: standards dropped with a reason is not checked, even if it was dispatched"
  C8g=$(mk_fast demo "[standards: a docs-only change]")
  log_others "$C8g" demo
  log_report "$C8g" demo '### Blocker · code-security · src/a.py:1 — eval on input'
  run_guard "$C8g"
  expect_exit 0

t "report-agrees: a check that cannot run (exit 2) fails report-agrees, never passes"
  # A branch whose slug is not a canonical slug: the check refuses it as a usage error.
  C8h=$(mk_build feat/Demo)
  for w in $WORKERS6; do log_dispatch "$C8h" "$w" Demo; done
  run_guard "$C8h"
  expect_exit 1
  expect_out "report-agrees: scripts/standards-report-check.sh could not run (exit 2"

# --- rules-delivered (docs/quality-programme-design.md § Agent rules picked by a script, and
# § The rules a dispatch carried) -------------------------------------------------------------
#
# The TDD and standards agents used to pick their own .sparkle/agent-rules/ files, and nothing
# recorded which ones they read. Now the session pastes `scripts/agent-rules-select.sh --inject`
# into each dispatch, hooks/dispatch-record.sh records each pasted rule's hash in a `rules=` field
# (`rules=none` for the empty block), and rules-delivered refuses the phase commit unless the LAST dispatch of
# each of the two agents carried every rule the selector selects now, at its file's hash, marked
# ok, and nothing else. Most fixtures here build real rule files and a real index.

# mk_rules <py: 1|0> -- a spec build on feat/demo whose base commit holds three rules, indexed by
# the real scripts/rules-index.sh: python.md and style.md match `*.py`, go.md matches `*.go`. The
# phase commit adds src/a.py (1: python.md and style.md are selected) or src/a.txt (0: nothing
# is). Sets RR.
rr_rule() {
  printf -- '---\nname: %s\npriority: high\nglobs: [%s]\npaths: []\ntopics: []\n---\n\n# %s\n\nUse four spaces for indentation.\n' \
    "${1%.md}" "$2" "$1" > "$RR/.sparkle/agent-rules/$1"
}
rr_index() { bash "$CG_ROOT/scripts/rules-index.sh" "$RR/.sparkle" >/dev/null 2>&1 || echo "rules-index.sh failed in $RR" >&2; }
mk_rules() {
  RR=$(mk_build "${RR_BRANCH:-feat/demo}")
  mkdir -p "$RR/.sparkle/agent-rules" "$RR/src"
  rr_rule python.md '"*.py"'; rr_rule style.md '"*.py"'; rr_rule go.md '"*.go"'
  rr_index
  git -C "$RR" add -A && git -C "$RR" commit -qm "rules"
  if [ "$1" = 1 ]; then printf 'x = 1\n' > "$RR/src/a.py"; else printf 'x\n' > "$RR/src/a.txt"; fi
  git -C "$RR" add -A && git -C "$RR" commit -qm "build(demo): phase 1"
}
# rr_field <rule>... -- the rules= field the hook writes for those rules pasted unedited;
# rules=none for none.
rr_field() {
  local r out=""
  for r in "$@"; do out="${out:+$out,}$r:$(lens_hash_file "$RR/.sparkle/agent-rules/$r"):ok"; done
  printf 'rules=%s' "${out:-none}"
}
# log_rr <agent> <rules field, or "" for none> -- one hook line for demo, now. A standards line
# also carries every lens and a clean kept report, so lenses-delivered and report-agrees pass.
log_rr() {
  local line
  line="$(date +%s)"$'\t'"$1"$'\tdemo\t'
  [ "$1" != build-tdd-agent ] || log_tests "$RR" demo
  if [ "$1" = build-standards-agent ]; then
    line="$line"$'\t'"$(lens_field_except)"$'\t'"$(std_report "$RR" demo "$(lens_field_except)")"
  fi
  [ -z "$2" ] || line="$line"$'\t'"$2"
  printf '%s\n' "$line" >> "$RR/.git/sparkle-dispatches.log"
}
# log_rr_all <rules field> -- all four workers; the TDD and standards dispatches carry <field>.
log_rr_all() {
  log_dispatch "$RR" build-verifier-agent demo
  log_dispatch "$RR" build-adversarial-verifier-agent demo
  log_rr build-tdd-agent "$1"
  log_rr build-standards-agent "$1"
}

t "rules-delivered: TDD and standards dispatches that carried every selected rule at its file's hash pass"
  mk_rules 1
  log_rr_all "$(rr_field python.md style.md)"
  run_guard "$RR"
  expect_exit 0
  expect_no_out "rules-delivered"

t "rules-delivered: one selected rule left out fails and names only that rule, for each agent"
  mk_rules 1
  log_rr_all "$(rr_field python.md)"
  run_guard "$RR"
  expect_exit 1
  expect_out "rules-delivered: rule style.md (.sparkle/agent-rules/style.md) was not in the last build-tdd-agent dispatch recorded for demo in this phase -- paste the output of scripts/agent-rules-select.sh --inject"
  expect_out "rules-delivered: rule style.md (.sparkle/agent-rules/style.md) was not in the last build-standards-agent dispatch"
  expect_no_out "rule python.md"

# lenses-delivered, report-agrees and rules-delivered run wherever workers-dispatched does, and workers-dispatched runs on every task-branch prefix
# (scripts/lib/task-branch.sh), not only feat/. Each case below is one already proven on feat/,
# on fix/: a workers-dispatched that keyed on one prefix would let a fix/ build skip all three.
t "lenses-delivered on fix/<slug>: a standards dispatch that carried no lens text fails"
  L1f=$(mk_build fix/demo)
  log_others "$L1f" demo
  log_raw "$L1f" build-standards-agent demo "$(date +%s)" ""
  run_guard "$L1f"
  expect_exit 1
  expect_out "lenses-delivered: lens code-security (context/lenses/code-security.md) was not in the last standards dispatch recorded for demo in this phase"

t "report-agrees on fix/<slug>: a report whose Lens results contradict its findings fails"
  C8f=$(mk_build fix/demo)
  log_others "$C8f" demo
  log_report "$C8f" demo '### Blocker · code-security · src/a.py:1 — eval on input'
  run_guard "$C8f"
  expect_exit 1
  expect_out "report-agrees: enforce: code_security is pass, and 1 Blocker(s) carry the code-security tag"

t "rules-delivered on fix/<slug>: one selected rule left out fails"
  RR_BRANCH=fix/demo mk_rules 1
  log_rr_all "$(rr_field python.md)"
  run_guard "$RR"
  expect_exit 1
  expect_out "rules-delivered: rule style.md (.sparkle/agent-rules/style.md) was not in the last build-tdd-agent dispatch recorded for demo in this phase"

t "rules-delivered on fix/<slug>: every selected rule carried passes (control)"
  RR_BRANCH=fix/demo mk_rules 1
  log_rr_all "$(rr_field python.md style.md)"
  run_guard "$RR"
  expect_exit 0
  expect_no_out "rules-delivered"

# --- INFO-3: a detached HEAD fails closed ------------------------------------------------------
#
# workers-dispatched keyed on `git branch --show-current`, which prints nothing on a detached HEAD, so workers-dispatched to rules-delivered never
# ran: detach, commit, run the guard, PASS. Now a detached HEAD runs workers-dispatched to rules-delivered as on the task branch
# that holds the commit, and refuses when no task branch, or task branches of two tasks, hold it.
t "INFO-3: detached on a task branch's commit, workers-dispatched runs as on that branch (no workers: FAIL)"
  D3a=$(mk_build fix/demo)
  git -C "$D3a" checkout -q --detach
  run_guard "$D3a"
  expect_exit 1
  expect_out "no dispatch log"
  expect_no_out "HEAD is detached"

t "INFO-3 control: detached on a task branch's commit with all four workers passes"
  D3b=$(mk_build fix/demo)
  for w in $WORKERS6; do log_dispatch "$D3b" "$w" demo; done
  git -C "$D3b" checkout -q --detach
  run_guard "$D3b"
  expect_exit 0

t "INFO-3: a commit made on a detached HEAD, held by no branch, fails closed"
  D3c=$(mk_build fix/demo)
  git -C "$D3c" checkout -q --detach
  printf 'x\n' > "$D3c/new.py"
  git -C "$D3c" add -A; git -C "$D3c" commit -qm "detached phase"
  run_guard "$D3c"
  expect_exit 1
  expect_out "workers-dispatched: HEAD is detached and no task branch holds HEAD, so the guard cannot tell which task it is for"

t "INFO-3: a commit two tasks' branches hold fails closed, naming both"
  D3d=$(mk_build fix/demo)
  git -C "$D3d" branch feat/other
  git -C "$D3d" checkout -q --detach
  run_guard "$D3d"
  expect_exit 1
  expect_out "task branches of more than one task hold HEAD (demo other)"

t "INFO-3 control: a detached commit only a non-task branch holds is refused too, not passed"
  D3e=$(mk_repo)
  commit_files "$D3e" src/a.py
  git -C "$D3e" checkout -q --detach
  run_guard "$D3e"
  expect_exit 1
  expect_out "no task branch holds HEAD"

t "rules-delivered: a rule whose file changed after the dispatch fails, and says the text differs"
  mk_rules 1
  log_rr_all "$(rr_field python.md style.md)"
  printf '\nAlso: no tabs.\n' >> "$RR/.sparkle/agent-rules/style.md"
  rr_index
  git -C "$RR" add -A && git -C "$RR" commit -q --amend --no-edit
  run_guard "$RR"
  expect_exit 1
  expect_out "rules-delivered: rule style.md reached the last build-tdd-agent dispatch for demo with different text"
  expect_no_out "rule python.md"

t "rules-delivered: a rule the hook marked altered fails, even at its file's hash"
  mk_rules 1
  log_rr_all "$(rr_field python.md style.md | sed 's/:ok$/:altered/')"
  run_guard "$RR"
  expect_exit 1
  expect_out "rules-delivered: rule style.md reached the last build-tdd-agent dispatch for demo edited"
  expect_no_out "rule python.md"

t "rules-delivered: the empty block (rules=none) passes when the selector selects nothing"
  mk_rules 0
  log_rr_all rules=none
  run_guard "$RR"
  expect_exit 0
  expect_no_out "rules-delivered"

t "rules-delivered: the empty block (rules=none) fails when the selector selects a rule"
  mk_rules 1
  log_rr_all rules=none
  run_guard "$RR"
  expect_exit 1
  expect_out "rules-delivered: rule python.md (.sparkle/agent-rules/python.md) was not in the last build-tdd-agent dispatch"
  expect_out "rules-delivered: rule style.md (.sparkle/agent-rules/style.md) was not in the last build-standards-agent dispatch"

t "rules-delivered: a dispatch with no rules= field carried no block and fails -- the TDD dispatch is judged too"
  mk_rules 1
  log_dispatch "$RR" build-verifier-agent demo
  log_dispatch "$RR" build-adversarial-verifier-agent demo
  log_rr build-tdd-agent ""
  log_rr build-standards-agent "$(rr_field python.md style.md)"
  run_guard "$RR"
  expect_exit 1
  expect_out "rules-delivered: the last build-tdd-agent dispatch recorded for demo in this phase carried no rules block -- paste the output of scripts/agent-rules-select.sh --inject into its prompt (the empty block when it selects nothing)"
  expect_no_out "build-standards-agent dispatch recorded for demo in this phase carried no rules block"

t "rules-delivered: a rule the standards dispatch carried that the selector does not select now fails, as a stale paste"
  mk_rules 1
  log_rr_all "$(rr_field python.md style.md go.md)"
  run_guard "$RR"
  expect_exit 1
  expect_out "rules-delivered: the last build-standards-agent dispatch for demo carried rule go.md, which scripts/agent-rules-select.sh does not select for this phase's files now"
  expect_no_out "rule python.md"

t "rules-delivered: the TDD dispatch may carry an extra rule (the tests-first step selects from the whole task's planned files)"
  mk_rules 1
  log_dispatch "$RR" build-verifier-agent demo
  log_dispatch "$RR" build-adversarial-verifier-agent demo
  log_rr build-tdd-agent "$(rr_field python.md style.md go.md)"
  log_rr build-standards-agent "$(rr_field python.md style.md)"
  run_guard "$RR"
  expect_no_out "rules-delivered"

t "rules-delivered: an extra rule on the TDD dispatch does not excuse a missing one"
  mk_rules 1
  log_dispatch "$RR" build-verifier-agent demo
  log_dispatch "$RR" build-adversarial-verifier-agent demo
  log_rr build-tdd-agent "$(rr_field style.md go.md)"
  log_rr build-standards-agent "$(rr_field python.md style.md)"
  run_guard "$RR"
  expect_exit 1
  expect_out "rules-delivered: rule python.md (.sparkle/agent-rules/python.md) was not in the last build-tdd-agent dispatch"
  expect_no_out "carried rule go.md"

t "rules-delivered: a stale index fails rules-delivered with the selector's refusal and the fix, never passes"
  mk_rules 1
  log_rr_all "$(rr_field python.md style.md)"
  # A rule edited and committed without rebuilding the index: the selector refuses (exit 1).
  printf '\nAlso: no tabs.\n' >> "$RR/.sparkle/agent-rules/go.md"
  git -C "$RR" add -A && git -C "$RR" commit -q --amend --no-edit
  run_guard "$RR"
  expect_exit 1
  expect_out "rules-delivered: scripts/agent-rules-select.sh could not select this phase's rules (exit 1:"
  expect_out "run scripts/rules-index.sh .sparkle, amend the phase commit with the new index"
  n=$(printf '%s\n' "$OUTPUT" | grep -c "could not select this phase's rules")
  if [ "$n" = 1 ]; then _ok; else _no "the selector's refusal should be reported once, not once per agent (got $n)"; fi

t "rules-delivered: a project with no agent rules at all still owes the empty block -- a dispatch with none fails"
  R9=$(mk_build feat/demo)
  for w in build-verifier-agent build-standards-agent build-adversarial-verifier-agent; do log_dispatch "$R9" "$w" demo; done
  printf '%s\tbuild-tdd-agent\tdemo\n' "$(date +%s)" >> "$R9/.git/sparkle-dispatches.log"
  run_guard "$R9"
  expect_exit 1
  expect_out "rules-delivered: the last build-tdd-agent dispatch recorded for demo in this phase carried no rules block"
  expect_no_out "build-standards-agent dispatch recorded for demo in this phase carried no rules block"

t "rules-delivered: the last dispatch counts -- an earlier one that carried the rules does not cover it"
  mk_rules 1
  log_rr_all "$(rr_field python.md style.md)"
  log_rr build-tdd-agent ""
  run_guard "$RR"
  expect_exit 1
  expect_out "rules-delivered: the last build-tdd-agent dispatch recorded for demo in this phase carried no rules block"

t "rules-delivered: a later dispatch with the rules repairs an earlier one without them"
  mk_rules 1
  log_rr build-tdd-agent ""
  log_rr_all "$(rr_field python.md style.md)"
  run_guard "$RR"
  expect_exit 0
  expect_no_out "rules-delivered"

t "rules-delivered control: a phase with no TDD or standards dispatch does not run rules-delivered -- workers-dispatched refuses it"
  mk_rules 1
  log_dispatch "$RR" build-verifier-agent demo
  log_dispatch "$RR" build-adversarial-verifier-agent demo
  run_guard "$RR"
  expect_exit 1
  expect_out "workers-dispatched: no dispatch of build-tdd-agent"
  expect_no_out "rules-delivered"

t "rules-delivered: a TDD dispatch from an earlier phase is not judged -- workers-dispatched refuses, rules-delivered adds nothing"
  P9=$(mk_phases feat/demo)
  printf '%s\tbuild-tdd-agent\tdemo\n' "$T0" >> "$P9/.git/sparkle-dispatches.log"
  for w in build-verifier-agent build-standards-agent build-adversarial-verifier-agent; do log_dispatch "$P9" "$w" demo "$T2"; done
  run_guard "$P9"
  expect_exit 1
  expect_out "build-tdd-agent was dispatched for demo only before this phase began"
  expect_no_out "rules-delivered"

t "rules-delivered spec dropped: a kept tests-first step demands the rules block on the TDD dispatch"
  F9=$(mk_fast demo "")
  for w in build-verifier-agent build-standards-agent build-adversarial-verifier-agent; do log_dispatch "$F9" "$w" demo; done
  printf '%s\tbuild-tdd-agent\tdemo\n' "$(date +%s)" >> "$F9/.git/sparkle-dispatches.log"
  run_guard "$F9"
  expect_exit 1
  expect_out "rules-delivered: the last build-tdd-agent dispatch recorded for demo in this phase carried no rules block"

t "rules-delivered spec dropped: tests-first and standards dropped with reasons owe no rules, even if dispatched"
  F9b=$(mk_fast demo "[tests-first: docs only; standards: docs only]")
  for w in build-verifier-agent build-adversarial-verifier-agent; do log_dispatch "$F9b" "$w" demo; done
  printf '%s\tbuild-tdd-agent\tdemo\n' "$(date +%s)" >> "$F9b/.git/sparkle-dispatches.log"
  printf '%s\tbuild-standards-agent\tdemo\n' "$(date +%s)" >> "$F9b/.git/sparkle-dispatches.log"
  run_guard "$F9b"
  expect_exit 0
  expect_no_out "rules-delivered"

t "rules-delivered: the real hook, sent the real selector's --inject output, records what rules-delivered accepts"
  if ! command -v jq >/dev/null 2>&1; then _ok; else
    mk_rules 1
    log_dispatch "$RR" build-verifier-agent demo
    log_dispatch "$RR" build-adversarial-verifier-agent demo
    log_rr build-standards-agent "$(rr_field python.md style.md)"
    { printf 'slug: demo\n\n'
      (cd "$RR" && bash "$CG_ROOT/scripts/agent-rules-select.sh" --inject --task .sparkle/tasks/demo.md src/a.py); } > "$TEST_TMP/r9-prompt.txt"
    jq -cn --rawfile p "$TEST_TMP/r9-prompt.txt" --arg c "$RR" \
      '{hook_event_name:"PostToolUse", tool_name:"Agent", cwd:$c, tool_input:{subagent_type:"sparkle:build-tdd-agent", prompt:$p}, tool_response:{agentId:"r9", content:[{type:"text", text:"TDD AGENT COMPLETE"}]}}' \
      | (cd "$RR" && bash "$CG_ROOT/hooks/dispatch-record.sh")
    log_tests "$RR" demo
    run_guard "$RR"
    expect_exit 0
    expect_no_out "rules-delivered"
  fi

t "rules-delivered: it has no override -- --skip-rules is rejected, not honoured"
  run_guard "$RR" --skip-rules
  expect_exit 2

# === tests-proven ======================================================
# hooks/test-run-record.sh logs each test run: <epoch> TAB <agent> TAB <slug> TAB pass|fail TAB
# <code hash> TAB <command>. Where the task keeps tests-first, tests-proven wants a failing run before a
# passing one in this phase, and the last run passed on the code the commit holds.

# log_run <repo> <slug> <pass|fail> [hash] [epoch] -- one test-run line; the hash defaults to HEAD's.
log_run() {
  local h="${4:-$(code_hash_tree "$1" HEAD)}"
  printf '%s\tmain\t%s\t%s\t%s\tnpm test\n' "${5:-$(date +%s)}" "$2" "$3" "$h" >> "$1/.git/sparkle-test-runs.log"
}
# others4 <repo> -- the verifier, standards and adversarial dispatches, now; the TDD dispatch is
# logged by hand (log_tests is not written), so each case writes its own test runs.
others4() {
  local w
  for w in build-verifier-agent build-standards-agent build-adversarial-verifier-agent; do log_dispatch "$1" "$w" demo; done
  printf '%s\tbuild-tdd-agent\tdemo\t\trules=none\n' "$(date +%s)" >> "$1/.git/sparkle-dispatches.log"
}

t "tests-proven: every worker dispatched but no test-run log fails, saying the hooks need jq"
  T10a=$(mk_build feat/demo)
  others4 "$T10a"
  run_guard "$T10a"
  expect_exit 1
  expect_out "tests-proven: no test-run log at"
  expect_out "they need jq"

t "tests-proven: passing runs only -- no failing run before a passing one -- fails (RED was never shown)"
  T10b=$(mk_build feat/demo)
  others4 "$T10b"
  log_run "$T10b" demo pass; log_run "$T10b" demo pass
  run_guard "$T10b"
  expect_exit 1
  expect_out "tests-proven: no failing test run is recorded for demo before a passing one"

t "tests-proven: a failing run, then a passing one on the commit's code, passes (control)"
  T10c=$(mk_build feat/demo)
  others4 "$T10c"
  log_run "$T10c" demo fail; log_run "$T10c" demo pass
  run_guard "$T10c"
  expect_exit 0
  expect_no_out "tests-proven"

t "tests-proven: a pass before the failing run does not count as GREEN -- fail then pass is the order"
  T10d=$(mk_build feat/demo)
  others4 "$T10d"
  log_run "$T10d" demo pass; log_run "$T10d" demo fail
  run_guard "$T10d"
  expect_exit 1
  expect_out "no failing test run is recorded for demo before a passing one"
  expect_out "tests-proven: the last test run recorded for demo before this commit failed (main)"

t "tests-proven: the last passing run on other code than the commit's fails"
  T10e=$(mk_build feat/demo)
  others4 "$T10e"
  log_run "$T10e" demo fail; log_run "$T10e" demo pass
  printf 'changed after the tests ran\n' > "$T10e/greet.py"
  git -C "$T10e" add -A && git -C "$T10e" commit -q --amend --no-edit
  run_guard "$T10e"
  expect_exit 1
  expect_out "tests-proven: the last passing test run for demo ran on other code than this commit holds"

t "tests-proven: a change under .sparkle/ after the tests ran is not code -- it still passes"
  T10f=$(mk_build feat/demo)
  others4 "$T10f"
  log_run "$T10f" demo fail; log_run "$T10f" demo pass
  printf -- '- evidence: x\n' >> "$T10f/.sparkle/tasks/demo.md"
  git -C "$T10f" add -A && git -C "$T10f" commit -q --amend --no-edit
  run_guard "$T10f"
  expect_exit 0
  expect_no_out "tests-proven"

t "tests-proven: runs before the phase began, or for another task, do not count"
  T10g=$(mk_phases feat/demo)
  others4 "$T10g"
  log_run "$T10g" demo fail "" "$T0"; log_run "$T10g" demo pass "" "$T0"
  log_run "$T10g" other fail; log_run "$T10g" other pass
  run_guard "$T10g"
  expect_exit 1
  expect_out "tests-proven: no test run is recorded for demo in this phase"

t "tests-proven spec dropped: tests-first dropped with a reason is not asked, even with no test-run log"
  T10h=$(mk_fast demo "[spec: touches 1 file; tests-first: a docs-only change]")
  for w in build-verifier-agent build-standards-agent build-adversarial-verifier-agent; do log_dispatch "$T10h" "$w" demo; done
  run_guard "$T10h"
  expect_exit 0
  expect_no_out "tests-proven"

t "tests-proven spec dropped: a task that keeps tests-first is asked"
  T10i=$(mk_fast demo "[spec: touches 1 file]")
  others4 "$T10i"
  run_guard "$T10i"
  expect_exit 1
  expect_out "tests-proven: no test-run log at"

# mk_repro -- a bug fix whose test already exists (context/scout.md § Steps: "a failing test
# defines done"). The base branch holds the bug and its repro test; fix/demo commits the task
# file (build's task-file step), and the fix commit changes only greet.py, so the repro is not in the
# commit's diff. Between the two commits the repro is run and fails on the unfixed code, as the
# TDD agent's first run would; the caller logs the run after the fix.
mk_repro() {
  local repo base
  repo=$(mk_repo)
  base=$(git -C "$repo" symbolic-ref --short HEAD)
  mkdir -p "$repo/.sparkle" "$repo/tests"
  printf 'metadata_branch: %s\n' "$base" > "$repo/.sparkle/sparkle-config.md"
  printf 'def greet(n): return "hi"\n' > "$repo/greet.py"
  printf 'from greet import greet\ndef test_name(): assert greet("Ann") == "hi Ann"\n' > "$repo/tests/test_greet.py"
  git -C "$repo" add -A; git -C "$repo" commit -qm "the bug and its repro"
  set_origin_head "$repo" "$base"
  git -C "$repo" checkout -qb fix/demo
  mkdir -p "$repo/.sparkle/tasks"
  printf -- '---\nslug: demo\nfeature: feat-x\nstatus: INITIALIZED\ndropped: [spec: a failing test defines done]\nrepro: tests/test_greet.py\n---\n\n# t\n' > "$repo/.sparkle/tasks/demo.md"
  git -C "$repo" add -A; GIT_COMMITTER_DATE="@$T1 +0000" git -C "$repo" commit -qm "build(demo): task file"
  printf '%s\tbuild-tdd-agent\tdemo\tfail\t%s\tpytest tests/test_greet.py\n' "$T2" "$(code_hash_tree "$repo" HEAD)" >> "$repo/.git/sparkle-test-runs.log"
  printf 'def greet(n): return "hi " + n\n' > "$repo/greet.py"
  git -C "$repo" add -A; GIT_COMMITTER_DATE="@$T3 +0000" git -C "$repo" commit -qm "fix(demo): greet by name"
  printf '%s' "$repo"
}

t "tests-proven repro: an existing test that fails, then passes after the fix, is the red run (spec dropped, test not in the diff)"
  T10j=$(mk_repro)
  run_cmd git -C "$T10j" diff --name-only HEAD^ HEAD
  expect_out "greet.py"
  expect_no_out "tests/"
  others4 "$T10j"
  log_run "$T10j" demo pass
  run_guard "$T10j"
  expect_exit 0
  expect_no_out "tests-proven"
  expect_no_out "workers-dispatched"

t "tests-proven repro twin: the same fix with the repro never seen failing is refused"
  T10k=$(mk_repro)
  : > "$T10k/.git/sparkle-test-runs.log"
  others4 "$T10k"
  log_run "$T10k" demo pass
  run_guard "$T10k"
  expect_exit 1
  expect_out "tests-proven: no failing test run is recorded for demo before a passing one"

# === --pending: the commit the hook builds before `git commit` runs ========
# hooks/task-commit-guard.sh commits the work tree with `git commit-tree` on top of HEAD and runs
# the guard on that commit with --pending. clean-tree then asks whether that commit IS the work tree.

# pending_commit <repo> -- the work tree as `git add -A` would stage it, committed on top of HEAD.
pending_commit() {
  local tree
  tree=$(code_tree_worktree "$1")
  git -C "$1" commit-tree "$tree" -p HEAD -m pending
}

t "--pending: a commit that holds the work tree passes clean-tree though HEAD does not"
  P1=$(mk_repo)
  printf 'new\n' > "$P1/greet.py"
  printf 'changed\n' > "$P1/.baseline"
  run_guard "$P1" "$(pending_commit "$P1")" --pending
  expect_exit 0
  expect_no_out "clean-tree"

t "--pending: a commit that is not the work tree fails clean-tree"
  P2=$(mk_repo)
  printf 'new\n' > "$P2/greet.py"
  pc=$(pending_commit "$P2")
  printf 'edited after\n' > "$P2/greet.py"
  run_guard "$P2" "$pc" --pending
  expect_exit 1
  expect_out "clean-tree: --pending, but"

t "--pending turns no check off: on HEAD it is stricter than clean-tree -- an untracked file fails it"
  P3=$(mk_repo)
  printf 'scratch\n' > "$P3/scratch.txt"
  run_guard "$P3" HEAD
  expect_exit 0
  run_guard "$P3" HEAD --pending
  expect_exit 1
  expect_out "clean-tree: --pending"

t "--pending: a spec task's pending commit is judged by workers-dispatched and tests-proven like the real one"
  P4=$(mk_build feat/demo)
  printf 'def greet(): pass\n' > "$P4/greet.py"
  run_guard "$P4" "$(pending_commit "$P4")" --pending
  expect_exit 1
  expect_out "workers-dispatched"
  expect_out "tests-proven"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-04  commit-guard.sh (reported-present) — FIXED, kept as a regression test
#
# reported-present used to compare the --expect manifest against `git diff-tree --name-only`,
# which C-quotes any path with a non-ASCII byte ("caf\303\251.md"). The manifest
# carries the raw UTF-8 name, so grep -Fxq never matched and reported-present reported a file
# that IS in the commit as missing. The gate has no override, so a phase that
# touched an accented filename could not pass it at all.
#
# Both branches now read `-z` NUL-terminated names and compare whole names.
# ---------------------------------------------------------------------------

t "BUG-04: reported-present finds a committed file whose name is non-ASCII"
  repo=$(mk_repo "nonascii")
  printf 'x\n' > "$repo/café.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "phase commit" >/dev/null 2>&1
  printf 'café.md\n' > "$TEST_TMP/expect-nonascii.txt"
  run_guard "$repo" HEAD --expect "$TEST_TMP/expect-nonascii.txt"
  expect_exit 0
  expect_out "PASS"

t "BUG-04 control: the same shape with an ASCII name passes"
  repo=$(mk_repo "ascii")
  printf 'x\n' > "$repo/cafe.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "phase commit" >/dev/null 2>&1
  printf 'cafe.md\n' > "$TEST_TMP/expect-ascii.txt"
  run_guard "$repo" HEAD --expect "$TEST_TMP/expect-ascii.txt"
  expect_exit 0

# --- bug hunt 2026-11-06 ------------------------------------------------------------------
#
# BUG-104: Scout's graph was read from the checked commit's own tree first, so ONE phase commit
# could add its code and rewrite its own graph entry to `dropped: [build: ...]`, and workers-dispatched then
# demanded no worker: VERDICT PASS with no dispatch log at all. The graph is written only
# through the sparkle/admin PR (context/scout.md), so a task branch's copy is never the
# approved one; the lookup now starts at the metadata branch.

# mk_waiver_repo <dropped-in-commit> -- the metadata branch (the repo's first branch) carries an
# approved graph where task `demo` drops nothing. feat/demo then makes ONE commit that adds the
# task file and some code, and rewrites the graph entry's dropped list to <dropped-in-commit>
# ("" leaves the graph untouched).
mk_waiver_repo() {
  local d b
  d=$(mk_repo)
  b=$(git -C "$d" symbolic-ref --short HEAD)
  mkdir -p "$d/.sparkle/roadmap"
  printf 'metadata_branch: %s\nprotected_branches: [%s]\n' "$b" "$b" > "$d/.sparkle/sparkle-config.md"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: demo\n    dropped: []\n---\n\n# Feature\n' \
    > "$d/.sparkle/roadmap/feat-x.md"
  git -C "$d" add -A; git -C "$d" commit -qm "approved graph"
  set_origin_head "$d" "$b"
  git -C "$d" checkout -qb feat/demo
  mkdir -p "$d/.sparkle/tasks" "$d/src"
  printf -- '---\nslug: demo\nfeature: feat-x\nstatus: INITIALIZED\n---\n\n# t\n\n## Task Description\n\nGreet.\n' \
    > "$d/.sparkle/tasks/demo.md"
  printf 'echo hi\n' > "$d/src/greet.sh"
  if [ -n "$1" ]; then
    printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: demo\n    dropped: %s\n---\n\n# Feature\n' "$1" \
      > "$d/.sparkle/roadmap/feat-x.md"
  fi
  git -C "$d" add -A; git -C "$d" commit -qm "build(demo): implement"
  printf '%s' "$d"
}

t "BUG-104: a phase commit that rewrites its own graph entry to drop 'build' does not pass workers-dispatched"
  R104=$(mk_waiver_repo "[build: trivial change]")
  run_guard "$R104"
  expect_exit 1
  expect_out "workers-dispatched"
  expect_out "build-adversarial-verifier-agent"

t "BUG-104 control: with the approved graph untouched, workers-dispatched demands all four workers"
  R104c=$(mk_waiver_repo "")
  run_guard "$R104c"
  expect_exit 1
  expect_out "build-adversarial-verifier-agent"

# --- bug hunt 2026-11-07 ----------------------------------------------------------
#
# Each case below was red against the guard as it stood (a gated repro in tests/bug-hunt/, or
# CR-1's code-read finding, written as a case here), and turned green with its fix.
# CHANGELOG.md 19.23.0 (Fixed) names each bug's mechanism and fix.

# ---------------------------------------------------------------------------
# BUG-275  scripts/commit-guard.sh (which branch of workers-dispatched runs: c6_is_spec, c6_task_text)
#
# Whether workers-dispatched, lenses-delivered and report-agrees ran at all was decided from the commit under check:
#   * a feature/* branch was a spec task when the WORKING TREE's task file had a
#     `## Implementation Roadmap` heading, so a phase commit that renamed or dropped that
#     heading turned the spec checks off; on feature/* nothing else ran, and the guard
#     printed PASS with no dispatch log at all;
#   * a task that drops spec got its checks only when `$REF:.sparkle/tasks/<slug>.md`
#     existed, so a phase commit that deleted its own task file turned them off.
# A gate with no override must not take its scope from the thing it checks: BUG-104 moved
# the dropped-steps lookup off the commit under check for the same reason. The commit this
# one is built on (its first parent) already holds the task file, untouched by the phase.
# ---------------------------------------------------------------------------

# mk_spec_phase <edit> -- feat/demo with a spec task file (Implementation Roadmap) in its
# base, then ONE phase commit that adds code; <edit> = rename also renames the heading in it.
# No dispatch log exists, so workers-dispatched must fail. Sets CGR.
mk_spec_phase() {
  CGR=$(mk_repo cg)
  git -C "$CGR" checkout -qb feat/demo
  mkdir -p "$CGR/.sparkle/tasks"
  local fm=""; [ -z "${SPEC_FM:-}" ] || fm="$SPEC_FM"$'\n'
  printf -- '---\nslug: demo\n%s---\n# t\n\n## Implementation Roadmap\n\n### Phases\n- [ ] Phase 1: greet\n' "$fm" > "$CGR/.sparkle/tasks/demo.md"
  git -C "$CGR" add -A && git -C "$CGR" commit -qm "spec"
  printf 'echo hi\n' > "$CGR/greet.sh"
  [ "$1" != rename ] || sed -i 's/^## Implementation Roadmap$/## Roadmap/' "$CGR/.sparkle/tasks/demo.md"
  git -C "$CGR" add -A && git -C "$CGR" commit -qm "phase 1"
}

t "BUG-275 control: a spec phase commit with no dispatch log fails workers-dispatched"
  mk_spec_phase keep
  run_guard "$CGR"
  expect_exit 1
  expect_out "workers-dispatched"

t "BUG-275: a spec phase commit that renames its task file's Implementation Roadmap heading still fails workers-dispatched"
  mk_spec_phase rename
  run_guard "$CGR"
  expect_exit 1
  expect_out "workers-dispatched"

t "BUG-275: a renamed Implementation Roadmap heading does not let the task file's own dropped: line excuse a worker"
  SPEC_FM='dropped: [adversarial: claimed in the file]' mk_spec_phase rename
  for w in build-tdd-agent build-verifier-agent build-standards-agent; do log_dispatch "$CGR" "$w" demo; done
  run_guard "$CGR"
  expect_exit 1
  expect_out "no dispatch of build-adversarial-verifier-agent"

# mk_nospec_phase <edit> -- feat/demo with a task file that has no roadmap in its base, then ONE phase
# commit that adds code; <edit> = delete also deletes the task file in it. Sets CGR.
mk_nospec_phase() {
  CGR=$(mk_repo cg)
  git -C "$CGR" checkout -qb feat/demo
  mkdir -p "$CGR/.sparkle/tasks"
  printf -- '---\nslug: demo\n---\n# t\n\n## Task Description\n\nGreet.\n' > "$CGR/.sparkle/tasks/demo.md"
  git -C "$CGR" add -A && git -C "$CGR" commit -qm "task file"
  printf 'echo hi\n' > "$CGR/greet.sh"
  git -C "$CGR" add -A
  [ "$1" != delete ] || git -C "$CGR" rm -q .sparkle/tasks/demo.md
  git -C "$CGR" commit -qm "build(demo): implement"
}

t "BUG-275 control: a no-roadmap phase commit with no dispatch log fails workers-dispatched"
  mk_nospec_phase keep
  run_guard "$CGR"
  expect_exit 1
  expect_out "workers-dispatched"

t "BUG-275: a no-roadmap phase commit that deletes its own task file still fails workers-dispatched"
  mk_nospec_phase delete
  run_guard "$CGR"
  expect_exit 1
  expect_out "workers-dispatched"

t "BUG-275 control: a no-roadmap task file deleted on the branch earlier, with no copy in the parent, is untouched"
  # As 'workers-dispatched: a task branch with no task file is untouched': neither the commit nor its parent
  # has a task file, so there is no task to judge.
  mk_nospec_phase keep
  git -C "$CGR" rm -q .sparkle/tasks/demo.md && git -C "$CGR" commit -qm "drop the task file"
  printf 'echo bye\n' > "$CGR/bye.sh"; git -C "$CGR" add -A && git -C "$CGR" commit -qm "more"
  run_guard "$CGR"
  expect_exit 0

# ---------------------------------------------------------------------------
# CR-1  scripts/commit-guard.sh c7_check_lenses (and scripts/standards-report-check.sh)
#
# The lenses the standards agent is owed came from scripts/quality-lenses.sh over the WORKING
# TREE's .sparkle/quality.md. A session that set a dimension to `off` there before the
# standards dispatch got a smaller lens set, and lenses-delivered agreed with it. The loader is now given
# origin/HEAD's quality.md (scripts/lib/metadata-branch.sh mb_base_quality), as
# docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD reads the
# context budgets; a project with no origin remote has no base, and reads its own as before.
# ---------------------------------------------------------------------------

# mk_cr1 <origin 0|1> -- a spec build on feat/demo whose phase commit also sets code-security
# off in .sparkle/quality.md, with every worker dispatched and the standards dispatch carrying
# every lens but code-security. With 1, origin/HEAD is the repo's first branch, which has no
# quality.md (so code-security is at its default, enforce). Sets CR.
mk_cr1() {
  local base
  CR=$(mk_repo cr1)
  base=$(git -C "$CR" symbolic-ref --short HEAD)
  [ "$1" = 0 ] || set_origin_head "$CR" "$base"
  git -C "$CR" checkout -qb feat/demo
  mkdir -p "$CR/.sparkle/tasks"
  printf '# t\n\n## Implementation Roadmap\n\n- [ ] Phase 1: greet\n' > "$CR/.sparkle/tasks/demo.md"
  git -C "$CR" add -A && git -C "$CR" commit -qm spec
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: code-security\n    mode: off\n```\n' > "$CR/.sparkle/quality.md"
  printf 'echo hi\n' > "$CR/greet.sh"
  git -C "$CR" add -A && git -C "$CR" commit -qm "build(demo): phase 1"
  log_others "$CR" demo
  log_raw "$CR" build-standards-agent demo "$(date +%s)" "$(lens_field_except code-security)"
}

t "CR-1: a phase that sets code-security off in its own quality.md still owes the code-security lens"
  mk_cr1 1
  run_guard "$CR"
  expect_exit 1
  expect_out "lenses-delivered: lens code-security (context/lenses/code-security.md) was not in the last standards dispatch"

t "CR-1 control: with no origin remote there is no base, and the working tree's quality.md is read"
  mk_cr1 0
  run_guard "$CR"
  expect_exit 0

t "CR-1: an origin remote with no origin/HEAD fails lenses-delivered closed, with the fix"
  mk_cr1 0
  git -C "$CR" remote add origin "$TEST_TMP/no-such-remote"
  run_guard "$CR"
  expect_exit 1
  expect_out "lenses-delivered: origin/HEAD is not set, so the quality rules cannot be read from the default branch -- run: git remote set-head origin --auto"

# ---------------------------------------------------------------------------
# BUG-400, BUG-401 (bug hunt 2026-11-13)  scripts/commit-guard.sh, which task file workers-dispatched reads
#
# BUG-400: workers-dispatched read the task file's `feature:` and `dropped:` lines from the commit under check.
# A phase commit that removed its `feature:` line (or pointed it at a feature with no graph) and
# wrote `dropped: [build: ...]` had workers-dispatched demand no worker, so lenses-delivered to tests-proven never ran. Now the parent's
# copy is read, and a task file whose feature: does not name a graph that lists the task fails.
# BUG-401: a task branch with no task file at all skipped every check, even when Scout's graph
# lists the task. Now it fails workers-dispatched; a branch whose slug no graph lists is still left alone.
# ---------------------------------------------------------------------------

# mk_listed -- a repo whose base branch is origin/HEAD and the metadata branch, holding Scout's
# approved graph: feature feat-x, task `demo`, dropping only `spec` (so all four workers are
# owed). HEAD is on feat/demo with nothing on it yet. Prints the repo.
mk_listed() {
  local repo base
  repo=$(mk_repo)
  base=$(git -C "$repo" symbolic-ref --short HEAD)
  mkdir -p "$repo/.sparkle/roadmap"
  printf 'metadata_branch: %s\n' "$base" > "$repo/.sparkle/sparkle-config.md"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: demo\n    type: feat\n    dropped: [spec: a one-file change]\n---\n\n# Feature\n' \
    > "$repo/.sparkle/roadmap/feat-x.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm "config and approved graph"
  set_origin_head "$repo" "$base"
  git -C "$repo" checkout -qb feat/demo
  printf '%s' "$repo"
}
# demo_task <repo> <frontmatter lines> -- writes .sparkle/tasks/demo.md, no Implementation Roadmap.
demo_task() {
  mkdir -p "$1/.sparkle/tasks"
  printf -- '---\nslug: demo\n%s\nstatus: INITIALIZED\n---\n\n# t\n\n## Task Description\n\nGreet by name.\n' "$2" \
    > "$1/.sparkle/tasks/demo.md"
}

# The ratchet: whatever the phase commit edits of its own task (the graph entry on its branch,
# its feature: line, its dropped: line, the task file itself), workers-dispatched still demands the four workers.
t "BUG-400 ratchet: a phase commit that edits its own graph entry, feature:, dropped:, or deletes its task file still fails workers-dispatched"
  for edit in graph nofeature repoint dropped delete; do
    RB=$(mk_listed)
    demo_task "$RB" $'feature: feat-x\ndropped: [spec: a one-file change]'
    git -C "$RB" add -A; git -C "$RB" commit -qm "build(demo): create task file"
    printf 'def greet(): pass\n' > "$RB/greet.py"
    case $edit in
      graph) mkdir -p "$RB/.sparkle/roadmap"
             printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: demo\n    type: feat\n    dropped: [spec: x; build: done by hand]\n---\n\n# Feature\n' \
               > "$RB/.sparkle/roadmap/feat-x.md" ;;
      nofeature) demo_task "$RB" 'dropped: [build: done by hand]' ;;
      repoint) demo_task "$RB" $'feature: no-such-feature\ndropped: [build: done by hand]' ;;
      dropped) demo_task "$RB" $'feature: feat-x\ndropped: [spec: x; build: done by hand]' ;;
      delete) rm "$RB/.sparkle/tasks/demo.md" ;;
    esac
    git -C "$RB" add -A; git -C "$RB" commit -qm "build(demo): implement"
    run_guard "$RB"
    [ "$STATUS" -eq 1 ] && _ok || _no "edit '$edit': expected exit 1, got $STATUS" "$OUTPUT"
    expect_out "no dispatch of build-adversarial-verifier-agent"
  done

t "BUG-400: with no graph, the dropped: line is read from the parent's task file, not the one the phase commit rewrote"
  RN=$(mk_fast demo "")
  printf 'def greet(): pass\n' > "$RN/greet.py"
  sed -i 's/^status: INITIALIZED$/status: INITIALIZED\ndropped: [build: done by hand]/' "$RN/.sparkle/tasks/demo.md"
  git -C "$RN" add -A; git -C "$RN" commit -qm "build(demo): implement"
  run_guard "$RN"
  expect_exit 1
  expect_out "no dispatch of build-tdd-agent"

t "BUG-400: a task file committed with the code that names no feature the graph lists for it fails workers-dispatched"
  for fm in 'dropped: [build: done by hand]' $'feature: no-such-feature\ndropped: [build: done by hand]'; do
    RS=$(mk_listed)
    demo_task "$RS" "$fm"
    printf 'def greet(): pass\n' > "$RS/greet.py"
    git -C "$RS" add -A; git -C "$RS" commit -qm "build(demo): implement"
    run_guard "$RS"
    expect_exit 1
    expect_out "but Scout's graph lists demo under feat-x"
  done

t "BUG-400 control: a task file committed with the code that names the graph's feature is judged by the graph"
  RT=$(mk_listed)
  demo_task "$RT" $'feature: feat-x\ndropped: [spec: a one-file change]'
  printf 'def greet(): pass\n' > "$RT/greet.py"
  git -C "$RT" add -A; git -C "$RT" commit -qm "build(demo): implement"
  run_guard "$RT"
  expect_exit 1
  expect_no_out "but Scout's graph lists"
  expect_out "no dispatch of build-tdd-agent"

t "BUG-401: a code commit on a task branch with no task file fails workers-dispatched when Scout's graph lists the task"
  RU=$(mk_listed)
  printf 'def greet(): pass\n' > "$RU/greet.py"
  git -C "$RU" add -A; git -C "$RU" commit -qm "build(demo): implement"
  run_guard "$RU"
  expect_exit 1
  expect_out "workers-dispatched: feat/demo is Scout's task demo (feature feat-x), but no task file is committed for it"

t "BUG-401: a graph only on the sparkle/admin tip counts too"
  RV=$(mk_fast other "")
  graph_on_branch "$RV" sparkle/admin "[spec: one file]" demo
  git -C "$RV" checkout -qb feat/demo
  printf 'def greet(): pass\n' > "$RV/greet.py"
  git -C "$RV" add -A; git -C "$RV" commit -qm "build(demo): implement"
  run_guard "$RV"
  expect_exit 1
  expect_out "is Scout's task demo (feature feat-x), but no task file is committed"

t "BUG-401 control: a code commit on a task branch whose slug no graph lists is left alone"
  RW=$(mk_listed)
  git -C "$RW" checkout -qb fix/typo
  printf 'def greet(): pass\n' > "$RW/greet.py"
  git -C "$RW" add -A; git -C "$RW" commit -qm "fix: typo"
  run_guard "$RW"
  expect_exit 0
