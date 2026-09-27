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
# The discipline itself is context/iron-law.md; this is its check. Consumers today
# are agents/build-batch-test-agent.md (build Step 6) and agents/build-tdd-agent.md
# (the fix loop re-entered from Steps 7 and 8).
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
# Checks (I-prefixed; C* is commit-guard's namespace and C4 is reserved there):
#   I1 fix-declared     exactly one `Fix Applied: yes|no` line per log
#   I2 root-cause       `Fix Applied: yes` carries a non-empty `Root Cause:`
#   I3 falsifiable      ... and a non-empty `Falsifying Observation:`
#   I7 reproduced       ... and a non-empty `Reproduction:` — the narrowest command that
#                       re-triggers the failure. Evidence first: an observation you cannot
#                       re-take is an anecdote, and a fix you cannot re-test is a hope.
#                       Numbered last because it was added after I1-I6 shipped; the record
#                       itself reads reproduce -> diagnose -> falsify.
#   I4 not-evasive      no field is a placeholder (N/A, TBD, unknown, ...)
#   I5 omitted-when-no  `Fix Applied: no` carries NONE of them — an always-rendered
#                       block that says "N/A" trains the reader to skip the heading,
#                       including on the instance that mattered (docs/guiding-principles.md
#                       Lens 4). It also stops a fix being logged as a non-fix while
#                       still carrying a record.
#   I6 eliminated-shape every `Hypotheses Eliminated:` entry names the observation
#                       that killed it (`- <hypothesis> -> <observation>`). A
#                       discarded hypothesis is evidence; a discarded patch is not,
#                       and without the observation the list is the old
#                       fixes_attempted under a new name.
#   I8 same-failure     a "fix" that is followed, on the very next iteration of the
#                       SAME loop, by the identical `Reproduction:` command failing
#                       again. Two logs can each individually pass I1-I7 — a real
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
#
# Exit 0 = PASS, 1 = FAIL (prints every violation), 2 = usage/error.

set -uo pipefail

die() { printf 'investigation-guard: %s\n' "$1" >&2; exit 2; }

[ $# -gt 0 ] || die "usage: investigation-guard.sh <iteration-log> [<iteration-log> ...]"

for arg in "$@"; do
  case "$arg" in
    -*) die "unknown flag '$arg' — this gate has no override flags" ;;
  esac
  [ -f "$arg" ] || die "log not found: $arg"
done

# field <file> <label> — the text after `Label:`, trimmed. Empty when the label
# is absent, which is indistinguishable from present-but-blank ON PURPOSE: both
# mean nobody recorded anything, and I2/I3/I7 report them identically.
#
# A bold label may close its bold AFTER the colon (`**Fix Applied:** yes`, the
# more common markdown spelling) as well as before it (`**Fix Applied**: yes`).
# Only the second was stripped, so the first read as `** yes`, failed I1's
# yes|no test, and hard-failed a correctly-recorded log on a gate with no
# override (bug hunt 2026-09-27, BUG-72).
field() {
  sed -n "s/^[[:space:]]*\*\{0,2\}$2\*\{0,2\}:\*\{0,2\}[[:space:]]*//p" "$1" | head -1 |
    sed -E 's/[[:space:]]+$//'
}

has_label() {
  grep -qE "^[[:space:]]*\*{0,2}$2\*{0,2}:" "$1"
}

# An evasion is a whole-value match only. "unknown ordering in the fixture map"
# is a real root cause that happens to start with the word; rejecting it would
# teach the agent to pad the field rather than fill it.
is_evasive() {
  printf '%s' "$1" | grep -qiE '^(n/?a|none|unknown|tbd|todo|see above|see log|-+|\.+|\?+)$'
}

printf 'investigation-guard: %s iteration log(s)\n' "$#"

violations=0
report() { violations=$((violations + 1)); printf '  %s\n' "$1"; }

