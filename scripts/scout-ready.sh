#!/usr/bin/env bash
# The plan view: where every task in Scout's graph stands (ROADMAP.md Phases 89, 97).
#
# Reads a roadmap feature file's `tasks:` list and says, for each task, whether
# it is done, in progress, ready to start, or blocked. Git answers it; nothing
# records it:
#
#   done         its close-out document, .sparkle/completed/<slug>-closeout.md, is on
#                <ref>. That is what /sparkle:close writes when the task lands. The name
#                is matched exactly: a prefix match would count `login` done the moment
#                `login-form` closed out. Done wins over a branch that lingers.
#   in-progress  not done, and a task/<slug> or feature/<slug> branch exists, local or
#                on origin (a remote-tracking ref: this script does not fetch; the
#                caller's discovery step has). The route's own prefix is looked for
#                first: task/ for fast, feature/ for full. Local before origin.
#   ready        not done, no branch, and every task in its blocked_by is done.
#   blocked      not done, no branch, and some task in its blocked_by is not done.
#
# For an in-progress task it also says who owns it and which step it is at.
#
#   owner  the author of the branch's latest commit that is not on <base>
#          (context/discovery.md § Owner Attribution), shown by the team roster's
#          name when .sparkle/sparkle-config.md maps that email (read from the branch
#          tip, then from <ref>). A branch with no commits of its own shows the tip
#          author and says "(no branch commits yet)".
#   step   the command to run next, worked out from what is on the branch tip. The
#          first word is always the command; the rest says why. First rule that
#          matches wins:
#            full route
#              plan                         no task file, or no phase that is not
#                                           the template's placeholder
#              design                       an open design (## Creative Phases) and
#                                           no .sparkle/creative/<slug>-* document
#              build missing-evidence <n>   phase n is ticked with no Trust Ledger block
#              build gate <n>               phase n's phase_gate is not answered
#              build changes-requested <n>  phase n's gate answer was no
#              build phase <n>/<total>      phase n is the first not built
#              verify                       no .sparkle/reflection/<slug>-capture.md
#                                           (verify writes it last, once it passed or
#                                           was dropped with a reason)
#              close                        otherwise
#            fast route
#              task                         no commit in <base>..<branch> touches
#                                           anything outside .sparkle/
#              verify                       no capture
#              close                        otherwise
#          The phase rules read the task file with scripts/lib/task-phases.awk, the
#          parser scripts/phase-approval-check.sh uses, so the step named here and the
#          gate that command runs agree.
#
# For a done task it also says how the task was done, from its close-out on <ref>:
#
#   model   the close-out's `- Models:` line (most tokens first)
#   tokens  the first number on its `- Tokens used:` line
#
# Both come from scripts/closeout-usage.sh, which /sparkle:close runs. A close-out
# written before those lines, or one that says `unknown`, shows -.
#
# Usage:
#   scout-ready.sh [--root <dir>] [--ref <git-ref>] [--base <git-ref>] <graph-file>
#     --root <dir>   the repository (default: git top level of the current directory)
#     --ref <ref>    where close-out documents are read from (default: HEAD). Callers
#                    pass the metadata branch, since that is where completed state lives.
#     --base <ref>   what a branch's own commits are counted from, for its owner and the
#                    fast route's change check (default: --ref). Callers pass
#                    origin/<pr_target>; when that is the metadata branch, --ref covers it.
#
# Output, tab-separated, one line per task in file order:
#   <slug>  done|in-progress|ready|blocked  route  <blocked-by slugs not done, or ->
#           <branch or ->  <owner or ->  <step or ->  <model or ->  <tokens or ->
# Columns are only ever appended, so a reader of the first ones keeps working.
# then one line:
#   next  <slug of the first ready task, or ->
# An in-progress task is never `next`: somebody has started it.
#
# A query, not a gate: it does not validate the graph (scripts/scout-graph-check.sh
# does that). Exit 0 = answered, 2 = usage/error.

