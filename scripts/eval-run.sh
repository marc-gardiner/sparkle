#!/usr/bin/env bash
# The eval runner: output-accuracy-evals' and grounding's readings, from one eval command the
# project declares (ROADMAP.md Phase 87 Wave 4, the AI-specific family; decided in
# docs/quality-programme-design.md § 62, built in § 64). The same shape as latency's reading,
# scripts/latency-apdex.sh (§ 35): a command declared in technology.md, run by the verifier at
# build Step 7, its record read back at Step 10.
#
# The project declares one command in .sparkle/technology.md § Development Commands § Evals. It
# runs the project's own eval suite (any framework, or its own test runner: Sparkle names none
# and installs nothing) against whatever model the project chooses, and prints one line per case
# on stdout (its logs go to stderr):
#
#   pass <case-id> [<tag>...] [<key>=<value>...]       e.g. `pass invented-entity grounding tokens=42`
#   fail <case-id> [<tag>...] [<key>=<value>...]
#
# Words are separated by spaces or tabs. <case-id> is a letter or digit, then letters, digits and
# . _ : / -. After it, a word holding `=` is a FIELD, never a tag: <key> is a letter, then
# letters, digits and _, and <value> is not empty. One field is defined: `tokens=<n>`, a whole
# number, at most once, what the case cost, for model-cost-drift later (§ 62); a `tokens=` that
# is not a whole number makes the line malformed. Any other field is kept in the raw lines and
# read by nothing yet. Every other word is a <tag>: a letter or digit, then letters, digits and
# . _ -. A case id may appear once: a case the command repeats is still one line, its verdict
# the command's (§ 64). Sparkle runs it from the checkout root, stdin closed, under a timeout.
#
# The readings, from the same run:
#   output-accuracy-evals   passing cases over all cases
#   grounding               passing cases tagged `grounding` over cases tagged `grounding`
#                           (scripts/lib/eval-grounding.sh, sourced here: grounding's checker)
# Each is floored to four places, never rounded up to a pass (as scripts/diff-coverage.sh). The
# threshold and pass/fail are scripts/quality-evidence.sh's: this script prints the ratio, never
# a verdict.
#
# Whether the phase is eval work at all is decided here, from facts, never by a model:
#   the dimension(s) off or n/a   `evals: skipped — ...`, and the command is not run
#   scripts/llm-surface.sh        yes: the command runs (Step 7) or its record is read (Step 10);
#                                 no: `skipped — the phase touches no LLM surface (...)`
# The changed files are the ones changed since HEAD in <checkout>, tracked or untracked.
#
# Usage:
#   eval-run.sh [--quality <quality.md>] --task <task-file> [--tag <tag>] [--timeout <seconds>] <checkout>
#       Build Step 7 (build-verifier-agent): when output-accuracy-evals or grounding is enforce
#       or advise, run the declared command and read it. The run is kept, for HEAD, at
#       <git common dir>/sparkle-reports/<slug>/evals.txt (the slug is the task file's name),
#       beside the hook's standards reports: never committed, and not written by a model.
#       --timeout defaults to 600 seconds (EVAL_TIMEOUT below).
#   eval-run.sh --read <output-accuracy-evals|grounding> [--quality <quality.md>] --task <task-file> <checkout>
#       Build Step 10 (scripts/quality-evidence.sh): the same decision for that dimension, then
#       its reading recomputed from the lines the Step 7 run kept, when that run was for HEAD.
#
# --tag <tag> (Step 7 only, build-verifier-agent passes `--tag phase`): count only the cases carrying
# that tag, the cases a phase should run (ROADMAP.md Phase 111). When no case carries it, every case is
# counted, as with no --tag, and the line says so. The tag is kept in the record, so Step 10's --read
# counts the same subset; grounding is then read within it (scripts/lib/eval-grounding.sh). With no
# --tag nothing changes: the nightly job runs the full set that way.
#
# The last line is the answer. Step 7:
#   evals: <p> of <n> case(s) passed (<ratio>); grounding: <gp> of <gn> (<ratio>)[; tokens: <sum>][; <tag note>][; the command exited <rc>]
#       (<tag note>, with --tag only: `only cases tagged <tag>`, or `no case tagged <tag>, so every case counted`)
#       (`grounding: no case tagged grounding` when none is; tokens only when every line has them)
# --read:
#   evals: <ratio> — <p> of <n> case(s) passed[ (<tag note>)]                      (output-accuracy-evals)
#   evals: <ratio> — <p> of <n> case(s) tagged grounding passed[ (<tag note>)]     (grounding)
# Either:
#   evals: skipped — <why>
#   evals: not covered — <why>    (no command declared, it timed out, exited non-zero with no
#                                  lines, printed a line in another shape, a case id twice, or
#                                  no lines; no record for HEAD; for grounding, no case tagged
#                                  grounding)
# A non-zero exit WITH lines is read (§ 62): an eval runner commonly exits non-zero because a case
# failed, and the failed case is on its line. The exit code is named on the Step 7 line.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = a reading, or skipped; 1 = not covered; 2 = usage/error.

