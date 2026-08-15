#!/usr/bin/env bash
# Checks that a work item's path through the workflow graph was legal, and
# answers whether the next step it wants to take is (docs/workflow-graph-design.md
# §3c, §3d).
#
# Two jobs, one body of parsing:
#
#   validate       adjacency, justified skip, completeness, conformance to the
#                  committed itinerary, loop budgets, deviation approval
#   --can-enter    the transition check — the PRIMARY enforcement. A node
#                  cannot be entered unless the itinerary permits it next, so
#                  writing the provenance entry IS the gate, and it fails
#                  closed. hooks/workflow-transition-guard.sh is the backstop
#                  for work that bypasses the transition entirely; neither
#                  substitutes for the other.
#
# The ledger is read from a task file's `## Workflow Provenance` section (the
# fenced yaml block under that heading), or from a bare .yaml file, which is
# what the tests use.
#
# Usage:
#   provenance-validator.sh <task-file> [--graph <file>] [--require-complete]
#   provenance-validator.sh <task-file> --can-enter <node-id>
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = PASS / PERMIT, 1 = FAIL / REFUSE, 2 = usage/error.

set -o pipefail

HERE=$(cd "$(dirname "$0")" 2>/dev/null && pwd) || { echo "provenance-validator: cannot resolve script dir" >&2; exit 2; }
ROOT=$(cd "$HERE/.." 2>/dev/null && pwd)         || { echo "provenance-validator: cannot resolve repo root" >&2; exit 2; }

ITEM=""
GRAPH="$ROOT/graph/workflow-graph.yaml"
REQUIRE_COMPLETE=""
CAN_ENTER=""

usage() { echo "usage: provenance-validator.sh <task-file> [--graph <file>] [--require-complete] [--can-enter <node-id>]" >&2; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --graph)            [ $# -ge 2 ] || usage; GRAPH="$2"; shift 2 ;;
    --require-complete) REQUIRE_COMPLETE=1; shift ;;
    --can-enter)        [ $# -ge 2 ] || usage; CAN_ENTER="$2"; shift 2 ;;
    -*)                 echo "provenance-validator: unknown flag '$1'" >&2; usage ;;
    *)                  [ -z "$ITEM" ] || { echo "provenance-validator: more than one task file given" >&2; usage; }
                        ITEM="$1"; shift ;;
  esac
done

[ -n "$ITEM" ] || usage
[ -f "$ITEM" ]  || { echo "provenance-validator: no such file: $ITEM" >&2; exit 2; }
[ -f "$GRAPH" ] || { echo "provenance-validator: no graph file at $GRAPH" >&2; exit 2; }

GPARSE="$HERE/lib/graph-parse.awk"
LPARSE="$HERE/lib/ledger-parse.awk"
CHECKS="$HERE/lib/provenance-validate.awk"
for f in "$GPARSE" "$LPARSE" "$CHECKS"; do
  [ -f "$f" ] || { echo "provenance-validator: missing $f" >&2; exit 2; }
done

# Pull the ledger out of a task file. A file with no `## Workflow Provenance`
# heading is treated as a bare ledger — that is how the tests and any future
# tooling feed one in directly.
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

# An empty ledger is a legitimate state (the item has not started), but an
# empty EXTRACTION from a file that claims to have the section is not.
if [ -z "$LEDGER" ] && grep -q '^## Workflow Provenance' "$ITEM"; then
  echo "provenance-validator: $ITEM has a '## Workflow Provenance' section but no fenced yaml block in it" >&2
  exit 2
fi

{
  awk -f "$GPARSE" "$GRAPH"          | sed 's/^/G	/'
  printf '%s\n' "$LEDGER" | awk -f "$LPARSE" | sed 's/^/L	/'
} | awk -F'\t' \
      -v item="$(basename "$ITEM")" \
      -v require_complete="$REQUIRE_COMPLETE" \
      -v can_enter="$CAN_ENTER" \
      -f "$CHECKS"
