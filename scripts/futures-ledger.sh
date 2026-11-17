#!/usr/bin/env bash
# The futures ledger: append one structural reading per closed task, and report
# which accumulated trends have crossed a leverage threshold (ROADMAP.md Phase 5).
#
# WHY A SERIES. A single structural reading is noise. Structure damage accumulates
# across branches and is invisible to every individual scan: a file growing 40 lines
# per PR for ten PRs never trips a size threshold on any one of them; an import count
# creeping 15 → 22 crosses the God-object line with no diff adding more than two.
# The signal that matters is accumulated drift crossing a threshold, which is exactly
# what a per-PR check can never see.
#
# WHY THRESHOLDS RATHER THAN SEVERITY. Structural damage is not worth fixing early.
# Splitting a file at 340 lines is churn; splitting it at 900, when four people are
# colliding in it, is leverage. A threshold fires when the fix is finally worth doing
# — which is why a crossing opens a ROADMAP ITEM (a human decides at planning time)
# rather than a task (interrupting a build).
#
# The ledger fits the existing state model exactly: no mutable registry file, one
# append-only document, and `git log` is the timeline — the same shape the task
# registry and progress timeline already use.
#
# Usage:
#   futures-ledger.sh <ledger-file> append <slug> <scan-output-file>
#   futures-ledger.sh <ledger-file> check [<scan-output-file>]
#     append  — add one row for <slug> from a scripts/structure-scan.sh output file,
#               creating the ledger with its header if absent. Then report crossings.
#     check   — report crossings without writing. With a scan file, the pending
#               reading is evaluated as if it were the newest row.
#
# Crossings print as `THRESHOLD <id> | <suggested-feat-slug> | <what and why>`.
# This script does NOT create the roadmap item: writing to `roadmap/` is a Sparkle file
# write with branch routing, which belongs in /sparkle:close where those rules live.
#
# Exit 0 = ran (whether or not thresholds fired — a crossing is a finding, not a
# failure), 2 = usage/error. There is deliberately no exit 1: this is a ledger, not
# a gate, and nothing here may block a close-out.

set -o pipefail

LEDGER="${1:-}"; MODE="${2:-}"
[ -z "$LEDGER" ] && { echo "futures-ledger: usage: futures-ledger.sh <ledger-file> append <slug> <scan-file> | <ledger-file> check [scan-file]" >&2; exit 2; }

# Tunables, stated as constants so a threshold change is a reviewed diff rather than
# a caller-supplied argument. Same reasoning as the no-override rule on the guards:
# a threshold the caller picks per run is not a threshold.
IMPORT_LIMIT=15           # max imports on one file before it reads as a God object
HOTSPOT_STREAK=3          # same file touched in this many consecutive close-outs

# One column per component and no composite: ROADMAP.md Phase 87 rules out a health score,
# grade or any other number that sums them (docs/quality-programme-design.md § Structure readings per phase).
HEADER_1='| Date | Task | Large | MaxLines | MaxImports | Test% | TODOs | Hotspots |'
HEADER_2='|------|------|------:|---------:|-----------:|------:|------:|----------|'

read_scan() {
  # Sets SCAN_<KEY> for each KEY=VALUE the scanner emitted. Only known keys are
  # accepted: a scan file is machine output, and silently absorbing an unexpected
  # key would let a malformed reading enter the ledger looking well-formed.
  local file="$1" line key val
  [ -f "$file" ] || { echo "futures-ledger: scan file not found: $file" >&2; exit 2; }
  while IFS= read -r line; do
    case "$line" in
      SCAN_DATE=*|LARGE_FILES=*|HUGE_FILES=*|MAX_LINES=*|MAX_IMPORTS=*|TEST_RATIO_PCT=*|TODO_MARKERS=*|HOTSPOTS=*|MAX_LINES_FILE=*|MAX_IMPORTS_FILE=*|SOURCE_LINE_LIMIT=*)
        key=${line%%=*}
        # shellcheck disable=SC2034  # val is read inside the eval string below
        val=${line#*=}
        eval "SCAN_$key=\$val" ;;
    esac
  done < "$file"
  # SCAN_DATE= is the first line of every snapshot structure-scan.sh prints, and its
  # --per-file output has none, so a per-file reading is refused here too.
  [ -z "${SCAN_SCAN_DATE:-}" ] && { echo "futures-ledger: $file is not a structure-scan output (no SCAN_DATE= line)" >&2; exit 2; }
  return 0
}

