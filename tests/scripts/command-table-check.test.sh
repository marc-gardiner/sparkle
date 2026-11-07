#!/usr/bin/env bash
# Tests for scripts/command-table-check.sh (ROADMAP.md Phases 52 and 94) -- CLAUDE.md's, README.md's
# and the CLAUDE template's command tables restate each command's description:, and this is what
# notices when a copy and the frontmatter disagree.
#
# Fixtures are throwaway trees. The last case runs against the real repo, because "the table
# as shipped agrees with the commands" is the property the check exists to hold; in CI that
# case is what enforces it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CHECK="$REPO_ROOT/scripts/command-table-check.sh"
run_check() { run_cmd bash "$CHECK" "$@"; }

add_cmd() { printf -- '---\ndescription: %s\n---\n\n# %s\n' "$3" "$2" > "$1/commands/$2.md"; }

# mk_tree -- two commands and three tables that agree with them: CLAUDE.md's three columns,
# README.md's three columns with a subcommand row, and the template's two columns.
mk_tree() {
  local d
  d=$(mktemp -d "$TEST_TMP/tree.XXXXXX")
  mkdir -p "$d/commands" "$d/templates"
  add_cmd "$d" go "Start here. Works out what to run next."
  add_cmd "$d" close "Close out the task, then use /sparkle:go again"
  cat > "$d/CLAUDE.md" <<'EOF'
# Proj

## Commands

| Command | Purpose | Tasks |
|---------|---------|-------|
| `/sparkle:go` | Start here. Works out what to run next. | All |
| `/sparkle:close` | Close out the task, then use `/sparkle:go` again | All |

Prose under the table.

## Next section

| `/sparkle:ghost` | not in the Commands section | x |
EOF
  cat > "$d/README.md" <<'EOF'
# Proj

## Detailed Workflow

### Commands

| Command | Purpose | Tasks |
|---------|---------|-------|
| `/sparkle:close` | Close out the task, then use `/sparkle:go` again | All |
| `/sparkle:go` | Start here. Works out what to run next. | Its own words, not checked |
| `/sparkle:go status` | A subcommand: no frontmatter, so its Purpose is not compared | - |

README prose under the table.

### Command Details
EOF
  cat > "$d/templates/CLAUDE-template.md" <<'EOF'
# Template

### Commands

| Command | Purpose |
|---------|---------|
| `/sparkle:go` | Start here. Works out what to run next. |
| `/sparkle:close` | Close out the task, then use `/sparkle:go` again |
EOF
  printf '%s' "$d"
}

t "a consistent tree passes and counts what it checked"
  T=$(mk_tree)
  run_check "$T"
  expect_exit 0
  expect_out "PASS (7 rows in 3 tables, 2 commands)"

t "CRLF files read the same as LF ones"
  T=$(mk_tree)
  sed -i 's/$/\r/' "$T/CLAUDE.md" "$T"/commands/*.md
  run_check "$T"
  expect_exit 0

t "usage: a flag exits 2 (no override)"
  T=$(mk_tree)
  run_check --force "$T"
  expect_exit 2
  expect_out "no flags"

t "usage: a tree with no CLAUDE.md exits 2"
  T=$(mk_tree)
  rm "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 2

t "a CLAUDE.md with no command rows exits 2: an empty check must not pass"
  T=$(mk_tree)
  printf '# nothing here\n' > "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 2
  expect_out "no command rows"

t "T2: a Purpose that differs only at the end fails (a prefix match would pass it)"
  T=$(mk_tree)
  sed -i 's/use `\/sparkle:go` again/use `\/sparkle:go` once more/' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "T2 CLAUDE.md: /sparkle:close"

t "T1: a command file with no row fails"
  T=$(mk_tree)
  add_cmd "$T" verify "Run it"
  run_check "$T"
  expect_exit 1
  expect_out "T1 commands/verify.md has no row in CLAUDE.md's table"

t "T1: a row naming no command file fails"
  T=$(mk_tree)
  sed -i 's#^Prose under the table.#| `/sparkle:phantom` | Nothing | All |#' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "T1 CLAUDE.md: table row /sparkle:phantom has no commands/phantom.md"

t "T1: a duplicated row fails"
  T=$(mk_tree)
  sed -i 's#^Prose under the table.#| `/sparkle:go` | Start here. Works out what to run next. | All |#' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "T1 CLAUDE.md: /sparkle:go has 2 rows"

t "T1: a 'Moved to' stub gets no exemption -- it needs a row like any command"
  T=$(mk_tree)
  add_cmd "$T" ship "Moved to /sparkle:close. Prints a redirect and stops"
  run_check "$T"
  expect_exit 1
  expect_out "T1 commands/ship.md has no row"

t "a command file with no description: fails"
  T=$(mk_tree)
  printf -- '---\nname: x\n---\n' > "$T/commands/go.md"
  run_check "$T"
  expect_exit 1
  expect_out "commands/go.md has no description"

t "README: a Purpose that drifted from its description fails, naming README.md"
  T=$(mk_tree)
  sed -i 's/Works out what to run next. | Its own/Works out what runs next. | Its own/' "$T/README.md"
  run_check "$T"
  expect_exit 1
  expect_out "T2 README.md: /sparkle:go Purpose differs"
  expect_no_out "T2 CLAUDE.md"

t "README: a command missing from its table fails"
  T=$(mk_tree)
  sed -i '/^| `\/sparkle:close`/d' "$T/README.md"
  run_check "$T"
  expect_exit 1
  expect_out "T1 commands/close.md has no row in README.md's table"

t "README: the Tasks column is its own words; only Purpose is compared"
  T=$(mk_tree)
  sed -i 's/Its own words, not checked/Anything at all/' "$T/README.md"
  run_check "$T"
  expect_exit 0

t "a subcommand row needs its command's file, not a Purpose match"
  T=$(mk_tree)
  sed -i 's#^README prose under the table.#| `/sparkle:phantom e2e` | whatever | - |#' "$T/README.md"
  run_check "$T"
  expect_exit 1
  expect_out "T1 README.md: subcommand row /sparkle:phantom e2e has no commands/phantom.md"

t "template: a two-column table is read by cell, so its Purpose is still compared"
  T=$(mk_tree)
  sed -i 's/then use `\/sparkle:go` again |$/then use `\/sparkle:go` once more |/' "$T/templates/CLAUDE-template.md"
  run_check "$T"
  expect_exit 1
  expect_out "T2 templates/CLAUDE-template.md: /sparkle:close"

t "usage: a tree with no README.md exits 2"
  T=$(mk_tree)
  rm "$T/README.md"
  run_check "$T"
  expect_exit 2

t "a README with no command rows exits 2: an empty check must not pass"
  T=$(mk_tree)
  printf '# nothing here
' > "$T/README.md"
  run_check "$T"
  expect_exit 2
  expect_out "no command rows"

t "every disagreement is reported in one run"
  T=$(mk_tree)
  add_cmd "$T" verify "Run it"
  sed -i 's/Works out what/Works out which/' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "T1 commands/verify.md"
  expect_out "T2 CLAUDE.md: /sparkle:go"

t "the three tables as shipped agree with the commands"
  run_check
  expect_exit 0
