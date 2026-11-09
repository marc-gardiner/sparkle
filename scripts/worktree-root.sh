#!/usr/bin/env bash
# THE one place that says where a project's worktrees live. Every command that
# needs the directory calls this script; none of them repeats the rule.
#
# Usage:
#   worktree-root.sh <repo> [<metadata_branch>]
#   worktree-root.sh --source <repo> [<metadata_branch>]
#     <repo>             the repository (any checkout of it, or a worktree)
#     <metadata_branch>  the branch to read the shared `.sparkle/sparkle-config.md`
#                        from (invariant 6: reads come from branches). Omit it and
#                        the main checkout's own file is read.
#     --source           print which rule answered (override | shared | default)
#                        instead of the path
#
# Resolution order, first one that gives a non-empty value wins:
#   1. override  `.sparkle/.local/worktree_root` in the main checkout: one path,
#                one person's choice. `.sparkle/.local/` is gitignored, so it never
#                reaches anyone else. Blank lines and lines starting with `#` are
#                skipped; the first other line is the value. It is read from the main
#                checkout even when <repo> is a worktree, because a worktree has no
#                `.sparkle/.local/` of its own.
#   2. shared    the `worktree_root:` key in `.sparkle/sparkle-config.md`
#   3. default   `~/sparkle-wt/<repo-slug>/`
#
# In any value, a leading `~` becomes $HOME and `<repo-slug>` becomes the repository's
# directory name, lower-cased, runs of other characters turned into `-`. That is why
# the shared value can be the generic `~/sparkle-wt/<repo-slug>/` and still be right on
# every machine. The path is printed without its trailing slash. A relative value is
# printed as written: scripts/worktree-setup.sh resolves it against its caller's directory.
#
# Exit 0 prints a path (or the source word); exit 2 is a usage error or not a git repository.

set -o pipefail

WANT_SOURCE=0
if [ "${1:-}" = "--source" ]; then WANT_SOURCE=1; shift; fi
REPO="${1:-}"; META="${2:-}"

if [ -z "$REPO" ] || [ $# -gt 2 ]; then
  echo "worktree-root.sh: usage: worktree-root.sh [--source] <repo> [<metadata_branch>]" >&2
  exit 2
fi

COMMON=$(git -C "$REPO" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || {
  echo "worktree-root.sh: not a git repository: $REPO" >&2
  exit 2
}
MAIN=$(dirname "$COMMON")
SLUG=$(basename "$MAIN" | tr '[:upper:]' '[:lower:]' | sed -e 's/[^a-z0-9][^a-z0-9]*/-/g' -e 's/^-//' -e 's/-$//')

trim() { sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'; }

override=""
if [ -f "$MAIN/.sparkle/.local/worktree_root" ]; then
  override=$(tr -d '\r' < "$MAIN/.sparkle/.local/worktree_root" | grep -v '^[[:space:]]*\(#\|$\)' | head -n 1 | trim)
fi

if [ -n "$META" ]; then
  cfg=$(git -C "$REPO" show "$META:.sparkle/sparkle-config.md" 2>/dev/null)
else
  cfg=$(cat "$MAIN/.sparkle/sparkle-config.md" 2>/dev/null)
fi
shared=""
if [ -n "$cfg" ]; then
  shared=$(printf '%s\n' "$cfg" | tr -d '\r' | sed -n 's/^worktree_root:[[:space:]]*//p' | head -n 1 \
    | sed -e 's/[[:space:]]#.*$//' -e "s/^[\"']//" -e "s/[\"']\$//" | trim)
fi

if [ -n "$override" ]; then
  value="$override"; source=override
elif [ -n "$shared" ]; then
  value="$shared"; source=shared
else
  # shellcheck disable=SC2088  # a literal "~", expanded below
  value='~/sparkle-wt/<repo-slug>/'; source=default
fi

if [ "$WANT_SOURCE" = 1 ]; then echo "$source"; exit 0; fi

value="${value//<repo-slug>/$SLUG}"
# shellcheck disable=SC2088  # matching a literal "~", to expand it
case "$value" in
  "~") value="$HOME" ;;
  "~/"*) value="$HOME/${value#\~/}" ;;
esac
[ "$value" != "/" ] && value="${value%/}"
echo "$value"
