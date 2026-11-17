#!/usr/bin/env bash
# Tests for scripts/readings-record.sh, the record step of a scheduled run (ROADMAP.md Phase 87
# Wave 3b item 1b; docs/quality-programme-design.md § Scheduled readings get a home).
#
# Every case runs in a real project repo with a real bare `origin`, so the push, the orphan
# branch, a refused push and the retry are git's own. The race case puts a pre-push hook in the
# project that, once, has a second clone record its own reading first: the push that follows is
# refused, as two scheduled runs at once would have it, and the script must fetch and append on
# top. Each case has a control beside it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
REC="$REPO_ROOT/scripts/readings-record.sh"
TAB=$'\t'

# new_proj -- a project on main, pushed to a bare origin; sets P (project) and O (origin).
new_proj() {
  P=$(mk_repo proj)
  git -C "$P" branch -qM main
  O=$(mktemp -d "$TEST_TMP/origin.XXXXXX")
  git init -q --bare "$O"
  # A bare init's HEAD names init.defaultBranch, which is master on a git with none set (Linux
  # CI) and main under Git for Windows. The race cases clone origin, and a clone whose HEAD names
  # a branch that does not exist checks out no commit, so the second writer stops before pushing.
  git -C "$O" symbolic-ref HEAD refs/heads/main
  git -C "$P" remote add origin "$O"
  git -C "$P" push -q origin main
}

# out <file> <line>... -- a checker's output: some prose, then the evidence lines given.
out() {
  local f="$1"; shift
  { printf 'supply-chain: 0 vulnerability group(s) at or above high (CVSS 7.0) among 3 package(s)\n'
    printf '%s\n' "$@"; } > "$f"
}

SC_PASS='supply-chain | enforce | scripts/dependency-audit.sh | 0 | 0 | pass'
SC_FAIL='supply-chain | enforce | scripts/dependency-audit.sh | 2 | 0 | fail'
TD_FAIL_ADV='tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 4 | 0 | fail'
SC_NC='supply-chain | enforce | scripts/dependency-audit.sh | - | 0 | not covered — osv-scanner not found'

# rec <args>... -- run the record step from the project root.
rec() { OUTPUT=$(cd "$P" && bash "$REC" "$@" 2>&1); STATUS=$?; }

# remote_file <id> -- the readings file for <id> on origin's sparkle-readings.
remote_file() { git -C "$O" show "sparkle-readings:readings/$1.tsv" 2>/dev/null; }

# ---------------------------------------------------------------------------
# Usage: nothing is recorded
# ---------------------------------------------------------------------------

t "usage: --date, --run, --from and an id are all needed; an override flag is refused"
  new_proj; out "$TEST_TMP/o1" "$SC_PASS"
  rec --run 1 --from "$TEST_TMP/o1" supply-chain
  expect_exit 2
  expect_out "usage:"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o1" --force supply-chain
  expect_exit 2
  expect_out "there is no override"

t "usage: a date that is not a real YYYY-MM-DD date is refused; a real one is not (control)"
  new_proj; out "$TEST_TMP/o2" "$SC_PASS"
  rec --date 2026-02-30 --run 1 --from "$TEST_TMP/o2" supply-chain
  expect_exit 2
  expect_out "is not a real date"
  rec --date 2028-02-29 --run 1 --from "$TEST_TMP/o2" supply-chain
  expect_exit 0

t "usage: a run id with a space, or an unknown dimension, is refused"
  new_proj; out "$TEST_TMP/o3" "$SC_PASS"
  rec --date 2026-11-06 --run "a b" --from "$TEST_TMP/o3" supply-chain
  expect_exit 2
  expect_out "is not a run id"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o3" supply-chains
  expect_exit 2
  expect_out "unknown dimension 'supply-chains'"

# ---------------------------------------------------------------------------
# The append and the push
# ---------------------------------------------------------------------------

