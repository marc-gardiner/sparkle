#!/usr/bin/env bash
# Deterministic presence gate on the investigation record a fix loop's iteration
# leaves behind (ROADMAP.md Phase 9 — the Iron Law fix loop).
#
# What it is for: Sparkle's fix loops used to observe a failure and then "Fix" it,
# with nothing in between and one structural requirement on the next attempt —
# that it DIFFER from the last one. That is guess-and-check with a deduplication
# list. A loop now has to reproduce the failure, reach a root cause, and name an
# observation that would falsify it before touching source. This script does not
# judge whether the root cause is right; it checks that one was recorded at all,
# which is the difference between a skipped investigation being visible and being
# silent. Tier 2 on the determinism ladder: the model generates, the script
# verifies the generation exists.
#
# The discipline itself is context/iron-law.md; this is its check. Its consumer is
# agents/build-tdd-agent.md, the one fix loop, re-entered from the verifier and from a review
# finding of the standards or adversarial check (the verifier opens with the affected-test run) and from the pass for a task that drops spec (context/build-steps/spec-dropped.md).
#
# Usage:
#   investigation-guard.sh <iteration-log> [<iteration-log> ...]
#     each argument is a .sparkle/.test-logs/<loop>-iter-<N>.md file
#
# There is deliberately NO override/skip flag, and no "no logs is fine" path: a
# gate the caller can self-waive is not a gate (scripts/commit-guard.sh). Being
# handed zero files exits 2 rather than printing PASS, because "the loop wrote no
# logs" and "the loop investigated everything" must not render alike.
#
# Checks:
#   fix-declared        exactly one `Fix Applied: yes|no` line per log
#   root-cause          `Fix Applied: yes` carries a non-empty `Root Cause:`
#   falsifiable         ... and a non-empty `Falsifying Observation:`
#   reproduced          ... and a non-empty `Reproduction:` — the narrowest command that
#                       re-triggers the failure. Evidence first: an observation you cannot
#                       re-take is an anecdote, and a fix you cannot re-test is a hope.
#                       The record itself reads reproduce -> diagnose -> falsify.
#   not-evasive         no field is a placeholder (N/A, TBD, unknown, ...)
#   omitted-when-no     `Fix Applied: no` carries NONE of them — an always-rendered
#                       block that says "N/A" trains the reader to skip the heading,
#                       including on the instance that mattered (docs/guiding-principles.md
#                       § Reviewer Load). It also stops a fix being logged as a non-fix while
#                       still carrying a record.
#   eliminated-shape    every `Hypotheses Eliminated:` entry names the observation
#                       that killed it (`- <hypothesis> -> <observation>`). A
#                       discarded hypothesis is evidence; a discarded patch is not,
#                       and without the observation the list is the old
#                       fixes_attempted under a new name.
#   same-failure        a "fix" that is followed, on the very next iteration of the
#                       SAME loop, by the identical `Reproduction:` command failing
#                       again. Two logs can each individually pass the checks above — a real
#                       root cause, a real falsifying observation, a real fix — and
#                       still be exactly the guess-and-check this file exists to
#                       end: an attempt that is "different" from the last only in
#                       its prose, not in what it predicts, is not informed by the
#                       failure it claims to fix. This is caught by string equality
#                       on `Reproduction:` across consecutive iterations, not model
#                       judgment — Tier 0 once the fields exist. FAILING here means
#                       ESCALATE, not "re-dispatch once more": the loop already
#                       produced a complete-looking investigation and it was wrong,
#                       which is exactly the signal context/iron-law.md names as
#                       beyond the current context, not a reason to spend another
#                       attempt on it.
#   ceiling             no fix loop applied more fixes than its ceiling. Counted from the
#                       logs whose `Fix Applied: yes`, per loop:
#                         tdd-<phase>-iter-<N>.md  2 per phase whose `Trigger:` begins `verifier`
#                                                  (affected tests, full suite, build, lint and
#                                                  acceptance criteria share it), and 2 whose
#                                                  `Trigger:` begins `review finding` (standards
#                                                  or adversarial findings)
#                                                  3 whose `Trigger:` begins `CI repair` (a failing pull-request
#                                                  check, context/ci-repair.md; one fix per attempt, three
#                                                  attempts per PR. These logs are local, so the count that
#                                                  holds across clones and sessions is the one in git:
#                                                  scripts/ci-repair-gate.sh counts the repair commits' trailers)
#                       Each word is matched at the start of the value. A tdd- fix log whose
#                       Trigger begins with none of them fails: its ceiling cannot be told. Any other filename has no ceiling here. That
#                       includes a batch-<id>-iter-<N>.md log left by a build from before
#                       v16.3.4, when build Step 6 had its own batch loop with a ceiling of
#                       3; nothing writes or passes those logs now. These are
#                       the loop budgets the workflow ledger carried until ROADMAP.md Phase
#                       97, where the count came from entries the orchestrator wrote about
#                       itself; the logs are written per fix and gated above. A ceiling is
#                       a limit, not a target: context/iron-law.md escalates on what the
#                       investigation shows, usually well before it.
#
# Exit 0 = PASS, 1 = FAIL (prints every violation), 2 = usage/error.

