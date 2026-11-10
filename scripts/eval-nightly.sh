#!/usr/bin/env bash
# The nightly eval run: output-accuracy-evals' and grounding's full-set readings, taken on a
# schedule (ROADMAP.md Phase 111; docs/quality-programme-design.md §§ 46 and 62). Both dimensions
# are per-phase in context/quality-registry.yaml: build Step 7 runs only the cases tagged `phase`
# (scripts/eval-run.sh --tag phase), so the cases that are not tagged `phase` are run here, with
# the rest, every night. The generated sparkle-quality-nightly.yml (scripts/quality-ci.sh) runs
# this, then scripts/readings-record.sh stores the evidence lines on the sparkle-readings branch
# (§ 46) and scripts/scheduled-issues.sh opens an issue for one that fails. It prints; it writes
# nothing.
#
# It is not scripts/eval-run.sh: that script is a phase's check. It needs a task file, asks
# scripts/llm-surface.sh whether the phase touched an LLM surface, and prints `evals:` lines for
# build. A scheduled run has no task and no phase, and the record step needs evidence lines
# (docs/quality-programme-design.md § 14), as scripts/flake-scan.sh prints. The eval command and
# its line format are the same: the first fenced block under `### Evals` in
# .sparkle/technology.md § Development Commands, one command, run from the repo root with no
# input, printing one `pass|fail <case-id> [<tag>...] [<key>=<value>...]` line per case (the
# format scripts/eval-run.sh documents). Its stderr is not read. Every case it prints counts: no
# --tag filter.
#
# The readings, from the one run, floored to four places as eval-run.sh does:
#   output-accuracy-evals   passing cases over all cases
#   grounding               passing cases tagged `grounding` over cases tagged `grounding`
#                           (scripts/lib/eval-grounding.sh: grounding's checker)
# The threshold is the effective one. pass is a ratio at or above it; fail is below it.
#
# The install, as scripts/flake-scan.sh reads it (§ 53): --install <file> is
# scripts/recorded-install.sh's output; its last line `install: ok` or `install: none — ...`
# goes on, and anything else (a failed install, or no result line) is not covered, and nothing is
# run. The project's own command may need keys or services (a model API key, say): the generated
# workflow gives it none, so a command that needs one reads not covered here until it is given one.
#
# Not covered, never a pass: no .sparkle/technology.md or no eval command in it, more than one
# command line, a run that exceeds the timeout (stopped with what it started), a command that
# exits non-zero with no lines (a non-zero exit WITH lines is read: a failed case makes a runner
# fail), a line in another shape, a case id twice, no lines, and, for grounding only, no case
# tagged grounding. A dimension that is off reads `not covered — off ...`, n/a `skipped — ...`,
# and when both are, nothing is run.
#
# Usage:
#   eval-nightly.sh [--quality <quality.md>] [--timeout <seconds>] [--install <file>] <repo>
#       --timeout defaults to 1800 seconds (EVAL_NIGHTLY_TIMEOUT below).
#       Prints `evals: <p> of <n> case(s) passed; grounding: <gp> of <gn>` (or why there is no
#       reading), then one evidence line per dimension, in this order, the last two lines:
#         output-accuracy-evals | <mode> | <checker> | <measured> | <threshold> | <result>
#         grounding | <mode> | <checker> | <measured> | <threshold> | <result>
#       The command's own output is never printed whole, so no line it prints can pass for an
#       evidence line.
#       Exit 0 when every dimension that is on passes (or all are off or n/a), 1 when one fails,
#       2 when one is on and not covered, or on a usage error.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.

set -uo pipefail

EVAL_NIGHTLY_TIMEOUT=1800
IDS=(output-accuracy-evals grounding)

die() { printf 'eval-nightly: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
# shellcheck source=lib/eval-grounding.sh
. "$SCRIPT_DIR/lib/eval-grounding.sh"

USAGE="usage: eval-nightly.sh [--quality <quality.md>] [--timeout <seconds>] [--install <file>] <repo>"
QUALITY="" ROOT="" TIMEOUT="$EVAL_NIGHTLY_TIMEOUT" INSTALL=""
while [ $# -gt 0 ]; do
  case "$1" in
    --quality) [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --timeout)
      [ $# -ge 2 ] && [[ "$2" =~ ^[1-9][0-9]*$ ]] || die "--timeout takes a whole number of seconds above 0"
      TIMEOUT="$2"; shift 2 ;;
    --install) [ $# -ge 2 ] && [ -n "$2" ] || die "--install takes a file"; INSTALL="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — the flags are --quality, --timeout and --install; there is no override" ;;
    *) [ -z "$ROOT" ] || die "one repo only — $USAGE"; ROOT="$1"; shift ;;
  esac
done
[ -n "$ROOT" ] || die "$USAGE"
[ -d "$ROOT" ] || die "not a directory: $ROOT"
[ -z "$QUALITY" ] || [ -f "$QUALITY" ] || die "quality.md not found: $QUALITY"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git repository: $ROOT"

eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1 < /dev/null); rc=$?
[ "$rc" -eq 0 ] || die "the project's quality.md fails scripts/quality-topology-check.sh (exit $rc) — run it for the reasons"
declare -A MODE THR CHK SRC
for id in "${IDS[@]}"; do
  row=$(printf '%s\n' "$eff" | tr -d '\r' | awk -F'\t' -v id="$id" '$1 == id')
  [ -n "$row" ] || die "$id is not in the registry's effective topology"
  IFS=$'\t' read -r _ MODE[$id] SRC[$id] THR[$id] chk _ <<< "$row"
  CHK[$id]="${chk%%,*}"
