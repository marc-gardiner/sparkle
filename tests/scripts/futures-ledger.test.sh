#!/usr/bin/env bash
# Tests for scripts/futures-ledger.sh — the append-only structural ledger and its
# leverage thresholds (ROADMAP.md Phase 5).
#
# The thresholds are the reason this exists, and every one of them is a claim about
# something NO per-PR check can see: drift that accumulates across branches. Each is
# pinned here from both sides — it fires when it should, and it stays quiet when it
# should, because a threshold that cries wolf gets ignored and then removed, taking
# the whole ledger with it.
#
# Ledger rows are written directly in most cases rather than produced by a scan: the
# unit under test is the trend arithmetic, and building N real repos at N sizes to
# drive it would test the scanner again instead.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LEDGER_SH="$ROOT/scripts/futures-ledger.sh"
SCAN_SH="$ROOT/scripts/structure-scan.sh"

run_ledger() { run_cmd bash "$LEDGER_SH" "$@"; }

# mk_ledger <path> — a ledger with only its header rows.
mk_ledger() {
  printf '| Date | Task | Large | MaxLines | MaxImports | Test%% | TODOs | Hotspots |\n' > "$1"
  printf '|------|------|------:|---------:|-----------:|------:|------:|----------|\n' >> "$1"
}

# row <path> <large> <maxlines> <imports> [hotspots]
row() {
  printf '| 2026-08-15 | task-x | %s | %s | %s | 80 | 3 | %s |\n' \
    "$2" "$3" "$4" "${5:-}" >> "$1"
}

# mk_scan <path> <large> <maxlines> <imports> [hotspots] — a synthetic scanner output
# file. It has no HEALTH= line: the scanner no longer prints one.
mk_scan() {
  local f="$1"
  cat > "$f" <<EOF
SCAN_DATE=2026-08-15
LARGE_FILES=${2:-0}
HUGE_FILES=0
MAX_LINES=${3:-100}
MAX_IMPORTS=${4:-5}
TEST_RATIO_PCT=80
TODO_MARKERS=3
HOTSPOTS=${5:-}
EOF
}

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: no arguments exits 2"
  run_ledger
  expect_exit 2
  expect_out "usage"

t "usage: an unknown mode exits 2"
  run_ledger "$TEST_TMP/l.md" frobnicate
  expect_exit 2
  expect_out "unknown mode"

t "usage: append without a slug exits 2"
  run_ledger "$TEST_TMP/l.md" append
  expect_exit 2
  expect_out "requires a task slug"

t "usage: append without a scan file exits 2"
  run_ledger "$TEST_TMP/l.md" append my-slug
  expect_exit 2
  expect_out "requires a scan output file"

t "usage: a missing scan file exits 2"
  run_ledger "$TEST_TMP/l.md" append my-slug "$TEST_TMP/no-such-scan"
  expect_exit 2
  expect_out "scan file not found"

# A file that is not scanner output must be rejected rather than producing a row of
# blanks that looks like a real reading forever after.
t "usage: a file that is not scanner output exits 2"
  printf 'hello\n' > "$TEST_TMP/notascan"
  run_ledger "$TEST_TMP/l2.md" append my-slug "$TEST_TMP/notascan"
  expect_exit 2
  expect_out "not a structure-scan output"

# The marker is SCAN_DATE=, the first line of every snapshot the scanner prints. A HEALTH=
# line alone no longer makes a file a reading (the scanner stopped printing one), and a
# --per-file output is not a snapshot: it has SOURCE_LINE_LIMIT= but no SCAN_DATE=.
t "marker: a file with HEALTH= but no SCAN_DATE= is not scanner output"
  printf 'HEALTH=90\nLARGE_FILES=1\n' > "$TEST_TMP/healthonly"
  run_ledger "$TEST_TMP/l3.md" append my-slug "$TEST_TMP/healthonly"
  expect_exit 2
  expect_out "not a structure-scan output (no SCAN_DATE= line)"

t "marker: a --per-file output is not a snapshot and is refused"
  printf 'SOURCE_LINE_LIMIT=500\nIMPORT_LIMIT=15\nFILES_MEASURED=1\nCOUNTED_FILES=0\n' > "$TEST_TMP/perfile"
  run_ledger "$TEST_TMP/l4.md" append my-slug "$TEST_TMP/perfile"
  expect_exit 2
  expect_out "no SCAN_DATE= line"

# ---------------------------------------------------------------------------
# Appending
# ---------------------------------------------------------------------------

