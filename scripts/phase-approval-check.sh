#!/usr/bin/env bash
# Every built phase has its evidence and a human's approval (ROADMAP.md Phase 97).
#
# Before /sparkle:build starts a phase, and before /sparkle:reflect starts, read the
# task file and require, for every phase ticked in `## Implementation Roadmap` →
# `### Phases`:
#
#   A1 evidence   a block for it in `## Trust Ledger`. The block is the record that the
#                 verifier, standards and adversarial steps ran on that phase (written
#                 by the /sparkle:build session at its Sparkle-files update). A ticked phase with no block is
#                 a phase whose evidence nobody can show.
#   A2 approved   every Trust Ledger block's `phase_gate` verdict is `approved`. The
#                 verdict is the human's answer at the phase gate (commands/build.md
#                 § The phase gate). `pending` means nobody has answered; `changes-requested`
#                 means the answer was no. Both block, and each is named, because the
#                 next action differs.
#   A0 spec       (no Implementation Roadmap only) the approved graph drops `spec` for this
#                 task, with a reason; else the task owes a roadmap and has none.
#   A3 all built  (--all-built only, for reflection) the phase list is non-empty and
#                 every phase is ticked.
#
# Until ROADMAP.md Phase 97 the workflow ledger enforced this order: the next phase
# could not be entered until the phase gate closed. That record goes; these facts are
# already in the task file for their own reasons, so the check needs no new record.
#
# A task file with no `## Implementation Roadmap` has no phases. It passes only when Scout's
# approved graph says the task drops `spec` (a task /sparkle:build runs in one pass, with no
# phases): the graph is read through scripts/lib/approved-graph.sh from the repository the
# caller is in (or the task file's own, when it sits in one), by the `slug:` and `feature:` in
# the task file's frontmatter. A task file with no roadmap whose graph keeps `spec`, or whose
# graph cannot be read, FAILS (A0): the roadmap is missing from a task that owes one, and a
# model's own copy of `dropped:` is not proof. Whether a spec-dropped task's change was made
# is a git question the caller answers (a commit on the branch outside .sparkle/).
#
# What counts as a phase, and why the Trust Ledger's example block does not, is
# scripts/lib/task-phases.awk's to say.
#
# Usage:
#   phase-approval-check.sh <task-file> [--all-built]
#   phase-approval-check.sh --deviations <task-file>
#
# --deviations prints facts from the task file and checks nothing: how many phases are planned
# and built, and each gate answer that was `changes-requested`, with its note, from the
# `phase_gate:` lines (the current answer, and the `earlier` ones that /sparkle:build's phase gate keeps
# when a gate is asked again). No verdicts, no prose. /sparkle:close pastes the lines word for
# word at the top of the PR's `## Where it deviated`, and `pr-body-guard.sh --task` (B7) checks
# the body still carries them. Exit 0 when it printed, 2 on a usage or read error. The A0-A3
# checks above do not run, so it prints for a task whose gate has not passed.
#
# There is deliberately NO override flag (same convention as scripts/commit-guard.sh).
# Exit 0 = PASS, 1 = FAIL (prints every violation), 2 = usage/error.

set -uo pipefail

die() { printf 'phase-approval-check: %s\n' "$1" >&2; exit 2; }

TASK=""; ALL_BUILT=0; DEVIATIONS=0
for arg in "$@"; do
  case "$arg" in
    --all-built) ALL_BUILT=1 ;;
    --deviations) DEVIATIONS=1 ;;
    -*) die "unknown flag '$arg' — the flags are --all-built and --deviations; there is no override" ;;
    *) [ -z "$TASK" ] || die "one task file only"; TASK="$arg" ;;
  esac
done
[ -n "$TASK" ] || die "usage: phase-approval-check.sh <task-file> [--all-built] | --deviations <task-file>"
[ "$DEVIATIONS" -eq 0 ] || [ "$ALL_BUILT" -eq 0 ] || die "--deviations prints facts and takes no other flag"
[ -f "$TASK" ] || die "task file not found: $TASK"

# One read, through the parser scout-ready.sh's step column shares
# (scripts/lib/task-phases.awk lists what it emits).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
parsed=$(awk -f "$SCRIPT_DIR/lib/task-phases.awk" "$TASK")