set -uo pipefail

die() { printf 'scout-ready: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT=""; REF="HEAD"; BASE=""; GRAPH=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root) [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --ref)  [ $# -ge 2 ] || die "--ref requires a git ref"; REF="$2"; shift 2 ;;
    --base) [ $# -ge 2 ] || die "--base requires a git ref"; BASE="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the flags are --root, --ref and --base" ;;
    *) [ -z "$GRAPH" ] || die "one graph file only"; GRAPH="$1"; shift ;;
  esac
done
[ -n "$GRAPH" ] || die "usage: scout-ready.sh [--root <dir>] [--ref <git-ref>] [--base <git-ref>] <graph-file>"
[ -f "$GRAPH" ] || die "graph file not found: $GRAPH"
if [ -z "$ROOT" ]; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"
fi
git -C "$ROOT" rev-parse --verify --quiet "$REF^{commit}" >/dev/null || die "not a commit in $ROOT: $REF"
[ -n "$BASE" ] || BASE="$REF"
git -C "$ROOT" rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || die "not a commit in $ROOT: $BASE"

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

# show_at <ref> <path> — the file's text at <ref>; exit 1 when it is not there.
# Not `git show <ref>:<path>`: Git Bash rewrites an argument shaped like
# `feature/x:.sparkle/y` as a Windows path list, and git then finds no such revision.
show_at() {
  local oid
  oid=$(git -C "$ROOT" ls-tree "$1" -- "$2" 2>/dev/null | awk '$2 == "blob" { print $3 }')
  [ -n "$oid" ] && git -C "$ROOT" cat-file blob "$oid"
}

# branch_of <slug> <route> — the task's branch, as a short ref name, or nothing.
branch_of() {
  local first=feature second=task p
  [ "$2" = fast ] && { first=task; second=feature; }
  for p in "$first" "$second"; do
    if git -C "$ROOT" rev-parse --verify --quiet "refs/heads/$p/$1" >/dev/null; then
      printf '%s' "$p/$1"; return
    fi
    if git -C "$ROOT" rev-parse --verify --quiet "refs/remotes/origin/$p/$1" >/dev/null; then
      printf '%s' "origin/$p/$1"; return
    fi
  done
}

