#!/usr/bin/env bash
# Prints the scopes a project's own recent commits used for the files a PR changes,
# so a PR title can borrow a scope the project already has (context/pr-conventions.md § Titles).
#
# Usage: pr-title-scopes.sh [--ref <ref>] [--limit <n>] [<file>...]
#   --ref    the branch whose history is read (default: origin/HEAD, origin/main, main, HEAD)
#   --limit  how many recent commits to read (default 200)
#   <file>   the changed files; with none, the files HEAD changed against --ref
#
# Output: one scope per line, most used first, for commits whose subject is
# `type(scope): ...` and that touched at least one of the files. No line when no scope
# fits: the title then has no scope. Exits 0 for a readable history, 2 on bad usage.
set -uo pipefail

die() { printf 'pr-title-scopes: %s\n' "$1" >&2; exit 2; }

REF="" LIMIT=200 FILES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --ref) [ $# -ge 2 ] || die "--ref needs a value"; REF="$2"; shift 2 ;;
    --limit) [ $# -ge 2 ] || die "--limit needs a value"; LIMIT="$2"; shift 2 ;;
    --) shift; FILES+=("$@"); break ;;
    -*) die "unknown flag '$1'" ;;
    *) FILES+=("$1"); shift ;;
  esac
done
case "$LIMIT" in ''|*[!0-9]*) die "--limit must be a number" ;; esac

git rev-parse --git-dir >/dev/null 2>&1 || die "not inside a git repository"

if [ -z "$REF" ]; then
  REF=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null) || REF=""
  for c in origin/main main HEAD; do
    [ -n "$REF" ] && break
    git rev-parse --verify --quiet "$c" >/dev/null 2>&1 && REF="$c"
  done
fi
git rev-parse --verify --quiet "$REF" >/dev/null 2>&1 || die "ref not found: $REF"

if [ ${#FILES[@]} -eq 0 ]; then
  while IFS= read -r f; do [ -n "$f" ] && FILES+=("$f"); done \
    < <(git -c core.quotepath=off diff --no-color --no-ext-diff --no-renames --name-only "$REF"...HEAD 2>/dev/null)
fi
[ ${#FILES[@]} -gt 0 ] || exit 0

wanted=$(printf '%s\n' "${FILES[@]}")
git -c core.quotepath=off log --no-merges --no-renames --name-only --format='@@%s' -n "$LIMIT" "$REF" 2>/dev/null \
  | awk -v wanted="$wanted" '
    BEGIN { n = split(wanted, w, "\n"); for (i = 1; i <= n; i++) if (w[i] != "") want[w[i]] = 1 }
    /^@@/ {
      scope = ""
      if (match($0, /^@@[a-z]+\([^)]+\)!?:/)) {
        s = substr($0, 4, RLENGTH - 3); sub(/^[a-z]+\(/, "", s); sub(/\)!?:$/, "", s); scope = s
      }
      next
    }
    scope != "" && ($0 in want) { count[scope]++ }
    END { for (s in count) printf "%d\t%s\n", count[s], s }' \
  | sort -t "$(printf '\t')" -k1,1nr -k2,2 | cut -f2
exit 0
