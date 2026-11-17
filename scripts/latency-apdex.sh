#!/usr/bin/env bash
# latency's reading: backend Apdex from a command the project declares (ROADMAP.md Phase 87,
# Wave 3a; docs/quality-programme-design.md § Latency, read from a declared command, after § The NFR record's open decisions settled where performance is measured). It runs at /sparkle:verify,
# for the whole task (--verify below), because latency's cadence is `verify` (ROADMAP.md
# Phase 111); a project that sets latency's cadence back to per-phase gets the per-phase
# run and --read as before.
#
# The project declares one command in .sparkle/profile.md § Commands § Latency.
# It starts its own service, sends its own requests, stops the service, and prints one response
# time in milliseconds per line on stdout (its logs go to stderr). Sparkle only runs it, with a
# timeout, and scores what it printed by the Apdex Technical Specification 1.1
# (https://www.apdex.org/wp-content/uploads/2020/09/ApdexTechnicalSpecificationV11_000.pdf):
#
#   § 2.5  "Satisfied Zone = zero to T. Tolerating Zone = Greater than T to F. Frustrated Zone =
#          Greater than F", and "The value of F is four times the value T."
#          So satisfied is t <= T, tolerating T < t <= 4T, frustrated t > 4T.
#   § 4.1  Apdex_T = (Satisfied count + Tolerating count / 2) / Total samples
#   § 5.1  shown to two decimals ("results equal to or greater than 0.995 round to 1.00"), with T
#          in seconds in brackets: "0.85 [5.5]"
#   § 5.2  "A small report group is defined as any number of samples between 0 and 99" and
#          "an asterisk (*) must be appended to that value"; with no samples there is no value.
#
# T is read from latency's effective standard (`T=<n>ms`, scripts/lib/apdex.sh), through
# scripts/quality-topology-check.sh --standard. The threshold and pass/fail are
# scripts/quality-evidence.sh's: this script prints the score, never a verdict.
#
# Whether the phase is latency work at all is decided here, from facts, never by a model:
#   latency off or n/a        `latency: skipped — latency is <mode> in quality.md`
#   scripts/api-surface.sh    yes: the command runs, or its record is read
#   a UI file changed         `pending — ...`: a UI's latency is Core Web Vitals, which
#                             /sparkle:verify's browser run measures (docs/quality-programme-design.md § The NFR record's open decisions, where performance is measured; § Core Web Vitals, read from the browser walk), not this
#                             command. scripts/quality-evidence.sh --verify fills the line from
#                             the run; a task whose verify ran no run reads `skipped`, so a run
#                             of UI-only tasks with no journey does not make the last API
#                             reading stale (docs/quality-programme-design.md § Latency, read from a declared command, Marc's call)
#   neither                   `skipped — the phase touches no API surface and no UI file`
# The changed files are the ones changed since HEAD in <checkout>, tracked or untracked. With
# --verify they are the whole task's: everything changed since the commit the task branched from
# (the merge base with origin/HEAD), tracked or untracked.
#
# Usage:
#   latency-apdex.sh [--quality <quality.md>] --task <task-file> [--timeout <seconds>] <checkout>
#       Build's verifier (build-verifier-agent): run the declared command and score it. The result
#       is kept, for HEAD, at <git common dir>/sparkle-reports/<slug>/latency.txt (the slug is
#       the task file's name), beside the hook's standards reports: never committed, and not
#       written by a model. --timeout defaults to 300 seconds (LATENCY_TIMEOUT below).
#   latency-apdex.sh --read [--quality <quality.md>] --task <task-file> <checkout>
#       The per-phase read (scripts/quality-evidence.sh, for a project that kept latency
#       per-phase): the same decision, then the score recomputed from the samples the run kept,
#       when that run was for HEAD.
#   latency-apdex.sh --verify [--read] [--quality <quality.md>] --task <task-file> [--timeout <seconds>] <checkout>
#       /sparkle:verify (context/verify/e2e.md, context/verify/entry-point.md): the same run, or
#       with --read the same read, for the whole task and not one phase. The surface is decided
#       over every file the task changed since it branched, and printed on a first line,
#       `surface: api|ui|api, ui|none`, for scripts/quality-evidence.sh --verify to read. A task
#       with no merge base to diff against (origin/HEAD not set) is `not covered`. The record is
#       the same file; --verify --read accepts one kept for an earlier commit when nothing but
#       .sparkle/ files changed since (verify's own report and capture are committed between the
#       run and the fill).
#
# The last line is the answer:
#   latency: <0.00-1.00> [<T in s>][*] Apdex, T=<T>ms, <N> sample(s): <s> satisfied, <t> tolerating, <f> frustrated
#   latency: skipped — <why>
#   latency: pending — <why>         (a UI-only change: read from /sparkle:verify's run, docs/quality-programme-design.md § Core Web Vitals, read from the browser walk)
#   latency: not covered — <why>     (no command declared, it failed, timed out, printed a line
#                                     that is not a time, or printed none; no record for HEAD)
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = a score, skipped, or pending; 1 = not covered; 2 = usage/error.

