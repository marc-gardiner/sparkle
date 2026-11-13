#!/usr/bin/env bash
# Repro cases for scripts/flake-scan.sh (and the profile reader it shares), scripts/mutation-sweep.sh
# and scripts/eval-nightly.sh. Found by the 2026-11-13 bug hunt; not fixed yet. Gated by bug_gate
# (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/sweep

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
SCAN="$ROOT/scripts/flake-scan.sh"
SWEEP="$ROOT/scripts/mutation-sweep.sh"
NIGHTLY="$ROOT/scripts/eval-nightly.sh"

# mk_q <id> <mode> -- Q, a quality.md outside the repo naming one dimension.
mk_q() {
  Q=$(mktemp "$TEST_TMP/q.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: %s\n    mode: %s\n```\n' "$1" "$2" > "$Q"
}
# mk_profile <repo> <heading> <command lines> -- a profile.md whose § Commands <heading> block holds them.
mk_profile() {
  mkdir -p "$1/.sparkle"
  printf '# Project profile\n\n## Commands\n### %s\n```bash\n%s\n```\n' "$2" "$3" > "$1/.sparkle/profile.md"
  git -C "$1" add -A && git -C "$1" commit -qm profile
}

# ---------------------------------------------------------------------------------------------
# Control (runs always): a Full Suite line that starts with `[ ` (a space) is kept and run, so a
# suite that fails its own guard reads as failing on every run.
# ---------------------------------------------------------------------------------------------
t "control: Full Suite '[ -f guard.txt ] || exit 1' runs, so every run fails"
  RC=$(mk_repo)
  mk_profile "$RC" "Full Suite" '[ -f guard.txt ] || exit 1
true'
  mk_q flake-detection advise
  OUTPUT=$(cd "$RC" && bash "$SCAN" --quality "$Q" . 2>&1); STATUS=$?
  expect_out "run 1 of 5: exit 1 (fail)"

# ---------------------------------------------------------------------------------------------
# BUG-320  scripts/lib/profile.sh profile_command (line 26), read by flake-scan.sh line 126
#
# A command line is dropped as a "[placeholder]" when it starts with `[` and the next character
# is not whitespace. `[[ -f guard.txt ]] || exit 1` starts `[[`, so it is dropped too. The suite
# `[[ -f guard.txt ]] || exit 1` / `true` loses its guard line, runs only `true`, and five runs
# all pass: flake-scan reads a suite that fails on every run as clean. A block holding only
# `[[ ... ]]` lines reads as "no Full Suite command" instead.
# ---------------------------------------------------------------------------------------------
t "BUG-320: Full Suite '[[ -f guard.txt ]] || exit 1' is run, not dropped as a placeholder"
  if bug_gate "BUG-320"; then
    R1=$(mk_repo)
    mk_profile "$R1" "Full Suite" '[[ -f guard.txt ]] || exit 1
true'
    mk_q flake-detection advise
    OUTPUT=$(cd "$R1" && bash "$SCAN" --quality "$Q" . 2>&1); STATUS=$?
    expect_out "run 1 of 5: exit 1 (fail)"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-321  scripts/mutation-sweep.sh suspect-module scan (lines 272 and 290)
#
# `git log --name-only` and `git ls-files` quote a path holding a non-ASCII byte
# ("mod\303\251/a.py", with the quotes, under git's default core.quotepath). eco_of reads the
# extension off the end of that string, finds `.py"`, and returns nothing, so is_source is false
# for every file under a non-ASCII folder. A module `modé/` with the week's only fix: commit is
# never counted, and the sweep picks another module (or reads "no source file changed").
# ---------------------------------------------------------------------------------------------
# commit_at <repo> <date> <subject> <path> -- appends a line to the file and commits it at that date.
commit_at() {
  mkdir -p "$1/$(dirname "$4")"
  printf '%s\n' "$3" >> "$1/$4"
  git -C "$1" add -A
  GIT_COMMITTER_DATE="${2}T12:00:00Z" GIT_AUTHOR_DATE="${2}T12:00:00Z" git -C "$1" commit -qm "$3"
}

t "control: the sweep picks the module with the fix: commit (ASCII folder)"
  RS=$(mk_repo)
  mkdir -p "$RS/.sparkle"; printf '# no exclusions\n' > "$RS/.sparkle/mutation.md"
  commit_at "$RS" 2026-11-03 "chore: plain" plain/b.py
  commit_at "$RS" 2026-11-04 "fix: oops" fixed/a.py
  OUTPUT=$(cd "$RS" && bash "$SWEEP" --as-of 2026-11-08 . 2>&1); STATUS=0
  expect_out "sweep: module fixed ("

t "BUG-321: the module with the only fix: commit is chosen when its folder name is non-ASCII"
  if bug_gate "BUG-321"; then
    RU=$(mk_repo)
    mkdir -p "$RU/.sparkle"; printf '# no exclusions\n' > "$RU/.sparkle/mutation.md"
    commit_at "$RU" 2026-11-03 "chore: plain" plain/b.py
    commit_at "$RU" 2026-11-04 "fix: oops" "mod$(printf '\303\251')/a.py"
    OUTPUT=$(cd "$RU" && bash "$SWEEP" --as-of 2026-11-08 . 2>&1); STATUS=0
    expect_out "sweep: module mod$(printf '\303\251') ("
  fi

# ---------------------------------------------------------------------------------------------
# BUG-322  scripts/eval-nightly.sh case-line awk (lines 188-194)
#
# scripts/eval-run.sh's parse rejects `tokens=` given twice on one line ("tokens= appears
# twice") and reads the run as not covered; eval-nightly.sh says it reads "the format
# scripts/eval-run.sh documents" but its awk has no such check. `pass a tokens=1 tokens=2` is
# counted as a passing case and the nightly reading is recorded, from a line the format calls
# malformed.
# ---------------------------------------------------------------------------------------------
mk_evals() {
  EV=$(mk_repo)
  printf '%s\n' "$1" > "$EV/cases.txt"
  mk_profile "$EV" "Evals" 'cat cases.txt'
  mk_q output-accuracy-evals enforce
}

t "control: a case line with tokens= once is read"
  mk_evals "pass a tokens=1"
  OUTPUT=$(cd "$EV" && bash "$NIGHTLY" --quality "$Q" . 2>&1); STATUS=$?
  expect_out "evals: 1 of 1 case(s) passed"

t "BUG-322: a case line with tokens= twice is not covered, as in eval-run.sh"
  if bug_gate "BUG-322"; then
    mk_evals "pass a tokens=1 tokens=2"
    OUTPUT=$(cd "$EV" && bash "$NIGHTLY" --quality "$Q" . 2>&1); STATUS=$?
    expect_out "evals: not covered"
  fi
