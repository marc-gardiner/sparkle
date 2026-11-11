#!/usr/bin/env bash
# The durable check behind ROADMAP.md Phase 69: one project profile (.sparkle/profile.md) replaced
# product.md, standards.md, architecture.md and technology.md. No file the plugin ships names any of
# the four again, or a reader would go looking for a file ignite no longer writes.
#
# The pattern skips names that only end in one of the words, such as a design file
# `<slug>-x-architecture.md` or a project's own `docs/ARCHITECTURE.md` (upper case).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PATTERN='(^|[^-A-Za-z_/]|[.]sparkle/)(product|standards|architecture|technology)(-template)?[.]md'

# old_names <dir>... -- every line under those folders (tracked or not) that names one of the four.
old_names() {
  (cd "$REPO_ROOT" && grep -rn -E "$PATTERN" "$@" 2>/dev/null | tr -d '\r')
}

t "no command, agent, context, template, script or hook names the four old files"
  OUTPUT=$(old_names commands agents context templates scripts hooks)
  [ -z "$OUTPUT" ] && _ok || _no "a file still names one of the four old files" "$OUTPUT"

t "control: the pattern does find a bare mention"
  d=$(mktemp -d "$TEST_TMP/readers.XXXXXX")
  printf 'Read `.sparkle/standards.md` first.\nSee technology.md.\n' > "$d/a.md"
  OUTPUT=$(grep -rn -E "$PATTERN" "$d")
  n=$(printf '%s\n' "$OUTPUT" | grep -c .)
  [ "$n" = 2 ] && _ok || _no "the pattern found $n of 2 mentions" "$OUTPUT"

t "control: a design file name or a project's own ARCHITECTURE.md is not a mention"
  d=$(mktemp -d "$TEST_TMP/readers.XXXXXX")
  printf 'Write .sparkle/design/<slug>-system-architecture.md.\nRead docs/ARCHITECTURE.md.\n' > "$d/a.md"
  OUTPUT=$(grep -rn -E "$PATTERN" "$d")
  [ -z "$OUTPUT" ] && _ok || _no "the pattern flagged a name that is not one of the four" "$OUTPUT"

t "the profile template exists and the four old templates do not"
  missing=""
  [ -f "$REPO_ROOT/templates/profile-template.md" ] || missing="profile-template.md is gone"
  for f in product standards architecture technology; do
    [ ! -e "$REPO_ROOT/templates/$f-template.md" ] || missing="$missing $f-template.md is back"
  done
  [ -z "$missing" ] && _ok || _no "$missing"
