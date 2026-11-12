# shellcheck shell=bash
# Which branches are task branches. Sourced, not run.
#
# A task's branch is `<type>/<slug>`: <type> is the task's `type` in Scout's graph, one of the
# TYPE VALUES in context/canonical-taxonomy.md § taxonomy://SCOUT_TASK_FIELDS (the Conventional
# Commits words: feat, fix, refactor, ...). This file is the one reader of that set. Every script
# and hook that asks "is this a task branch, and for which slug" or "which branch is this task
# on" asks it here: scripts/commit-guard.sh (C6-C9 run on every task branch), scripts/scout-ready.sh
# (the in-progress lookup), scripts/scout-graph-check.sh (G4: a type in the set),
# scripts/worktree-setup.sh (it makes worktrees for task branches only) and
# hooks/dispatch-record.sh (the slug from the cwd's branch), hooks/test-run-record.sh (the slug of
# the work tree a test ran in) and hooks/task-commit-guard.sh (which commits it judges). A copy of the set anywhere else is a
# check that can stop firing on a prefix it never heard of. (templates/claude_transcript_to_md.py
# is Python and reads the same block itself; tests/scripts/lib/task-branch.test.sh holds the two
# to the same set.)
#
# `chore/sparkle-admin`, `chore/sparkle-init` and `chore/sparkle-learning` are Sparkle's own
# branches, never task branches, though `chore` is a type: context/slug-rules.md reserves the
# three slugs, and G4 refuses them.
#
# Runs under bash 3.2 (macOS), like scripts/commit-guard.sh, which sources it: no `declare -A`, no
# `mapfile`.
#
# Functions. Each returns 2 (TB_WHY says why) when the taxonomy is missing or its TYPE VALUES
# block parses empty, so a caller can fail closed rather than read "not a task branch":
#   tb_load                reads the set into TB_TYPES. Call it once, outside a $(...), so later
#                          calls do not read the file again
#   tb_types               the types, one per line
#   tb_is_type <word>      whether <word> is a type (exit 0 or 1)
#   tb_slug_of <branch>    the slug of a task branch (`fix/login` -> `login`), exit 0; exit 1 for
#                          an admin branch, a prefix outside the set, or no slug after it
#   tb_find <repo> <slug>  the task's branch: `<type>/<slug>` when it is local, `origin/<type>/<slug>`
#                          when it is only a remote-tracking ref (this does not fetch). Exit 1 when
#                          there is none, exit 2 when two types hold the slug (TB_WHY names them,
#                          and it is printed on stderr, since a caller often runs this in a $(...)):
#                          never a silent pick
#   tb_containing <repo> <commit>  the slugs of the task branches, local or on origin, whose tip
#                          has <commit> in its history, one per line, each once (exit 0 when
#                          none)

TB_TAXONOMY="${TB_TAXONOMY:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/context/canonical-taxonomy.md}"
TB_ADMIN_BRANCHES="chore/sparkle-admin chore/sparkle-init chore/sparkle-learning"
TB_TYPES=""
TB_WHY=""

tb_load() {
  [ -z "$TB_TYPES" ] || return 0
  if [ ! -f "$TB_TAXONOMY" ]; then
    TB_WHY="the taxonomy is missing: $TB_TAXONOMY"; return 2
  fi
  # The TYPE VALUES block of the SCOUT_TASK_FIELDS section: the first word of each line.
  # Section-scoped, as scripts/lib/taxonomy-sets.sh reads its blocks, so another section's
  # block can never stand in for this one.
  TB_TYPES=$(awk '
    { sub(/\r$/, "") }
    /^## / { sec = index($0, "taxonomy://SCOUT_TASK_FIELDS") > 0; next }
    !sec { next }
    inb && /^```/ { exit }
    inb && NF { print $1; next }
    index($0, "TYPE VALUES (exact strings, case-sensitive):") { inb = 1 }
  ' "$TB_TAXONOMY")
  if [ -z "$TB_TYPES" ]; then
    TB_WHY="no TYPE VALUES block in taxonomy://SCOUT_TASK_FIELDS of $TB_TAXONOMY"; return 2
  fi
}

tb_types() {
  tb_load || return 2
  printf '%s\n' "$TB_TYPES"
}

tb_is_type() {
  local t
  tb_load || return 2
  [ -n "$1" ] || return 1
  for t in $TB_TYPES; do [ "$t" = "$1" ] && return 0; done
  return 1
}

tb_slug_of() {
  local b="$1" a rc
  tb_load || return 2
  for a in $TB_ADMIN_BRANCHES; do [ "$b" = "$a" ] && return 1; done
  case "$b" in */?*) ;; *) return 1 ;; esac
  tb_is_type "${b%%/*}"; rc=$?
  [ "$rc" -eq 0 ] || return "$rc"
  printf '%s\n' "${b#*/}"
}

tb_find() {
  local repo="$1" slug="$2" refs t found="" n=0
  tb_load || return 2
  TB_WHY=""
  refs=$(git -C "$repo" for-each-ref --format='%(refname)' refs/heads refs/remotes/origin 2>/dev/null)
  refs=$'\n'"$refs"$'\n'
  for t in $TB_TYPES; do
    tb_slug_of "$t/$slug" >/dev/null || continue   # chore/sparkle-admin is no task's branch
    case "$refs" in
      *$'\n'"refs/heads/$t/$slug"$'\n'*) found="$found $t/$slug"; n=$((n + 1)) ;;
      *$'\n'"refs/remotes/origin/$t/$slug"$'\n'*) found="$found origin/$t/$slug"; n=$((n + 1)) ;;
    esac
  done
  found="${found# }"
  [ "$n" -gt 0 ] || return 1
  if [ "$n" -gt 1 ]; then
    TB_WHY="task $slug is on more than one branch ($found): keep one, and delete or rename the others"
    printf 'task-branch: %s\n' "$TB_WHY" >&2
    return 2
  fi
  printf '%s\n' "$found"
}

tb_containing() {
  local repo="$1" commit="$2" ref b
  tb_load || return 2
  git -C "$repo" for-each-ref --contains "$commit" --format='%(refname)' refs/heads refs/remotes/origin 2>/dev/null \
    | while IFS= read -r ref; do
        case "$ref" in
          refs/heads/*) b="${ref#refs/heads/}" ;;
          refs/remotes/origin/*) b="${ref#refs/remotes/origin/}" ;;
          *) continue ;;
        esac
        tb_slug_of "$b"
      done | sort -u
}
