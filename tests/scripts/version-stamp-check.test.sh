#!/usr/bin/env bash
# Tests for scripts/version-stamp-check.sh (ROADMAP.md Phase 94) -- a doc that says it covers a
# Sparkle version must name the one plugin.json ships.
#
# Fixtures are throwaway git repos. The last case runs against the real repo: "every stamp as
# shipped names this release" is the property the check exists to hold, and in CI that case is
# what enforces it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CHECK="$REPO_ROOT/scripts/version-stamp-check.sh"
run_check() { run_cmd bash "$CHECK" "$@"; }

# mk_tree -- plugin.json at 2.3.4, one markdown and one HTML stamp that match it, and dated
# history that is not a stamp. Everything tracked.
mk_tree() {
  local d
  d=$(mk_repo stamps)
  mkdir -p "$d/.claude-plugin" "$d/docs"
  printf '{\n  "name": "sparkle",\n  "version": "2.3.4"\n}\n' > "$d/.claude-plugin/plugin.json"
  printf '# Guide\n\n**Covers:** Sparkle 2.3.4 (Claude Code plugin)\n\nShipped in Sparkle 1.0.0.\n' > "$d/docs/guide.md"
  printf '<footer><span>Covers Sparkle 2.3.4 · a plugin</span></footer>\n' > "$d/docs/page.html"
  git -C "$d" add -A
  git -C "$d" commit -qm "docs"
  printf '%s' "$d"
}

t "matching stamps pass and are counted; dated history is not a stamp"
  T=$(mk_tree)
  run_check "$T"
  expect_exit 0
  expect_out "PASS (2 stamps, plugin.json 2.3.4)"

t "stamp-matches: a markdown stamp one version behind fails and names the file and line"
  T=$(mk_tree)
  sed -i 's/Sparkle 2\.3\.4 (Claude/Sparkle 2.3.3 (Claude/' "$T/docs/guide.md"
  run_check "$T"
  expect_exit 1
  expect_out "stamp-matches docs/guide.md:3 says it covers Sparkle 2.3.3; plugin.json is 2.3.4"

t "stamp-matches: an HTML stamp fails too"
  T=$(mk_tree)
  sed -i 's/Covers Sparkle 2\.3\.4/Covers Sparkle 2.2.0/' "$T/docs/page.html"
  run_check "$T"
  expect_exit 1
  expect_out "stamp-matches docs/page.html:1"

t "stamp-matches: a version bump with no stamp moved fails every stamp, in one run"
  T=$(mk_tree)
  sed -i 's/"2\.3\.4"/"2.4.0"/' "$T/.claude-plugin/plugin.json"
  run_check "$T"
  expect_exit 1
  expect_out "docs/guide.md:3"
  expect_out "docs/page.html:1"

t "stamp-matches: a stamp that differs only in a longer number fails (a prefix match would pass it)"
  T=$(mk_tree)
  sed -i 's/Sparkle 2\.3\.4 (Claude/Sparkle 2.3.40 (Claude/' "$T/docs/guide.md"
  run_check "$T"
  expect_exit 1
  expect_out "Sparkle 2.3.40"

t "a v before the number is read the same"
  T=$(mk_tree)
  sed -i 's/Sparkle 2\.3\.4 (Claude/Sparkle v2.3.4 (Claude/' "$T/docs/guide.md"
  run_check "$T"
  expect_exit 0

t "CRLF files read the same as LF ones"
  T=$(mk_tree)
  sed -i 's/$/\r/' "$T/docs/guide.md" "$T/.claude-plugin/plugin.json"
  run_check "$T"
  expect_exit 0
  expect_out "PASS (2 stamps"

t "CHANGELOG.md and ROADMAP.md at the root are history, not stamps"
  T=$(mk_tree)
  printf '**Covers:** Sparkle 1.0.0\n' > "$T/CHANGELOG.md"
  printf '**Covers:** Sparkle 1.0.0\n' > "$T/ROADMAP.md"
  git -C "$T" add -A && git -C "$T" commit -qm "history"
  run_check "$T"
  expect_exit 0

t "an untracked file is not read"
  T=$(mk_tree)
  printf '**Covers:** Sparkle 1.0.0\n' > "$T/docs/scratch.md"
  run_check "$T"
  expect_exit 0

t "a stale stamp in a file that is tracked but not committed yet still fails"
  T=$(mk_tree)
  printf '**Covers:** Sparkle 1.0.0\n' > "$T/docs/new.md"
  git -C "$T" add docs/new.md
  run_check "$T"
  expect_exit 1
  expect_out "stamp-matches docs/new.md:1"

t "no stamp anywhere passes, and says it found none"
  T=$(mk_tree)
  git -C "$T" rm -q docs/guide.md docs/page.html
  run_check "$T"
  expect_exit 0
  expect_out "PASS (0 stamps"

t "usage: a flag exits 2 (no override)"
  T=$(mk_tree)
  run_check --force "$T"
  expect_exit 2
  expect_out "no flags"

t "usage: no plugin.json exits 2"
  T=$(mk_tree)
  rm "$T/.claude-plugin/plugin.json"
  run_check "$T"
  expect_exit 2

t "usage: a plugin.json with no x.y.z version exits 2, not a pass"
  T=$(mk_tree)
  printf '{ "name": "sparkle" }\n' > "$T/.claude-plugin/plugin.json"
  run_check "$T"
  expect_exit 2
  expect_out "no x.y.z"

t "usage: a tree that is not a git repo exits 2"
  T=$(mktemp -d "$TEST_TMP/plain.XXXXXX")
  mkdir -p "$T/.claude-plugin"
  printf '{ "version": "2.3.4" }\n' > "$T/.claude-plugin/plugin.json"
  GIT_CEILING_DIRECTORIES="$TEST_TMP" run_check "$T"
  expect_exit 2
  expect_out "not a git repository"

t "every stamp as shipped names plugin.json's version"
  # tests/mutants.sh runs this file in a plain copy whose git dir sits outside the tree, and the
  # check reads the stamps with git grep. CI runs it in a real checkout, which is where it holds.
  if git -C "$REPO_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    run_check
    expect_exit 0
    expect_out "PASS ("
  else
    echo 'skip  shipped stamps: this tree is not a git checkout (a tests/mutants.sh copy)'
  fi