done

on() { case "${MODE[$1]}" in enforce|advise) return 0 ;; esac; return 1; }

# line <id> <measured> <result> -- the evidence line.
line() { printf '%s | %s | %s | %s | %s | %s\n' "$1" "${MODE[$1]}" "${CHK[$1]}" "$2" "${THR[$1]}" "$3"; }

# off_or_na <id> -- the line for a dimension that is not on. Sets MODE and THR as flake-scan does.
off_or_na() {
  local id="$1" why
  case "${MODE[$id]}" in
    off)
      if [ "${SRC[$id]}" = named ]; then why="off in quality.md"; else why="off by default"; fi
      line "$id" - "not covered — $why" ;;
    "n/a"*) why="${MODE[$id]#n/a — }"; MODE[$id]=n/a THR[$id]=-; line "$id" - "skipped — $why" ;;
  esac
}

# stop <exit> <why> -- every dimension that is on is not covered for <why>, the rest read as they
# are, and the script exits.
stop() {
  local id
  printf 'evals: not covered — %s\n' "$2"
  for id in "${IDS[@]}"; do
    if on "$id"; then line "$id" - "not covered — $2"; else off_or_na "$id"; fi
  done
  exit "$1"
}

if ! on output-accuracy-evals && ! on grounding; then
  printf 'evals: skipped — output-accuracy-evals is %s and grounding is %s\n' "${MODE[output-accuracy-evals]%% *}" "${MODE[grounding]%% *}"
  for id in "${IDS[@]}"; do off_or_na "$id"; done
  exit 0
fi

# --- the install (§ 53) ---------------------------------------------------------------------
if [ -n "$INSTALL" ]; then
  il=$(tr -d '\r' < "$INSTALL" 2>/dev/null | grep -av '^[[:space:]]*$' | tail -n 1)
  case "$il" in
    "install: ok"|"install: none — "*) ;;
    "install: failed — "*) stop 2 "the recorded Install command did not succeed (${il#install: failed — }), so the evals were not run" ;;
    *) stop 2 "no install result in $INSTALL (scripts/recorded-install.sh's last line), so the evals were not run" ;;
  esac
fi

