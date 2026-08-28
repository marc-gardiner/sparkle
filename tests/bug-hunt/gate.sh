# shellcheck shell=bash
# Shared prologue for the bug-hunt repro suite (tests/bug-hunt/*.test.sh).
#
# Every file here asserts the CORRECT behaviour of a defect that is still
# unfixed, so every file here is RED. That would turn the build red for
# everyone, so the whole tree is gated behind one environment variable:
#
#   bash tests/run.sh                              # normal suite, green
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt   # the repros, red
#
# As each bug is fixed, delete its `bug_gate` line so the case runs
# unconditionally and becomes an ordinary regression test. When the last one
# is un-gated, delete this file and move the cases into tests/scripts/ and
# tests/hooks/ alongside their siblings.
#
# Sourced instead of $ASSERT: it sources $ASSERT itself, then adds the paths
# tests/run.sh does not export and the fixtures these repros need.

. "$ASSERT"

BUGHUNT_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

# Paths tests/run.sh does not export.
REFERENCE_GUARD="$BUGHUNT_ROOT/scripts/reference-guard.sh"
AGENT_REGISTRY_GUARD="$BUGHUNT_ROOT/scripts/agent-registry-guard.sh"
TAXONOMY_SETS="$BUGHUNT_ROOT/scripts/lib/taxonomy-sets.sh"

# bug_gate <BUG-id> — call as the first line of a case. Records one passing
# assertion naming the skip (the runner fails a file that asserts nothing) and
# returns 1 so the caller can `return`/`continue` past the real case.
bug_gate() {
  if [ "${SPARKLE_BUGHUNT:-0}" = "1" ]; then
    return 1
  fi
  STATUS=0 OUTPUT="skipped $1 (set SPARKLE_BUGHUNT=1 to run the repros)"
  expect_out "skipped $1"
  return 0
}

# --- fixtures the repros need beyond assert.sh's ----------------------------

# mk_bare_repo [dir-infix] — a baselined repo whose PATH contains the given
# infix, so a case can put "push", a space, or a non-ASCII byte in the path
# itself. mktemp keeps two calls with the same infix from colliding; every git
# call is silenced because the path is returned on stdout and any stray git
# chatter would be captured as part of it.
mk_bare_repo() {
  local d
  d=$(mktemp -d "$TEST_TMP/${1:-repo}.XXXXXX")
  {
    git -C "$d" init -q
    git -C "$d" config user.email "test@example.invalid"
    git -C "$d" config user.name "Sparkle Test"
    git -C "$d" config commit.gpgsign false
    git -C "$d" config core.autocrlf false
    : > "$d/.baseline"
    git -C "$d" add -A
    git -C "$d" commit -qm "baseline"
  } >/dev/null 2>&1
  printf '%s' "$d"
}

# mk_sparkle_repo [dir-infix] — as above plus a .sparkle/sparkle-config.md
# declaring the CURRENT branch protected, which is what the branch guard reads.
mk_sparkle_repo() {
  local d branch
  d=$(mk_bare_repo "${1:-repo}")
  branch=$(git -C "$d" symbolic-ref --quiet --short HEAD)
  mkdir -p "$d/.sparkle"
  printf 'protected_branches: [%s]\n' "$branch" > "$d/.sparkle/sparkle-config.md"
  { git -C "$d" add -A; git -C "$d" commit -qm "sparkle config"; } >/dev/null 2>&1
  printf '%s' "$d"
}

# current_branch <repo>
current_branch() { git -C "$1" symbolic-ref --quiet --short HEAD; }

# run_hook <hook-path> <command-string> <cwd> — feeds the PreToolUse JSON the
# hook contract specifies on stdin. Sets STATUS and OUTPUT.
run_hook() {
  local hook="$1" command="$2" cwd="$3" payload
  payload=$(COMMAND="$command" CWD="$cwd" \
    "${JQ:-jq}" -n --arg c "$command" --arg d "$cwd" \
    '{tool_input: {command: $c}, cwd: $d}')
  OUTPUT=$(printf '%s' "$payload" | bash "$hook" 2>&1)
  STATUS=$?
}