t "append: the first append creates the ledger with its header and explanation"
  led="$TEST_TMP/new-ledger.md"
  mk_scan "$TEST_TMP/s1" 1 600 9 ""
  run_ledger "$led" append first-task "$TEST_TMP/s1"
  expect_exit 0
  expect_out "appended reading for first-task"
  run_cmd cat "$led"
  expect_out "# Futures Ledger"
  expect_out "Append-only"
  # The row is stamped with `date -u` by futures-ledger.sh, so the expectation
  # has to be computed too. Hardcoding the authoring date passed on 2026-08-15
  # and failed every day after it — unrelated to this file's subject, fixed here
  # because a red suite makes every other case unprovable.
  expect_out "| $(date -u +%Y-%m-%d) | first-task | 1 | 600 | 9 | 80 | 3 |"

# No composite score anywhere (ROADMAP.md Phase 87): the ledger records the components
# and nothing that sums them.
t "no composite: a new ledger has no Health column and the append reports no health"
  led="$TEST_TMP/nohealth-ledger.md"
  mk_scan "$TEST_TMP/s0" 1 600 9 ""
  run_ledger "$led" append first-task "$TEST_TMP/s0"
  expect_exit 0
  expect_no_out "health"
  run_cmd cat "$led"
  expect_out "| Date | Task | Large | MaxLines | MaxImports | Test% | TODOs | Hotspots |"
  expect_no_out "Health"

t "no composite: a real scan appends and its components land in their columns"
  repo=$(mk_repo)
  mkdir -p "$repo/src"
  printf 'import a from "a";\nimport b from "b";\nconst x = 1;\n' > "$repo/src/a.ts"
  git -C "$repo" add -A; git -C "$repo" commit -qm fixture
  bash "$SCAN_SH" "$repo" > "$TEST_TMP/real-scan-0"
  led="$TEST_TMP/real-ledger-0.md"
  run_ledger "$led" append real-task "$TEST_TMP/real-scan-0"
  expect_exit 0
  run_cmd cat "$led"
  expect_out "| real-task | 0 | 3 | 2 | 0 | 0 |"

t "append: a second append adds a row and keeps the first"
  led="$TEST_TMP/two-ledger.md"
  mk_scan "$TEST_TMP/s2" 1 600 9 ""
  run_ledger "$led" append task-one "$TEST_TMP/s2"
  run_ledger "$led" append task-two "$TEST_TMP/s2"
  run_cmd cat "$led"
  expect_out "task-one"
  expect_out "task-two"

# The count is load-bearing for every window threshold, and the obvious `printf '%s'`
# spelling undercounts by one — a two-row ledger reporting as one silently disables
# the very comparisons the file exists for.
t "append: the reading count is right (a two-row ledger reports two)"
  led="$TEST_TMP/count-ledger.md"
  mk_scan "$TEST_TMP/s3" 1 600 9 ""
  run_ledger "$led" append task-one "$TEST_TMP/s3"
  expect_out "first reading recorded as the baseline"
  run_ledger "$led" append task-two "$TEST_TMP/s3"
  expect_out "2 reading(s)"

t "append: it consumes real scanner output, not just synthetic fixtures"
  repo=$(mk_repo)
  mkdir -p "$repo/src"
  printf 'import a from "a";\nconst x = 1;\n' > "$repo/src/a.ts"
  git -C "$repo" add -A; git -C "$repo" commit -qm fixture
  run_cmd bash "$SCAN_SH" "$repo"
  printf '%s\n' "$OUTPUT" > "$TEST_TMP/real-scan"
  led="$TEST_TMP/real-ledger.md"
  run_ledger "$led" append real-task "$TEST_TMP/real-scan"
  expect_exit 0
  expect_out "appended reading for real-task"

# A project's first reading is its baseline: a file already over a limit before the first
# task closed is not that task's doing (RUN-LOG item 31).
t "baseline: the first reading fires no threshold even over every limit"
  led="$TEST_TMP/base.md"
  mk_scan "$TEST_TMP/base-scan" 9 2000 40 "src/god.ts"
  run_ledger "$led" append first-task "$TEST_TMP/base-scan"
  expect_exit 0
  expect_out "first reading recorded as the baseline"
  expect_no_out "THRESHOLD"

t "baseline: the second reading fires again (twin: the baseline rule is for one row only)"
  mk_scan "$TEST_TMP/base-scan2" 9 2000 40 "src/god.ts"
  run_ledger "$led" append second-task "$TEST_TMP/base-scan2"
  expect_out "THRESHOLD import-count"

