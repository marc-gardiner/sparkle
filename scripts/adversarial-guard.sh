#!/usr/bin/env bash
# Deterministic presence gate on the proof behind every test the adversarial
# verifier keeps (ROADMAP.md Phase 61 — the bound on build-adversarial-verifier-agent).
#
# What it is for: an agent rewarded for finding test-coverage gaps will manufacture
# them. Phase 61's rule is that a test the verifier writes earns its place ONLY by
# failing against a mutant or a deliberately broken variant — otherwise it is
# discarded, not committed. This script does not judge whether a kept test is good;
# it checks that the clean-pass / variant-fail proof was recorded at all, which is
# the difference between a skipped proof being visible and being silent. Tier 2 on
# the determinism ladder: the model generates the proof, the script verifies one
# exists.
#
# The discipline is agents/build-adversarial-verifier-agent.md; this is its check.
# The dispatching session runs it at build's adversarial check, never the agent being checked — a gate
# the checked party runs on itself is not a gate (scripts/commit-guard.sh).
#
# Log format (one block per candidate test, blank-line separated):
#
#   CANDIDATE: <test name>
#   Technique: edge-case | fault-injection | contract | characterization   (optional; absent means edge-case)
#   Disposition: kept | discarded
#   Clean run: pass | fail            (the test against unmodified production code)
#   Variant run: fail (<what it killed>) | pass
#   Kept as: <path>                   (kept blocks only)
#
# A log with no candidate blocks is valid ONLY if it carries a line
# `NO CANDIDATES: <reason>` — a trivial or docs-only phase with nothing to attack.
#
# Usage: adversarial-guard.sh <log-file>
# There is deliberately NO override/skip flag, and no "no log is fine" path: being
# handed a missing or empty file exits 2 rather than printing PASS.
#
# Checks:
#   candidates          >= 1 `CANDIDATE:` block, OR a `NO CANDIDATES: <reason>` line
#   disposition         every block has `Disposition: kept|discarded`, and a
#                       `Technique:` from TECHNIQUES below if it has one
#   kept-clean          every kept block has `Clean run: pass`
#   kept-variant        every kept block has `Variant run: fail (<non-empty>)`
#   kept-path           every kept block has a non-empty `Kept as:` path
#   not-evasive         no field is a placeholder (N/A, TBD, unknown, ...)
#
# `Technique:` names the pass that wrote the candidate (ROADMAP.md Phase 87 Wave 1a).
# It is optional and defaults to edge-case, so a log written before the field
# existed passes unchanged. The guard adds no check for it beyond disposition's closed
# set: the clean-pass / variant-fail bound (kept-clean/kept-variant) is the same whichever pass
# produced the candidate. The count per technique is printed, never gated.
#
# Exit 0 = PASS, 1 = FAIL (prints every offending block), 2 = usage/error.

set -uo pipefail

LOG="${1:-}"

die() { printf 'adversarial-guard: %s\n' "$1" >&2; exit 2; }

# A failing run records its check names for scripts/sparkle-findings.sh (lib/task-records.sh).
# shellcheck source=lib/task-records.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/task-records.sh"
FAIL_TEXT=""
trap '[ $? -eq 1 ] && tr_log_check_failure adversarial-guard "$(dirname "$LOG")" "$FAIL_TEXT"' EXIT

case "$LOG" in
  -*) die "unknown flag '$LOG' — this gate has no override flags" ;;
  "") die "usage: adversarial-guard.sh <log-file>" ;;