# Every ledger row, oldest first, as raw pipe-delimited text.
ledger_rows() {
  [ -f "$LEDGER" ] || return 0
  grep '^| 2' "$LEDGER" 2>/dev/null
}

# field <row> <n> — the nth cell, trimmed.
field() {
  printf '%s' "$1" | awk -F'|' -v n="$2" '{gsub(/^[ \t]+|[ \t]+$/,"",$(n+1)); print $(n+1)}'
}

case "$MODE" in
  append)
    SLUG="${3:-}"; SCAN="${4:-}"
    [ -z "$SLUG" ] && { echo "futures-ledger: append requires a task slug" >&2; exit 2; }
    [ -z "$SCAN" ] && { echo "futures-ledger: append requires a scan output file" >&2; exit 2; }
    read_scan "$SCAN"
    if [ ! -f "$LEDGER" ]; then
      mkdir -p "$(dirname "$LEDGER")" 2>/dev/null
      {
        echo "# Futures Ledger"
        echo
        echo "One structural reading per closed task, appended by \`/sparkle:close\`."
        echo "Append-only: never edit or delete a row — the series IS the signal, and a"
        echo "corrected row destroys the trend it was correcting. \`git log\` is the timeline."
        echo
        echo "Every gate in sparkle asks *does it work?*. This file is the other half of the"
        echo "question — *what did shipping it cost the structure?* — and it is worthless on"
        echo "the day it starts, load-bearing three months later."
        echo
        echo "Columns are the components, and nothing sums them: a composite cannot tell you"
        echo "which dimension is drifting. \`Large\` counts production files"
        echo "over the scanner's line limit; \`Hotspots\` are the production files that task"
        echo "touched, which is what makes \"the same file, K close-outs running\" answerable."
        echo
        echo "$HEADER_1"
        echo "$HEADER_2"
      } > "$LEDGER"
    fi
    printf '| %s | %s | %s | %s | %s | %s | %s | %s |\n' \
      "$(date -u +%Y-%m-%d)" "$SLUG" "${SCAN_LARGE_FILES:-0}" \
      "${SCAN_MAX_LINES:-0}" "${SCAN_MAX_IMPORTS:-0}" "${SCAN_TEST_RATIO_PCT:-0}" \
      "${SCAN_TODO_MARKERS:-0}" "${SCAN_HOTSPOTS:-}" >> "$LEDGER"
    echo "futures-ledger: appended reading for $SLUG"
    PENDING=""
    ;;
  check)
    SCAN="${3:-}"
    PENDING=""
    if [ -n "$SCAN" ]; then read_scan "$SCAN"; PENDING="yes"; fi
    ;;
  *)
    echo "futures-ledger: unknown mode '${MODE:-}' (expected append or check)" >&2; exit 2 ;;
esac

# --- threshold evaluation -----------------------------------------------------------
rows=$(ledger_rows)
if [ -n "$PENDING" ]; then
  rows=$(printf '%s\n| %s | (pending) | %s | %s | %s | %s | %s | %s |\n' \
    "$rows" "$(date -u +%Y-%m-%d)" "${SCAN_LARGE_FILES:-0}" \
    "${SCAN_MAX_LINES:-0}" "${SCAN_MAX_IMPORTS:-0}" "${SCAN_TEST_RATIO_PCT:-0}" \
    "${SCAN_TODO_MARKERS:-0}" "${SCAN_HOTSPOTS:-}" | sed '/^$/d')
fi

# printf with a trailing newline: `wc -l` counts newlines, so the bare-%s form
# undercounts by one and a two-row ledger reports as one.
count=$(printf '%s\n' "$rows" | sed '/^$/d' | wc -l | tr -d ' ')
if [ "$count" -eq 0 ]; then
  echo "futures-ledger: no readings yet"
  exit 0
fi
# A project's first reading is its baseline. Files that were already large or coupled
# before the first task closed are not that task's doing, so nothing fires until a
# second reading gives the series a direction.
if [ "$count" -eq 1 ]; then
  echo "futures-ledger: first reading recorded as the baseline; thresholds start with the next close-out"
  exit 0
fi

last=$(printf '%s\n' "$rows" | sed '/^$/d' | tail -n 1)
prev=$(printf '%s\n' "$rows" | sed '/^$/d' | tail -n 2 | head -n 1)
l_large=$(field "$last" 3)
l_maxlines=$(field "$last" 4); l_imports=$(field "$last" 5)
l_hotspots=$(field "$last" 8)

