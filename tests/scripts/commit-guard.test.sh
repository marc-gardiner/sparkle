#!/usr/bin/env bash
# Tests for scripts/commit-guard.sh — the only Tier 0 gate in the plugin.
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
# The absence of an override (scripts/commit-guard.sh:32-34)
#
# An orchestrator was observed re-running the guard with --test-optional to
# bypass a failing phase. A gate the caller can self-waive is not a gate, so
# every unknown flag must exit 2 — never be ignored, never pass through.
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
# ("${2:-}" at :35), so a flag placed after it is swallowed as a filename and
# never reaches the -*) rejection branch. EXPECT then names a nonexistent file,
# which C3 skips silently, and the run reports PASS. The gate is not actually
# waived — C2 still fires when production files are present — but "any unknown
# flag exits 2" is simply false in this position, which is the property
# :32-34 asks for. Expected to flip to exit 2 when 16e lands.
t "no-override: KNOWN GAP — a flag after --expect is swallowed, and the run passes"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  run_guard "$repo" --expect --test-optional
  expect_exit 0
  expect_out "VERDICT: PASS"
  expect_no_out "unknown flag"

t "no-override: even swallowed, --test-optional does not waive C2"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  run_guard "$repo" --expect --test-optional
  expect_exit 1
  expect_out "C2 TDD-invariant"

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
# C2 — the TDD invariant
# ---------------------------------------------------------------------------

t "C2: production files with no test file fails"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  run_guard "$repo"
  expect_exit 1
  expect_out "C2 TDD-invariant"

t "C2: the failure names the offending production file"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py src/b.py
  run_guard "$repo"
  expect_out "src/a.py"
  expect_out "src/b.py"

t "C2: production plus a test file passes"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  run_guard "$repo"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "C2: a docs-only commit passes (no production files)"
  repo=$(mk_repo)
  commit_files "$repo" README.md docs/guide.md
  run_guard "$repo"
  expect_exit 0

t "C2: a test-only commit passes"
  repo=$(mk_repo)
  commit_files "$repo" tests/test_a.py
  run_guard "$repo"
  expect_exit 0

t "C2: counts are reported on the summary line"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py src/b.py tests/test_a.py
  run_guard "$repo"
  expect_out "prod=2 test=1"

# ---------------------------------------------------------------------------
# TEST_RE (scripts/commit-guard.sh:52) — what counts as a test file
#
# Driven end-to-end rather than by sourcing the regex: the gate is the
# behaviour, not the string. Each candidate is committed alongside a
# production file, so counting as a test means PASS and not counting means a
# C2 failure.
# ---------------------------------------------------------------------------

counts_as_test() {
  t "TEST_RE: $1 counts as a test file"
  local repo; repo=$(mk_repo)
  commit_files "$repo" "$1" src/prod.py
  run_guard "$repo"
  expect_exit 0
}

not_a_test() {
  t "TEST_RE: $1 does NOT count as a test file"
  local repo; repo=$(mk_repo)
  commit_files "$repo" "$1" src/prod.py
  run_guard "$repo"
  expect_exit 1
}

# REGRESSION (scripts/commit-guard.sh:48-51). This bug already shipped: the
# path branch lacked its (^|/) anchor, `git diff-tree --name-only` emits paths
# with no leading slash, so a bare "/tests?/" never matched a repo-root tests/
# tree and C2 false-failed EVERY commit on such a project. It must not happen
# twice — this is the case that catches it.
counts_as_test "tests/unit/foo/test_bar.py"

counts_as_test "tests/test_a.py"
counts_as_test "test/foo.py"
counts_as_test "src/__tests__/a.js"
counts_as_test "src/a.test.ts"
counts_as_test "src/a.spec.js"
counts_as_test "app/module/tests/helper.py"
counts_as_test "app/module/test/helper.py"

# The anchor cuts both ways: "test"/"tests" must be a whole path segment.
not_a_test "src/latest/a.py"
not_a_test "src/contest/a.py"
not_a_test "src/mytests/a.py"
not_a_test "docs/testing.md"
not_a_test "src/attest.py"

t "TEST_RE: a file matching both patterns counts as a test, not production"
  repo=$(mk_repo)
  commit_files "$repo" src/a.test.ts
  run_guard "$repo"
  expect_exit 0
  expect_out "prod=0 test=1"

# ---------------------------------------------------------------------------
# SRC_RE (scripts/commit-guard.sh:53) — what counts as production
#
# Committed alone, with no test file: counting as production means a C2
# failure, and not counting means the commit sails through.
# ---------------------------------------------------------------------------

counts_as_prod() {
  t "SRC_RE: $1 counts as production"
  local repo; repo=$(mk_repo)
  commit_files "$repo" "$1"
  run_guard "$repo"
  expect_exit 1
  expect_out "prod=1 test=0"
}

not_prod() {
  t "SRC_RE: $1 does not count as production"
  local repo; repo=$(mk_repo)
  commit_files "$repo" "$1"
  run_guard "$repo"
  expect_exit 0
  expect_out "prod=0 test=0"
}

counts_as_prod "src/a.ts"
counts_as_prod "src/a.tsx"
counts_as_prod "src/a.js"
counts_as_prod "src/a.jsx"
counts_as_prod "src/a.mjs"
counts_as_prod "src/a.cjs"
counts_as_prod "src/a.py"
counts_as_prod "src/a.go"
counts_as_prod "src/a.rb"
counts_as_prod "src/A.java"
counts_as_prod "src/a.rs"
counts_as_prod "src/A.kt"
counts_as_prod "src/A.swift"

not_prod "README.md"
not_prod "config/settings.json"
not_prod "config/ci.yml"
not_prod "package-lock.json"
not_prod "src/styles.css"