t "check: an empty ledger reports no trend rather than erroring"
  run_ledger "$TEST_TMP/never-written.md" check
  expect_exit 0
  expect_out "no readings yet"

# ---------------------------------------------------------------------------
# large-file-count — large-file count rising between consecutive close-outs
# ---------------------------------------------------------------------------

t "large-file-count: fires when the large-file count rose since the previous close-out"
  led="$TEST_TMP/t1.md"; mk_ledger "$led"
  row "$led" 2 600 9
  row "$led" 4 620 9
  run_ledger "$led" check
  expect_exit 0
  expect_out "THRESHOLD large-file-count"
  expect_out "2 → 4"

t "large-file-count: stays quiet when the count is unchanged"
  led="$TEST_TMP/t1b.md"; mk_ledger "$led"
  row "$led" 4 600 9
  row "$led" 4 600 9
  run_ledger "$led" check
  expect_no_out "large-file-count"

t "large-file-count: stays quiet when the count FELL — cleanup is not a finding"
  led="$TEST_TMP/t1c.md"; mk_ledger "$led"
  row "$led" 6 600 9
  row "$led" 3 600 9
  run_ledger "$led" check
  expect_no_out "large-file-count"

t "large-file-count: cannot fire on a single reading (there is nothing to compare against)"
  led="$TEST_TMP/t1d.md"; mk_ledger "$led"
  row "$led" 9 600 9
  run_ledger "$led" check
  expect_no_out "large-file-count"

# ---------------------------------------------------------------------------
# file-at-leverage-size — a file has reached the size where splitting is leverage, not churn
# ---------------------------------------------------------------------------

t "file-at-leverage-size: fires on a file at or past 900 lines"
  led="$TEST_TMP/t2.md"; mk_ledger "$led"
  row "$led" 3 300 9
  row "$led" 3 940 9
  run_ledger "$led" check
  expect_out "THRESHOLD file-at-leverage-size"
  expect_out "940 lines"

# The phase's own argument: splitting a file at 340 lines is churn. A threshold that
# fires early is the failure mode, not a conservative default.
t "file-at-leverage-size: stays quiet at 600 lines — big, but not yet worth the split"
  led="$TEST_TMP/t2b.md"; mk_ledger "$led"
  row "$led" 3 600 9
  run_ledger "$led" check
  expect_no_out "file-at-leverage-size"

# ---------------------------------------------------------------------------
# import-count — import count crossing the God-object line
# ---------------------------------------------------------------------------

t "import-count: fires when one file's imports pass the limit"
  led="$TEST_TMP/t3.md"; mk_ledger "$led"
  row "$led" 1 300 9
  row "$led" 1 300 22
  run_ledger "$led" check
  expect_out "THRESHOLD import-count"
  expect_out "22 modules"
  expect_no_out "now imports"

t "import-count: stays quiet exactly at the limit"
  led="$TEST_TMP/t3b.md"; mk_ledger "$led"
  row "$led" 1 300 15
  run_ledger "$led" check
  expect_no_out "import-count"

# ---------------------------------------------------------------------------
# There is no health threshold. One used to fire when "health fell 10 points across 5 close-outs", and health is gone. A
# ledger whose components all worsen over a window fires nothing named after health.
# ---------------------------------------------------------------------------

t "no health threshold: a sliding ledger fires no health threshold"
  led="$TEST_TMP/health.md"; mk_ledger "$led"
  for l in 1 2 3 4 5; do row "$led" "$l" 300 9; done
  run_ledger "$led" check
  expect_exit 0
  expect_no_out "THRESHOLD health"
  expect_no_out "health"

# ---------------------------------------------------------------------------
# recurring-hotspot — the same file in K consecutive close-outs
#
# Three PRs each adding a near-duplicate helper are three clean diffs and one
# duplication problem. This is the only reading that can notice.
# ---------------------------------------------------------------------------

t "recurring-hotspot: fires when one file appears in three consecutive close-outs"
  led="$TEST_TMP/t5.md"; mk_ledger "$led"
  row "$led" 1 300 9 "src/god.ts src/a.ts"
  row "$led" 1 300 9 "src/god.ts src/b.ts"
  row "$led" 1 300 9 "src/god.ts src/c.ts"
  run_ledger "$led" check
  expect_out "THRESHOLD recurring-hotspot"
  expect_out "src/god.ts"