t "record: the first run makes the orphan branch on origin, one line per id, and leaves the checkout alone"
  new_proj; out "$TEST_TMP/o4" "$SC_PASS" "$TD_FAIL_ADV"
  head_id=$(git -C "$P" rev-parse HEAD)
  rec --date 2026-11-06 --run 101 --from "$TEST_TMP/o4" supply-chain tech-debt-freshness
  expect_exit 0
  OUTPUT=$(remote_file supply-chain)
  expect_out "2026-11-06${TAB}101${TAB}${head_id}${TAB}${SC_PASS}"
  OUTPUT=$(remote_file tech-debt-freshness)
  expect_out "2026-11-06${TAB}101${TAB}${head_id}${TAB}${TD_FAIL_ADV}"
  # orphan: one commit, no history shared with main
  [ "$(git -C "$O" rev-list --count sparkle-readings)" = 1 ] && _ok || _no "the branch should be one commit"
  git -C "$O" merge-base main sparkle-readings > /dev/null 2>&1 && _no "the branch shares history with main" || _ok
  # the checkout: same branch, same commit, clean
  [ "$(git -C "$P" symbolic-ref --short HEAD)" = main ] && [ "$(git -C "$P" rev-parse HEAD)" = "$head_id" ] \
    && [ -z "$(git -C "$P" status --porcelain)" ] && _ok || _no "the checkout changed"
  # origin's main is not touched
  [ "$(git -C "$O" rev-parse main)" = "$head_id" ] && _ok || _no "origin's main moved"

t "record control: a second run appends below the first, never rewrites it"
  out "$TEST_TMP/o5" "$SC_FAIL"
  rec --date 2026-11-07 --run 102 --from "$TEST_TMP/o5" supply-chain
  OUTPUT=$(remote_file supply-chain | cut -f2 | tr '\n' ' ')
  expect_out "101 102 "
  [ "$(git -C "$O" rev-list --count sparkle-readings)" = 2 ] && _ok || _no "expected two commits"

t "record: the only ref pushed is sparkle-readings"
  OUTPUT=$(git -C "$O" for-each-ref --format='%(refname)' | tr '\n' ' ')
  expect_out "refs/heads/main refs/heads/sparkle-readings "

t "record: a tab inside the evidence line is stored as a space, and the next run is recorded"
  new_proj; out "$TEST_TMP/o5t" "supply-chain | enforce | scripts/dependency-audit.sh | - | 0 | not covered — osv-scanner:${TAB}command not found"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o5t" supply-chain
  expect_exit 1
  OUTPUT=$(remote_file supply-chain)
  expect_out "not covered — osv-scanner: command not found"
  [ "$(printf '%s\n' "$OUTPUT" | awk -F'\t' '{ print NF }')" = 4 ] && _ok || _no "the stored line is not four tab-separated fields" "$OUTPUT"
  out "$TEST_TMP/o5u" "$SC_PASS"
  rec --date 2026-11-07 --run 2 --from "$TEST_TMP/o5u" supply-chain
  expect_exit 0

# ---------------------------------------------------------------------------
# Exit codes: an enforced reading that fails turns the run red, an advise one never does
# ---------------------------------------------------------------------------

t "exit: an enforced fail is recorded, and exits 1"
  new_proj; out "$TEST_TMP/o6" "$SC_FAIL"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o6" supply-chain
  expect_exit 1
  OUTPUT=$(remote_file supply-chain)
  expect_out "$SC_FAIL"

t "exit: an enforced not covered is recorded too, and exits 1"
  new_proj; out "$TEST_TMP/o7" "$SC_NC"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o7" supply-chain
  expect_exit 1
  OUTPUT=$(remote_file supply-chain)
  expect_out "not covered — osv-scanner not found"

t "exit control: an advise fail is recorded and exits 0"
  new_proj; out "$TEST_TMP/o8" "$TD_FAIL_ADV"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o8" tech-debt-freshness
  expect_exit 0