# KNOWN GAP — Phase 16b. SRC_RE lists 13 extensions, so these score prod=0 and
# C2 returns PASS on a commit with no tests at all. It fails OPEN, which is the
# dangerous direction. Pinned as-is so 16b's fix shows up as a diff here; these
# assertions are expected to flip to counts_as_prod when it lands.
not_prod "src/Service.cs"
not_prod "src/index.php"
not_prod "src/App.vue"
not_prod "src/App.svelte"
not_prod "src/schema.sql"

# KNOWN GAP — same family, same fix. SRC_RE is matched case-sensitively, so an
# uppercase extension escapes it. Rare in a repo, routine on a case-insensitive
# filesystem where a rename can change case without git noticing.
not_prod "src/Legacy.PY"
not_prod "src/Legacy.TS"

# KNOWN GAP — ROADMAP 16e, and the widest fail-open hole in the guard.
# `core.quotePath` defaults to true, so git renders any non-ASCII path as a
# C-quoted string WITH literal surrounding double quotes:
#     "src/caf\303\251.py"
# SRC_RE anchors on \.(py|…)$ and the string now ends in a quote character, so
# it never matches: prod=0, and a commit of untested production code passes.
# Silent, and it hits any codebase with accented or CJK filenames. The fix is
# one flag — `git -C "$WT" -c core.quotePath=false diff-tree …`.
t "SRC_RE: KNOWN GAP — a non-ASCII production path is not counted at all"
  repo=$(mk_repo)
  commit_files "$repo" "src/café.py"
  run_guard "$repo"
  expect_exit 0
  expect_out "prod=0 test=0"

# The same quoting breaks TEST_RE in the other direction, and this is the more
# damaging half: the leading quote character sits where (^|/) expects the start
# of the string, so a repo-root tests/ path with a non-ASCII segment matches
# neither TEST_RE nor SRC_RE. It counts as nothing, and a commit that genuinely
# has tests false-fails C2 — the anchor bug of :48-51 all over again, reached
# by a different route. Fails closed here, open above; one flag fixes both.
t "TEST_RE: KNOWN GAP — a non-ASCII test path counts as nothing, false-failing C2"
  repo=$(mk_repo)
  commit_files "$repo" "tests/café/test_a.py" src/prod.py
  run_guard "$repo"
  expect_exit 1
  expect_out "prod=1 test=0"
  expect_out "C2 TDD-invariant"

t "SRC_RE: a production filename containing a space is still counted"
  repo=$(mk_repo)
  commit_files "$repo" "src/my file.py"
  run_guard "$repo"
  expect_exit 1
  expect_out "prod=1 test=0"
  expect_out "src/my file.py"

t "C2: deleting a production file counts it as production (CHARACTERIZATION)"
  # Deleting src/a.py with no test file in the commit fails C2 — `diff-tree
  # --name-only` lists deletions exactly like additions, so removing dead code
  # is blocked by the TDD invariant. Defensible (a deletion usually should
  # touch tests) but undocumented and never decided. ROADMAP 16e.
  repo=$(mk_repo)
  commit_files "$repo" src/a.py tests/test_a.py
  git -C "$repo" rm -q src/a.py
  git -C "$repo" commit -qm "remove dead code"
  run_guard "$repo"
  expect_exit 1
  expect_out "C2 TDD-invariant"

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
# silently ([ -f "$EXPECT" ] at :77), so a caller that writes the manifest to
# the wrong path gets a PASS with C3 never running. Not in 16a's scope to fix;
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
  expect_exit 1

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
  commit_files "$repo" src/a.py
  run_guard "$repo"
  expect_exit 1
  expect_out "C2 TDD-invariant"

# ---------------------------------------------------------------------------
# Combined failures
# ---------------------------------------------------------------------------

t "both C1 and C2 can fail on one run, and both are reported"
  repo=$(mk_repo)
  commit_files "$repo" src/a.py
  write_file "$repo" src/a.py "modified after the commit"
  run_guard "$repo"
  expect_exit 1
  expect_out "C1 clean-tree"
  expect_out "C2 TDD-invariant"
  expect_out "VERDICT: FAIL"

# CHARACTERIZATION, not endorsement: `git diff-tree` reports no files for a
# root commit (it has no parent), so the guard scores prod=0 test=0 and passes
# a first-ever commit however much production code it contains. Sparkle always
# commits onto an existing branch, so this is latent rather than live — but it
# is a real hole in the invariant and nothing else records it.
t "root commit: CHARACTERIZATION — a parentless commit reports no files at all"
  repo=$(mk_empty_repo)
  commit_files "$repo" src/a.py src/b.py
  run_guard "$repo"
  expect_exit 0
  expect_out "prod=0 test=0"

# CHARACTERIZATION, not endorsement, and the most live of the three holes:
# `git diff-tree` prints nothing for a merge commit unless given -m or -c, so
# the guard scores prod=0 test=0 and PASSES a merge carrying any amount of
# untested production code. Sparkle lands work through PR merges, so unlike
# the root-commit case this shape occurs in normal operation. Whether the
# guard should ever run against a merge is the open question — it is built for
# phase commits — but silently passing is the wrong answer either way.
t "merge commit: CHARACTERIZATION — a merge reports no files and passes"
  repo=$(mk_repo)
  base=$(git -C "$repo" rev-parse --abbrev-ref HEAD)
  git -C "$repo" checkout -q -b side
  commit_files "$repo" src/untested.py
  git -C "$repo" checkout -q "$base"
  commit_files "$repo" README.md
  git -C "$repo" merge -q --no-ff side -m "merge side" >/dev/null 2>&1
  run_guard "$repo"
  expect_exit 0
  expect_out "prod=0 test=0"