t "recurring-hotspot: stays quiet at two consecutive appearances"
  led="$TEST_TMP/t5b.md"; mk_ledger "$led"
  row "$led" 1 300 9 "src/a.ts"
  row "$led" 1 300 9 "src/god.ts"
  row "$led" 1 300 9 "src/god.ts"
  run_ledger "$led" check
  expect_no_out "recurring-hotspot"

t "recurring-hotspot: a file touched three times but NOT consecutively does not fire"
  led="$TEST_TMP/t5c.md"; mk_ledger "$led"
  row "$led" 1 300 9 "src/god.ts"
  row "$led" 1 300 9 "src/other.ts"
  row "$led" 1 300 9 "src/other.ts"
  row "$led" 1 300 9 "src/god.ts"
  run_ledger "$led" check
  expect_no_out "recurring-hotspot"

# Matching must be on the whole path. Under substring matching the bare `a.ts` in
# the newest row would match the `src/a.ts` in the two before it, inventing a
# three-close-out streak out of two different files — and a threshold that invents
# findings is the one failure mode that gets the whole ledger switched off.
t "recurring-hotspot: matching is whole-path — a bare filename does not match a path ending in it"
  led="$TEST_TMP/t5d.md"; mk_ledger "$led"
  row "$led" 1 300 9 "src/a.ts"
  row "$led" 1 300 9 "src/a.ts"
  row "$led" 1 300 9 "a.ts"
  run_ledger "$led" check
  expect_no_out "recurring-hotspot"

# The other direction: the same path really repeated must still fire, so the fix for
# the case above cannot be "never match anything".
t "recurring-hotspot: the whole-path rule still fires on a genuine three-close-out streak"
  led="$TEST_TMP/t5e.md"; mk_ledger "$led"
  row "$led" 1 300 9 "src/a.ts other.ts"
  row "$led" 1 300 9 "src/a.ts"
  row "$led" 1 300 9 "src/a.ts"
  run_ledger "$led" check
  expect_out "THRESHOLD recurring-hotspot"

# ---------------------------------------------------------------------------
# check with a pending reading
# ---------------------------------------------------------------------------

# So a caller can see what a close-out WOULD report before committing the row.
t "check: a pending scan is evaluated as if it were the newest row"
  led="$TEST_TMP/pend.md"; mk_ledger "$led"
  row "$led" 2 300 9
  mk_scan "$TEST_TMP/pending-scan" 5 300 9 ""
  run_ledger "$led" check "$TEST_TMP/pending-scan"
  expect_out "THRESHOLD large-file-count"
  expect_out "2 → 5"

t "check: a pending scan is NOT written to the ledger"
  led="$TEST_TMP/pend2.md"; mk_ledger "$led"
  row "$led" 2 300 9
  mk_scan "$TEST_TMP/pending-scan2" 5 300 9 ""
  run_ledger "$led" check "$TEST_TMP/pending-scan2"
  run_cmd cat "$led"
  expect_no_out "(pending)"
  expect_no_out "| 5 | 300 |"

# ---------------------------------------------------------------------------
# The ledger is not a gate
# ---------------------------------------------------------------------------

# A crossing is a finding, not a failure. If a threshold could fail a close-out, the
# first false positive would get the whole mechanism switched off — and the ledger's
# value is entirely in being uninterrupted across months.
t "not-a-gate: every threshold crossing still exits 0"
  led="$TEST_TMP/nogate.md"; mk_ledger "$led"
  for _ in 1 2 3 4 5; do row "$led" 9 2000 40 "src/god.ts"; done
  run_ledger "$led" check
  expect_exit 0
  expect_out "threshold(s) crossed"

t "not-a-gate: a crossing routes to a roadmap item, not a task"
  led="$TEST_TMP/route.md"; mk_ledger "$led"
  row "$led" 1 300 9
  row "$led" 1 940 9
  run_ledger "$led" check
  expect_out "open a roadmap item per crossing"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-30  scripts/futures-ledger.sh:163 vs scripts/structure-scan.sh:122
#
# structure-scan already answers "is a file at roughly twice the limit?" and
# publishes it as HUGE_FILES=, derived from the run's own --source-line-limit.
# futures-ledger parses that key into SCAN_HUGE_FILES (line 62) and then never
# reads it: file-at-leverage-size is re-derived from MAX_LINES against a hardcoded 900.
#
# So for any project whose line limit is not the default 500, file-at-leverage-size — described in
# its own comment as "the leverage point the phase is built around" — cannot
# fire. Verified: a 400-line file under a 200-line limit gives HUGE_FILES=1 and
# no threshold at all.
# ---------------------------------------------------------------------------