# --- the command ----------------------------------------------------------------------------
TECH="$ROOT/.sparkle/technology.md"
[ -f "$TECH" ] || stop 2 "no .sparkle/technology.md, so no eval command is declared (§ Development Commands § Evals)"
# The first fenced block under `### Evals`: its lines that are not blank, a # comment, or a
# [placeholder]. Exactly one is the command (read as scripts/eval-run.sh reads it).
cmds=$(awk '
  { sub(/\r$/, "") }
  /^```/ { fence = !fence; if (ine && !fence) done = 1; next }
  fence { if (ine && !done && $0 !~ /^[[:space:]]*(#|\[|$)/) print; next }
  /^(#|##|###) / { ine = ($0 ~ /^### +Evals[[:space:]]*$/) }' "$TECH")
ncmd=$(printf '%s' "$cmds" | grep -c .)
[ "$ncmd" -gt 0 ] || stop 2 "no eval command in .sparkle/technology.md § Development Commands § Evals (absent, or still its placeholder)"
[ "$ncmd" -eq 1 ] || stop 2 ".sparkle/technology.md § Evals declares $ncmd command lines: declare one command that prints one \`pass|fail <case-id> [<tag>...]\` line per case"

TMPS=()
trap 'rm -f "${TMPS[@]+"${TMPS[@]}"}"' EXIT
tmp() { local f; f=$(mktemp "${TMPDIR:-/tmp}/evals-nightly.XXXXXX") || die "cannot make a temp file"; TMPS+=("$f"); printf '%s' "$f"; }
out=$(tmp) err=$(tmp) cases=$(tmp)
flag=$(mktemp -u "${TMPDIR:-/tmp}/evals-nightly-timedout.XXXXXX")
TMPS+=("$flag")

# The command and the watchdog each get a process group of their own (set -m), so a timeout
# stops what the command started too, and stopping the watchdog stops its sleep.
set -m
(cd "$ROOT" && exec bash -c "$cmds") > "$out" 2> "$err" < /dev/null &
pid=$!
( sleep "$TIMEOUT"; : > "$flag"; kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null
  sleep 2; kill -KILL -- "-$pid" 2>/dev/null ) > /dev/null 2>&1 &
wd=$!
set +m
wait "$pid"; crc=$?
kill -TERM -- "-$wd" 2>/dev/null || kill -TERM "$wd" 2>/dev/null
wait "$wd" 2>/dev/null

[ ! -e "$flag" ] || stop 2 "the eval command did not finish within ${TIMEOUT}s and was stopped"
if [ "$crc" -ne 0 ] && ! grep -q . "$out"; then
  last=$(tr -d '\r' < "$err" | grep . | tail -n 1)
  stop 2 "the eval command exited $crc and printed no case lines${last:+ (its last error line: ${last:0:120})}"
fi

# --- the cases (the line format scripts/eval-run.sh documents) -------------------------------
res=$(awk -v out="$cases" '
  function bad(why) { printf "BAD\t%d\t%s\t%s\n", NR, why, substr($0, 1, 60); exit }
  { sub(/\r$/, "") }
  {
    k = split($0, w, /[ \t]+/)
    if (w[1] == "") { for (i = 1; i < k; i++) w[i] = w[i + 1]; k-- }
    if (k >= 1 && w[k] == "") k--
    if (k < 2 || (w[1] != "pass" && w[1] != "fail")) bad("not `pass|fail <case-id> [<tag>...]`")
    if (w[2] !~ /^[A-Za-z0-9][A-Za-z0-9._:\/-]*$/) bad("the case id is not letters, digits and . _ : / -")
    if (w[2] in seen) bad("case " w[2] " appears twice")
    seen[w[2]] = 1
    tags = ""
    for (i = 3; i <= k; i++) {
      if (w[i] ~ /=/) {
        if (w[i] !~ /^[A-Za-z][A-Za-z0-9_]*=[^=]+$/) bad("a field is not <key>=<value>")
        if (w[i] ~ /^tokens=/ && w[i] !~ /^tokens=[0-9]+$/) bad("tokens= takes a whole number")
      } else if (w[i] ~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) tags = tags (tags == "" ? "" : " ") w[i]
      else bad("a tag is not letters, digits and . _ -")
    }
    printf "%s\t%s\t%s\t-\n", w[1], w[2], tags > out
    n++; if (w[1] == "pass") p++
  }
  END { printf "OK\t%d\t%d\n", n, p }' "$out")
case "$res" in
  BAD*)
    IFS=$'\t' read -r _ bn kind v <<< "$res"
    stop 2 "line $bn of the eval command's output is not a case line ($kind): '$v'" ;;
esac
IFS=$'\t' read -r _ N P <<< "$res"
[ "$N" -gt 0 ] || stop 2 "the eval command printed no case lines"
read -r GP GN < <(eval_grounding "$cases")

# ratio <passed> <total> -- floored to four places, never rounded up to a pass.
ratio() { local q=$(( $1 * 10000 / $2 )); printf '%d.%04d' $((q / 10000)) $((q % 10000)); }
# at_least <measured> <threshold> -- 0 when measured is at or above the threshold.
at_least() { awk -v m="$1" -v t="$2" 'BEGIN { exit !(m + 0 >= t + 0) }'; }

printf 'evals: %d of %d case(s) passed; ' "$P" "$N"
if [ "$GN" -gt 0 ]; then printf 'grounding: %d of %d\n' "$GP" "$GN"; else printf 'grounding: no case tagged grounding\n'; fi

rc=0
for id in "${IDS[@]}"; do
  on "$id" || { off_or_na "$id"; continue; }
  thr="${THR[$id]}"
  if [[ ! "$thr" =~ ^(0(\.[0-9]+)?|\.[0-9]+|1(\.0+)?)$ ]]; then
    line "$id" - "not covered — the effective threshold '$thr' is not a ratio"; [ "$rc" -ge 2 ] || rc=2; continue
  fi
  case "$id" in
    output-accuracy-evals) m=$(ratio "$P" "$N") ;;
    grounding)
      if [ "$GN" -eq 0 ]; then
        line "$id" - "not covered — no case is tagged grounding: the eval suite holds no grounding case (AITG-APP-11)"
        [ "$rc" -ge 2 ] || rc=2; continue
      fi
      m=$(ratio "$GP" "$GN") ;;
  esac
  if at_least "$m" "$thr"; then line "$id" "$m" pass
  else line "$id" "$m" fail; [ "$rc" -ge 1 ] || rc=1; fi
done
exit "$rc"