# ---------------------------------------------------------------------------
# Refusals: nothing reaches origin
# ---------------------------------------------------------------------------

t "refuse: no line for an id records nothing, for any id"
  new_proj; out "$TEST_TMP/o9" "$SC_PASS"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o9" supply-chain tech-debt-freshness
  expect_exit 2
  expect_out "no evidence line for tech-debt-freshness"
  git -C "$O" rev-parse --verify -q sparkle-readings > /dev/null && _no "nothing may be pushed" || _ok

t "refuse: two lines for one id in a run"
  new_proj; out "$TEST_TMP/o10" "$SC_PASS" "$SC_FAIL"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o10" supply-chain
  expect_exit 2
  expect_out "two lines for supply-chain"

t "refuse: a line not in the evidence shape (five fields)"
  new_proj; out "$TEST_TMP/o11" "supply-chain | enforce | scripts/dependency-audit.sh | 0 | pass"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o11" supply-chain
  expect_exit 2
  expect_out "six"

t "counts: a '<id> counts:' line goes on the end of that id's stored line, after a tab"
  new_proj; out "$TEST_TMP/oc1" "$SC_PASS" "$TD_FAIL_ADV" "tech-debt-freshness counts: debt=3 todo=2 large=1"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/oc1" supply-chain tech-debt-freshness
  expect_exit 0
  OUTPUT=$(remote_file tech-debt-freshness)
  expect_out "${TD_FAIL_ADV}${TAB}debt=3 todo=2 large=1"
  # control: an id with no counts line is stored as before, four fields
  OUTPUT=$(remote_file supply-chain | awk -F'\t' '{ print NF }')
  [ "$OUTPUT" = 4 ] && _ok || _no "supply-chain's line should have four fields" "$OUTPUT"

t "counts: a counts line that is not <key>=<n> pairs, or two for one id, records nothing"
  new_proj; out "$TEST_TMP/oc2" "$TD_FAIL_ADV" "tech-debt-freshness counts: debt=03"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/oc2" tech-debt-freshness
  expect_exit 2
  expect_out "the counts line for tech-debt-freshness cannot be recorded: 'debt=03'"
  out "$TEST_TMP/oc3" "$TD_FAIL_ADV" "tech-debt-freshness counts: debt=3" "tech-debt-freshness counts: debt=4"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/oc3" tech-debt-freshness
  expect_exit 2
  expect_out "two counts lines for tech-debt-freshness"
  git -C "$O" rev-parse --verify -q sparkle-readings > /dev/null && _no "nothing may be pushed" || _ok

t "refuse: a date earlier than the file's last line; origin's tip stays where it was"
  new_proj; out "$TEST_TMP/o12" "$SC_PASS"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o12" supply-chain
  tip=$(git -C "$O" rev-parse sparkle-readings)
  rec --date 2026-11-05 --run 2 --from "$TEST_TMP/o12" supply-chain
  expect_exit 2
  expect_out "a file stays in date order"
  [ "$(git -C "$O" rev-parse sparkle-readings)" = "$tip" ] && _ok || _no "origin's tip moved"

t "refuse control: the same date as the last line is accepted (two runs in one day)"
  rec --date 2026-11-06 --run 3 --from "$TEST_TMP/o12" supply-chain
  expect_exit 0

t "refuse: no origin remote"
  P=$(mk_repo noorigin); out "$TEST_TMP/o13" "$SC_PASS"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/o13" supply-chain
  expect_exit 2
  expect_out "no origin remote"

# ---------------------------------------------------------------------------
# A push race: refused once, then fetched and appended on top
# ---------------------------------------------------------------------------

