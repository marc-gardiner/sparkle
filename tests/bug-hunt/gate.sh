# shellcheck shell=bash
# Shared prologue for the bug-hunt repro suite (tests/bug-hunt/*.test.sh).
#
# EVERY GATE IS GONE, again. These files began as repros for defects that were
# still unfixed, so each case was red and skipped behind `bug_gate <BUG-id>`
# unless SPARKLE_BUGHUNT=1 was set. Phase 54's 30 defects shipped across
# PR1-PR5; ROADMAP.md Phase 85's hunt brought the gate back, and its last eight
# gated defects shipped in 9.1.7. Every case now runs unconditionally in the
# ordinary suite as a plain regression test, and `bug_gate` has been deleted
# along with its last caller. SPARKLE_BUGHUNT gates nothing.
#
#   bash tests/run.sh bug-hunt   # green, like any other directory
#
# What remains here is fixtures: the paths tests/run.sh does not export, and
# the repo/hook helpers these cases need beyond tests/lib/assert.sh.
#
# This directory is a staging area, not a permanent home. With both hunts'
# gated cases resolved, every case here belongs in tests/scripts/, tests/hooks/
# or tests/tools/ beside its siblings — see ROADMAP.md Phase 54.
#
# Sourced instead of $ASSERT: it sources $ASSERT itself, then adds the paths
# tests/run.sh does not export and the fixtures these repros need.

. "$ASSERT"

BUGHUNT_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

# Paths tests/run.sh does not export.
REFERENCE_GUARD="$BUGHUNT_ROOT/scripts/reference-guard.sh"
AGENT_REGISTRY_GUARD="$BUGHUNT_ROOT/scripts/agent-registry-guard.sh"
TAXONOMY_SETS="$BUGHUNT_ROOT/scripts/lib/taxonomy-sets.sh"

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
