#!/usr/bin/env bash
# Tests for scripts/pr-body-guard.sh — the Tier 0 gate over a PR description.
#
# Same claim as commit-guard: this is trustworthy BECAUSE it is a script and
# not a model judgment, which is worth nothing unless something checks the
# script. The gate exists because a PR body was once published from the wrong
# file and the "verification" was a character count — a claim presented instead
# of settled.
#
# Everything here is a pure function of a diff and a markdown file: build a
# throwaway repo, commit a known change, write a known body, assert the exit
# code. No mocking, no model.
#
# The blocking/warning split is deliberate and load-bearing: B* are facts about
# the repository (a wrong risk class is an error, not an opinion), W* are about
# human judgment. A gate that blocks a teammate's hand-written body on
# formatting is a gate that gets disabled — taking B1-B4 with it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

PR_GUARD="${PR_GUARD:-$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/pr-body-guard.sh}"

# --- helpers ----------------------------------------------------------------

# run_pr_guard <repo> <args>... — the guard reads the CWD's git repo, so it must
# run inside the fixture. Invoked via `bash` because that is how production
# calls it; no script in this repo carries an exec bit.
run_pr_guard() {
  local repo="$1"; shift
  OUTPUT=$(cd "$repo" && bash "$PR_GUARD" "$@" 2>&1)
  STATUS=$?
}

# mk_body <repo> <name> — reads the body from stdin, echoes the path written.
# Each case uses a unique name so a stale file from a previous case in the same
# shared repo can never be read by accident.
mk_body() {
  local repo="$1" name="$2"
  cat > "$repo/$name"
  printf '%s' "$repo/$name"
}

# A body with every mandatory section filled, so a case can vary exactly one
# thing. Declares "mutating" — additive_body flips it.
good_body() {
  cat <<'EOF'
**mutating** · renames a thing · **5 min**

One sentence of summary.

## Start here

1. Read the first commit.

## Proof

| | Claim | Check |
|---|---|---|
| OK | tests pass | `bash tests/run.sh` |

## Limits

- Does not prove the migration runs.
EOF
}

additive_body() { good_body | sed 's/\*\*mutating\*\*/**additive**/'; }

# --- shared fixtures --------------------------------------------------------
#
# Each DIFF SHAPE is built once and reused; only the body varies per case.
# A git repo per case cost ~1.3s per assertion against commit-guard's ~0.3s,
# and a slow suite is a suite that stops being run.

ADD_REPO=$(mk_repo);  ADD_BASE=$(git -C "$ADD_REPO" rev-parse HEAD)
commit_files "$ADD_REPO" src/brand-new.ts

MUT_REPO=$(mk_repo);  MUT_BASE=$(git -C "$MUT_REPO" rev-parse HEAD)
write_file "$MUT_REPO" .baseline changed
git -C "$MUT_REPO" commit -qam "modify"

DEL_REPO=$(mk_repo);  DEL_BASE=$(git -C "$DEL_REPO" rev-parse HEAD)
git -C "$DEL_REPO" rm -q .baseline
git -C "$DEL_REPO" commit -qm "delete"

BUMP_REPO=$(mk_repo); BUMP_BASE=$(git -C "$BUMP_REPO" rev-parse HEAD)
write_file "$BUMP_REPO" plugin.json '{ "version": "3.0.0" }'
git -C "$BUMP_REPO" add -A
git -C "$BUMP_REPO" commit -qm "bump"
write_file "$BUMP_REPO" .baseline changed
git -C "$BUMP_REPO" commit -qam "modify"

# --- usage and error paths (exit 2) -----------------------------------------

t "usage: no arguments exits 2"
  run_pr_guard "$ADD_REPO"
  expect_exit 2
  expect_out "usage"

t "usage: a body file that does not exist exits 2"
  run_pr_guard "$ADD_REPO" "$ADD_REPO/nope.md"
  expect_exit 2
  expect_out "body file not found"

t "usage: an unknown flag exits 2 — this gate has no override"
  run_pr_guard "$ADD_REPO" --skip-checks
  expect_exit 2
  expect_out "no override flags"

