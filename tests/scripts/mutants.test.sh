#!/usr/bin/env bash
# Tests for tests/mutants.sh — the tool that breaks each check and requires its
# test to go red.
#
# The failure that matters most is a false "killed": a run that died for some
# other reason (memory, a missing tool, a filter that matched nothing) reported
# as proof. Every verdict other than killed is pinned here for that reason.
#
# Each case builds a tiny git repo holding a copy of the real tests/run.sh and
# tests/lib/assert.sh, one script under test (lib/add.sh) and its test file,
# so the tool parses the real runner's summary, not an imitation of it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
TOOL="$REPO_ROOT/tests/mutants.sh"

# The add.sh every fixture starts from. FX_FFLOG, when set, records whether
# fail-fast was on for each call.
ADD_FIXED='#!/usr/bin/env bash
[ -n "${FX_FFLOG:-}" ] && echo "ff=${SPARKLE_FAIL_FAST:-unset}" >> "$FX_FFLOG"
K=0
echo $(( $1 + $2 ))'

# mk_fixture — a repo whose first commit has a buggy add.sh (for <REVERT>) and
# whose second has the fixed one. Prints the repo path.
mk_fixture() {
  local r
  r=$(mk_repo)
  mkdir -p "$r/lib" "$r/tests/lib" "$r/tests/fx" "$r/tests/mutants"
  cp "$REPO_ROOT/tests/run.sh" "$r/tests/run.sh"
  cp "$REPO_ROOT/tests/lib/assert.sh" "$r/tests/lib/assert.sh"
  printf '%s\n' '#!/usr/bin/env bash' 'echo $(( $1 * $2 ))' > "$r/lib/add.sh"
  cat > "$r/tests/fx/add.test.sh" <<'EOF'
. "$ASSERT"
ADD="$(cd "$(dirname "$0")/../.." && pwd)/lib/add.sh"
t "adds two numbers"
  run_cmd bash "$ADD" 2 3
  expect_out 5
t "adds zero"
  run_cmd bash "$ADD" 4 0
  expect_out 4
EOF
  cat > "$r/tests/fx/red.test.sh" <<'EOF'
. "$ASSERT"
t "always red"
  STATUS=1; expect_exit 0
EOF
  git -C "$r" add -A && git -C "$r" commit -qm "buggy add"
  printf '%s\n' "$ADD_FIXED" > "$r/lib/add.sh"
  git -C "$r" add -A && git -C "$r" commit -qm "fix add"
  printf '%s' "$r"
}

# row <id> <file> <old> <new> <filter> [only] — one table row.
row() {
  printf '%s\t%s\t%s\t%s\t%s' "$1" "$2" "$3" "$4" "$5"
  [ -n "${6:-}" ] && printf '\t%s' "$6"
  printf '\n'
}

# commit_table <repo> <name> — commits tests/mutants/<name> (written by the
# caller), so the tool's dirty-tree warning stays out of the way.
commit_table() {
  git -C "$1" add -A && git -C "$1" commit -qm "table $2"
}

line_of() {  # line_of <id> — the tool's output line for one break
  printf '%s\n' "$OUTPUT" | grep -E "^  [A-Za-z ]+ +$1( |$)" | head -1
}

expect_line() {  # expect_line <id> <verdict word> [evidence substring]
  local l; l=$(line_of "$1")
  case "$l" in
    "  $2 "*"${3:-}"*) _ok ;;
    *) _no "expected '$1' to be $2${3:+ with '$3'}, got: ${l:-<no line>}" "$OUTPUT" ;;
  esac
}

# --- one run, many verdicts --------------------------------------------------

repo=$(mk_fixture)
base=$(git -C "$repo" rev-parse HEAD~1)
{
  row kill     lib/add.sh   '$1 + $2'            '$1 - $2'                     fx/add
  row survive  lib/add.sh   'echo $(( $1 + $2 ))' "printf '%s\\n' \$(( \$1 + \$2 ))" fx/add
  row missing  lib/add.sh   'no such text'       'x'                           fx/add
  row die      tests/run.sh 'total_pass=0'       'exit 3'                      fx/add
  row crash    tests/fx/add.test.sh 't "adds two numbers"' 'kill -9 $$'      fx/add
  row revert   lib/add.sh   '-'                  '<REVERT>'                    fx/add
  row pair     lib/add.sh   '$1 + $2'            '$1 + $2 + K'                 fx/add
  row pair     lib/add.sh   'K=0'                'K=1'                         fx/add
  row half     lib/add.sh   'K=0'                'K=1'                         fx/add
  row elsewhere lib/add.sh  '$1 + $2'            '$1 - $2'                     fx/add  only:nosuchos
  row empty    lib/add.sh   ' + $2'              '<EMPTY>'                     fx/add
} > "$repo/tests/mutants/many.tsv"
commit_table "$repo" many
run_cmd bash "$TOOL" "$repo/tests/mutants/many.tsv" --jobs 2 --base "$base"

