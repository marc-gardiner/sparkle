# shellcheck shell=bash
# Shared prologue for the bug-hunt repro suite (tests/bug-hunt/*.test.sh).
#
# Phase 54's 30 defects all shipped, so `bug_gate` was deleted once its last
# caller went away — every case from that hunt now runs unconditionally as a
# plain regression test. ROADMAP.md Phase 85 (2026-09-26) found 12 more
# defects that are NOT fixed yet, so `bug_gate` is reintroduced below for
# their cases specifically: red by design, and skipped in the ordinary run so
# `bash tests/run.sh` stays green until each one is fixed, per the convention
# CLAUDE.md's "Running the Tests" section documents.
#
#   bash tests/run.sh bug-hunt                   # skips these cases (green)
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt  # runs them (red until fixed)
#
# What remains here besides the gate is fixtures: the paths tests/run.sh does
# not export, and the repo/hook helpers these cases need beyond tests/lib/assert.sh.
#
# This directory is a staging area, not a permanent home. Phase 54's own cases
# belong in tests/scripts/ and tests/hooks/ beside their siblings once this
# hunt's cases are resolved too — see ROADMAP.md Phase 54.
#
# Sourced instead of $ASSERT: it sources $ASSERT itself, then adds the paths
# tests/run.sh does not export and the fixtures these repros need.

. "$ASSERT"

# bug_gate <BUG-id> — 0 (run the case) if SPARKLE_BUGHUNT=1, 1 (skip it,
# printing why) otherwise. Wrap a still-unfixed case's body in
# `if bug_gate "BUG-31"; then ... fi` so the ordinary unconditional
# `bash tests/run.sh` run stays green. A file gated this way still needs at
# least one case that runs unconditionally (its "control", asserting the
# neighbouring CORRECT behaviour) or the runner's "file ran no assertions at
# all" check fires on a default run.
bug_gate() {
  if [ "${SPARKLE_BUGHUNT:-0}" = "1" ]; then
    return 0
  fi
  printf '  SKIP  %s (unfixed defect, ROADMAP.md Phase 85 — set SPARKLE_BUGHUNT=1 to run)\n' "$1"
  return 1
}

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
