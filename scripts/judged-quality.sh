#!/usr/bin/env bash
# Writes the quality.md a change is judged by to a file, for a prose step to pass on as
# --quality. It is scripts/lib/metadata-branch.sh's mb_base_quality, the reader commit-guard's `lenses-delivered` check,
# the standards report check and Scout's `quality` check use, so the Lenses block a session builds and the
# checks that judge the dispatch read the same copy. They used to read three: the worktree's,
# origin/HEAD's and the metadata branch's, and in a dev/main layout every phase commit was
# refused (bug hunt 2026-11-13, BUG-520).
#
# Usage: judged-quality.sh <checkout> <out-file>
#
# Which copy:
#   the metadata branch's .sparkle/quality.md, named by origin/HEAD's sparkle-config.md and read
#   at origin/<branch> first; origin/HEAD's when its config names no metadata branch. A branch
#   with no quality.md gives a file with an empty `dimensions:` list: every dimension at its
#   registry default.
#   With no origin remote at all, the checkout's own .sparkle/quality.md (the empty list when it
#   has none). A project with no remote has no pull request and no shared branch to protect, and
#   the three scripts above read the working tree there too, so every reader still agrees.
#
# Prints one line, `quality: <where it was read from>`.
#   Exit 0  <out-file> is written
#   Exit 2  usage error, or the rules cannot be read: an origin remote with no origin/HEAD, or a
#           metadata branch that is not here. The message ends with the fix. Nothing falls back
#           to the checkout's own copy.

set -uo pipefail

die() { printf 'judged-quality: %s\n' "$1" >&2; exit 2; }

[ "$#" -eq 2 ] || die "usage: judged-quality.sh <checkout> <out-file>"
CO="$1" OUT="$2"
case "$CO$OUT" in -*) die "usage: judged-quality.sh <checkout> <out-file> (no flags: this script has none)" ;; esac
git -C "$CO" rev-parse --is-inside-work-tree > /dev/null 2>&1 || die "$CO is not a git checkout"

# shellcheck source=lib/metadata-branch.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/metadata-branch.sh"

mb_base_quality "$CO" "$OUT"; rc=$?
case "$rc" in
  0) printf 'quality: %s\n' "$MB_QUALITY_FROM" ;;
  1) if [ -f "$CO/.sparkle/quality.md" ]; then
       cp "$CO/.sparkle/quality.md" "$OUT" || die "cannot write $OUT"
       printf "quality: the checkout's own .sparkle/quality.md (there is no origin remote)\n"
     else
       printf '# Quality\n\nNo .sparkle/quality.md: every dimension keeps its registry default.\n\n```yaml\ndimensions:\n```\n' > "$OUT" \
         || die "cannot write $OUT"
       printf 'quality: the registry defaults (no origin remote, and no .sparkle/quality.md here)\n'
     fi ;;
  *) die "$MB_WHY" ;;
esac
exit 0