set -uo pipefail

LATENCY_TIMEOUT=300

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/apdex.sh
. "$SCRIPT_DIR/lib/apdex.sh"
# shellcheck source=lib/profile.sh
. "$SCRIPT_DIR/lib/profile.sh"
# shellcheck source=lib/kept-record.sh
. "$SCRIPT_DIR/lib/kept-record.sh"

die() { printf 'latency-apdex: %s\n' "$1" >&2; exit 2; }
answer() { printf 'latency: %s\n' "$2"; exit "$1"; }
uncovered() { answer 1 "not covered — $1"; }

USAGE="usage: latency-apdex.sh [--read] [--verify] [--quality <quality.md>] --task <task-file> [--timeout <seconds>] <checkout>"
READ=0 VERIFY=0 QUALITY="" TASK="" ROOT="" TIMEOUT="$LATENCY_TIMEOUT"
while [ $# -gt 0 ]; do
  case "$1" in
    --read) READ=1; shift ;;
    --verify) VERIFY=1; shift ;;
    --quality) [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --task) [ $# -ge 2 ] && [ -n "$2" ] || die "--task takes the task file"; TASK="$2"; shift 2 ;;
    --timeout)
      [ $# -ge 2 ] && [[ "$2" =~ ^[1-9][0-9]*$ ]] || die "--timeout takes a whole number of seconds above 0"
      TIMEOUT="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — $USAGE" ;;
    *) [ -z "$ROOT" ] || die "one checkout only — $USAGE"; ROOT="$1"; shift ;;
  esac
done
[ -n "$TASK" ] && [ -n "$ROOT" ] || die "$USAGE"
[ -f "$TASK" ] || die "task file not found: $TASK"
[ -d "$ROOT" ] || die "checkout not found: $ROOT"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git checkout: $ROOT"
SLUG=$(basename "$TASK" .md)
[[ "$SLUG" =~ ^[A-Za-z0-9._-]+$ ]] || die "the task file's name '$SLUG' is not a slug"

# --- is latency on, and what is T --------------------------------------------------------
eff=$(bash "$SCRIPT_DIR/quality-topology-check.sh" --effective ${QUALITY:+"$QUALITY"} 2>&1) \
  || die "scripts/quality-topology-check.sh refused the topology: $(printf '%s\n' "$eff" | grep . | tail -n 1)"
mode=$(printf '%s\n' "$eff" | tr -d '\r' | awk -F'\t' '$1 == "latency" { print $2 }')
case "$mode" in
  enforce|advise) ;;
  *) answer 0 "skipped — latency is ${mode:-off} in quality.md" ;;
esac
std=$(bash "$SCRIPT_DIR/quality-topology-check.sh" --standard latency ${QUALITY:+"$QUALITY"} 2>&1) \
  || die "scripts/quality-topology-check.sh --standard latency failed: $(printf '%s\n' "$std" | grep . | tail -n 1)"
std=$(printf '%s' "$std" | tr -d '\r')
# The `apdex-target` check has already refused a standard with no T; the second call is only for its message, which
# the first one set in a subshell.
T=$(apdex_t "$std") || { apdex_t "$std" > /dev/null; die "$APDEX_T_ERR"; }

# --- is this phase latency work -----------------------------------------------------------
# The diff base: HEAD for a phase (what is uncommitted), the commit the task branched from for
# --verify (the whole task). No merge base is not guessed at: the task's files are unknown, and an
# unknown surface is not covered, never skipped.
DIFF_BASE=HEAD
if [ "$VERIFY" = 1 ]; then
  DIFF_BASE=$(git -C "$ROOT" merge-base HEAD refs/remotes/origin/HEAD 2>/dev/null) \
    || uncovered "no base to diff the task against (the merge base with origin/HEAD): which files the task changed is unknown"
fi
FILES=()
while IFS= read -r -d '' f; do
  [ -n "$f" ] && FILES+=("$f")
done < <({ git -C "$ROOT" diff -z --name-only "$DIFF_BASE" 2>/dev/null
           git -C "$ROOT" ls-files -z --others --exclude-standard 2>/dev/null; } | sort -zu)
