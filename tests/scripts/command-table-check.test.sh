#!/usr/bin/env bash
# Tests for scripts/command-table-check.sh (ROADMAP.md Phases 52 and 94) -- CLAUDE.md's and README.md's
# command tables restate each command's description:, and this is what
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

# mk_tree -- two commands and two tables that agree with them: CLAUDE.md's three columns,
# README.md's three columns with a subcommand row.
mk_tree() {
  local d
  d=$(mktemp -d "$TEST_TMP/tree.XXXXXX")
  mkdir -p "$d/commands"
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
  printf '%s' "$d"
}

t "a consistent tree passes and counts what it checked"
  T=$(mk_tree)
  run_check "$T"
  expect_exit 0
  expect_out "PASS (5 rows in 2 tables, 2 commands)"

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

t "purpose-matches: a Purpose that differs only at the end fails (a prefix match would pass it)"
  T=$(mk_tree)
  sed -i 's/use `\/sparkle:go` again/use `\/sparkle:go` once more/' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "purpose-matches CLAUDE.md: /sparkle:close"

t "one-row: a command file with no row fails"
  T=$(mk_tree)
  add_cmd "$T" verify "Run it"
  run_check "$T"
  expect_exit 1
  expect_out "one-row commands/verify.md has no row in CLAUDE.md's table"

t "one-row: a row naming no command file fails"
  T=$(mk_tree)
  sed -i 's#^Prose under the table.#| `/sparkle:phantom` | Nothing | All |#' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "one-row CLAUDE.md: table row /sparkle:phantom has no commands/phantom.md"

t "one-row: a duplicated row fails"
  T=$(mk_tree)
  sed -i 's#^Prose under the table.#| `/sparkle:go` | Start here. Works out what to run next. | All |#' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "one-row CLAUDE.md: /sparkle:go has 2 rows"

t "one-row: a 'Moved to' stub gets no exemption -- it needs a row like any command"
  T=$(mk_tree)
  add_cmd "$T" ship "Moved to /sparkle:close. Prints a redirect and stops"
  run_check "$T"
  expect_exit 1
  expect_out "one-row commands/ship.md has no row"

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
  expect_out "purpose-matches README.md: /sparkle:go Purpose differs"
  expect_no_out "purpose-matches CLAUDE.md"

t "README: a command missing from its table fails"
  T=$(mk_tree)
  sed -i '/^| `\/sparkle:close`/d' "$T/README.md"
  run_check "$T"
  expect_exit 1
  expect_out "one-row commands/close.md has no row in README.md's table"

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
  expect_out "one-row README.md: subcommand row /sparkle:phantom e2e has no commands/phantom.md"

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
  expect_out "one-row commands/verify.md"
  expect_out "purpose-matches CLAUDE.md: /sparkle:go"

t "the two tables as shipped agree with the commands"
  run_check
  expect_exit 0

t "the project CLAUDE.md template stays at 25 lines or fewer (read every session)"
  n=$(wc -l < "$REPO_ROOT/templates/CLAUDE-template.md" | tr -d ' ')
  run_cmd test "$n" -le 25
  expect_exit 0

t "the template is one block between sparkle:begin and sparkle:end markers, with no table or # title"
  run_cmd bash -c 'f=$1; [ "$(head -1 "$f")" = "<!-- sparkle:begin -->" ] && [ "$(tail -1 "$f")" = "<!-- sparkle:end -->" ] && ! grep -q "^| " "$f" && ! grep -q "^# " "$f"' _ "$REPO_ROOT/templates/CLAUDE-template.md"
  expect_exit 0
