#!/usr/bin/env bash
# Every built phase has its evidence and a human's approval (ROADMAP.md Phase 97).
#
# Before /sparkle:build starts a phase, and before /sparkle:reflect starts, read the
# task file and require, for every phase ticked in `## Implementation Roadmap` →
# `### Phases`:
#
#   A1 evidence   a block for it in `## Trust Ledger`. The block is the record that the
#                 verifier, standards and adversarial steps ran on that phase (written
#                 by the /sparkle:build session at Step 10). A ticked phase with no block is
#                 a phase whose evidence nobody can show.
#   A2 approved   every Trust Ledger block's `phase_gate` verdict is `approved`. The
#                 verdict is the human's answer at the phase gate (commands/build.md
#                 Step 12). `pending` means nobody has answered; `changes-requested`
#                 means the answer was no. Both block, and each is named, because the
#                 next action differs.
#   A3 all built  (--all-built only, for reflection) the phase list is non-empty and
#                 every phase is ticked.
#
# Until ROADMAP.md Phase 97 the workflow ledger enforced this order: the next phase
# could not be entered until the phase gate closed. That record goes; these facts are
# already in the task file for their own reasons, so the check needs no new record.
#
# A task file with no `## Implementation Roadmap` (a no-spec task, commands/task.md Step
# 4.2) has no phases and passes here. Whether a no-spec task's change was made is a git
# question the caller answers (a commit on the branch outside .sparkle/).
#
# What counts as a phase, and why the Trust Ledger's example block does not, is
# scripts/lib/task-phases.awk's to say.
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

# One read, through the parser scout-ready.sh's step column shares
# (scripts/lib/task-phases.awk lists what it emits).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
parsed=$(awk -f "$SCRIPT_DIR/lib/task-phases.awk" "$TASK")

has_roadmap=0
declare -A TICKED=() BLOCK=() VERDICT=()
ORDER=()
while IFS=$'\t' read -r kind a b _; do
  case "$kind" in
    ROADMAP) has_roadmap=1 ;;
    P) ORDER+=("$a"); TICKED[$a]="$b" ;;
    B) BLOCK[$a]=1 ;;
    V) VERDICT[$a]="$b" ;;
  esac
done <<< "$parsed"

if [ "$has_roadmap" -eq 0 ]; then
  printf 'phase-approval-check: PASS — no Implementation Roadmap, so no phases to check (a no-spec task: its change is checked from git)\n'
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
