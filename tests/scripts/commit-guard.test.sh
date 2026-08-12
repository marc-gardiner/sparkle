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

# KNOWN GAP — ROADMAP 16e. `--expect` takes the NEXT argument unconditionally
# ("${2:-}"), so a flag placed after it is swallowed as a filename and never
# reaches the -*) rejection branch. EXPECT then names a nonexistent file, which
# C3 skips silently, and the run reports PASS — so "any unknown flag exits 2"
# is simply false in this position. Expected to flip to exit 2 when 16e lands.
t "no-override: KNOWN GAP — a flag after --expect is swallowed, and the run passes"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --expect --test-optional
  expect_exit 0
  expect_out "VERDICT: PASS"
  expect_no_out "unknown flag"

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

t "C3: --expect with no file path is a no-op, not an error"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --expect
  expect_exit 0

# KNOWN GAP — ROADMAP 16e. C3 compares with `grep -Fxq`, which is a whole-line
# match including the trailing \r a CRLF manifest carries. A manifest written
# on Windows therefore false-fails EVERY line, blocking a phase whose files are
# all present. Same shape and same blast radius as the anchor bug this suite
# exists for: correct code, one invisible character, gate fails closed.
t "C3: KNOWN GAP — a CRLF manifest false-fails every expected file"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  printf 'src/a.py\r\ntests/test_a.py\r\n' > "$TEST_TMP/expect-crlf"
  run_guard "$repo" --expect "$TEST_TMP/expect-crlf"
  expect_exit 1
  expect_out "C3 reported-present"

# CHARACTERIZATION, not endorsement: a missing --expect file is skipped
# silently ([ -f "$EXPECT" ]), so a caller that writes the manifest to the
# wrong path gets a PASS with C3 never running. Not in 16a's scope to fix;
# pinned so the behaviour is at least known.
t "C3: CHARACTERIZATION — a nonexistent expect file is silently skipped"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --expect "$TEST_TMP/no-such-manifest"
  expect_exit 0
  expect_no_out "C3"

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

t "args: CHARACTERIZATION — a third positional silently replaces the ref"
  # The *) branch reassigns REF on every positional after the first, so a
  # caller passing one argument too many checks a different commit than it
  # named, with no warning. ROADMAP 16e.
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  good=$(git -C "$repo" rev-parse HEAD)
  run_guard "$repo" "$good" "no-such-ref"
  expect_exit 2
  expect_out "cannot read commit no-such-ref"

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