surf=$(bash "$SCRIPT_DIR/api-surface.sh" --task "$TASK" --root "$ROOT" "${FILES[@]+"${FILES[@]}"}" 2>&1 < /dev/null); src=$?
surf=$(printf '%s\n' "$surf" | head -n 1 | tr -d '\r')
UI_FILE=""
for f in "${FILES[@]+"${FILES[@]}"}"; do
  case "$(printf '%s' "${f##*/}" | tr '[:upper:]' '[:lower:]')" in
    *.html|*.htm|*.css|*.scss|*.sass|*.less|*.jsx|*.tsx|*.vue|*.svelte|*.astro) UI_FILE="$f"; break ;;
  esac
done
if [ "$VERIFY" = 1 ]; then
  # The first line scripts/quality-evidence.sh --verify reads: which halves of latency the task owes.
  case "$src:${UI_FILE:+ui}" in
    0:ui) printf 'surface: api, ui\n' ;;
    0:) printf 'surface: api\n' ;;
    1:ui) printf 'surface: ui\n' ;;
    1:) printf 'surface: none\n' ;;
  esac
fi
case "$src" in
  0) ;;
  1)
    [ -z "$UI_FILE" ] || answer 0 "pending — a UI file changed ($UI_FILE) and no API surface did: its Core Web Vitals are read from /sparkle:verify's browser run (scripts/web-vitals.sh)"
    unit=phase; [ "$VERIFY" = 0 ] || unit=task
    answer 0 "skipped — the $unit touches no API surface and no UI file (${surf#api-surface: no — })" ;;
  *) uncovered "scripts/api-surface.sh could not answer (exit $src): ${surf:-no output}" ;;
esac