fired=0
fire() { fired=$((fired + 1)); printf 'THRESHOLD %s | %s | %s\n' "$1" "$2" "$3"; }

# large-file-count — a new file has crossed the large-file line since the previous close-out.
if [ "$count" -ge 2 ]; then
  p_large=$(field "$prev" 3)
  if [ "${l_large:-0}" -gt "${p_large:-0}" ]; then
    fire large-file-count "split-oversized-files" \
      "production files over the line limit rose ${p_large} → ${l_large} since the last close-out; the largest is now ${l_maxlines} lines"
  fi
fi

# file-at-leverage-size — a file is at roughly twice the limit. This is the leverage point the phase is
# built around: not "a file is biggish", but "a file is now expensive to work in".
#
# Prefer the scanner's own answer. structure-scan already decides this against THIS
# project's --source-line-limit and publishes it as HUGE_FILES=; futures-ledger parsed
# that key into SCAN_HUGE_FILES and then never read it, re-deriving file-at-leverage-size from MAX_LINES
# against a hardcoded 900. So for any project whose limit is not the default 500, the
# threshold this phase is built around could not fire (BUG-30, ROADMAP.md Phase 54).
#
# The 900 rule stays as the fallback for a ledger row with no scan attached: historical
# rows do not carry a huge-file count, and file-at-leverage-size must still be evaluable from them alone.
if [ "${SCAN_HUGE_FILES:-}" != "" ] && [ "${SCAN_HUGE_FILES:-0}" -ge 1 ]; then
  fire file-at-leverage-size "split-oversized-files" \
    "${SCAN_HUGE_FILES} production file(s) are at twice this project's line limit (${SCAN_SOURCE_LINE_LIMIT:-?}) — past the point where splitting is leverage rather than churn"
elif [ -z "${SCAN_HUGE_FILES:-}" ] && [ "${l_maxlines:-0}" -ge 900 ]; then
  fire file-at-leverage-size "split-oversized-files" \
    "the largest production file is ${l_maxlines} lines — past the point where splitting is leverage rather than churn"
fi

# import-count — import count on the worst file crosses the God-object line.
if [ "${l_imports:-0}" -gt "$IMPORT_LIMIT" ]; then
  fire import-count "reduce-module-coupling" \
    "one production file imports ${l_imports} modules (limit ${IMPORT_LIMIT}) — the coupling that makes a file hard to move"
fi

# There is no threshold on a health score: the score is gone (docs/quality-programme-design.md § Structure readings per phase),
# and each threshold here reads one component.

# recurring-hotspot — the same production file in K consecutive close-outs. Three PRs each adding a
# near-duplicate helper are three clean diffs and one duplication problem; this is the
# only reading that can notice.
if [ "$count" -ge "$HOTSPOT_STREAK" ] && [ -n "$l_hotspots" ]; then
  recent=$(printf '%s\n' "$rows" | sed '/^$/d' | tail -n "$HOTSPOT_STREAK")
  # The cell is split with read -a, not `for f in $l_hotspots`, which also glob-expanded a
  # name. Each name is percent-encoded by structure-scan.sh (BUG-209), so a space inside a
  # path never splits it; name is the decoded path the message shows.
  read -r -a hot <<< "$l_hotspots"
  for f in "${hot[@]}"; do
    name=$f; name=${name//%20/ }; name=${name//%7C/|}; name=${name//%09/$'\t'}; name=${name//%0A/$'\n'}; name=${name//%25/%}
    hits=0
    while IFS= read -r r; do
      case " $(field "$r" 8) " in *" $f "*) hits=$((hits + 1)) ;; esac
    done <<EOF
$recent
EOF
    if [ "$hits" -ge "$HOTSPOT_STREAK" ]; then
      fire recurring-hotspot "refactor-$(printf '%s' "$name" | tr '/.' '--' | tr -cd 'A-Za-z0-9-' | cut -c1-40)" \
        "$name was touched in ${hits} consecutive close-outs — repeated edits to one file are the shape of a missing seam"
    fi
  done
fi

if [ "$fired" -eq 0 ]; then
  echo "futures-ledger: $count reading(s), no threshold crossed"
else
  echo "futures-ledger: $count reading(s), $fired threshold(s) crossed — open a roadmap item per crossing (not a task: a threshold fires when the fix is finally worth scheduling)"
fi
exit 0