set -uo pipefail

die() { printf 'investigation-guard: %s\n' "$1" >&2; exit 2; }

# A failing run records its check names for scripts/sparkle-findings.sh (lib/task-records.sh).
# shellcheck source=lib/task-records.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/task-records.sh"
FAIL_TEXT=""
trap '[ $? -eq 1 ] && tr_log_check_failure investigation-guard "$(dirname "$1")" "$FAIL_TEXT"' EXIT

[ $# -gt 0 ] || die "usage: investigation-guard.sh <iteration-log> [<iteration-log> ...]"

for arg in "$@"; do
  case "$arg" in
    -*) die "unknown flag '$arg' — this gate has no override flags" ;;
  esac
  [ -f "$arg" ] || die "log not found: $arg"
done

# parse_log <file> — every fact the checks need from one log, in ONE awk read.
# The checks used to re-read each log with a separate sed|head|sed pipeline per
# field, a grep per label and a grep per evasion test, then read it all again
# for same-failure — about 25 processes per log, on a gate the fix loop runs after every
# iteration, and on Git Bash (a platform this suite supports) process creation
# is the whole cost. Emits records separated by \037 (a non-whitespace IFS
# character, so an empty or tab-bearing value survives `read` intact):
#
#   DECL <n>              how many `Fix Applied:` lines there are
#   F    <label> <value>  the FIRST value of each label, trimmed
#   HAS  <label>          the label appears at all (omitted-when-no)
#   H    <entry>          one `Hypotheses Eliminated:` entry (eliminated-shape)
#
# A field's value is the text after `Label:`, trimmed. Empty when the label is
# absent, which is indistinguishable from present-but-blank ON PURPOSE: both
# mean nobody recorded anything, and root-cause, falsifiable and reproduced report them
# identically.
#
# A bold label may close its bold AFTER the colon (`**Fix Applied:** yes`, the
# more common markdown spelling) as well as before it (`**Fix Applied**: yes`).
# Only the second was stripped, so the first read as `** yes`, failed fix-declared's
# yes|no test, and hard-failed a correctly-recorded log on a gate with no
# override (bug hunt 2026-09-27, BUG-72).
#
# `[*]*` rather than `\*{0,2}` or `[*]?[*]?`: interval expressions are missing
# from older mawk (the default awk on Debian/Ubuntu), and mawk does not match a
# run of `?`-quantified atoms leftmost-longest, so `[*]?[*]?` left one `*` of
# `**Fix Applied:**` behind. Tolerating a third asterisk costs nothing.
parse_log() {
  awk '
    BEGIN {
      nl = split("Fix Applied|Root Cause|Falsifying Observation|Reproduction|Trigger", LBL, "|")
    }
    {
      if ($0 ~ /^[[:space:]]*[*]*Fix Applied[*]*:/) decl++
      for (i = 1; i <= nl; i++) {
        if ($0 !~ ("^[[:space:]]*[*]*" LBL[i] "[*]*:")) continue
        has[i] = 1
        if (i in val) continue
        v = $0
        sub("^[[:space:]]*[*]*" LBL[i] "[*]*:[*]*[[:space:]]*", "", v)
        sub(/[[:space:]]+$/, "", v)
        val[i] = v
      }
    }
    /^[[:space:]]*[*]*Hypotheses Eliminated[*]*:/ { inlist = 1; next }
    !inlist { next }
    /^[[:space:]]*$/ { inlist = 0; next }
    /^[[:space:]]*[-*][[:space:]]/ { e = $0; sub(/^[[:space:]]*[-*][[:space:]]+/, "", e); print "H\037" e; next }
    { inlist = 0 }
    END {
      print "DECL\037" decl + 0
      for (i = 1; i <= nl; i++) {
        if (i in val) print "F\037" LBL[i] "\037" val[i]
        if (has[i]) print "HAS\037" LBL[i]
      }
    }
  ' "$1"
}

