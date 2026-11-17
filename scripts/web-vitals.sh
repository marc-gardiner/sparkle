#!/usr/bin/env bash
# latency's UI half: Core Web Vitals, read from /sparkle:verify's browser run (ROADMAP.md
# Phase 87, Wave 4; docs/quality-programme-design.md § Core Web Vitals, read from the browser walk, after the decision in § The NFR record's open decisions: "UI Core Web Vitals
# are measured during /sparkle:verify's E2E run, which already has the live page").
#
# The E2E runner runs context/verify/web-vitals.js, unchanged, on every page it visits, and copies
# each line it returns into its runner-<section>.json, in a `web_vitals` array of strings:
#
#   sparkle-web-vitals/1 doc=<timeOrigin> lcp=<ms|none|hidden|unsupported> cls=<score|unsupported> inp=<ms|none|unsupported> interactions=<n> seal=<8 hex>
#
# This script reads those lines from a run's directory and judges each metric against its
# "good" threshold at the 75th percentile, as web.dev defines them (https://web.dev/articles/vitals,
# read 2026-11-08: "a good threshold to measure is the 75th percentile of page loads", and a page
# passes when it meets the targets "for all three of the Core Web Vitals metrics"):
#
#   LCP  good <= 2500 ms, poor > 4000 ms   (https://web.dev/articles/lcp)
#   INP  good <= 200 ms,  poor > 500 ms    (https://web.dev/articles/inp)
#   CLS  good <= 0.1,     poor > 0.25      (https://web.dev/articles/cls)
#
# Between good and poor is "needs improvement". Only "good" counts as met.
#
# Samples. One per page load (a document, its `doc=`): a document measured twice keeps its last
# line, which saw the most input. A page load whose LCP is `hidden` (the page was hidden before
# it painted: "those pages should be ignored when calculating LCP", web.dev/articles/lcp) or
# `none` gives no LCP sample; one whose INP is `none` (no click, tap or key press) gives no INP
# sample. CLS always gives one: 0 is a real reading.
#
# p75 is the nearest rank: sort the samples, take the ceil(0.75 x n)-th. With fewer than four
# samples that is the largest, so a short run is judged by its worst page (a judgment call, docs/quality-programme-design.md § Core Web Vitals, read from the browser walk): there
# is no minimum count, and a metric read from under four page loads is marked `*`.
#
# Never a pass (the whole reading is `not covered — <why>`, exit 1):
#   no run directory, no runner-<section>.json in it, a file that cannot be read, a file with no
#   `web_vitals` array (or two, or one that holds anything but strings), an empty array, a line
#   that is not the shape above, a seal that does not match its line (FNV-1a, 32-bit, over the
#   text before " seal="), `unsupported` for any metric on any line, an `inp=none` with
#   interactions above 0 (or the reverse), and a metric with no sample at all.
# The files read are the runners' own: names `runner-<section>.json`, where a section is letters,
# digits, `-` and `_`. The orchestrator's `runner-<section>.stripped.json` copies and a partial
# file saved under another name are not read.
#
# Usage:
#   web-vitals.sh <run-dir>     .sparkle/e2e/artifacts/<run-id>/ of one /sparkle:verify run
#
# Output: one line per metric, then the reading as the last line:
#   web-vitals: LCP p75 <ms> ms (good <= 2500 ms): <good|needs improvement|poor>, <n> page load(s)[*]
#   web-vitals: INP p75 <ms> ms (good <= 200 ms): ...
#   web-vitals: CLS p75 <score> (good <= 0.1): ...
#   web-vitals: <1.00|0.66|0.33|0.00> — <g> of 3 Core Web Vitals good at p75, <N> page load(s) from <F> runner file(s)[; * under 4 page loads, p75 is the worst]
#   web-vitals: not covered — <why>
# The number on the last line is the share of the three metrics that are good, cut (never
# rounded) to two places. scripts/quality-evidence.sh --verify reads it as latency's measured
# value; at latency's default threshold, 0.85, only all three good passes, which is web.dev's
# assessment.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = a reading; 1 = not covered; 2 = usage/error.

set -uo pipefail
export LC_ALL=C

die() { printf 'web-vitals: %s\n' "$1" >&2; exit 2; }
uncovered() { printf 'web-vitals: not covered — %s\n' "$1"; exit 1; }

USAGE="usage: web-vitals.sh <run-dir>"
[ $# -eq 1 ] || die "$USAGE"
case "$1" in -*) die "unknown flag '$1' — there are no flags; $USAGE" ;; esac
DIR="${1%/}"
[ -d "$DIR" ] || uncovered "no run directory at $DIR: no browser run recorded a page"

