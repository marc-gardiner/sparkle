#!/usr/bin/env bash
# Tests that the unknown-flag check reads a `Flags:` line, not the argument hint. The hint shows what
# a person normally types (the main argument and at most two flags); the full list sits on one
# `Flags:` line under the command's `## Entry` heading, and the preflight points at it. A listed
# flag is accepted, an unlisted one still stops with [UNKNOWN FLAG].

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PREFLIGHT="$REPO_ROOT/context/preflight.md"
C4="$REPO_ROOT/commands/c4.md"
BUILD="$REPO_ROOT/commands/build.md"

# flat -- stdin with line breaks turned into spaces, so a sentence wrapped across lines reads as one.
flat() { tr '\n' ' ' | tr -s ' '; }

# flags_line <file> -- the `Flags:` line of a command, carriage returns off.
flags_line() { tr -d '\r' < "$1" | grep -a '^Flags: '; }

t "the preflight reads the command's Flags line and prints it in the stop"
  OUTPUT=$(tr -d '\r' < "$PREFLIGHT" | flat)
  # shellcheck disable=SC2016  # the literal backticks the prose carries
  expect_out 'a flag on the command'"'"'s `Flags:` line, the line under its `## Entry` heading'
  expect_out 'is not a flag this command takes. [UNKNOWN FLAG]'
  expect_out 'Fix: run it again with one of: <the Flags: line>'
  expect_no_out 'a flag in the command'"'"'s `argument-hint:` frontmatter'

t "every flag-taking command has exactly one Flags line"
  for c in build c4 doctor roadmap spec verify; do
    n=$(flags_line "$REPO_ROOT/commands/$c.md" | wc -l | tr -d ' ')
    if [ "$n" = 1 ]; then _ok; else _no "commands/$c.md has $n Flags lines"; fi
  done

t "every flag a hint shows is on the Flags line"
  for c in build c4 doctor roadmap spec verify; do
    f="$REPO_ROOT/commands/$c.md"
    line=$(flags_line "$f")
    for flag in $(tr -d '\r' < "$f" | grep -a '^argument-hint:' | grep -o -- '--[a-z][a-z-]*'); do
      case "$line" in *"$flag"*) _ok ;; *) _no "$c: $flag is in the hint but not on the Flags line" ;; esac
    done
  done

t "c4 keeps a flag off the hint, and the Flags line accepts it"
  OUTPUT=$(tr -d '\r' < "$C4" | grep -a '^argument-hint:')
  expect_no_out '--dry-run'
  OUTPUT=$(flags_line "$C4")
  expect_out '--dry-run'

t "an unlisted flag is on neither c4's hint nor its Flags line, so it still stops"
  OUTPUT=$(tr -d '\r' < "$C4" | grep -a -e '^argument-hint:' -e '^Flags: ')
  expect_no_out '--bogus'

t "build lists --ci-repair on its Flags line, and --bogus stays unlisted"
  OUTPUT=$(flags_line "$BUILD")
  expect_out '--ci-repair'
  expect_no_out '--bogus'
