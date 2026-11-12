#!/usr/bin/env bash
# No command, context or agent file writes to a fixed temp path (batch 3, item 19).
#
# A path like ${TMPDIR:-/tmp}/<slug>.graph.md or /tmp/glossary-lint-<slug>.md is the same file
# for every session: two sessions on one machine working the same feature overwrite each
# other's copy. Each such path is a `mktemp` one instead. A line that is a mktemp call
# (`mktemp "${TMPDIR:-/tmp}/sparkle-x.XXXXXX"`) is the right form and is not flagged.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

t "no fixed temp path in commands/, context/ or agents/"
OUTPUT=$(cd "$REPO_ROOT" && grep -rnE '(TMPDIR:-/tmp\}?|/tmp)/[A-Za-z<$]' commands context agents | grep -v 'mktemp' || true)
if [ -z "$OUTPUT" ]; then _ok; else _no "fixed temp path(s) (use mktemp):" "$OUTPUT"; fi

t "the control: the check does see a fixed path"
OUTPUT=$(printf 'git show a:b > "${TMPDIR:-/tmp}/<slug>.graph.md"\nX=$(mktemp "${TMPDIR:-/tmp}/sparkle-g.XXXXXX")\n' | grep -E '(TMPDIR:-/tmp\}?|/tmp)/[A-Za-z<$]' | grep -v 'mktemp')
expect_out '<slug>.graph.md'
expect_no_out 'sparkle-g'