# An evasion is a whole-value match only. "unknown ordering in the fixture map"
# is a real root cause that happens to start with the word; rejecting it would
# teach the agent to pad the field rather than fill it.
EVASIVE_RE='^(n/?a|none|unknown|tbd|todo|see above|see log|-+|\.+|\?+)$'
# The value is tested whole, after surrounding `*`, backticks and quotes and a
# trailing `.`, `!` or `,` are dropped: `Root Cause: N/A.` and `TBD.` used to pass
# (bug hunt 2026-11-06, BUG-115). A real cause that ends in a full stop is still
# a real cause, so only the whole value counts.
is_evasive() {
  local rc=1 v="$1"
  v=$(printf '%s' "$v" | sed -E 's/^[*`"'"'"'[:space:]]+//; s/[*`"'"'"'[:space:]]+$//; s/[.!,]+$//; s/[*`"'"'"'[:space:]]+$//')
  [ -n "$v" ] || v="$1"
  shopt -s nocasematch
  [[ $v =~ $EVASIVE_RE ]] && rc=0
  shopt -u nocasematch
  return "$rc"
}

printf 'investigation-guard: %s iteration log(s)\n' "$#"

violations=0
report() { violations=$((violations + 1)); printf '  %s\n' "$1"; FAIL_TEXT="$FAIL_TEXT
$1"; }

same_failure_input=""
declare -A LOOP_FIXES=() LOOP_CEILING=()
for log in "$@"; do
  declared=0; applied=""; cause=""; falsifier=""; repro=""; trigger=""; has_cause=0; has_falsifier=0; has_repro=0
  entries=()
  while IFS=$'\037' read -r kind a b; do
    case "$kind" in
      DECL) declared="$a" ;;
      F)
        case "$a" in
          "Fix Applied") applied="$b" ;;
          "Root Cause") cause="$b" ;;
          "Falsifying Observation") falsifier="$b" ;;
          "Reproduction") repro="$b" ;;
          "Trigger") trigger="$b" ;;
        esac ;;
      HAS)
        case "$a" in
          "Root Cause") has_cause=1 ;;
          "Falsifying Observation") has_falsifier=1 ;;
          "Reproduction") has_repro=1 ;;
        esac ;;
      H) entries+=("$a${b:+$'\037'$b}") ;;
    esac
  done < <(parse_log "$log")

  # same-failure rows are built for EVERY log, whatever the per-log checks below conclude.
  base="${log##*/}"
  if [[ $base =~ -iter-([0-9]+)\.md$ ]]; then
    n="${BASH_REMATCH[1]}"
    key="${base:0:${#base}-${#BASH_REMATCH[0]}}"
    # 10# forces base 10: bash's printf reads a zero-padded argument as octal,
    # so `08`/`09` errored to stderr, collapsed to 0, and sorted before every
    # earlier iteration — same-failure then named the wrong iteration as the offender
    # (BUG-11, ROADMAP.md Phase 54).
    same_failure_input+=$(printf '%s\037%05d\037%s\037%s\037%s' "$key" "$((10#$n))" "$applied" "$repro" "$log")$'\n'

    # The ceiling counts applied fixes per loop. Which loop a tdd- log belongs to is its
    # Trigger, because the verifier's and the review's fixes both write tdd-<phase> logs.
    if [ "$applied" = "yes" ]; then
      loop=""
      case "$key" in
        tdd-*)
          case "$trigger" in
            verifier|"verifier "*) loop="$key (verifier)"; LOOP_CEILING[$loop]=2 ;;
            "review finding"*) loop="$key (review finding)"; LOOP_CEILING[$loop]=2 ;;
            "CI repair"*) loop="$key (CI repair)"; LOOP_CEILING[$loop]=3 ;;
            *) report "ceiling: $log applied a fix but its 'Trigger:' begins with none of verifier, review finding or CI repair, so its loop's ceiling cannot be told" ;;
          esac ;;
      esac
      [ -n "$loop" ] && LOOP_FIXES[$loop]=$(( ${LOOP_FIXES[$loop]:-0} + 1 ))
    fi
  fi

  if [ "$declared" -eq 0 ]; then
    report "fix-declared: $log has no 'Fix Applied: yes|no' line"
    continue
  fi
  if [ "$declared" -gt 1 ]; then
    report "fix-declared: $log has $declared 'Fix Applied:' lines, expected exactly 1"
    continue
  fi

  case "$applied" in
    yes|no) ;;
    *) report "fix-declared: $log has 'Fix Applied: $applied' — expected yes or no"
       continue ;;
  esac

  if [ "$applied" = "yes" ]; then
    [ -n "$cause" ]     || report "root-cause: $log applied a fix with no 'Root Cause:'"
    [ -n "$falsifier" ] || report "falsifiable: $log applied a fix with no 'Falsifying Observation:'"
    [ -n "$repro" ]     || report "reproduced: $log applied a fix with no 'Reproduction:'"
    if [ -n "$cause" ] && is_evasive "$cause"; then
      report "not-evasive: $log 'Root Cause: $cause' records no cause"
    fi
    if [ -n "$falsifier" ] && is_evasive "$falsifier"; then
      report "not-evasive: $log 'Falsifying Observation: $falsifier' names no observation"
    fi
    if [ -n "$repro" ] && is_evasive "$repro"; then
      report "not-evasive: $log 'Reproduction: $repro' names no command"
    fi
  else
    [ "$has_cause" -eq 1 ] &&
      report "omitted-when-no: $log declares no fix but carries 'Root Cause:' — omit the field, do not fill it"
    [ "$has_falsifier" -eq 1 ] &&
      report "omitted-when-no: $log declares no fix but carries 'Falsifying Observation:' — omit the field, do not fill it"
    [ "$has_repro" -eq 1 ] &&
      report "omitted-when-no: $log declares no fix but carries 'Reproduction:' — omit the field, do not fill it"
  fi

  # eliminated-shape reads only the list's own block: entries stop at the next label or blank
  # line, so an unrelated bullet later in the log is not judged as a hypothesis.
  for entry in ${entries[@]+"${entries[@]}"}; do
    case "$entry" in
      *'->'*|*'→'*) ;;
      *) report "eliminated-shape: $log entry '$entry' names no eliminating observation (use '- <hypothesis> -> <observation>')" ;;
    esac
  done