# roster_name <branch> <email> — the team roster's name for <email>, or exit 1.
roster_name() {
  local at
  for at in "$1" "$REF"; do
    show_at "$at" .sparkle/sparkle-config.md | awk -v want="$2" '
      { sub(/\r$/, "") }
      /^team:[[:space:]]*$/ { in_team = 1; next }
      in_team && /^[^[:space:]]/ { in_team = 0 }
      in_team && /^[[:space:]]+[^#[:space:]][^:]*:[[:space:]]*[^[:space:]]/ {
        k = $0; sub(/^[[:space:]]+/, "", k); sub(/:.*$/, "", k)
        v = $0; sub(/^[^:]*:[[:space:]]*/, "", v); sub(/[[:space:]]*(#.*)?$/, "", v)
        if (tolower(k) == tolower(want)) { print v; found = 1; exit }
      }
      END { exit (found ? 0 : 1) }' && return 0
  done
  return 1
}

# owner_of <branch>
owner_of() {
  local line note="" name
  line=$(git -C "$ROOT" log -1 --format='%ae|%an' "$BASE..$1" 2>/dev/null)
  if [ -z "$line" ]; then
    line=$(git -C "$ROOT" log -1 --format='%ae|%an' "$1")
    note=" (no branch commits yet)"
  fi
  name=$(roster_name "$1" "${line%%|*}") || name="${line#*|}"
  printf '%s%s' "$name" "$note"
}

# step_of <slug> <route> <branch> — the rules are in the header, in the same order.
step_of() {
  local s="$1" route="$2" b="$3"
  if [ "$route" = fast ]; then
    if [ -z "$(git -C "$ROOT" log --format= --name-only "$BASE..$b" -- . ':(exclude).sparkle' 2>/dev/null)" ]; then
      printf 'task'; return
    fi
  else
    local task kind a c d n real=0 design=0 first_open=""
    local -a order=()
    local -A ticked=() block=() verdict=()
    task=$(show_at "$b" ".sparkle/tasks/$s.md") || { printf 'plan'; return; }
    while IFS=$'\t' read -r kind a c d; do
      case "$kind" in
        P) order+=("$a"); ticked[$a]="$c"; [ "$d" = 1 ] || real=1 ;;
        B) block[$a]=1 ;;
        V) verdict[$a]="$c" ;;
        D) design=1 ;;
      esac
    done < <(printf '%s\n' "$task" | awk -f "$SCRIPT_DIR/lib/task-phases.awk")
    [ "$real" = 1 ] || { printf 'plan'; return; }
    if [ "$design" = 1 ] && ! git -C "$ROOT" ls-tree --name-only "$b" .sparkle/creative/ 2>/dev/null \
         | sed 's#.*/##' | awk -v p="$s-" 'index($0, p) == 1 { f = 1 } END { exit (f ? 0 : 1) }'; then
      printf 'design'; return
    fi
    for n in "${order[@]}"; do
      if [ "${ticked[$n]}" = 1 ]; then
        if [ -z "${block[$n]+x}" ]; then printf 'build missing-evidence %s' "$n"; return; fi
        case "${verdict[$n]-}" in
          approved) ;;
          changes-requested) printf 'build changes-requested %s' "$n"; return ;;
          *) printf 'build gate %s' "$n"; return ;;
        esac
      elif [ -z "$first_open" ]; then
        first_open="$n"
      fi
    done
    [ -z "$first_open" ] || { printf 'build phase %s/%s' "$first_open" "${#order[@]}"; return; }
  fi
  if [ -n "$(git -C "$ROOT" ls-tree --name-only "$b" -- ".sparkle/reflection/$s-capture.md" 2>/dev/null)" ]; then
    printf 'close'
  else
    printf 'verify'
  fi
}

# usage_of <slug> — "<model>\t<tokens>" from the task's close-out on REF, - for either
# the close-out does not give.
usage_of() {
  show_at "$REF" ".sparkle/completed/$1-closeout.md" | awk '
    { sub(/\r$/, "") }
    /^- Models: / && model == "" { model = substr($0, 11) }
    /^- Tokens used: / && tokens == "" { tokens = substr($0, 16); sub(/[^0-9].*$/, "", tokens) }
    END {
      if (model == "" || model == "unknown") model = "-"
      if (tokens == "") tokens = "-"
      printf "%s\t%s", model, tokens
    }'
}

next="-"
for ((i = 1; i <= N; i++)); do
  s="${VAL[$i:slug]:-task-$i}"
  route="${VAL[$i:route]:--}"
  if [ -n "${DONE[$s]+x}" ]; then
    printf '%s\tdone\t%s\t-\t-\t-\t-\t%s\n' "$s" "$route" "$(usage_of "$s")"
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
  branch=$(branch_of "$s" "$route")
  if [ -n "$branch" ]; then
    printf '%s\tin-progress\t%s\t%s\t%s\t%s\t%s\t-\t-\n' "$s" "$route" "${waiting:--}" \
      "$branch" "$(owner_of "$branch")" "$(step_of "$s" "$route" "$branch")"
  elif [ -z "$waiting" ]; then
    printf '%s\tready\t%s\t-\t-\t-\t-\t-\t-\n' "$s" "$route"
    [ "$next" = "-" ] && next="$s"
  else
    printf '%s\tblocked\t%s\t%s\t-\t-\t-\t-\t-\n' "$s" "$route" "$waiting"
  fi
done
printf 'next\t%s\n' "$next"
exit 0