for log in "$@"; do
  declared=$(grep -cE '^[[:space:]]*\*{0,2}Fix Applied\*{0,2}:' "$log")

  if [ "$declared" -eq 0 ]; then
    report "I1 fix-declared: $log has no 'Fix Applied: yes|no' line"
    continue
  fi
  if [ "$declared" -gt 1 ]; then
    report "I1 fix-declared: $log has $declared 'Fix Applied:' lines, expected exactly 1"
    continue
  fi

  applied=$(field "$log" "Fix Applied")
  case "$applied" in
    yes|no) ;;
    *) report "I1 fix-declared: $log has 'Fix Applied: $applied' — expected yes or no"
       continue ;;
  esac

  cause=$(field "$log" "Root Cause")
  falsifier=$(field "$log" "Falsifying Observation")
  repro=$(field "$log" "Reproduction")

  if [ "$applied" = "yes" ]; then
    [ -n "$cause" ]     || report "I2 root-cause: $log applied a fix with no 'Root Cause:'"
    [ -n "$falsifier" ] || report "I3 falsifiable: $log applied a fix with no 'Falsifying Observation:'"
    [ -n "$repro" ]     || report "I7 reproduced: $log applied a fix with no 'Reproduction:'"
    if [ -n "$cause" ] && is_evasive "$cause"; then
      report "I4 not-evasive: $log 'Root Cause: $cause' records no cause"
    fi
    if [ -n "$falsifier" ] && is_evasive "$falsifier"; then
      report "I4 not-evasive: $log 'Falsifying Observation: $falsifier' names no observation"
    fi
    if [ -n "$repro" ] && is_evasive "$repro"; then
      report "I4 not-evasive: $log 'Reproduction: $repro' names no command"
    fi
  else
    for label in "Root Cause" "Falsifying Observation" "Reproduction"; do
      has_label "$log" "$label" &&
        report "I5 omitted-when-no: $log declares no fix but carries '$label:' — omit the field, do not fill it"
    done
  fi

  # I6 reads only the list's own block: entries stop at the next label or blank
  # line, so an unrelated bullet later in the log is not judged as a hypothesis.
  while IFS= read -r entry; do
    case "$entry" in
      *'->'*|*'→'*) ;;
      *) report "I6 eliminated-shape: $log entry '$entry' names no eliminating observation (use '- <hypothesis> -> <observation>')" ;;
    esac
  done < <(awk '
    /^[[:space:]]*\*{0,2}Hypotheses Eliminated\*{0,2}:/ { inlist = 1; next }
    !inlist { next }
    /^[[:space:]]*$/ { inlist = 0; next }
    /^[[:space:]]*[-*][[:space:]]/ { sub(/^[[:space:]]*[-*][[:space:]]+/, ""); print; next }
    { inlist = 0 }
  ' "$log")
done

# I8 same-failure — group logs by loop (filename minus its trailing
# -iter-<N>.md), order by N, and compare each Fix-Applied:yes log's
# Reproduction against the very next iteration's. A log whose filename does
# not carry -iter-<N>.md is skipped here (I8 needs the ordering; I1-I7 above
# already judged its own content regardless of naming).
i8_rows=$(
  for log in "$@"; do
    base=$(basename "$log")
    n=$(printf '%s' "$base" | sed -nE 's/.*-iter-([0-9]+)\.md$/\1/p')
    [ -n "$n" ] || continue
    key=$(printf '%s' "$base" | sed -E 's/-iter-[0-9]+\.md$//')
    applied=$(field "$log" "Fix Applied")
    repro=$(field "$log" "Reproduction")
    # 10# forces base 10: bash's printf reads a zero-padded argument as octal,
    # so `08`/`09` errored to stderr, collapsed to 0, and sorted before every
    # earlier iteration — I8 then named the wrong iteration as the offender
    # (BUG-11, ROADMAP.md Phase 54).
    printf '%s\t%05d\t%s\t%s\t%s\n' "$key" "$((10#$n))" "$applied" "$repro" "$log"
  done | sort
)

prev_key="" prev_applied="" prev_repro=""
if [ -n "$i8_rows" ]; then
  while IFS=$'\t' read -r key n applied repro log; do
    if [ "$key" = "$prev_key" ] && [ "$prev_applied" = "yes" ] &&
       [ -n "$prev_repro" ] && [ "$repro" = "$prev_repro" ]; then
      report "I8 same-failure: $log reproduces the identical failure ($repro) the previous iteration already claimed to fix — escalate, do not retry"
    fi
    prev_key="$key"; prev_applied="$applied"; prev_repro="$repro"
  done <<< "$i8_rows"
fi

if [ "$violations" -gt 0 ]; then
  printf 'investigation-guard: FAIL (%s violation(s) across %s log(s))\n' "$violations" "$#"
  exit 1
fi
printf 'investigation-guard: PASS (%s log(s))\n' "$#"
exit 0