COMMON=$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null) || die "no git directory for $ROOT"
case "$COMMON" in /*|[A-Za-z]:*) ;; *) COMMON="$ROOT/$COMMON" ;; esac
REC="$COMMON/sparkle-reports/$SLUG/latency.txt"
HEAD_ID=$(git -C "$ROOT" rev-parse HEAD 2>/dev/null) || die "$ROOT has no HEAD commit"

# score <file of samples> -- the answer line from one response time per line, or not covered.
score() {
  local counts s tol fr n h v ts
  counts=$(awk -v T="$T" '
    { sub(/\r$/, "") }
    !/^[0-9]+([.][0-9]+)?$/ { printf "BAD\t%d\t%s\n", NR, substr($0, 1, 60); exit }
    { if ($0 + 0 <= T) s++; else if ($0 + 0 <= 4 * T) t++; else f++ }
    END { printf "OK\t%d\t%d\t%d\n", s, t, f }' "$1")
  case "$counts" in
    BAD*)
      IFS=$'\t' read -r _ n v <<< "$counts"
      uncovered "line $n of the command's output is not a response time in milliseconds: '$v'" ;;
  esac
  IFS=$'\t' read -r _ s tol fr <<< "$counts"
  n=$((s + tol + fr))
  [ "$n" -gt 0 ] || uncovered "the command printed no response times (Apdex 1.1 § 5.2: no samples, no value)"
  # (s + tol/2) / n to hundredths, rounded half up (§ 5.1), in whole numbers: (2s + tol) / 2n.
  h=$(( (200 * (2 * s + tol) + 2 * n) / (4 * n) ))
  if [ "$h" -ge 100 ]; then v="1.00"; else v=$(printf '0.%02d' "$h"); fi
  ts=$(awk -v t="$T" 'BEGIN { x = sprintf("%.3f", t / 1000); sub(/0+$/, "", x); sub(/[.]$/, "", x); print x }')
  # Fewer than 100 samples is a small group, marked with an asterisk (§ 5.2).
  if [ "$n" -lt 100 ]; then ts="$ts]*"; else ts="$ts]"; fi
  answer 0 "$v [$ts Apdex, T=${T}ms, $n sample(s): $s satisfied, $tol tolerating, $fr frustrated"
}

# --- The Sparkle-files update: read the verifier's run record ------------------------------
if [ "$READ" = 1 ]; then
  if [ "$VERIFY" = 1 ]; then
    [ -f "$REC" ] || uncovered "no latency run is recorded for this task: /sparkle:verify runs scripts/latency-apdex.sh --verify against the running app"
  else
    [ -f "$REC" ] || uncovered "no latency run is recorded for this phase: build-verifier-agent runs scripts/latency-apdex.sh in the verifier"
  fi
  rec_head=$(sed -n 's/^head: //p' "$REC" | head -n 1 | tr -d '\r')
  if [ "$rec_head" != "$HEAD_ID" ]; then
    # --verify only: verify commits its report and capture (.sparkle/ files) after the run, so a
    # record for an earlier commit still describes this code when nothing else changed since.
    ok=0
    if [ "$VERIFY" = 1 ] && [[ "$rec_head" =~ ^[0-9a-f]{40}$ ]] \
       && git -C "$ROOT" merge-base --is-ancestor "$rec_head" "$HEAD_ID" 2>/dev/null; then
      ok=1
      while IFS= read -r -d '' f; do
        case "$f" in .sparkle/*) ;; *) ok=0; break ;; esac
      done < <(git -C "$ROOT" diff -z --name-only "$rec_head" "$HEAD_ID" 2>/dev/null)
    fi
    [ "$ok" = 1 ] || uncovered "the latency run on record is for commit ${rec_head:0:7}, not HEAD ${HEAD_ID:0:7}: it was not run for this code"
  fi
  # BUG-343: HEAD does not move inside a phase, so the record also has to be for this code.
  kept_record_ok "$REC" "$ROOT" \
    || uncovered "the code changed after the latency run the verifier kept: run the verifier again"
  status=$(sed -n 's/^status: //p' "$REC" | head -n 1 | tr -d '\r')
  case "$status" in
    ran) ;;
    "not covered — "?*) uncovered "${status#not covered — }" ;;
    *) uncovered "the latency record has no status a run writes ($REC)" ;;
  esac
  samples=$(mktemp "${TMPDIR:-/tmp}/latency.XXXXXX") || die "cannot make a temp file"
  sed -n '/^samples:$/,$p' "$REC" | sed 1d > "$samples"
  trap 'rm -f "$samples"' EXIT
  score "$samples"
fi

# --- The verifier: run the declared command ----------------------------------------------
# keep <status> [<samples file>] -- the record the Sparkle-files update reads.
keep() {
  mkdir -p "$(dirname "$REC")" || die "cannot write $REC"
  { printf 'head: %s\n' "$HEAD_ID"
    kept_code_line "$ROOT"
    printf 't_ms: %s\n' "$T"
    printf 'status: %s\n' "$1"
    printf 'samples:\n'
    [ -z "${2:-}" ] || tr -d '\r' < "$2"; } > "$REC"
}
fail_kept() { keep "not covered — $1"; uncovered "$1"; }

PROFILE="$ROOT/.sparkle/profile.md"
[ -f "$PROFILE" ] || fail_kept "no .sparkle/profile.md, so no latency command is declared (§ Commands § Latency)"
# The first fenced block under `### Latency` in `## Commands`: its lines that are not blank, a #
# comment, or a [placeholder]. Exactly one is the command (read by lib/profile.sh's profile_command).
cmds=$(profile_command "$PROFILE" Latency)
ncmd=$(printf '%s' "$cmds" | grep -c .)
[ "$ncmd" -gt 0 ] || fail_kept "no latency command in .sparkle/profile.md § Commands § Latency (absent, None, or still its placeholder)"
[ "$ncmd" -eq 1 ] || fail_kept ".sparkle/profile.md § Latency declares $ncmd command lines: declare one command that prints one response time in milliseconds per line"

out=$(mktemp "${TMPDIR:-/tmp}/latency-out.XXXXXX") || die "cannot make a temp file"
err=$(mktemp "${TMPDIR:-/tmp}/latency-err.XXXXXX") || die "cannot make a temp file"
flag=$(mktemp -u "${TMPDIR:-/tmp}/latency-timedout.XXXXXX")
trap 'rm -f "$out" "$err" "$flag"' EXIT

# The command and the watchdog each get a process group of their own (set -m), so a timeout
# stops the service the command started too, and stopping the watchdog stops its sleep.
set -m
(cd "$ROOT" && exec bash -c "$cmds") > "$out" 2> "$err" < /dev/null &
pid=$!
( sleep "$TIMEOUT"; : > "$flag"; kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null
  sleep 2; kill -KILL -- "-$pid" 2>/dev/null ) > /dev/null 2>&1 &
wd=$!
set +m
wait "$pid"; rc=$?
kill -TERM -- "-$wd" 2>/dev/null || kill -TERM "$wd" 2>/dev/null
wait "$wd" 2>/dev/null

[ ! -e "$flag" ] || fail_kept "the latency command did not finish within ${TIMEOUT}s and was stopped"
if [ "$rc" -ne 0 ]; then
  last=$(tr -d '\r' < "$err" | grep . | tail -n 1)
  fail_kept "the latency command exited $rc: ${last:-no error output}"
fi
keep ran "$out"
score "$out"