# fnv1a <text> -- FNV-1a, 32-bit, over the text's bytes (the line is ASCII, checked before), as
# hex: the same sum web-vitals.js computes over its UTF-16 code units.
fnv1a() {
  local s="$1" h=2166136261 i c
  for (( i = 0; i < ${#s}; i++ )); do
    printf -v c '%d' "'${s:i:1}"
    h=$(( ((h ^ c) * 16777619) & 0xFFFFFFFF ))
  done
  printf '%08x' "$h"
}

FILES=()
for f in "$DIR"/runner-*.json; do
  [ -e "$f" ] || continue
  [[ "${f##*/}" =~ ^runner-[A-Za-z0-9_-]+\.json$ ]] && FILES+=("$f")
done
[ "${#FILES[@]}" -gt 0 ] || uncovered "no runner telemetry (runner-<section>.json) in $DIR"

LINE_RE='^sparkle-web-vitals/1 doc=([0-9]+\.[0-9]{3}) lcp=([0-9]+|none|hidden|unsupported) cls=([0-9]+\.[0-9]{4}|unsupported) inp=([0-9]+|none|unsupported) interactions=([0-9]+) seal=([0-9a-f]{8})$'

declare -A KEEP=()   # <file index>:<doc> -> the document's last line
KEYS=()
fi_=0
for f in "${FILES[@]}"; do
  fi_=$((fi_ + 1))
  name="${f##*/}"
  [ -r "$f" ] || uncovered "cannot read $name"
  text=$(tr '\r\n\t' '   ' < "$f" 2>/dev/null) || uncovered "cannot read $name"
  arrays=$(printf '%s' "$text" | grep -o '"web_vitals"[[:space:]]*:[[:space:]]*\[[^]]*\]')
  n=$(printf '%s' "$arrays" | grep -c .)
  [ "$n" -gt 0 ] || uncovered "$name has no web_vitals array: the runner did not record context/verify/web-vitals.js's lines"
  [ "$n" -eq 1 ] || uncovered "$name has $n web_vitals arrays: which one is the run's cannot be told"
  body="${arrays#*\[}"; body="${body%]}"
  rest=$(printf '%s' "$body" | sed 's/"[^"]*"//g')
  [[ "$rest" =~ ^[[:space:],]*$ ]] || uncovered "$name's web_vitals array holds something that is not a string"
  mapfile -t LINES < <(printf '%s' "$body" | grep -o '"[^"]*"' | sed 's/^"//; s/"$//')
  [ "${#LINES[@]}" -gt 0 ] || uncovered "$name's web_vitals array is empty: no page was measured"
  ln=0
  for l in "${LINES[@]}"; do
    ln=$((ln + 1))
    [[ "$l" =~ $LINE_RE ]] || uncovered "$name line $ln is not a sparkle-web-vitals/1 line: '$l'"
    doc="${BASH_REMATCH[1]}" lcp="${BASH_REMATCH[2]}" cls="${BASH_REMATCH[3]}" inp="${BASH_REMATCH[4]}"
    nint="${BASH_REMATCH[5]}" seal="${BASH_REMATCH[6]}"
    [ "$(fnv1a "${l% seal=*}")" = "$seal" ] || uncovered "$name line $ln: its seal does not match the line (it was changed after web-vitals.js wrote it): '$l'"
    for m in "lcp=$lcp" "cls=$cls" "inp=$inp"; do
      [ "${m#*=}" != unsupported ] || uncovered "$name line $ln: the browser does not support ${m%%=*} (${m}): '$l'"
    done
    if { [ "$inp" = none ] && [ "$nint" != 0 ]; } || { [ "$inp" != none ] && [ "$nint" = 0 ]; }; then
      uncovered "$name line $ln: inp=$inp disagrees with interactions=$nint: '$l'"
    fi
    k="$fi_:$doc"
    [ -n "${KEEP[$k]+x}" ] || KEYS+=("$k")
    KEEP[$k]="$lcp $cls $inp"
  done
done

LCP=() CLS=() INP=()
for k in "${KEYS[@]}"; do
  read -r lcp cls inp <<< "${KEEP[$k]}"
  [[ "$lcp" =~ ^[0-9]+$ ]] && LCP+=("$lcp")
  # CLS in ten-thousandths, a whole number: 0.1000 is 1000.
  c="${cls/./}"; CLS+=("$((10#$c))")
  [[ "$inp" =~ ^[0-9]+$ ]] && INP+=("$inp")
done

# p75 <values...> -- the nearest-rank 75th percentile: the ceil(0.75 n)-th smallest.
p75() {
  local n=$# r
  r=$(( (3 * n + 3) / 4 ))
  printf '%s\n' "$@" | sort -n | sed -n "${r}p"
}

[ "${#LCP[@]}" -gt 0 ] || uncovered "no page load gave an LCP: every page was hidden before it painted, or recorded none"
[ "${#INP[@]}" -gt 0 ] || uncovered "no page load gave an INP: the run recorded no click, tap or key press"

GOOD=0 FEW=0
# judge <name> <p75 shown> <p75 as a number> <good> <poor> <good shown> <n>
judge() {
  local band mark=""
  if [ "$3" -le "$4" ]; then band=good; GOOD=$((GOOD + 1))
  elif [ "$3" -le "$5" ]; then band="needs improvement"
  else band=poor; fi
  [ "$7" -ge 4 ] || { mark="*"; FEW=1; }
  printf 'web-vitals: %s p75 %s (good <= %s): %s, %s page load(s)%s\n' "$1" "$2" "$6" "$band" "$7" "$mark"
}
v=$(p75 "${LCP[@]}"); judge LCP "$v ms" "$v" 2500 4000 "2500 ms" "${#LCP[@]}"
v=$(p75 "${INP[@]}"); judge INP "$v ms" "$v" 200 500 "200 ms" "${#INP[@]}"
v=$(p75 "${CLS[@]}"); judge CLS "$(printf '%d.%04d' $((v / 10000)) $((v % 10000)))" "$v" 1000 2500 "0.1" "${#CLS[@]}"

case "$GOOD" in 3) share=1.00 ;; 2) share=0.66 ;; 1) share=0.33 ;; *) share=0.00 ;; esac
tail=""; [ "$FEW" = 0 ] || tail="; * under 4 page loads, p75 is the worst"
printf 'web-vitals: %s — %s of 3 Core Web Vitals good at p75, %s page load(s) from %s runner file(s)%s\n' \
  "$share" "$GOOD" "${#KEYS[@]}" "${#FILES[@]}" "$tail"
exit 0