done

# same-failure — group logs by loop (filename minus its trailing
# -iter-<N>.md), order by N, and compare each Fix-Applied:yes log's
# Reproduction against the very next iteration's. A log whose filename does
# not carry -iter-<N>.md is skipped here (same-failure needs the ordering; the checks above
# already judged its own content regardless of naming).
# \037-separated and byte-order sorted: a TAB is IFS whitespace, so an empty
# Fix Applied or Reproduction collapsed into its neighbour and shifted every
# field after it, and a locale collation that ignores control characters can
# interleave two loops whose names share a prefix.
same_failure_rows=$(printf '%s' "$same_failure_input" | LC_ALL=C sort)

prev_key="" prev_applied="" prev_repro=""
if [ -n "$same_failure_rows" ]; then
  while IFS=$'\037' read -r key n applied repro log; do
    if [ "$key" = "$prev_key" ] && [ "$prev_applied" = "yes" ] &&
       [ -n "$prev_repro" ] && [ "$repro" = "$prev_repro" ]; then
      report "same-failure: $log reproduces the identical failure ($repro) the previous iteration already claimed to fix — escalate, do not retry"
    fi
    prev_key="$key"; prev_applied="$applied"; prev_repro="$repro"
  done <<< "$same_failure_rows"
fi

for loop in "${!LOOP_FIXES[@]}"; do
  if [ "${LOOP_FIXES[$loop]}" -gt "${LOOP_CEILING[$loop]}" ]; then
    report "ceiling: $loop applied ${LOOP_FIXES[$loop]} fixes, over its ceiling of ${LOOP_CEILING[$loop]} — escalate to a human"
  fi
done

if [ "$violations" -gt 0 ]; then
  printf 'investigation-guard: FAIL (%s violation(s) across %s log(s))\n' "$violations" "$#"
  exit 1
fi
printf 'investigation-guard: PASS (%s log(s))\n' "$#"
exit 0
