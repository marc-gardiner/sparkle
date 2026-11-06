#!/usr/bin/env bash
# How a task was done: the usage lines of its close-out (ROADMAP.md Phase 97).
#
# /sparkle:close runs this and pastes its output into the close-out's ## Metadata
# verbatim, so the numbers come from transcripts and Scout's graph, not from what
# the model remembers or estimates about itself. It prints:
#
#   - Models: <model ids that used tokens, most first>
#   - Tokens used: <n> (uncached input, cache read, cache write, output)
#   - Peak context: <the largest single context any agent reached>
#   - Scout estimate: <est_context_tokens> (peak context <ratio>x the estimate)
#   - Scout measured: <measured_tokens>
#   - Tokens source: <which sessions were counted, which were not found, and the limits>
#
# Scout's two numbers are read from the task's entry in <graph-file> with
# scripts/lib/scout-graph-parse.awk, the parser scout-graph-check.sh and
# scout-ready.sh use. Tokens are summed by templates/claude_telemetry.py --usage
# over the sessions hooks/dispatch-record.sh logged for the task, in
# <git common dir>/sparkle-dispatches.log, plus the session running this one.
#
# Limits, which the Tokens source line also states:
#   - One clone. The dispatch log is inside .git, and transcripts are on this
#     machine. A task two people worked on counts only this clone's sessions.
#   - A session that dispatched no agent for this task is not found. Every route
#     dispatches the TDD agent, so the sessions that wrote code are.
#   - A session that also worked on another task counts in full for both.
#   - This session counts up to the moment this runs; the transcript file is also
#     written asynchronously, so its last turn or two may be missing
#     (https://code.claude.com/docs/en/hooks, transcript_path).
#   - Transcripts age out after cleanupPeriodDays (30 by default), and their format
#     is internal to Claude Code (https://code.claude.com/docs/en/sessions). A
#     session whose transcript is gone is named under "not found".
#
# Usage:
#   closeout-usage.sh [--root <dir>] <slug> <graph-file>
#     --root <dir>  the repository or one of its worktrees (default: git top level of
#                   the current directory)
#
# Exit 0 = printed, 2 = usage error (including a slug the graph does not list).

set -uo pipefail

die() { printf 'closeout-usage: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT=""; SLUG=""; GRAPH=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root) [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the only flag is --root" ;;
    *) if [ -z "$SLUG" ]; then SLUG="$1"; elif [ -z "$GRAPH" ]; then GRAPH="$1"; else die "too many arguments"; fi; shift ;;
  esac
done
[ -n "$SLUG" ] && [ -n "$GRAPH" ] || die "usage: closeout-usage.sh [--root <dir>] <slug> <graph-file>"
[ -f "$GRAPH" ] || die "graph file not found: $GRAPH"
if [ -z "$ROOT" ]; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"
fi

declare -A VAL
idx=""
while IFS=$'\t' read -r kind a _ c d; do
  case "$kind" in
    NOFM) die "no frontmatter in $GRAPH" ;;
    BAD)  die "cannot read line $a of $GRAPH — run scripts/scout-graph-check.sh" ;;
    F)    VAL[$a:$c]="$d"; [ "$c" = slug ] && [ "$d" = "$SLUG" ] && idx="$a" ;;
  esac
done < <(awk -f "$SCRIPT_DIR/lib/scout-graph-parse.awk" "$GRAPH")
[ -n "$idx" ] || die "task '$SLUG' is not in $GRAPH"
est="${VAL[$idx:est_context_tokens]:-}"
measured="${VAL[$idx:measured_tokens]:-}"

common=$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null) || die "not a git repository: $ROOT"
case "$common" in /*|[A-Za-z]:*) ;; *) common="$ROOT/$common" ;; esac

# The first interpreter that runs as Python 3. `command -v python3` alone picked the Windows Store
# alias, which prints "Python was not found" and exits 9009, so no usage line was written
# (bug hunt 2026-11-06, BUG-204). tests/mutants.sh chooses its interpreter the same way.
PY=""
for c in python3 python; do
  "$c" -c 'import sys; assert sys.version_info[0] == 3' </dev/null >/dev/null 2>&1 && { PY=$c; break; }
done
if [ -z "$PY" ]; then
  printf -- '- Models: unknown\n- Tokens used: unknown\n- Peak context: unknown\n'
  printf -- '- Scout estimate: %s\n- Scout measured: %s\n' "${est:--}" "${measured:--}"
  printf -- '- Tokens source: not measured; Python 3 was not found to read the transcripts.\n'
  exit 0
fi

"$PY" "$SCRIPT_DIR/../templates/claude_telemetry.py" --usage "$SLUG" \
  --dispatch-log "$common/sparkle-dispatches.log" --est "$est" --measured "$measured"