t "a break the test catches is killed, with the first FAIL line as evidence"
  expect_line kill killed "FAIL  adds two numbers"

t "a break the test misses is SURVIVED"
  expect_line survive SURVIVED

t "an <old> text that is not in the file is INVALID, never killed"
  expect_line missing INVALID "not found in lib/add.sh"

t "a run that dies without its summary line is NO VERDICT, not killed"
  expect_line die "NO VERDICT" "no summary line"

t "a test file killed from outside is NO VERDICT: a runner-reported crash is not proof"
  expect_line crash "NO VERDICT" "failed only through a crash"

t "<REVERT> restores the file from --base"
  expect_line revert killed "FAIL  adds two numbers"

t "rows sharing an id are applied together"
  expect_line pair killed

t "one row of that pair alone survives — so the pair's kill needed both"
  expect_line half SURVIVED

t "<EMPTY> deletes the old text"
  expect_line empty killed

t "a break marked for another OS is skipped and named, not run"
  expect_line elsewhere skipped "only provable on nosuchos"

t "any survivor, invalid or no verdict fails the run"
  expect_exit 1
  expect_out "mutants: 4 killed, 2 survived, 2 no verdict, 0 timeout, 1 invalid, 1 skipped"

t "results print in table order"
  order=$(printf '%s\n' "$OUTPUT" | grep -oE '^  [A-Za-z ]+ +(kill|survive|missing|die|crash|revert|pair|half|elsewhere|empty)( |$)' | awk '{print $NF}' | tr '\n' ' ')
  run_cmd test "$order" = "kill survive missing die crash revert pair half elsewhere empty "
  expect_exit 0

# --- fail-fast is for breaks only -------------------------------------------

repo=$(mk_fixture)
row ff lib/add.sh '$1 + $2' '$1 - $2' fx/add > "$repo/tests/mutants/ff.tsv"
commit_table "$repo" ff
fflog="$TEST_TMP/ff.log"
OUTPUT=$(SPARKLE_FAIL_FAST=1 FX_FFLOG="$fflog" bash "$TOOL" "$repo/tests/mutants/ff.tsv" --jobs 1 2>&1)
STATUS=$?

t "every break killed and a green baseline exits 0"
  expect_exit 0

t "the baseline runs without fail-fast (even when the caller's shell has it set), every case"
  run_cmd test "$(grep -c '^ff=unset$' "$fflog")" = 2
  expect_exit 0

t "a break runs with fail-fast and stops at its first failing case"
  run_cmd test "$(grep -c '^ff=1$' "$fflog")" = 1
  expect_exit 0

# --- order, sharing, timeout -------------------------------------------------

repo=$(mk_fixture)
{
  row slow  lib/add.sh 'echo $(( $1 + $2 ))' 'sleep 4; echo slow >> "$FX_LOG"; echo 0' fx/add
  row quick lib/add.sh 'echo $(( $1 + $2 ))' 'echo quick >> "$FX_LOG"; echo 0'        fx/add
} > "$repo/tests/mutants/order.tsv"
commit_table "$repo" order
log="$TEST_TMP/order.log"
ORDER_OUT=$(FX_LOG="$log" bash "$TOOL" "$repo/tests/mutants/order.tsv" --jobs 2 2>&1)

t "the later row finished first..."
  run_cmd test "$(tr '\n' ' ' < "$log")" = "quick slow "
  expect_exit 0

t "...and the results still print in table order"
  order=$(printf '%s\n' "$ORDER_OUT" | grep -oE '^  killed +(slow|quick)' | awk '{print $2}' | tr '\n' ' ')
  run_cmd test "$order" = "slow quick "
  expect_exit 0

repo=$(mk_fixture)
SHARE='d=$(cd "$(dirname "$0")/.." && pwd); [ -e "$d/inuse" ] && echo SHARED >> "$FX_LOG"; : > "$d/inuse"; echo "$d" >> "$FX_LOG"; sleep 2; rm -f "$d/inuse"; echo 0'
for i in 1 2 3 4; do
  row "s$i" lib/add.sh 'echo $(( $1 + $2 ))' "$SHARE" fx/add
done > "$repo/tests/mutants/share.tsv"
commit_table "$repo" share
log="$TEST_TMP/share.log"
SHARE_OUT=$(FX_LOG="$log" bash "$TOOL" "$repo/tests/mutants/share.tsv" --jobs 2 2>&1)

t "two workers each keep their own copy: never two breaks in one copy at once"
  run_cmd test "$(grep -c SHARED "$log")" = 0
  expect_exit 0

t "two workers used two copies, each reused for its later breaks"
  run_cmd test "$(grep -v SHARED "$log" | sort -u | wc -l | tr -d ' ')" = 2
  expect_exit 0
  run_cmd test "$(grep -vc SHARED "$log")" = 4
  expect_exit 0

