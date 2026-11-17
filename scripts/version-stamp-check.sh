#!/usr/bin/env bash
# Fails when a doc says it covers a Sparkle version other than the one .claude-plugin/plugin.json
# ships (ROADMAP.md Phase 94). A doc's stamp is a promise that it was written for this release;
# nothing compared it, so the Story Complete guide and the field guide both said 19.5.0 while the
# plugin was at 19.22.0.
#
#   stamp-matches  every stamp names plugin.json's version exactly.
#
# A stamp is `Covers` followed, within a few characters of markup or punctuation, by
# `Sparkle <x.y.z>` (an optional `v` before the number): `**Covers:** Sparkle 1.2.3` in markdown,
# `Covers Sparkle 1.2.3` in an HTML footer. Only that word marks one. A dated record that says
# "against Sparkle 9.3.0" or "shipped in Sparkle 9.2.0" is history, not a stamp, and is left alone.
#
# Scanned: every tracked *.md and *.html file except the root CHANGELOG.md and ROADMAP.md, which
# name past versions on purpose. Tracked only (one git grep), so scratch, worktrees and other
# untracked copies are never read. One git grep rather than a loop per file: a loop took minutes
# on Windows.
#
# It runs on every pull request, through tests/scripts/version-stamp-check.test.sh in CI, not only
# when the version moves. On a pull request that leaves plugin.json alone main's stamps already
# match, so it can only fail on a stamp that pull request wrote wrong. On one that moves the
# version, which is every release (CLAUDE.md § Updating the Plugin), it fails until the stamps
# move too. Firing on a version change only would need the base branch's plugin.json in CI, and
# would pass a stale stamp everywhere else.
#
# Usage: version-stamp-check.sh [repo-root]     (defaults to the repo this script lives in)
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = PASS, 1 = FAIL (prints every stale stamp), 2 = usage/error.

set -o pipefail

ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    -*) echo "version-stamp-check: unknown flag '$1' -- this gate has no flags" >&2; exit 2 ;;
    *) [ -z "$ROOT" ] || { echo "version-stamp-check: usage: version-stamp-check.sh [repo-root]" >&2; exit 2; }
       ROOT="$1" ;;
  esac
  shift
done
if [ -z "$ROOT" ]; then
  ROOT=$(cd "$(dirname "$0")/.." 2>/dev/null && pwd) || { echo "version-stamp-check: cannot resolve repo root" >&2; exit 2; }
fi
MANIFEST="$ROOT/.claude-plugin/plugin.json"
[ -f "$MANIFEST" ] || { echo "version-stamp-check: $MANIFEST not found" >&2; exit 2; }
VERSION=$(tr -d '\r' < "$MANIFEST" | sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)".*/\1/p' | head -n 1)
[ -n "$VERSION" ] || { echo "version-stamp-check: no x.y.z \"version\" in $MANIFEST" >&2; exit 2; }
git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1 || { echo "version-stamp-check: $ROOT is not a git repository" >&2; exit 2; }

# One git grep over the tracked files: "file:line:match" for each stamp. Exit 1 is "no stamp
# anywhere", which is a pass; anything above it is git failing, which is not.
HITS=$(git -C "$ROOT" grep -I -n -o -E 'Covers[^A-Za-z0-9]{0,12}Sparkle v?[0-9]+\.[0-9]+\.[0-9]+' \
  -- '*.md' '*.html' ':!CHANGELOG.md' ':!ROADMAP.md')
rc=$?
[ "$rc" -le 1 ] || { echo "version-stamp-check: git grep failed in $ROOT (exit $rc)" >&2; exit 2; }

fail=0
stamps=0
while IFS= read -r hit; do
  [ -n "$hit" ] || continue
  file=${hit%%:*}; rest=${hit#*:}; line=${rest%%:*}
  found=${hit##*Sparkle }; found=${found#v}
  stamps=$((stamps + 1))
  if [ "$found" != "$VERSION" ]; then
    fail=1
    printf '  - stamp-matches %s:%s says it covers Sparkle %s; plugin.json is %s\n' "$file" "$line" "$found" "$VERSION"
  fi
done <<< "$HITS"

if [ "$fail" -eq 0 ]; then
  echo "version-stamp-check: PASS ($stamps stamps, plugin.json $VERSION)"
  exit 0
fi
echo "version-stamp-check: FAIL"
exit 1