set -uo pipefail

EVAL_TIMEOUT=600

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/eval-grounding.sh
. "$SCRIPT_DIR/lib/eval-grounding.sh"

die() { printf 'eval-run: %s\n' "$1" >&2; exit 2; }
answer() { printf 'evals: %s\n' "$2"; exit "$1"; }
uncovered() { answer 1 "not covered — $1"; }

USAGE="usage: eval-run.sh [--read <output-accuracy-evals|grounding>] [--quality <quality.md>] --task <task-file> [--tag <tag>] [--timeout <seconds>] <checkout>"
READ="" QUALITY="" TASK="" ROOT="" TIMEOUT="$EVAL_TIMEOUT" TIMED=0 TAG=""
while [ $# -gt 0 ]; do
  case "$1" in
    --read)
      [ $# -ge 2 ] && { [ "$2" = output-accuracy-evals ] || [ "$2" = grounding ]; } \
        || die "--read takes output-accuracy-evals or grounding"
      READ="$2"; shift 2 ;;
    --quality) [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --task) [ $# -ge 2 ] && [ -n "$2" ] || die "--task takes the task file"; TASK="$2"; shift 2 ;;
    --tag)
      [ $# -ge 2 ] && [[ "$2" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "--tag takes one tag: letters, digits and . _ -"
      TAG="$2"; shift 2 ;;
    --timeout)
      [ $# -ge 2 ] && [[ "$2" =~ ^[1-9][0-9]*$ ]] || die "--timeout takes a whole number of seconds above 0"
      TIMEOUT="$2"; TIMED=1; shift 2 ;;
    -*) die "unknown flag '$1' — $USAGE" ;;
    *) [ -z "$ROOT" ] || die "one checkout only — $USAGE"; ROOT="$1"; shift ;;
  esac
done
[ -n "$TASK" ] && [ -n "$ROOT" ] || die "$USAGE"
[ -z "$READ" ] || [ "$TIMED" = 0 ] || die "--read reads the kept run; it runs nothing, so it takes no --timeout"
[ -z "$READ" ] || [ -z "$TAG" ] || die "--read counts the tag the Step 7 run kept; it takes no --tag"
[ -f "$TASK" ] || die "task file not found: $TASK"
[ -d "$ROOT" ] || die "checkout not found: $ROOT"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git checkout: $ROOT"
TASK_ABS="$(cd "$(dirname "$TASK")" && pwd)/$(basename "$TASK")"
SLUG=$(basename "$TASK" .md)
[[ "$SLUG" =~ ^[A-Za-z0-9._-]+$ ]] || die "the task file's name '$SLUG' is not a slug"

# --- is either dimension on ---------------------------------------------------------------
eff=$(bash "$SCRIPT_DIR/quality-topology-check.sh" --effective ${QUALITY:+"$QUALITY"} 2>&1) \
  || die "scripts/quality-topology-check.sh refused the topology: $(printf '%s\n' "$eff" | grep . | tail -n 1)"
mode_of() { printf '%s\n' "$eff" | tr -d '\r' | awk -F'\t' -v id="$1" '$1 == id { print $2 }'; }
on() { case "$1" in enforce|advise) return 0 ;; esac; return 1; }
if [ -n "$READ" ]; then
  m=$(mode_of "$READ")
  on "$m" || answer 0 "skipped — $READ is ${m:-off} in quality.md"
else
  m1=$(mode_of output-accuracy-evals) m2=$(mode_of grounding)
  on "$m1" || on "$m2" \
    || answer 0 "skipped — output-accuracy-evals is ${m1:-off} and grounding is ${m2:-off} in quality.md"
fi

# --- is this phase LLM work ---------------------------------------------------------------
FILES=()
while IFS= read -r -d '' f; do
  [ -n "$f" ] && FILES+=("$f")
done < <({ git -C "$ROOT" diff -z --name-only HEAD 2>/dev/null
           git -C "$ROOT" ls-files -z --others --exclude-standard 2>/dev/null; } | sort -zu)
