#!/usr/bin/env bash
# Tests for scripts/prompt-emphasis-lint.sh: capitalised emphasis words in prompt files are
# findings (a plain instruction with its reason works better, and the gate behind a rule is a
# script, not capitals); code, quoted strings and priority values are not prose and are skipped.
#
# Fixtures are plain folders with a commands/ or agents/ file each; the script needs no git.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LINT="$REPO_ROOT/scripts/prompt-emphasis-lint.sh"
run_lint() { run_cmd bash "$LINT" "$@"; }

# mk_prompts <file-under-the-folder> <content> -- a throwaway folder holding that one file.
mk_prompts() {
  local d
  d=$(mktemp -d "$TEST_TMP/prompts.XXXXXX")
  mkdir -p "$d/$(dirname "$1")"
  printf '%s\n' "$2" > "$d/$1"
  printf '%s' "$d"
}

# --- found ----------------------------------------------------------------------------------

t "found: each emphasis word is reported at its file and line, once per line"
  T=$(mk_prompts commands/a.md $'# A\n\nYou MUST run it. NEVER skip it. MUST again.\nPlain line.\nThis is CRITICAL.')
  run_lint --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:3: MUST"
  expect_out "commands/a.md:3: NEVER"
  expect_out "commands/a.md:5: CRITICAL"
  expect_out "prompt-emphasis-lint: 3 finding(s)"

t "found: MANDATORY, IMPORTANT and ALWAYS are shouting too"
  T=$(mk_prompts commands/a.md $'**IMPORTANT**: read this.\nALWAYS do it.\n## Gate (MANDATORY)')
  run_lint --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: IMPORTANT"
  expect_out "commands/a.md:2: ALWAYS"
  expect_out "commands/a.md:3: MANDATORY"

t "found: the banner phrases HARD GATE and NON-NEGOTIABLE, in a heading or a sentence"
  T=$(mk_prompts agents/a.md $'### Lint (HARD GATE)\nThis is NON-NEGOTIABLE.')
  run_lint --repo "$T"
  expect_exit 1
  expect_out "agents/a.md:1: HARD GATE"
  expect_out "agents/a.md:2: NON-NEGOTIABLE"

t "found: a word in a table cell, a list item and frontmatter is read like any other"
  T=$(mk_prompts commands/a.md $'---\ndescription: it MUST work\n---\n| a | b |\n|---|---|\n| MUST | x |\n- NEVER this')
  run_lint --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:2: MUST"
  expect_out "commands/a.md:6: MUST"
  expect_out "commands/a.md:7: NEVER"

t "found: every default folder is read (commands, agents, context, templates), nested ones too"
  T=$(mk_prompts commands/a.md 'MUST')
  mkdir -p "$T/agents" "$T/context/deep" "$T/templates"
  printf 'NEVER\n' > "$T/agents/b.md"
  printf 'ALWAYS\n' > "$T/context/deep/c.md"
  printf 'CRITICAL\n' > "$T/templates/d.md"
  run_lint --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: MUST"
  expect_out "agents/b.md:1: NEVER"
  expect_out "context/deep/c.md:1: ALWAYS"
  expect_out "templates/d.md:1: CRITICAL"

t "found: a CRLF file is read the same"
  T=$(mk_prompts commands/a.md 'x')
  printf 'You MUST stop.\r\nFine.\r\n' > "$T/commands/a.md"
  run_lint --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: MUST"

# --- not prose: skipped ---------------------------------------------------------------------

t "plain prose passes: lowercase must and never are ordinary words"
  T=$(mk_prompts commands/a.md $'The file must exist; it is never empty, and you always read it first.\nImportant files, Mandatory fields and a Critical path are title case, not shouting.')
  run_lint --repo "$T"
  expect_exit 0
  expect_out "prompt-emphasis-lint: 0 finding(s)"

t "skipped: a fenced code block, with its fence lines, is not prose"
  T=$(mk_prompts commands/a.md $'Before.\n```bash\ngrep -q NEVER file\n# MUST be kept\n```\n~~~\nALWAYS\n~~~\nAfter.')
  run_lint --repo "$T"
  expect_exit 0

t "skipped: a fence closes where it says; prose after it is read again"
  T=$(mk_prompts commands/a.md $'```\nMUST\n```\nNEVER after the block.')
  run_lint --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:4: NEVER"
  expect_no_out "commands/a.md:2"

t "skipped: an inline code span, single or double backtick, is not prose"
  T=$(mk_prompts commands/a.md $'Grep for `MUST` and `NEVER` here.\nA ``MUST ` x`` span too.')
  run_lint --repo "$T"
  expect_exit 0

t "found: the prose beside a code span is still read"
  T=$(mk_prompts commands/a.md 'Run `ls` and you MUST read `a.md`.')
  run_lint --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: MUST"

t "skipped: a double-quoted label or value is not an order"
  T=$(mk_prompts commands/a.md 'Create a test for every criterion marked "MUST", and one headed "NEVER".')
  run_lint --repo "$T"
  expect_exit 0

t "skipped: a priority value (MoSCoW level) is not emphasis"
  T=$(mk_prompts agents/a.md $'**Priority**: MUST\n**Priority**: [MUST | SHOULD | COULD]\nPriority: MUST')
  run_lint --repo "$T"
  expect_exit 0

t "found: a MUST that is not a priority value is read even on a priority line"
  T=$(mk_prompts agents/a.md '**Priority**: MUST. You MUST set it.')
  run_lint --repo "$T"
  expect_exit 1
  expect_out "agents/a.md:1: MUST"

t "boundaries: a longer word that contains an emphasis word is not one"
  T=$(mk_prompts commands/a.md $'MUSTARD and ALWAYSON and UNNEVER are not shouting.\nMUST-FIX is one token.')
  run_lint --repo "$T"
  expect_exit 0

# --- scope ----------------------------------------------------------------------------------

t "scope: only .md files are read"
  T=$(mk_prompts commands/a.md 'fine')
  printf 'MUST\n' > "$T/commands/script.sh"
  run_lint --repo "$T"
  expect_exit 0

t "scope: named paths replace the default folders"
  T=$(mk_prompts commands/a.md 'MUST')
  mkdir -p "$T/agents"
  printf 'fine\n' > "$T/agents/b.md"
  run_lint --repo "$T" agents
  expect_exit 0
  run_lint --repo "$T" commands/a.md
  expect_exit 1
  expect_out "commands/a.md:1: MUST"

t "scope: a repo with none of the default folders is a pass"
  T=$(mktemp -d "$TEST_TMP/empty.XXXXXX")
  run_lint --repo "$T"
  expect_exit 0

# --- usage (exit 2) -------------------------------------------------------------------------

t "usage: an unknown flag exits 2 (no override flag)"
  T=$(mk_prompts commands/a.md 'MUST')
  run_lint --repo "$T" --force
  expect_exit 2
  expect_out "no override flag"

t "usage: a named path that is not there exits 2, not a pass"
  T=$(mk_prompts commands/a.md 'fine')
  run_lint --repo "$T" no-such-folder
  expect_exit 2
  expect_out "no such file or folder: no-such-folder"

t "usage: a --repo that is not a directory exits 2"
  run_lint --repo "$TEST_TMP/nope"
  expect_exit 2
  expect_out "no such directory"
