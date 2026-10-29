#!/usr/bin/env bash
# Which task in Scout's graph is next (ROADMAP.md Phase 89).
#
# Reads a roadmap feature file's `tasks:` list and says, for each task, whether
# it is done, ready to start, or blocked. Git answers it; nothing records it:
#
#   done     its close-out document, .sparkle/completed/<slug>-closeout.md, is on
#            <ref>. That is what /sparkle:ship writes when the task lands. The name
#            is matched exactly: a prefix match would count `login` done the moment
#            `login-form` closed out.
#   ready    not done, and every task in its blocked_by is done.
#   blocked  not done, and some task in its blocked_by is not done.
#
# Usage:
#   scout-ready.sh [--root <dir>] [--ref <git-ref>] <graph-file>
#     --root <dir>   the repository (default: git top level of the current directory)
#     --ref <ref>    where close-out documents are read from (default: HEAD). Callers
#                    pass the metadata branch, since that is where completed state lives.
#
# Output, tab-separated, one line per task in file order:
#   <slug>  done|ready|blocked  route  <blocked-by slugs that are not done, comma-joined, or ->
# then one line:
#   next  <slug of the first ready task, or ->
#
# A query, not a gate: it does not validate the graph (scripts/scout-graph-check.sh
# does that). Exit 0 = answered, 2 = usage/error.

set -uo pipefail

die() { printf 'scout-ready: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT=""; REF="HEAD"; GRAPH=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root) [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --ref)  [ $# -ge 2 ] || die "--ref requires a git ref"; REF="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the flags are --root and --ref" ;;
    *) [ -z "$GRAPH" ] || die "one graph file only"; GRAPH="$1"; shift ;;
  esac
done
[ -n "$GRAPH" ] || die "usage: scout-ready.sh [--root <dir>] [--ref <git-ref>] <graph-file>"
[ -f "$GRAPH" ] || die "graph file not found: $GRAPH"
if [ -z "$ROOT" ]; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"
fi
git -C "$ROOT" rev-parse --verify --quiet "$REF^{commit}" >/dev/null || die "not a commit in $ROOT: $REF"

declare -A VAL
N=0
while IFS=$'\t' read -r kind a _ c d; do
  case "$kind" in
    NOFM) die "no frontmatter in $GRAPH" ;;
    BAD)  die "cannot read line $a of $GRAPH — run scripts/scout-graph-check.sh" ;;
    F)    [ "$a" -gt "$N" ] && N="$a"; VAL[$a:$c]="$d" ;;
  esac
done < <(awk -f "$SCRIPT_DIR/lib/scout-graph-parse.awk" "$GRAPH")
[ "$N" -gt 0 ] || die "no tasks in $GRAPH"

# Close-out documents on REF, as bare file names.
declare -A DONE
completed=$(git -C "$ROOT" ls-tree --name-only "$REF" .sparkle/completed/ 2>/dev/null | sed 's#.*/##')
for ((i = 1; i <= N; i++)); do
  s="${VAL[$i:slug]:-}"
  [ -n "$s" ] || continue
  while IFS= read -r name; do
    [ "$name" = "$s-closeout.md" ] && DONE[$s]=1
  done <<< "$completed"
done

next="-"
for ((i = 1; i <= N; i++)); do
  s="${VAL[$i:slug]:-task-$i}"
  route="${VAL[$i:route]:--}"
  if [ -n "${DONE[$s]+x}" ]; then
    printf '%s\tdone\t%s\t-\n' "$s" "$route"
    continue
  fi
  waiting=""
  deps="${VAL[$i:blocked_by]:-[]}"
  deps="${deps#[}"; deps="${deps%]}"
  IFS=',' read -r -a dep_list <<< "$deps"
  for dep in "${dep_list[@]}"; do
    dep="${dep#"${dep%%[![:space:]]*}"}"; dep="${dep%"${dep##*[![:space:]]}"}"
    [ -n "$dep" ] || continue
    [ -n "${DONE[$dep]+x}" ] || waiting="${waiting:+$waiting,}$dep"
  done
  if [ -z "$waiting" ]; then
    printf '%s\tready\t%s\t-\n' "$s" "$route"
    [ "$next" = "-" ] && next="$s"
  else
    printf '%s\tblocked\t%s\t%s\n' "$s" "$route" "$waiting"
  fi
done
printf 'next\t%s\n' "$next"
exit 0