# race_hook -- a pre-push hook in $P that, the first time only, has a second clone of origin
# record its own supply-chain reading (run "other"), so origin moves after this push has read it.
race_hook() {
  local other mark
  other=$(mktemp -d "$TEST_TMP/other.XXXXXX")
  git clone -q "$O" "$other"
  git -C "$other" config user.email "other@example.invalid"; git -C "$other" config user.name "Other"
  out "$TEST_TMP/other.out" "$SC_PASS"
  mark="$TEST_TMP/race-fired.$RANDOM"
  {
    printf '#!/bin/sh\n'
    printf '[ -f "%s" ] && exit 0\n' "$mark"
    printf ': > "%s"\n' "$mark"
    printf 'unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL\n'
    printf 'cd "%s" && bash "%s" --date 2026-11-07 --run other --from "%s" supply-chain < /dev/null > /dev/null 2>&1\n' "$other" "$REC" "$TEST_TMP/other.out"
    printf 'exit 0\n'
  } > "$P/.git/hooks/pre-push"
  chmod +x "$P/.git/hooks/pre-push"
}

t "race: the push is refused once, then the reading is appended on top of the other run's"
  new_proj; out "$TEST_TMP/o14" "$SC_PASS"
  rec --date 2026-11-06 --run first --from "$TEST_TMP/o14" supply-chain
  race_hook
  rec --date 2026-11-07 --run mine --from "$TEST_TMP/o14" supply-chain
  expect_exit 0
  expect_out "push 1 of 5 refused"
  OUTPUT=$(remote_file supply-chain | cut -f2 | tr '\n' ' ')
  expect_out "first other mine "
  [ "$(git -C "$O" rev-list --count sparkle-readings)" = 3 ] && _ok || _no "expected three commits, none lost"

# race_shim -- a `git` first on PATH that, at this run's first `git push`, has a second clone of
# origin record its own reading (run "between") and only then runs the real push. Unlike the
# pre-push hook above, origin has moved before the push starts, so a plain push is refused as not
# a fast-forward, while a forced one would go through and drop the "between" reading.
race_shim() {
  local other real
  real=$(command -v git)
  other=$(mktemp -d "$TEST_TMP/between.XXXXXX")
  git clone -q "$O" "$other"
  git -C "$other" config user.email "between@example.invalid"; git -C "$other" config user.name "Between"
  out "$TEST_TMP/between.out" "$SC_PASS"
  SHIM=$(mktemp -d "$TEST_TMP/shim.XXXXXX")
  {
    printf '#!/bin/sh\n'
    # shellcheck disable=SC2016  # $1 and $@ belong to the shim
    printf 'if [ "$1" = push ] && [ ! -f "%s/fired" ]; then\n' "$SHIM"
    printf '  : > "%s/fired"\n' "$SHIM"
    printf '  (unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL\n'
    printf '   cd "%s" && bash "%s" --date 2026-11-07 --run between --from "%s" supply-chain < /dev/null > /dev/null 2>&1)\n' "$other" "$REC" "$TEST_TMP/between.out"
    printf 'fi\n'
    # shellcheck disable=SC2016  # $@ belongs to the shim
    printf 'exec "%s" "$@"\n' "$real"
  } > "$SHIM/git"
  chmod +x "$SHIM/git"
}

t "race: origin moved before the push started; the push is refused, never forced, and both readings stay"
  new_proj; out "$TEST_TMP/o16" "$SC_PASS"
  rec --date 2026-11-06 --run first --from "$TEST_TMP/o16" supply-chain
  race_shim
  OUTPUT=$(cd "$P" && PATH="$SHIM:$PATH" bash "$REC" --date 2026-11-07 --run mine --from "$TEST_TMP/o16" supply-chain 2>&1); STATUS=$?
  expect_exit 0
  expect_out "push 1 of 5 refused"
  OUTPUT=$(remote_file supply-chain | cut -f2 | tr '\n' ' ')
  expect_out "first between mine "

t "race control: with no other writer the first push goes through"
  new_proj; out "$TEST_TMP/o15" "$SC_PASS"
  rec --date 2026-11-06 --run solo --from "$TEST_TMP/o15" supply-chain
  expect_exit 0
  expect_no_out "refused"
