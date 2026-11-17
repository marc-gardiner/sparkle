#!/usr/bin/env bash
# Tests for scripts/scheduled-issues.sh, the issue step of a scheduled run (ROADMAP.md Phase 87
# Wave 3b item 1d; docs/quality-programme-design.md § A failed scheduled run opens an issue).
#
# Nothing here reaches GitHub. `gh` is a stub first on PATH. It logs each call to GH_LOG, one
# line per call, newlines in an argument written as \n. Asked `issue list`, it prints GH_LIST
# (what the real call's --jq gives: "<number><tab><title>" per open issue), GH_LIST_ERR on
# stderr, and exits GH_LIST_RC. Asked `issue create`, it prints a new issue's URL, number
# GH_NEW (default 7), unless an argument holds GH_CREATE_FAIL, when it prints a 403 and exits 1.
# Asked `issue comment` or `issue close`, it prints GH_EDIT_ERR and exits GH_EDIT_RC.
# Each case has a control beside it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SI="$REPO_ROOT/scripts/scheduled-issues.sh"
TAB=$'\t'

GH_STUB=$(mktemp -d "$TEST_TMP/ghstub.XXXXXX")
GH_LOG="$TEST_TMP/gh.log"
cat > "$GH_STUB/gh" <<'STUB'
#!/usr/bin/env bash
line="$*"
printf '%s\n' "${line//$'\n'/\\n}" >> "$GH_LOG"
case "$1 $2" in
  "issue list")
    [ -z "${GH_LIST:-}" ] || printf '%s\n' "$GH_LIST"
    [ -z "${GH_LIST_ERR:-}" ] || printf '%s\n' "$GH_LIST_ERR" >&2
    exit "${GH_LIST_RC:-0}" ;;
  "issue create")
    if [ -n "${GH_CREATE_FAIL:-}" ]; then
      for a in "$@"; do
        case "$a" in *"$GH_CREATE_FAIL"*) printf 'HTTP 403: Resource not accessible by integration\n' >&2; exit 1 ;; esac
      done
    fi
    printf '\nCreating issue in o/r\n\nhttps://github.com/o/r/issues/%s\n' "${GH_NEW:-7}" ;;
  *)
    [ -z "${GH_EDIT_ERR:-}" ] || printf '%s\n' "$GH_EDIT_ERR" >&2
    exit "${GH_EDIT_RC:-0}" ;;
esac
STUB
chmod +x "$GH_STUB/gh"

# The stub must be the gh the script finds, or a case would act on a real repository. A PATH
# entry written C:/... splits at its colon and is never searched, so check, and stop the file
# before any case runs. GH_TOKEN and GH_REPO below are fake either way.
if [ "$(PATH="$GH_STUB:$PATH" command -v gh)" != "$GH_STUB/gh" ]; then
  t "setup: the stub gh is first on PATH"
  _no "PATH=\"$GH_STUB:\$PATH\" finds $(PATH="$GH_STUB:$PATH" command -v gh), not the stub — stopping before anything calls gh"
  exit 1
fi

P=$(mk_repo proj)
HEAD_ID=$(git -C "$P" rev-parse HEAD)
URL="https://github.com/o/r/actions/runs/4242"
TITLE_SC="sparkle quality: supply-chain failing on its scheduled run"
TITLE_FD="sparkle quality: flake-detection failing on its scheduled run"

SC_PASS='supply-chain | enforce | scripts/dependency-audit.sh | 0 | 0 | pass'
SC_FAIL='supply-chain | enforce | scripts/dependency-audit.sh | 2 | 0 | fail'
SC_NC='supply-chain | enforce | scripts/dependency-audit.sh | - | 0 | not covered — osv-scanner not found'
SC_ADV_FAIL='supply-chain | advise | scripts/dependency-audit.sh | 2 | 0 | fail'
SC_SKIP='supply-chain | n/a | scripts/dependency-audit.sh | - | 0 | skipped — no dependencies'
FD_FAIL='flake-detection | enforce | scripts/flake-scan.sh | 1 | 0 | fail'
FD_PASS='flake-detection | enforce | scripts/flake-scan.sh | 0 | 0 | pass'

