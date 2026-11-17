#!/usr/bin/env bash
# Tags each Sparkle release, so a project's generated CI can check Sparkle out at the version
# that generated it (docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step). Run by
# .github/workflows/release-tag.yml on every push to main.
#
# It reads the version from .claude-plugin/plugin.json and, when origin has no tag
# v<version> yet, pushes one at HEAD. A version already tagged is left alone: the tag stays on
# the first commit on main that carried it, and a later push that did not bump the version (a
# docs change) moves nothing. A tag is never moved or deleted here.
#
# Usage, from the repository root:  release-tag.sh [<plugin.json>]
# Exit 0 = tagged, or already tagged; 1 = the push failed and the tag is still not there;
# 2 = usage/error (no readable version, origin unreachable).

set -uo pipefail

die() { printf 'release-tag: %s\n' "$1" >&2; exit 2; }

[ $# -le 1 ] || die "usage: release-tag.sh [<plugin.json>]"
PJ="${1:-.claude-plugin/plugin.json}"
[ -f "$PJ" ] || die "not found: $PJ"

version=$(tr -d '\r' < "$PJ" | sed -n 's/^[[:space:]]*"version":[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "no x.y.z version in $PJ (read '$version')"
tag="v$version"

# has_tag -- 0 when origin has the tag, 1 when it does not; dies when origin cannot be read.
# git ls-remote --exit-code exits 2 when no ref matches.
has_tag() {
  git ls-remote --exit-code --tags origin "refs/tags/$tag" > /dev/null 2>&1
  case $? in
    0) return 0 ;;
    2) return 1 ;;
    *) die "cannot read origin's tags" ;;
  esac
}

if has_tag; then
  printf 'release-tag: %s is already tagged — nothing to do\n' "$tag"
  exit 0
fi
if git push -q origin "HEAD:refs/tags/$tag"; then
  printf 'release-tag: tagged %s at %s\n' "$tag" "$(git rev-parse HEAD)"
  exit 0
fi
# Another run may have pushed it between the check and the push.
if has_tag; then
  printf 'release-tag: %s was tagged by another run meanwhile — nothing to do\n' "$tag"
  exit 0
fi
printf 'release-tag: could not push %s\n' "$tag" >&2
exit 1