# --deviations: the facts, from the task file alone. Each line starts "- " so a body pastes it as
# a list item. A gate answer is printed as the gate wrote it: the current `changes-requested`
# answer with its time and note, and every `earlier` one, oldest first.
if [ "$DEVIATIONS" -eq 1 ]; then
  planned=0 built=0
  while IFS=$'\t' read -r kind a b _; do
    if [ "$kind" = P ]; then planned=$((planned + 1)); [ "$b" = 1 ] && built=$((built + 1)); fi
  done <<< "$parsed"
  printf -- '- phases planned: %s\n- phases built: %s\n' "$planned" "$built"
  tr -d '\r' < "$TASK" | awk '
    /^## / { sec = $0; sub(/^## +/, "", sec); sub(/[[:space:]]+$/, "", sec); next }
    sec == "Trust Ledger" && /^[[:space:]]*-[[:space:]]+phase:/ {
      v = $0; sub(/^[^:]*:[[:space:]]*/, "", v); sub(/[[:space:]]*(#.*)?$/, "", v)
      cur = (v ~ /^[0-9]+$/) ? v : ""; next
    }
    sec == "Trust Ledger" && cur != "" && /^[[:space:]]*phase_gate:/ {
      line = $0
      if (match(line, /earlier:[[:space:]]*"[^"]*"/)) {
        e = substr(line, RSTART, RLENGTH); sub(/^earlier:[[:space:]]*"/, "", e); sub(/"$/, "", e)
        n = split(e, parts, /; /)
        for (i = 1; i <= n; i++) print "- phase " cur " gate: " parts[i]
        line = substr(line, 1, RSTART - 1)
      }
      if (match(line, /verdict:[[:space:]]*"?changes-requested/)) {
        at = ""; note = ""
        if (match(line, /[ ,{]at:[[:space:]]*[^,}"]+/)) { at = substr(line, RSTART, RLENGTH); sub(/^[ ,{]at:[[:space:]]*/, "", at); sub(/[[:space:]]+$/, "", at) }
        if (match(line, /note:[[:space:]]*"[^"]*"/)) { note = substr(line, RSTART, RLENGTH); sub(/^note:[[:space:]]*"/, "", note); sub(/"$/, "", note) }
        out = "- phase " cur " gate: changes-requested"
        if (at != "") out = out " at " at
        if (note != "") out = out ": " note
        print out
      }
    }'
  exit 0
fi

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
  # shellcheck source=lib/approved-graph.sh
  . "$SCRIPT_DIR/lib/approved-graph.sh"
  tf=$(tr -d '\r' < "$TASK")
  slug=$(printf '%s\n' "$tf" | ag_frontmatter_value slug)
  [ -n "$slug" ] || slug=$(basename "$TASK" .md)
  feature=$(printf '%s\n' "$tf" | ag_frontmatter_value feature)
  case "$slug" in ""|*[!a-z0-9-]*) slug="" ;; esac
  case "$feature" in ""|*[!a-z0-9-]*) feature="" ;; esac
  # The checkout to read the graph from: the caller's, else the task file's own.
  WT=$(git -C "$PWD" rev-parse --show-toplevel 2>/dev/null) \
    || WT=$(git -C "$(dirname "$TASK")" rev-parse --show-toplevel 2>/dev/null) || WT=""
  # shellcheck disable=SC2034  # read by approved-graph.sh
  REF=HEAD
  why="Scout's graph was not read (no slug or feature in the task file's frontmatter, or no repository to read it from)"
  if [ -n "$slug" ] && [ -n "$feature" ] && [ -n "$WT" ]; then
    dropped=$(ag_approved_field "$slug" "$feature" dropped); rc=$?
    if [ "$rc" -eq 0 ]; then
      if printf '%s' "$dropped" | ag_excused_steps | grep -qx spec; then
        printf 'phase-approval-check: PASS — no Implementation Roadmap, and Scout'"'"'s graph drops spec for %s, so there are no phases to check (its change is checked from git)\n' "$slug"
        exit 0
      fi
      why="Scout's graph keeps spec for $slug"
    elif [ "$rc" -eq 2 ]; then
      why="Scout's graph was not read: $(mb_why "$WT")"
    else
      why="Scout's graph has no entry for $slug in feature $feature"
    fi
  fi
  printf 'phase-approval-check: FAIL (1 violation(s)) in %s\n  A0 spec: no Implementation Roadmap, and %s — a task that keeps spec owes a roadmap before it is built\n' "$TASK" "$why"
  exit 1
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
