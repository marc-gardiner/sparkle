#!/usr/bin/env bash
# Structural gate for the Sparkle workflow graph (docs/workflow-graph-design.md §7).
#
# The graph is data, so its integrity is a script with an exit code rather than
# a convention someone remembers — the determinism ladder applied to Sparkle's
# own structure. Same class of check as scripts/commit-guard.sh, and it runs in
# tests/run.sh, so a graph that does not validate fails CI rather than failing a
# developer mid-run.
#
# What it catches, none of which is visible at runtime until it is too late:
#
#   G1  the file does not parse as the documented subset
#   G2  a node is missing a required field for its kind
#   G3  an unknown kind
#   G4  an id whose lane is undeclared, or whose suffix disagrees with its kind
#   G5  an edge pointing at a node that does not exist
#   G6  an unreachable node, or an entry point that is not a node. A gate's
#       failure edge counts as an arrival: a node a run can only reach by
#       failing a gate is reachable, not dead
#   G7  a cycle that is neither a declared loop back-edge nor a gate failure edge
#   G8  a loop with no `until` or no `budget` — an unbounded loop makes
#       "was this traversal legal?" unanswerable (design §3c)
#   G9  a gate with no failure edge — a GPS that cannot re-route is a map
#   G10 a fork/gate/loop that does not name the input class deciding it, so the
#       edge it takes could never be recorded, replayed, or skip-checked
#   G11 a field on a kind that has no use for it
#   G12 a `does` line that is not a usable road sign
#
# Usage: graph-validator.sh [graph-file]   (default: graph/workflow-graph.yaml)
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = PASS, 1 = FAIL (prints every violation), 2 = usage/error.

set -o pipefail

HERE=$(cd "$(dirname "$0")" 2>/dev/null && pwd) || { echo "graph-validator: cannot resolve script dir" >&2; exit 2; }
ROOT=$(cd "$HERE/.." 2>/dev/null && pwd)         || { echo "graph-validator: cannot resolve repo root" >&2; exit 2; }

GRAPH="${1:-$ROOT/graph/workflow-graph.yaml}"
PARSER="$HERE/lib/graph-parse.awk"
CHECKS="$HERE/lib/graph-validate.awk"

[ -f "$GRAPH" ]  || { echo "graph-validator: no graph file at $GRAPH" >&2; exit 2; }
[ -f "$PARSER" ] || { echo "graph-validator: missing parser at $PARSER" >&2; exit 2; }
[ -f "$CHECKS" ] || { echo "graph-validator: missing checks at $CHECKS" >&2; exit 2; }

awk -f "$PARSER" "$GRAPH" | awk -v graph="$GRAPH" -f "$CHECKS"
