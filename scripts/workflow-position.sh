#!/usr/bin/env bash
# The GPS query: where one work item is on the workflow graph, and what happens
# next (docs/workflow-graph-design.md §3b).
#
# This is what replaced `/sparkle:go`'s hand-maintained five-row routing table.
# The table's own line said "if a future command changes a status token, update
# this table in lockstep" — a hand-maintained mirror of machine-readable truth.
# Guidance now comes from the graph plus the item's own ledger, so there is no
# second copy to keep in step.
#
# Usage:
#   workflow-position.sh <task-file> [--graph <file>] [--mode <mode>]
#
#   report     (default) the GPS answer: where you are, what to do, what's left
#   next       the node id to enter next            (for scripting)
#   command    the slash command that performs it, empty if a fork decides first
#   remaining  every node from here to the end      (the full route, on request)
#   on-fail    where the current gate routes on failure
#
# Exit 0 = answered, 1 = no answer available, 2 = usage/error.
# Read-only: it never writes to the task file.

set -o pipefail

HERE=$(cd "$(dirname "$0")" 2>/dev/null && pwd) || { echo "workflow-position: cannot resolve script dir" >&2; exit 2; }
ROOT=$(cd "$HERE/.." 2>/dev/null && pwd)         || { echo "workflow-position: cannot resolve repo root" >&2; exit 2; }

ITEM=""
GRAPH="$ROOT/graph/workflow-graph.yaml"
MODE="report"

usage() { echo "usage: workflow-position.sh <task-file> [--graph <file>] [--mode report|next|command|remaining|on-fail]" >&2; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --graph) [ $# -ge 2 ] || usage; GRAPH="$2"; shift 2 ;;
    --mode)  [ $# -ge 2 ] || usage; MODE="$2";  shift 2 ;;
    -*)      echo "workflow-position: unknown flag '$1'" >&2; usage ;;
    *)       [ -z "$ITEM" ] || usage; ITEM="$1"; shift ;;
  esac
done

case "$MODE" in
  report|next|command|remaining|on-fail) ;;
  *) echo "workflow-position: unknown mode '$MODE'" >&2; usage ;;
esac

[ -n "$ITEM" ]  || usage
[ -f "$ITEM" ]  || { echo "workflow-position: no such file: $ITEM" >&2; exit 2; }
[ -f "$GRAPH" ] || { echo "workflow-position: no graph file at $GRAPH" >&2; exit 2; }

GPARSE="$HERE/lib/graph-parse.awk"
LPARSE="$HERE/lib/ledger-parse.awk"
POS="$HERE/lib/position.awk"
for f in "$GPARSE" "$LPARSE" "$POS"; do
  [ -f "$f" ] || { echo "workflow-position: missing $f" >&2; exit 2; }
done

# Same extraction as provenance-validator.sh: the fenced yaml under the
# `## Workflow Provenance` heading, or the whole file if it has no heading.
extract() {
  if grep -q '^## Workflow Provenance' "$1"; then
    awk '
      /^## Workflow Provenance/ { seeking = 1; next }
      seeking && /^```/         { seeking = 0; inblock = 1; next }
      inblock && /^```/         { inblock = 0; done = 1; next }
      inblock                   { print }
      /^## / && done            { exit }
    ' "$1"
  else
    cat "$1"
  fi
}

LEDGER=$(extract "$ITEM")

# Position is guidance, not a gate. It reports from whatever the ledger says
# and leaves the judgement of whether that ledger is legal to
# provenance-validator.sh — the two must not disagree about who fails closed.
{
  awk -f "$GPARSE" "$GRAPH"                  | sed 's/^/G	/'
  printf '%s\n' "$LEDGER" | awk -f "$LPARSE" | sed 's/^/L	/'
} | awk -F'\t' \
      -v item="$(basename "$ITEM" .md)" \
      -v mode="$MODE" \
      -f "$POS"
