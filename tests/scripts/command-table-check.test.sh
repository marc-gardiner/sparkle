#!/usr/bin/env bash
# Tests for scripts/command-table-check.sh (ROADMAP.md Phase 52) -- CLAUDE.md's command table
# restates each command's description:, and this is what notices when the two disagree.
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

# mk_tree -- two real commands, one redirect, and a table that agrees with them.
mk_tree() {
  local d
  d=$(mktemp -d "$TEST_TMP/tree.XXXXXX")
  mkdir -p "$d/commands"
  add_cmd "$d" go "Start here. Works out what to run next."
  add_cmd "$d" close "Close out the task, then use /sparkle:go again"
  add_cmd "$d" ship "Moved to /sparkle:close. Prints a redirect and stops"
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
  printf '%s' "$d"
}

t "a consistent tree passes and counts what it checked"
  T=$(mk_tree)
  run_check "$T"
  expect_exit 0
  expect_out "PASS (2 rows, 2 commands, 2 redirects)"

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
  expect_out "T2 /sparkle:close"

t "T1: a command file with no row fails"
  T=$(mk_tree)
  add_cmd "$T" verify "Run it"
  run_check "$T"
  expect_exit 1
  expect_out "T1 commands/verify.md has no row"

t "T1: a row naming no command file fails"
  T=$(mk_tree)
  sed -i 's#^Prose under the table.#| `/sparkle:phantom` | Nothing | All |#' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "T1 table row /sparkle:phantom has no commands/phantom.md"

t "T1: a duplicated row fails"
  T=$(mk_tree)
  sed -i 's#^Prose under the table.#| `/sparkle:go` | Start here. Works out what to run next. | All |#' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "T1 /sparkle:go has 2 rows"

t "T1: a redirect file listed in the table fails"
  T=$(mk_tree)
  sed -i 's#^Prose under the table.#| `/sparkle:ship` | Moved to /sparkle:close. Prints a redirect and stops | - |#' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "T1 table row /sparkle:ship is a redirect"

t "T3: a real command whose description starts 'Moved to' is not silently exempted"
  T=$(mk_tree)
  add_cmd "$T" sneaky "Moved to nowhere, but still a command"
  run_check "$T"
  expect_exit 1
  expect_out "T3 commands/sneaky.md says"

t "T3: a listed redirect that stopped being a redirect fails"
  T=$(mk_tree)
  add_cmd "$T" ship "Ships things"
  run_check "$T"
  expect_exit 1
  expect_out "T3 commands/ship.md is in the redirect list"

t "a command file with no description: fails"
  T=$(mk_tree)
  printf -- '---\nname: x\n---\n' > "$T/commands/go.md"
  run_check "$T"
  expect_exit 1
  expect_out "commands/go.md has no description"

t "every disagreement is reported in one run"
  T=$(mk_tree)
  add_cmd "$T" verify "Run it"
  sed -i 's/Works out what/Works out which/' "$T/CLAUDE.md"
  run_check "$T"
  expect_exit 1
  expect_out "T1 commands/verify.md"
  expect_out "T2 /sparkle:go"

t "the table as shipped agrees with the commands"
  run_check
  expect_exit 0
