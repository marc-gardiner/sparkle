#!/usr/bin/env bash
# Repro cases for scripts/lib/profile.sh (profile_command, profile_docs) and scripts/profile-check.sh,
# found by the 2026-11-13 bug hunt; not fixed yet. Gated by bug_gate (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/profile

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
# shellcheck source=../../scripts/lib/profile.sh
. "$ROOT/scripts/lib/profile.sh"
PCHECK="$ROOT/scripts/profile-check.sh"

# mk_pf <text> -- PF, a file holding <text>.
mk_pf() { PF=$(mktemp "$TEST_TMP/profile.XXXXXX"); printf '%s\n' "$1" > "$PF"; }

# ---------------------------------------------------------------------------------------------
# Control (runs always): a `[ -f x ]` test line is a command, and `.md` files under docs/ are docs.
# ---------------------------------------------------------------------------------------------
t "control: profile_command keeps '[ -f package.json ] && npm test'"
  mk_pf '## Commands
### Test
```bash
[ -f package.json ] && npm test
```'
  OUTPUT=$(profile_command "$PF" Test); STATUS=0
  expect_out "[ -f package.json ] && npm test"

t "control: profile_docs lists an ASCII docs/ file"
  RC=$(mk_repo); commit_files "$RC" docs/guide.md
  OUTPUT=$(profile_docs "$RC"); STATUS=0
  expect_out "docs/guide.md"

# ---------------------------------------------------------------------------------------------
# BUG-330  scripts/lib/profile.sh profile_command (line ~28) and scripts/profile-check.sh P7
#          (line ~387): the "[placeholder]" test is `^\[[^[:space:]]`, a `[` with no space after it.
#
# The comment says that spares `[ -f x ] && ...`, but the bash test form `[[ -f x ]] && ...` (and a
# PowerShell type literal `[Environment]::...`) also has a non-space after its first `[`. Such a line
# is dropped as a placeholder: profile_command prints nothing for a block that holds a real
# command, and P7 FAILs a valid profile with "a block with no command line".
# ---------------------------------------------------------------------------------------------
t "BUG-330: profile_command keeps a '[[ -f package.json ]] && npm test' line"
  if bug_gate "BUG-330"; then
    mk_pf '## Commands
### Test
```bash
[[ -f package.json ]] && npm test
```'
    OUTPUT=$(profile_command "$PF" Test); STATUS=0
    expect_out "[[ -f package.json ]] && npm test"
  fi

t "BUG-330: profile_command_state says 'command' for a block of one '[[ ... ]] &&' line"
  if bug_gate "BUG-330"; then
    mk_pf '## Commands
### Test
```bash
[[ -f package.json ]] && npm test
```'
    OUTPUT=$(profile_command_state "$PF" Test); STATUS=0
    [ "$OUTPUT" = command ] && _ok || _no "a recorded test command was read as '$OUTPUT'" "$OUTPUT"
  fi

t "BUG-330: P7 passes a profile whose Test block is '[[ -f package.json ]] && npm test'"
  if bug_gate "BUG-330"; then
    RP=$(mk_repo)
    mkdir -p "$RP/.sparkle"
    printf '# Readme\n' > "$RP/README.md"
    git -C "$RP" add -A
    git -C "$RP" commit -qm readme
    cat > "$RP/.sparkle/profile.md" <<'PROFILE'
# Project profile

<!-- sparkle:profile 1 · format: templates/profile-template.md · checked by scripts/profile-check.sh -->

## Commands
### Test
```bash
[[ -f package.json ]] && npm test
```

## Sources
| Question | State | Source | Checked |
|---|---|---|---|
| purpose | none | confirmed at ignite | 2026-11-11 |
| personas | none | confirmed at ignite | 2026-11-11 |
| principles | none | confirmed at ignite | 2026-11-11 |
| architecture | none | confirmed at ignite | 2026-11-11 |
| layout | none | confirmed at ignite | 2026-11-11 |
| testing | none | confirmed at ignite | 2026-11-11 |
| stack | none | confirmed at ignite | 2026-11-11 |
| external-systems | none | confirmed at ignite | 2026-11-11 |
| commands | value | README.md | 2026-11-11 |
| known-failures | none | ran at ignite, none failing | 2026-11-11 |
PROFILE
    OUTPUT=$(cd "$RP" && bash "$PCHECK" 2>&1 | tr -d '\r'; exit "${PIPESTATUS[0]}"); STATUS=$?
    expect_exit 0
    expect_no_out "P7 commands"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-331  scripts/lib/profile.sh profile_docs (line ~58): `git ls-files` without -z or
#          -c core.quotepath=off.
#
# git prints a path with a non-ASCII byte C-quoted ("docs/gu\303\255a.md", quotes included), so the
# awk rules, all anchored on the path's first letters, match nothing and the doc is silently left
# out of the probe's DOCS section and of --provenance's comparison. scripts/outcome-git.sh passes
# `-c core.quotepath=off` for this reason.
# ---------------------------------------------------------------------------------------------
t "BUG-331: profile_docs lists a tracked doc whose name has a non-ASCII letter"
  if bug_gate "BUG-331"; then
    R2=$(mk_repo); commit_files "$R2" "docs/guía.md" "docs/guide.md"
    OUTPUT=$(profile_docs "$R2"); STATUS=0
    expect_out "docs/guide.md"
    expect_out "docs/guía.md"
  fi