# out <file> <line>... -- a checker's output: some prose, then the evidence lines given.
out() {
  local f="$1"; shift
  { printf 'checker: some prose the checker printed first\n'
    printf '%s\n' "$@"; } > "$f"
}

# si <args>... -- run the issue step from the project root, with the stub gh first on PATH.
si() {
  : > "$GH_LOG"
  OUTPUT=$(cd "$P" && GH_LOG="$GH_LOG" GH_TOKEN=sparkle-test-not-a-token GH_REPO=sparkle-test.invalid/none \
    PATH="$GH_STUB:$PATH" bash "$SI" "$@" 2>&1)
  STATUS=$?
}

# std <from file> <id>... -- the arguments the generated step passes, for a nightly run.
std() {
  local f="$1"; shift
  si --cadence nightly --date 2026-11-08 --run 4242 --url "$URL" --from "$f" "$@"
}

# expect_calls <n> -- how many times the stub ran.
expect_calls() {
  local got
  got=$(grep -c . "$GH_LOG" 2>/dev/null)
  if [ "${got:-0}" = "$1" ]; then _ok; else _no "expected $1 gh call(s), got ${got:-0}"; sed 's/^/        /' "$GH_LOG"; fi
}

# expect_call <pattern> -- some logged call matches the grep pattern (fixed string).
expect_call() {
  if grep -qF -- "$1" "$GH_LOG"; then _ok; else _no "no gh call holding: $1"; sed 's/^/        /' "$GH_LOG"; fi
}
expect_no_call() {
  if grep -qF -- "$1" "$GH_LOG"; then _no "a gh call holds: $1"; sed 's/^/        /' "$GH_LOG"; else _ok; fi
}

# ---------------------------------------------------------------------------
# Usage: gh is never called
# ---------------------------------------------------------------------------

t "usage: every flag and an id are needed; an override flag is refused; gh is not called"
  out "$TEST_TMP/o1" "$SC_FAIL"
  si --date 2026-11-08 --run 4242 --url "$URL" --from "$TEST_TMP/o1" supply-chain
  expect_exit 2
  expect_out "usage:"
  expect_calls 0
  std "$TEST_TMP/o1" --force supply-chain
  expect_exit 2
  expect_out "there is no override"
  expect_calls 0

t "usage: a bad cadence, date, run id, url or dimension is refused before gh is called"
  si --cadence hourly --date 2026-11-08 --run 4242 --url "$URL" --from "$TEST_TMP/o1" supply-chain
  expect_exit 2; expect_out "--cadence 'hourly'"
  si --cadence nightly --date 2026-02-30 --run 4242 --url "$URL" --from "$TEST_TMP/o1" supply-chain
  expect_exit 2; expect_out "not a real date"
  si --cadence nightly --date 2026-11-08 --run 'a b' --url "$URL" --from "$TEST_TMP/o1" supply-chain
  expect_exit 2; expect_out "not a run id"
  si --cadence nightly --date 2026-11-08 --run 4242 --url "http://x.example/run" --from "$TEST_TMP/o1" supply-chain
  expect_exit 2; expect_out "not an https:// address"
  std "$TEST_TMP/o1" no-such-dimension
  expect_exit 2; expect_out "unknown dimension"
  std "$TEST_TMP/o1" supply-chain supply-chain
  expect_exit 2; expect_out "named twice"
  expect_calls 0

t "usage control: the same arguments, well formed, run"
  GH_LIST="" std "$TEST_TMP/o1" supply-chain
  expect_exit 0

# ---------------------------------------------------------------------------
# Open, comment, close
# ---------------------------------------------------------------------------

t "first failure: one issue opened, titled for the dimension, after one list of the open issues"
  out "$TEST_TMP/o2" "$SC_FAIL"
  GH_LIST="" std "$TEST_TMP/o2" supply-chain
  expect_exit 0
  expect_out "opened    supply-chain: https://github.com/o/r/issues/7"
  expect_calls 2
  expect_call "issue list --state open --limit 1000 --json number,title --jq"
  expect_call "issue create --title $TITLE_SC --body "

t "first failure: the body names the reading, the run's link, its date, its cadence and the commit"
  expect_call "- reading: \`$SC_FAIL\`"
  expect_call "- run: $URL (nightly, run 4242)"
  expect_call "- date: 2026-11-08"
  expect_call "- commit: \`$HEAD_ID\`"

