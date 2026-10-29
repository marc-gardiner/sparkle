#!/usr/bin/env bash
# Every built phase has its evidence and a human's approval (ROADMAP.md Phase 97).
#
# Before /sparkle:build starts a phase, and before /sparkle:reflect starts, read the
# task file and require, for every phase ticked in `## Implementation Roadmap` →
# `### Phases`:
#
#   A1 evidence   a block for it in `## Trust Ledger`. The block is the record that the
#                 verifier, standards and adversarial steps ran on that phase (written
#                 by the build orchestrator at Step 10). A ticked phase with no block is
#                 a phase whose evidence nobody can show.
#   A2 approved   every Trust Ledger block's `phase_gate` verdict is `approved`. The
#                 verdict is the human's answer at the phase gate (commands/build.md
#                 Step 5). `pending` means nobody has answered; `changes-requested`
#                 means the answer was no. Both block, and each is named, because the
#                 next action differs.
#   A3 all built  (--all-built only, for reflection) the phase list is non-empty and
#                 every phase is ticked.
#
# Until ROADMAP.md Phase 97 the workflow ledger enforced this order: the next phase
# could not be entered until the phase gate closed. That record goes; these facts are
# already in the task file for their own reasons, so the check needs no new record.
#
# A task file with no `## Implementation Roadmap` (a fast task, commands/task.md Step
# 4.2) has no phases and passes here. Whether a fast task's change was made is a git
# question the caller answers (a commit on the branch outside .sparkle/).
#
# The Trust Ledger's own example block (`- phase: [N]`) is not a phase: only a numeric
# `phase:` counts. Only `### Phases` lines of the form `- [x] Phase <N>` are phases;
# the New Source Files checkboxes are not.
#
# Usage:
#   phase-approval-check.sh <task-file> [--all-built]
#
# There is deliberately NO override flag (same convention as scripts/commit-guard.sh).
# Exit 0 = PASS, 1 = FAIL (prints every violation), 2 = usage/error.

set -uo pipefail

die() { printf 'phase-approval-check: %s\n' "$1" >&2; exit 2; }

TASK=""; ALL_BUILT=0
for arg in "$@"; do
  case "$arg" in
    --all-built) ALL_BUILT=1 ;;
    -*) die "unknown flag '$arg' — the only flag is --all-built; there is no override" ;;
    *) [ -z "$TASK" ] || die "one task file only"; TASK="$arg" ;;
  esac
done
[ -n "$TASK" ] || die "usage: phase-approval-check.sh <task-file> [--all-built]"
[ -f "$TASK" ] || die "task file not found: $TASK"

# One read. Emits:
#   ROADMAP                the file has an `## Implementation Roadmap` section
#   P <n> <ticked 0|1>     one `### Phases` line
#   B <n>                  a Trust Ledger block for phase <n>
#   V <n> <verdict>        that block's phase_gate verdict (empty when it has none)
parsed=$(awk '
  { sub(/\r$/, "") }
  /^## / {
    sec = $0; sub(/^## +/, "", sec); sub(/[[:space:]]+$/, "", sec)
    sub3 = ""
    if (sec == "Implementation Roadmap") print "ROADMAP"
    next
  }
  /^### / { sub3 = $0; sub(/^### +/, "", sub3); sub(/[[:space:]]+$/, "", sub3); next }
  sec == "Implementation Roadmap" && sub3 == "Phases" && /^[[:space:]]*[-*] \[[ xX]\] Phase [0-9]+/ {
    t = ($0 ~ /\[[xX]\]/) ? 1 : 0
    n = $0; sub(/^.*\] Phase /, "", n); sub(/[^0-9].*$/, "", n)
    print "P\t" n "\t" t
    next
  }
  sec == "Trust Ledger" && /^[[:space:]]*-[[:space:]]+phase:/ {
    v = $0; sub(/^[^:]*:[[:space:]]*/, "", v); sub(/[[:space:]]*(#.*)?$/, "", v)
    cur = (v ~ /^[0-9]+$/) ? v : ""
    if (cur != "") print "B\t" cur
    next
  }
  sec == "Trust Ledger" && cur != "" && /^[[:space:]]*phase_gate:/ {
    v = $0
    if (match(v, /verdict:[[:space:]]*"?[a-z-]+/)) {
      v = substr(v, RSTART, RLENGTH); sub(/^verdict:[[:space:]]*"?/, "", v)
    } else v = ""
    print "V\t" cur "\t" v
  }
' "$TASK")

has_roadmap=0
declare -A TICKED=() BLOCK=() VERDICT=()
ORDER=()
while IFS=$'\t' read -r kind a b; do
  case "$kind" in
    ROADMAP) has_roadmap=1 ;;
    P) ORDER+=("$a"); TICKED[$a]="$b" ;;
    B) BLOCK[$a]=1 ;;
    V) VERDICT[$a]="$b" ;;
  esac
done <<< "$parsed"

if [ "$has_roadmap" -eq 0 ]; then
  printf 'phase-approval-check: PASS — no Implementation Roadmap, so no phases to check (a fast task: its change is checked from git)\n'
  exit 0
fi

violations=0
report() { violations=$((violations + 1)); printf '  %s\n' "$1"; }

for n in ${ORDER[@]+"${ORDER[@]}"}; do
  if [ "${TICKED[$n]}" = "1" ]; then
    [ -n "${BLOCK[$n]+x}" ] || report "A1 evidence: phase $n is ticked built but has no Trust Ledger block — no record that its verifier, standards and adversarial steps ran"
  elif [ "$ALL_BUILT" -eq 1 ]; then
    report "A3 all-built: phase $n is not built yet — run /sparkle:build"
  fi
done

for n in "${!BLOCK[@]}"; do
  v="${VERDICT[$n]-}"
  if [ -z "${VERDICT[$n]+x}" ]; then
    report "A2 approved: phase $n's Trust Ledger block has no phase_gate line"
    continue
  fi
  case "$v" in
    approved) ;;
    pending) report "A2 approved: phase $n is pending its gate — nobody has approved it yet" ;;
    changes-requested) report "A2 approved: phase $n has changes-requested at its gate — make the change, then have its gate re-asked" ;;
    "") report "A2 approved: phase $n's phase_gate carries no verdict" ;;
    *) report "A2 approved: phase $n's phase_gate verdict is '$v' — expected approved" ;;
  esac
done

if [ "$ALL_BUILT" -eq 1 ] && [ "${#ORDER[@]}" -eq 0 ]; then
  report "A3 all-built: the Implementation Roadmap lists no phases"
fi

if [ "$violations" -gt 0 ]; then
  printf 'phase-approval-check: FAIL (%s violation(s)) in %s\n' "$violations" "$TASK"
  exit 1
fi
printf 'phase-approval-check: PASS (%s phase(s) listed) in %s\n' "${#ORDER[@]}" "$TASK"
exit 0
