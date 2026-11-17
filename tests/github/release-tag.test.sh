#!/usr/bin/env bash
# Tests for .github/scripts/release-tag.sh, which .github/workflows/release-tag.yml runs on every
# push to main: it tags v<plugin.json version> at HEAD when origin has no such tag, so a
# project's generated CI can check Sparkle out at that version (docs/quality-programme-design.md
# § Sparkle on the CI runner, and the verdict step). Each case pushes to a bare repository standing in for origin.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TAGGER="$REPO_ROOT/.github/scripts/release-tag.sh"
WORKFLOW="$REPO_ROOT/.github/workflows/release-tag.yml"

# new_clone <version> -- a bare origin and a clone of it whose main carries plugin.json at
# <version>, pushed; sets ORIGIN and C.
new_clone() {
  ORIGIN=$(mktemp -d "$TEST_TMP/origin.XXXXXX")
  git init -q --bare "$ORIGIN"
  C=$(mk_repo clone)
  git -C "$C" branch -qM main
  git -C "$C" remote add origin "$ORIGIN"
  set_version "$1"
}

# set_version <version> -- commit plugin.json at <version> and push main.
set_version() {
  mkdir -p "$C/.claude-plugin"
  printf '{\n  "name": "sparkle",\n  "version": "%s",\n  "commands": "./commands"\n}\n' "$1" > "$C/.claude-plugin/plugin.json"
  git -C "$C" add -A && git -C "$C" commit -qm "version $1"
  git -C "$C" push -q origin main
}

run_tag() { OUTPUT=$(cd "$C" && bash "$TAGGER" "$@" 2>&1); STATUS=$?; }
origin_tag() { git -C "$ORIGIN" rev-parse -q --verify "refs/tags/$1" 2>/dev/null; }

t "a version with no tag on origin is tagged at HEAD"
  new_clone 1.2.3
  run_tag
  expect_exit 0
  expect_out "tagged v1.2.3"
  [ "$(origin_tag v1.2.3)" = "$(git -C "$C" rev-parse HEAD)" ] && _ok || _no "origin's v1.2.3 is not HEAD"

t "a version already tagged is left where it is"
  new_clone 1.2.3
  run_tag
  first=$(origin_tag v1.2.3)
  printf 'docs\n' > "$C/README.md"; git -C "$C" add -A; git -C "$C" commit -qm docs; git -C "$C" push -q origin main
  run_tag
  expect_exit 0
  expect_out "v1.2.3 is already tagged"
  [ "$(origin_tag v1.2.3)" = "$first" ] && _ok || _no "the tag moved"

t "a bumped version gets its own tag, and the old one stays"
  new_clone 1.2.3
  run_tag
  first=$(origin_tag v1.2.3)
  set_version 1.3.0
  run_tag
  expect_out "tagged v1.3.0"
  [ "$(origin_tag v1.3.0)" = "$(git -C "$C" rev-parse HEAD)" ] && _ok || _no "v1.3.0 is not HEAD"
  [ "$(origin_tag v1.2.3)" = "$first" ] && _ok || _no "v1.2.3 moved"

t "a version that is not x.y.z tags nothing"
  new_clone 1.2
  run_tag
  expect_exit 2
  expect_out "no x.y.z version"
  [ -z "$(git -C "$ORIGIN" tag)" ] && _ok || _no "a tag was pushed"

t "a CRLF plugin.json is read the same"
  new_clone 2.0.0
  sed -i 's/$/\r/' "$C/.claude-plugin/plugin.json"
  run_tag
  expect_exit 0
  expect_out "tagged v2.0.0"

t "no plugin.json exits 2"
  new_clone 1.0.0
  run_tag "$C/nope.json"
  expect_exit 2
  expect_out "not found"

t "an origin that cannot be read exits 2, not 0"
  new_clone 1.0.0
  git -C "$C" remote set-url origin "$TEST_TMP/no-such-origin"
  run_tag
  expect_exit 2
  expect_out "cannot read origin's tags"

t "the workflow runs the script on a push to main, with write access to contents"
  OUTPUT=$(tr -d '\r' < "$WORKFLOW")
  expect_out "on:
  push:
    branches: [main]"
  expect_out "permissions:
  contents: write"
  expect_out "run: bash .github/scripts/release-tag.sh"
