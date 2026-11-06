#!/usr/bin/env bash
# Did Scout's approved graph drop <step> for <slug>, and why?
#
# Usage: step-dropped.sh <worktree> <slug> <step> [ref]
#
#   Exit 0  <step> is dropped; prints its reason (one line)
#   Exit 1  it is not: the task keeps the step, no graph has an entry for the task, or the
#           entry names the step with no reason. The step is owed.
#   Exit 2  usage error
#
# /sparkle:close (phase-gates.md, close check 2) and /sparkle:verify (Step 0.2) ask this
# about `verify`. The answer comes only from Scout's graph, wherever it is (the metadata
# branch, then the chore/sparkle-admin tip; never the checked commit's own tree, which the
# task branch could have rewritten -- bug hunt 2026-11-06, BUG-104), never from a line
# in the task file: a human approved the graph (scripts/scout-graph-check.sh makes a
# dropped `verify` need that approval), while a task-file line is whatever was last typed
# there. There is no flag to say "treat it as dropped".
#
# ROADMAP.md Phase 101. The lookup is scripts/lib/approved-graph.sh, shared with C6.

set -o pipefail

if [ "$#" -lt 3 ] || [ "$#" -gt 4 ]; then
  echo "step-dropped: usage: step-dropped.sh <worktree> <slug> <step> [ref]" >&2; exit 2
fi
# shellcheck disable=SC2034  # WT is read by lib/approved-graph.sh, sourced below
WT="$1"; slug="$2"; step="$3"; REF="${4:-HEAD}"
case "$slug" in ""|*[!a-z0-9-]*) echo "step-dropped: '$slug' is not a task slug (a-z, 0-9 and -)" >&2; exit 2 ;; esac
case "$step" in ""|-*|*[!a-z-]*) echo "step-dropped: '$step' is not a step name" >&2; exit 2 ;; esac
case "$REF" in -*) echo "step-dropped: '$REF' is not a ref (no flags: this script has none)" >&2; exit 2 ;; esac

# shellcheck source=lib/approved-graph.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/approved-graph.sh"

feature=$(ag_task_feature "$slug") || exit 1
dropped=$(ag_approved_field "$slug" "$feature" dropped) || exit 1
printf '%s' "$dropped" | ag_reason_of "$step"