t "control: a passing dimension never opens an issue"
  out "$TEST_TMP/o3" "$SC_PASS"
  GH_LIST="" std "$TEST_TMP/o3" supply-chain
  expect_exit 0
  expect_out "no issue  supply-chain: pass (none open)"
  expect_calls 1
  expect_no_call "issue create"

t "repeat failure: a comment on the open issue, and no new issue"
  GH_LIST="12${TAB}$TITLE_SC" std "$TEST_TMP/o2" supply-chain
  expect_exit 0
  expect_out "commented supply-chain: #12 (still failing)"
  expect_calls 2
  expect_call "issue comment 12 --body Still failing: the nightly run on 2026-11-08."
  expect_call "$URL"
  expect_no_call "issue create"

t "repeat control: an open issue whose title only resembles this dimension's is not this one"
  GH_LIST="12${TAB}$TITLE_SC (old)
13${TAB}sparkle quality: supply-chain-x failing on its scheduled run
14${TAB}$TITLE_FD" std "$TEST_TMP/o2" supply-chain
  expect_exit 0
  expect_out "opened    supply-chain:"
  expect_no_call "issue comment"

t "repeat failure with two open issues of that title: the oldest is commented on"
  GH_LIST="31${TAB}$TITLE_SC
9${TAB}$TITLE_SC" std "$TEST_TMP/o2" supply-chain
  expect_out "commented supply-chain: #9"
  expect_calls 2

t "pass: the open issue is closed with a comment naming the run"
  GH_LIST="12${TAB}$TITLE_SC" std "$TEST_TMP/o3" supply-chain
  expect_exit 0
  expect_out "closed    supply-chain: #12 (passing again)"
  expect_calls 2
  expect_call "issue close 12 --comment Passing again: the nightly run on 2026-11-08."
  expect_call "- run: $URL (nightly, run 4242)"

t "pass: every open issue of that title is closed"
  GH_LIST="31${TAB}$TITLE_SC
9${TAB}$TITLE_SC" std "$TEST_TMP/o3" supply-chain
  expect_out "closed    supply-chain: #9"
  expect_out "closed    supply-chain: #31"
  expect_calls 3

t "pass control: a pass leaves another dimension's open issue alone"
  GH_LIST="14${TAB}$TITLE_FD" std "$TEST_TMP/o3" supply-chain
  expect_out "no issue  supply-chain: pass (none open)"
  expect_calls 1

t "two dimensions failing: two issues, one per dimension"
  out "$TEST_TMP/o4" "$SC_FAIL" "$FD_FAIL"
  GH_LIST="" std "$TEST_TMP/o4" supply-chain flake-detection
  expect_exit 0
  expect_calls 3
  expect_call "issue create --title $TITLE_SC "
  expect_call "issue create --title $TITLE_FD "

t "one failing, one passing, each with an open issue: one comment, one close"
  out "$TEST_TMP/o5" "$SC_FAIL" "$FD_PASS"
  GH_LIST="12${TAB}$TITLE_SC
14${TAB}$TITLE_FD" std "$TEST_TMP/o5" supply-chain flake-detection
  expect_exit 0
  expect_out "commented supply-chain: #12"
  expect_out "closed    flake-detection: #14"
  expect_calls 3

# ---------------------------------------------------------------------------
# Which readings count
# ---------------------------------------------------------------------------

t "an enforced reading that is not covered opens an issue"
  out "$TEST_TMP/o6" "$SC_NC"
  GH_LIST="" std "$TEST_TMP/o6" supply-chain
  expect_exit 0
  expect_out "opened    supply-chain:"
  expect_call "not covered — osv-scanner not found"

t "an advise failure opens no issue, and leaves an open one as it is"
  out "$TEST_TMP/o7" "$SC_ADV_FAIL"
  GH_LIST="" std "$TEST_TMP/o7" supply-chain
  expect_exit 0
  expect_out "no issue  supply-chain: fail (advise reading"
  expect_calls 1
  GH_LIST="12${TAB}$TITLE_SC" std "$TEST_TMP/o7" supply-chain
  expect_calls 1
  expect_no_call "issue close"