t "BUG-30: file-at-leverage-size fires when the scanner itself reports a file at twice the limit"
  repo=$(mktemp -d "$TEST_TMP/scan3.XXXXXX")
  mkdir -p "$repo/src"
  for n in $(seq 400); do echo "x = $n"; done > "$repo/src/big.py"
  {
    git -C "$repo" init -q -b main
    git -C "$repo" config user.email "test@example.invalid"
    git -C "$repo" config user.name "Sparkle Test"
    git -C "$repo" add -A
    git -C "$repo" commit -qm baseline
  } >/dev/null 2>&1

  scan="$TEST_TMP/scan-out.txt"
  bash "$SCAN_SH" "$repo" --source-line-limit 200 > "$scan" 2>&1
  # Precondition: the scanner agrees the file is huge for THIS project's limit.
  huge=$(sed -n 's/^HUGE_FILES=//p' "$scan")
  if [ "${huge:-0}" -lt 1 ]; then
    STATUS=1; OUTPUT="fixture no longer reproduces: HUGE_FILES=$huge"
    expect_exit 0
  else
    mk_ledger "$TEST_TMP/ledger.md"; row "$TEST_TMP/ledger.md" 0 100 5
    OUTPUT=$(bash "$LEDGER_SH" "$TEST_TMP/ledger.md" check "$scan" 2>&1)
    STATUS=$?
    expect_out "file-at-leverage-size"
  fi

t "BUG-30 control: at the default limit a 1000-line file does fire file-at-leverage-size"
  repo=$(mktemp -d "$TEST_TMP/scan4.XXXXXX")
  mkdir -p "$repo/src"
  for n in $(seq 1000); do echo "x = $n"; done > "$repo/src/big.py"
  {
    git -C "$repo" init -q -b main
    git -C "$repo" config user.email "test@example.invalid"
    git -C "$repo" config user.name "Sparkle Test"
    git -C "$repo" add -A
    git -C "$repo" commit -qm baseline
  } >/dev/null 2>&1
  scan="$TEST_TMP/scan-out2.txt"
  bash "$SCAN_SH" "$repo" > "$scan" 2>&1
  mk_ledger "$TEST_TMP/ledger2.md"; row "$TEST_TMP/ledger2.md" 0 100 5
  run_cmd bash "$LEDGER_SH" "$TEST_TMP/ledger2.md" check "$scan"
  expect_out "file-at-leverage-size"

# --- bug hunt 2026-11-06 (area C) ---------------------------------------------------------
# BUG-209: structure-scan.sh joined HOTSPOTS with spaces and recurring-hotspot split the cell on spaces
# (`for f in $l_hotspots`), so `src/my file.py` became two "files": recurring-hotspot reported `src/my was
# touched` with the slug refactor-src-my. structure-scan now percent-encodes a path in the
# list (`src/my%20file.py`) and recurring-hotspot reads the cell with read -a and prints the decoded name.

# streak <infix> <path> -- three commits each touching <path>, each scanned and appended;
# prints the third append's output.
streak() {
  local r i
  r=$(mk_repo "$1")
  mkdir -p "$r/$(dirname "$2")"
  for i in 1 2 3; do
    printf 'x = %s\n' "$i" > "$r/$2"
    git -C "$r" add -A && git -C "$r" commit -qm "touch $i"
    bash "$SCAN_SH" "$r" --touched HEAD~1..HEAD > "$TEST_TMP/$1-scan-$i.txt"
    bash "$LEDGER_SH" "$TEST_TMP/$1-ledger.md" append "task-$i" "$TEST_TMP/$1-scan-$i.txt" > "$TEST_TMP/$1-out-$i.txt"
  done
  cat "$TEST_TMP/$1-out-3.txt"
}

t "BUG-209: a recurring hotspot whose path has a space is named whole"
  OUTPUT=$(streak b209 "src/my file.py"); STATUS=0
  expect_out "recurring-hotspot"
  expect_out "src/my file.py was touched in 3 consecutive close-outs"
  expect_out "refactor-src-myfile-py"
  expect_no_out "src/my was touched"

t "BUG-209 control: a recurring hotspot with a plain path fires recurring-hotspot with its name"
  OUTPUT=$(streak b209c src/core.py); STATUS=0
  expect_out "src/core.py was touched in 3 consecutive close-outs"