t "usage: a third argument exits 2 rather than being silently swallowed"
  b=$(additive_body | mk_body "$ADD_REPO" u1.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE" extra
  expect_exit 2

t "usage: an unreadable base ref exits 2"
  b=$(additive_body | mk_body "$ADD_REPO" u2.md)
  run_pr_guard "$ADD_REPO" "$b" does-not-exist
  expect_exit 2
  expect_out "base ref not found"

# --- B1: risk class is a fact about the diff, not an opinion ----------------

t "B1: a modified pre-existing file is mutating, and a body saying so passes"
  b=$(good_body | mk_body "$MUT_REPO" b1a.md)
  run_pr_guard "$MUT_REPO" "$b" "$MUT_BASE"
  expect_exit 0
  expect_out "ok    B1"

t "B1: a body claiming additive over a mutating diff FAILS"
  b=$(additive_body | mk_body "$MUT_REPO" b1b.md)
  run_pr_guard "$MUT_REPO" "$b" "$MUT_BASE"
  expect_exit 1
  expect_out "body says 'additive' but the diff is 'mutating'"

t "B1: a delete is mutating even though nothing was modified"
  b=$(additive_body | mk_body "$DEL_REPO" b1c.md)
  run_pr_guard "$DEL_REPO" "$b" "$DEL_BASE"
  expect_exit 1
  expect_out "the diff is 'mutating'"

t "B1: only-added files are additive, and a body saying so passes"
  b=$(additive_body | mk_body "$ADD_REPO" b1d.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    B1"

t "B1: a body declaring no risk class at all FAILS"
  b=$(good_body | sed '1d' | mk_body "$ADD_REPO" b1e.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "declares no risk class"

t "B1: REGRESSION — prose mentioning the other class does not override the header"
  # The guard once scanned the whole body, so a Decisions bullet discussing
  # "the additive/mutating derivation" set the class and a body headed
  # "additive" was read as "mutating". Found by running the gate on its own PR.
  b=$( { additive_body; printf '
## Decisions

- The additive/mutating derivation is B1.
'; } | mk_body "$MUT_REPO" b1f.md)
  run_pr_guard "$MUT_REPO" "$b" "$MUT_BASE"
  expect_exit 1
  expect_out "body says 'additive' but the diff is 'mutating'"

# --- B2: mandatory sections -------------------------------------------------

t "B2: a body missing Limits FAILS"
  b=$(additive_body | sed '/## Limits/,$d' | mk_body "$ADD_REPO" b2a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Limits(missing)"

t "B2: a section present but empty FAILS — a heading is not content"
  b=$(printf '**additive**\n\n## Start here\n\n1. x\n\n## Proof\n\n## Limits\n\n- y\n' | mk_body "$ADD_REPO" b2b.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Proof(empty)"

t "B2: all three mandatory sections present and filled passes"
  b=$(additive_body | mk_body "$ADD_REPO" b2c.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_out "ok    B2"

t "B2: a heading inside a collapsed block does not satisfy a mandatory section"
  b=$(printf '**additive**\n\n## Start here\n\n1. x\n\n## Proof\n\n- y\n\n<details>\n## Limits\n\n- hidden\n</details>\n' | mk_body "$ADD_REPO" b2d.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_out "B2"

# --- B3: no account-gated session link --------------------------------------

t "B3: a claude.ai session URL FAILS — dead link for every reviewer but the author"
  b=$( { additive_body; printf '\nClaude-Session: https://claude.ai/code/session_011Ng5\n'; } | mk_body "$ADD_REPO" b3a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "B3"

t "B3: a plain attribution footer is fine"
  b=$( { additive_body; printf '\nGenerated by Claude Code\n'; } | mk_body "$ADD_REPO" b3b.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    B3"

# --- B4: a breaking claim needs a version bump ------------------------------

t "B4: claiming a breaking change with no version bump FAILS"
  b=$( { good_body; printf '\n## Rollout & Security\n\n- Breaking: yes.\n'; } | mk_body "$MUT_REPO" b4a.md)
  run_pr_guard "$MUT_REPO" "$b" "$MUT_BASE"
  expect_exit 1
  expect_out "no \"version\" bump"

t "B4: a breaking change alongside a version bump passes"
  b=$( { good_body; printf '\n## Rollout & Security\n\n- Breaking: yes.\n'; } | mk_body "$BUMP_REPO" b4b.md)
  run_pr_guard "$BUMP_REPO" "$b" "$BUMP_BASE"
  expect_exit 0
  expect_out "ok    B4"

t "B4: a body making no breaking claim never runs the check"
  b=$(additive_body | mk_body "$ADD_REPO" b4c.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_no_out "B4"

# --- W*: judgment checks warn, they never block -----------------------------

t "W1: an over-long body warns but still exits 0"
  filler=$(head -c 3000 < /dev/zero | tr '\0' 'x')
  b=$( { additive_body; printf '\n%s\n' "$filler"; } | mk_body "$ADD_REPO" w1a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "WARN  W1"

t "W1: bounds count only the UNCOLLAPSED body — Background does not count against it"
  filler=$(head -c 3000 < /dev/zero | tr '\0' 'x')
  b=$( { additive_body; printf '\n<details>\n%s\n</details>\n' "$filler"; } | mk_body "$ADD_REPO" w1b.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_no_out "WARN  W1"

t "W2: a section saying None warns — delete the section instead"
  b=$( { additive_body; printf '\n## Rollout & Security\n\nNone\n'; } | mk_body "$ADD_REPO" w2a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "WARN  W2"

t "W4: an unfilled template placeholder warns"
  b=$( { additive_body; printf '\n## Decisions\n\n- **<the choice>.** x\n'; } | mk_body "$ADD_REPO" w4a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "WARN  W4"

t "warnings alone never fail the gate"
  b=$( { additive_body; printf '\n## Rollout & Security\n\nN/A\n'; } | mk_body "$ADD_REPO" w5a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "VERDICT: PASS"

# --- regressions -------------------------------------------------------------

t "REGRESSION: a CRLF body does not false-fail every check"
  # Same shape as the commit-guard anchor bug: correct input, one invisible
  # character, gate fails closed. A body authored on Windows must pass.
  b=$(additive_body | sed 's/$/\r/' | mk_body "$ADD_REPO" r1.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "VERDICT: PASS"