# From the checkout root: llm-surface.sh reads each file's lines, by the names git gave.
surf=$(cd "$ROOT" && bash "$SCRIPT_DIR/llm-surface.sh" --task "$TASK_ABS" "${FILES[@]+"${FILES[@]}"}" 2>&1 < /dev/null); src=$?
surf=$(printf '%s\n' "$surf" | head -n 1 | tr -d '\r')
case "$src" in
  0) ;;
  1) answer 0 "skipped — the phase touches no LLM surface (${surf#llm-surface: no — })" ;;
  *) uncovered "scripts/llm-surface.sh could not answer (exit $src): ${surf:-no output}" ;;
esac

COMMON=$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null) || die "no git directory for $ROOT"
case "$COMMON" in /*|[A-Za-z]:*) ;; *) COMMON="$ROOT/$COMMON" ;; esac
REC="$COMMON/sparkle-reports/$SLUG/evals.txt"
HEAD_ID=$(git -C "$ROOT" rev-parse HEAD 2>/dev/null) || die "$ROOT has no HEAD commit"

TMPS=()
trap 'rm -f "${TMPS[@]+"${TMPS[@]}"}"' EXIT
tmp() { local f; f=$(mktemp "${TMPDIR:-/tmp}/evals.XXXXXX") || die "cannot make a temp file"; TMPS+=("$f"); printf '%s' "$f"; }

# parse <lines file> <cases file> -- the command's lines as cases, one tab-separated row each
# (verdict, case id, tags, tokens or -), into <cases file>. Sets N (cases), P (passed) and TOK
# (the token sum, or empty when a line has none); or returns 1 with WHY, naming the line.
parse() {
  local res kind n v
  WHY=""
  res=$(awk -v out="$2" '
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
      tags = ""; tk = "-"
      for (i = 3; i <= k; i++) {
        if (w[i] ~ /=/) {
          # A field, never a tag. tokens is the one defined; another is kept in the raw lines
          # and read by nothing yet.
          if (w[i] !~ /^[A-Za-z][A-Za-z0-9_]*=[^=]+$/) bad("a field is not <key>=<value>")
          if (w[i] ~ /^tokens=/) {
            if (w[i] !~ /^tokens=[0-9]+$/) bad("tokens= takes a whole number")
            if (tk != "-") bad("tokens= appears twice")
            tk = substr(w[i], 8) + 0
          }
        } else if (w[i] ~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) tags = tags (tags == "" ? "" : " ") w[i]
        else bad("a tag is not letters, digits and . _ -")
      }
      printf "%s\t%s\t%s\t%s\n", w[1], w[2], tags, tk > out
      n++; if (w[1] == "pass") p++
      if (tk == "-") notk = 1; else tok += tk
    }
    END { printf "OK\t%d\t%d\t%s\n", n, p, (notk || n == 0 ? "" : tok) }' "$1")
  case "$res" in
    BAD*)
      IFS=$'\t' read -r _ n kind v <<< "$res"
      WHY="line $n of the eval command's output is not a case line ($kind): '$v'"; return 1 ;;
  esac
  IFS=$'\t' read -r _ N P TOK <<< "$res"
  [ "$N" -gt 0 ] || { WHY="the eval command printed no case lines"; return 1; }
}

# apply_tag <cases file> <tag> -- count only the cases carrying <tag>: the file is cut down to them and
# N, P and TOK are counted again, with NOTE saying which. When no case carries it, nothing is cut.
NOTE=""
apply_tag() {
  local sub; sub=$(tmp)
  awk -F'\t' -v t="$2" '{ k = split($3, tg, " "); for (i = 1; i <= k; i++) if (tg[i] == t) { print; break } }' "$1" > "$sub"
  if [ -s "$sub" ]; then cat "$sub" > "$1"; NOTE="only cases tagged $2"
  else NOTE="no case tagged $2, so every case counted"; fi
  read -r N P TOK < <(awk -F'\t' '{ n++; if ($1 == "pass") p++; if ($4 == "-") notk = 1; else tok += $4 }
    END { printf "%d %d %s\n", n, p, (notk || n == 0 ? "" : tok) }' "$1")
}

# ratio <passed> <total> -- floored to four places, never rounded up to a pass.
ratio() { local q=$(( $1 * 10000 / $2 )); printf '%d.%04d' $((q / 10000)) $((q % 10000)); }

# --- Step 10: read the Step 7 run's record ------------------------------------------------
if [ -n "$READ" ]; then
  [ -f "$REC" ] || uncovered "no eval run is recorded for this phase: build-verifier-agent runs scripts/eval-run.sh at Step 7"
  rec_head=$(sed -n 's/^head: //p' "$REC" | head -n 1 | tr -d '\r')
  [ "$rec_head" = "$HEAD_ID" ] \
    || uncovered "the eval run on record is for commit ${rec_head:0:7}, not HEAD ${HEAD_ID:0:7}: Step 7 did not run it for this phase"
  status=$(sed -n 's/^status: //p' "$REC" | head -n 1 | tr -d '\r')
  case "$status" in
    ran) ;;
    "not covered — "?*) uncovered "${status#not covered — }" ;;
    *) uncovered "the eval record has no status a run writes ($REC)" ;;
  esac
  lines=$(tmp) cases=$(tmp)
  sed -n '/^lines:$/,$p' "$REC" | sed 1d > "$lines"
  parse "$lines" "$cases" || uncovered "$WHY"
  rec_tag=$(sed -n 's/^tag: //p' "$REC" | head -n 1 | tr -d '\r')
  [ -z "$rec_tag" ] || apply_tag "$cases" "$rec_tag"
  note=""; [ -z "$NOTE" ] || note=" ($NOTE)"
  if [ "$READ" = grounding ]; then
    read -r gp gn < <(eval_grounding "$cases")
    [ "$gn" -gt 0 ] || uncovered "no case is tagged grounding: the eval suite holds no grounding case (AITG-APP-11)"
    answer 0 "$(ratio "$gp" "$gn") — $gp of $gn case(s) tagged grounding passed$note"
  fi
  answer 0 "$(ratio "$P" "$N") — $P of $N case(s) passed$note"

fi

# --- Step 7: run the declared command -----------------------------------------------------
# keep <status> [<exit> <lines file>] -- the record Step 10 reads.
keep() {
  mkdir -p "$(dirname "$REC")" || die "cannot write $REC"
  { printf 'head: %s\n' "$HEAD_ID"
    printf 'status: %s\n' "$1"
    printf 'exit: %s\n' "${2:--}"
    [ -z "$TAG" ] || printf 'tag: %s\n' "$TAG"
    printf 'lines:\n'
    [ -z "${3:-}" ] || tr -d '\r' < "$3"; } > "$REC"
}
fail_kept() { keep "not covered — $1"; uncovered "$1"; }

TECH="$ROOT/.sparkle/technology.md"
[ -f "$TECH" ] || fail_kept "no .sparkle/technology.md, so no eval command is declared (§ Development Commands § Evals)"
# The first fenced block under `### Evals`: its lines that are not blank, a # comment, or a
# [placeholder]. Exactly one is the command. Fences are tracked everywhere, so a `# comment` in
# another section's block is never taken for a heading (as scripts/latency-apdex.sh reads § Latency).
cmds=$(awk '
  { sub(/\r$/, "") }
  /^```/ { fence = !fence; if (ine && !fence) done = 1; next }
  fence { if (ine && !done && $0 !~ /^[[:space:]]*(#|\[|$)/) print; next }
  /^(#|##|###) / { ine = ($0 ~ /^### +Evals[[:space:]]*$/) }' "$TECH")
ncmd=$(printf '%s' "$cmds" | grep -c .)
[ "$ncmd" -gt 0 ] || fail_kept "no eval command in .sparkle/technology.md § Development Commands § Evals (absent, or still its placeholder)"
[ "$ncmd" -eq 1 ] || fail_kept ".sparkle/technology.md § Evals declares $ncmd command lines: declare one command that prints one \`pass|fail <case-id> [<tag>...]\` line per case"

out=$(tmp) err=$(tmp)
flag=$(mktemp -u "${TMPDIR:-/tmp}/evals-timedout.XXXXXX")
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
wait "$pid"; rc=$?
kill -TERM -- "-$wd" 2>/dev/null || kill -TERM "$wd" 2>/dev/null
wait "$wd" 2>/dev/null

[ ! -e "$flag" ] || fail_kept "the eval command did not finish within ${TIMEOUT}s and was stopped"
if [ "$rc" -ne 0 ] && ! grep -q . "$out"; then
  last=$(tr -d '\r' < "$err" | grep . | tail -n 1)
  fail_kept "the eval command exited $rc and printed no case lines: ${last:-no error output}"
fi
cases=$(tmp)
# A run whose lines cannot be read is kept as not covered, so Step 10 reads the same answer.
parse "$out" "$cases" || fail_kept "$WHY"
keep ran "$rc" "$out"
[ -z "$TAG" ] || apply_tag "$cases" "$TAG"
read -r gp gn < <(eval_grounding "$cases")
if [ "$gn" -gt 0 ]; then g="grounding: $gp of $gn ($(ratio "$gp" "$gn"))"; else g="grounding: no case tagged grounding"; fi
line="$P of $N case(s) passed ($(ratio "$P" "$N")); $g"
[ -z "$TOK" ] || line="$line; tokens: $TOK"
[ -z "$NOTE" ] || line="$line; $NOTE"
[ "$rc" -eq 0 ] || line="$line; the command exited $rc"
answer 0 "$line"