t "a skipped reading opens nothing and closes nothing"
  out "$TEST_TMP/o8" "$SC_SKIP"
  GH_LIST="12${TAB}$TITLE_SC" std "$TEST_TMP/o8" supply-chain
  expect_exit 0
  expect_calls 1

t "an advise pass still closes the open issue (the dimension was moved to advise)"
  out "$TEST_TMP/o9" 'supply-chain | advise | scripts/dependency-audit.sh | 0 | 0 | pass'
  GH_LIST="12${TAB}$TITLE_SC" std "$TEST_TMP/o9" supply-chain
  expect_out "closed    supply-chain: #12"

t "no evidence line for a dimension is a failure: the checker died, and nothing was recorded"
  out "$TEST_TMP/o10" "$FD_PASS"
  GH_LIST="" std "$TEST_TMP/o10" supply-chain flake-detection
  expect_exit 0
  expect_out "opened    supply-chain:"
  expect_call "- reading: none — no evidence line for supply-chain"
  expect_out "no issue  flake-detection: pass (none open)"

t "a --from file that was never written is read as empty, and named"
  GH_LIST="" std "$TEST_TMP/never-written.out" supply-chain
  expect_exit 0
  expect_out "opened    supply-chain:"
  expect_call "(not written: $TEST_TMP/never-written.out)"

t "two evidence lines, or one not in the evidence-line shape, are failures too"
  out "$TEST_TMP/o11" "$SC_PASS" "$SC_PASS"
  GH_LIST="" std "$TEST_TMP/o11" supply-chain
  expect_out "opened    supply-chain:"
  expect_call "two evidence lines for supply-chain"
  out "$TEST_TMP/o12" 'supply-chain | enforce | scripts/dependency-audit.sh | 0 | 0 | green'
  GH_LIST="" std "$TEST_TMP/o12" supply-chain
  expect_out "opened    supply-chain:"
  expect_call "cannot be read"

# ---------------------------------------------------------------------------
# gh failures: reported, the step fails, nothing opened blind
# ---------------------------------------------------------------------------

t "gh cannot list the open issues: exit 1, named, and nothing opened (no duplicate made blind)"
  GH_LIST_RC=1 GH_LIST_ERR="HTTP 401: Bad credentials" std "$TEST_TMP/o2" supply-chain
  expect_exit 1
  expect_out "gh failed: cannot list the open issues (HTTP 401: Bad credentials)"
  expect_calls 1

t "gh cannot open one issue: the other dimension is still handled, and the step exits 1"
  GH_LIST="" GH_CREATE_FAIL="$TITLE_SC" std "$TEST_TMP/o4" supply-chain flake-detection
  expect_exit 1
  expect_out "gh failed supply-chain: cannot open an issue (HTTP 403: Resource not accessible by integration)"
  expect_out "opened    flake-detection:"
  expect_calls 3

t "gh cannot comment or close: named, exit 1"
  GH_LIST="12${TAB}$TITLE_SC" GH_EDIT_RC=1 GH_EDIT_ERR="HTTP 403: nope" std "$TEST_TMP/o2" supply-chain
  expect_exit 1
  expect_out "gh failed supply-chain: cannot comment on #12 (HTTP 403: nope)"
  GH_LIST="12${TAB}$TITLE_SC" GH_EDIT_RC=1 GH_EDIT_ERR="HTTP 403: nope" std "$TEST_TMP/o3" supply-chain
  expect_exit 1
  expect_out "gh failed supply-chain: cannot close #12 (HTTP 403: nope)"

t "gh control: the same calls succeeding exit 0, whatever the readings say"
  GH_LIST="12${TAB}$TITLE_SC" std "$TEST_TMP/o2" supply-chain
  expect_exit 0

t "the generated step's output files: the same --from list readings-record.sh reads"
  out "$TEST_TMP/dependency-audit.out" "$SC_FAIL"
  out "$TEST_TMP/flake-scan.out" "$FD_PASS"
  GH_LIST="" si --cadence weekly --date 2026-11-09 --run 5 --url "$URL" \
    --from "$TEST_TMP/dependency-audit.out" --from "$TEST_TMP/flake-scan.out" supply-chain flake-detection
  expect_exit 0
  expect_out "opened    supply-chain:"
  expect_call "The weekly run on 2026-11-09 did not meet"