esac
[ $# -eq 1 ] || die "expected exactly one argument (got $#)"
[ -f "$LOG" ] || die "log file not found: $LOG"

# Read once; strip CR so a log written on Windows does not fail every match.
TEXT=$(<"$LOG")
TEXT=${TEXT//$'\r'/}
[ -n "${TEXT//[[:space:]]/}" ] || die "log is empty — 'the verifier wrote no log' and 'the verifier attacked nothing' must not look alike"

fails=0
fail() { printf 'FAIL  %s: %s\n' "$1" "$2"; FAIL_TEXT="$FAIL_TEXT
FAIL  $1: $2"; fails=$((fails + 1)); }
pass() { printf 'ok    %s: %s\n' "$1" "$2"; }

# A placeholder standing in for a real value — matched as a whole token, so
# "unknown ordering in the fixture" (a real cause) does not trip it but a bare
# "unknown" does. Mirrors investigation-guard.sh's not-evasive.
PLACEHOLDER='n/?a|tbd|to-?do|unknown|tk|xxx'

# The passes that write candidates. The mutation pass writes none; it supplies
# mutants. scripts/adversarial-techniques.sh decides which of these run.
TECHNIQUES="edge-case fault-injection contract characterization"
declare -A tech_count

# --- candidates at least one candidate, or an explicit none ------------------------
cand_count=$(printf '%s\n' "$TEXT" | grep -c '^CANDIDATE:')
if [ "$cand_count" -eq 0 ]; then
  if printf '%s\n' "$TEXT" | grep -Eq '^NO CANDIDATES:[[:space:]]*[^[:space:]]'; then
    # The reason gets not-evasive's whole-value placeholder test: `NO CANDIDATES: n/a`
    # skips every block while saying nothing, and used to pass (bug hunt
    # 2026-11-06, BUG-111). Surrounding quotes, `*`, backticks and a trailing
    # full stop are not part of the value.
    if printf '%s\n' "$TEXT" | sed -nE 's/^NO CANDIDATES:[[:space:]]*//p' \
         | sed -E 's/[[:space:]]+$//; s/^[*`"'"'"'(]+//; s/[*`"'"'"').!,]+$//' \
         | grep -Eiqx "($PLACEHOLDER)|\.*"; then
      fail not-evasive "'NO CANDIDATES:' gives a placeholder (N/A / TBD / TODO / unknown / ...), not a reason"
      printf '\nVERDICT: FAIL (%d blocking)\n' "$fails"
      exit 1
    fi
    pass candidates "no candidates, reason recorded"
    printf '\nVERDICT: PASS (0 blocking)\n'
    exit 0
  fi
  fail candidates "no CANDIDATE blocks and no 'NO CANDIDATES: <reason>' line"
  printf '\nVERDICT: FAIL (%d blocking)\n' "$fails"
  exit 1
fi
pass candidates "$cand_count candidate block(s)"

# --- walk each block -------------------------------------------------------
block=""
name=""
block_started=0
check_block() {
  # block_started distinguishes "no block has been seen yet" (the initial
  # call, before the first CANDIDATE: line, when name is also empty) from "a
  # block was seen but its CANDIDATE: line named nothing". Gating on
  # `[ -n "$name" ]` alone conflated the two: a bare `CANDIDATE:` line (no
  # name) skipped the per-block checks entirely for that block while candidates' count still
  # included it, so a kept test with a failed clean run and a passing variant
  # run — exactly what kept-clean/kept-variant exist to catch — reported a clean PASS as long
  # as its header line carried no name (bug hunt 2026-09-26, BUG-34).
  [ "$block_started" -eq 1 ] || return 0
  local label="${name:-<unnamed CANDIDATE block>}"
  local disp clean variant keptas tech
  tech=$(printf '%s\n' "$block"    | sed -n 's/^Technique:[[:space:]]*//p'   | head -n1 | tr 'A-Z' 'a-z' | tr -d '[:space:]')
  [ -n "$tech" ] || tech=edge-case
  case " $TECHNIQUES " in
    *" $tech "*) tech_count[$tech]=$(( ${tech_count[$tech]:-0} + 1 )) ;;
    *) fail disposition "$label: Technique is '$tech', not one of: $TECHNIQUES" ;;
  esac
  disp=$(printf '%s\n' "$block"    | sed -n 's/^Disposition:[[:space:]]*//p' | head -n1 | tr 'A-Z' 'a-z' | tr -d '[:space:]')
  clean=$(printf '%s\n' "$block"   | sed -n 's/^Clean run:[[:space:]]*//p'   | head -n1)
  variant=$(printf '%s\n' "$block" | sed -n 's/^Variant run:[[:space:]]*//p' | head -n1)
  keptas=$(printf '%s\n' "$block"  | sed -n 's/^Kept as:[[:space:]]*//p'     | head -n1)

  case "$disp" in
    kept|discarded) ;;
    *) fail disposition "$label: Disposition is '${disp:-<missing>}', not kept|discarded" ;;
  esac

  if [ "$disp" = kept ]; then
    printf '%s\n' "$clean" | grep -qi '^pass' \
      || fail kept-clean "$label: kept, but 'Clean run:' is '${clean:-<missing>}' (must be pass)"
    # Must read: fail (<something with a real word in it>). An empty "()", a
    # bare "..." or "fail" alone all mean the kill was not described.
    if printf '%s\n' "$variant" | grep -qiE '^fail[[:space:]]*\([^)]*[A-Za-z0-9][^)]*\)'; then :; else
      fail kept-variant "$label: kept, but 'Variant run:' is '${variant:-<missing>}' (must be: fail (<what it killed>))"
    fi
    [ -n "${keptas//[[:space:]]/}" ] \
      || fail kept-path "$label: kept, but no 'Kept as:' path"
  fi

  # A label line whose VALUE is a placeholder — the whole value, or the whole
  # of a `fail (...)` kill description, so "Variant run: fail (TBD)" is caught.
  # A placeholder WORD inside a real value is not one: the old check matched
  # the token anywhere on the line, so `CANDIDATE: rejects unknown currency
  # code` — an edge-case test, exactly what this verifier writes — failed not-evasive,
  # as did any path under a `tk/` or `na/` directory. That contradicted the
  # header's own promise ("unknown ordering in the fixture" does not trip it)
  # on a gate with no override (bug hunt 2026-09-27, BUG-70).
  if printf '%s\n' "$block" \
       | sed -nE 's/^[A-Za-z][A-Za-z ]*:[[:space:]]*//p' \
       | sed -E 's/[[:space:]]+$//; s/^[Ff][Aa][Ii][Ll][[:space:]]*\((.*)\)$/\1/; s/^\((.*)\)$/\1/; s/^[[:space:]]+|[[:space:]]+$//g' \
       | grep -Eiqx "($PLACEHOLDER)"; then
    fail not-evasive "$label: a field carries a placeholder (N/A / TBD / TODO / unknown / ...)"
  fi
  # A value that is, or contains, a bare ellipsis.
  if printf '%s\n' "$block" | grep -Eq '^[A-Za-z][A-Za-z ]*:[[:space:]]*(\.\.\.|.*[[:space:]]\.\.\.([[:space:]]|$))'; then
    fail not-evasive "$label: a field is left as '...'"
  fi
}

while IFS= read -r line; do
  case "$line" in
    "CANDIDATE:"*)
      check_block
      name=${line#CANDIDATE:}
      name=${name# }
      block="$line"$'\n'
      block_started=1
      ;;
    *)
      [ "$block_started" -eq 1 ] && block+="$line"$'\n'
      ;;
  esac
done <<< "$TEXT"
check_block

[ "$fails" -eq 0 ] && pass kept-proof "every kept test carries its clean-pass / variant-fail proof"

tally=""
for t in $TECHNIQUES; do
  [ -n "${tech_count[$t]:-}" ] && tally+="${tally:+, }$t ${tech_count[$t]}"
done
printf 'info  techniques: %s\n' "${tally:-none}"

printf '\n'
if [ "$fails" -gt 0 ]; then
  printf 'VERDICT: FAIL (%d blocking)\n' "$fails"
  exit 1
fi
printf 'VERDICT: PASS (0 blocking)\n'
exit 0