t "the reused copies were restored between breaks: all four killed, none invalid"
  OUTPUT="$SHARE_OUT"
  expect_out "mutants: 4 killed, 0 survived, 0 no verdict, 0 timeout, 0 invalid, 0 skipped"

repo=$(mk_fixture)
row loop lib/add.sh 'echo $(( $1 + $2 ))' 'sleep 60; echo 0' fx/add > "$repo/tests/mutants/loop.tsv"
commit_table "$repo" loop
start=$SECONDS
run_cmd bash "$TOOL" "$repo/tests/mutants/loop.tsv" --jobs 1 --timeout 3
took=$((SECONDS - start))

t "a break that runs past --timeout is TIMEOUT, and fails the run"
  expect_exit 1
  expect_line loop TIMEOUT "over 3s"

t "the timed-out run is stopped rather than waited out"
  run_cmd test "$took" -lt 45
  expect_exit 0

# --- runs that must not pass -------------------------------------------------

repo=$(mk_fixture)
{
  row a lib/add.sh '$1 + $2' '$1 - $2' fx/add
  row b lib/add.sh '$1 + $2' '$1 - $2' fx/red
} > "$repo/tests/mutants/red.tsv"
commit_table "$repo" red
run_cmd bash "$TOOL" "$repo/tests/mutants/red.tsv" --jobs 2

t "a red baseline stops everything before any break runs"
  expect_exit 1
  expect_out "RED         fx/red"
  expect_out "no break was run"
  expect_no_out "breaks (SPARKLE_FAIL_FAST=1)"

repo=$(mk_fixture)
row a lib/add.sh '$1 + $2' '$1 - $2' fx/no-such-test > "$repo/tests/mutants/none.tsv"
commit_table "$repo" none
run_cmd bash "$TOOL" "$repo/tests/mutants/none.tsv" --jobs 1

t "a filter that matches no test file is no verdict, never a pass"
  expect_exit 1
  expect_out "RED         fx/no-such-test  (noverdict"
  expect_out "no break was run"

t "an id filter that matches no break refuses to run nothing"
  run_cmd bash "$TOOL" "$repo/tests/mutants/none.tsv" zzz
  expect_exit 2
  expect_out "nothing run proves nothing"

t "a malformed row is refused"
  printf 'only-an-id\tlib/add.sh\n' > "$repo/tests/mutants/bad.tsv"
  run_cmd bash "$TOOL" "$repo/tests/mutants/bad.tsv"
  expect_exit 2
  expect_out "bad.tsv line 1"

t "uncommitted changes are warned about: the copies are of HEAD"
  row a lib/add.sh '$1 + $2' '$1 - $2' fx/add > "$repo/tests/mutants/none.tsv"
  run_cmd bash "$TOOL" "$repo/tests/mutants/none.tsv" --jobs 1
  expect_out "uncommitted changes. The copies are of HEAD, so those changes are NOT tested"

# --- memory ------------------------------------------------------------------

repo=$(mk_fixture)
row m lib/add.sh '$1 + $2' '$1 - $2' fx/add > "$repo/tests/mutants/mem.tsv"
commit_table "$repo" mem
meminfo="$TEST_TMP/meminfo"
printf 'MemTotal: 99999999 kB\nMemFree: 10240 kB\n' > "$meminfo"
( sleep 4; printf 'MemTotal: 99999999 kB\nMemFree: 9999999 kB\n' > "$meminfo" ) &
OUTPUT=$(MUTANTS_MEMINFO="$meminfo" MUTANTS_MIN_FREE_MB=1024 bash "$TOOL" "$repo/tests/mutants/mem.tsv" --jobs 1 2>&1)
STATUS=$?
wait

t "no new break starts while free memory is under the floor; it waits and says so"
  expect_out "free memory 10 MB is under 1024 MB; waiting"
  expect_exit 0

t "the lowest free memory seen is reported"
  expect_out "lowest free memory 10 MB"

# --- bug hunt 2026-11-06 (area C) ---------------------------------------------------------
# BUG-210: --jobs, --base and --timeout were read with `VAR="${2:-}"; shift 2`. With the flag
# last, `shift 2` shifts nothing (bash leaves the parameters alone when n > $#), so the loop saw
# the same flag forever. The table here does not exist, so the fixed tool stops with exit 2
# before it copies anything.
for flag in --jobs --base --timeout; do
  t "BUG-210: 'mutants.sh <table> $flag' with no value is a usage error, not a hang"
    run_cmd timeout 20 bash "$TOOL" "$TEST_TMP/no-such-table.tsv" "$flag"
    expect_exit 2
    expect_out "$flag needs a value"
done

t "BUG-210 control: a missing table with no trailing flag is a usage error"
  run_cmd timeout 20 bash "$TOOL" "$TEST_TMP/no-such-table.tsv"
  expect_exit 2
  expect_out "no table at"
