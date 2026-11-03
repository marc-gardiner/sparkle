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
# The blocking/warning split is deliberate and load-bearing: B* are facts
# (a missing section, a dead link, an unbacked breaking claim), W* are human
# judgment. A gate that blocks a teammate's hand-written body on formatting is
# a gate that gets disabled — taking B1-B3 with it.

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

# A body with all three mandatory sections filled, so a case can vary exactly
# one thing.
good_body() {
  cat <<'EOF'
## Intent

One sentence of plain-language intent.

## Story

- 🎯 **Goal** — why this started.

## Verification

- ✅ Tests pass — `bash tests/run.sh`
EOF
}

# --- shared fixtures --------------------------------------------------------

ADD_REPO=$(mk_repo)
commit_files "$ADD_REPO" src/brand-new.ts
ADD_BASE=$(git -C "$ADD_REPO" rev-parse HEAD~1)

# B3 is scoped to .claude-plugin/plugin.json specifically (bug hunt
# 2026-09-26, BUG-56) — CLAUDE.md's "Updating the Plugin" section requires
# THAT file's own version field to move, not any *.json's.
BUMP_REPO=$(mk_repo)
write_file "$BUMP_REPO" .claude-plugin/plugin.json '{ "version": "3.0.0" }'
git -C "$BUMP_REPO" add -A
git -C "$BUMP_REPO" commit -qm "bump"
BUMP_BASE=$(git -C "$BUMP_REPO" rev-parse HEAD~1)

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
  b=$(good_body | mk_body "$ADD_REPO" u1.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE" extra
  expect_exit 2

t "usage: an unreadable base ref exits 2"
  b=$(good_body | mk_body "$ADD_REPO" u2.md)
  run_pr_guard "$ADD_REPO" "$b" does-not-exist
  expect_exit 2
  expect_out "base ref not found"

# --- B1: the three mandatory sections ----------------------------------------

t "B1: all three sections present and filled passes"
  b=$(good_body | mk_body "$ADD_REPO" b1a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    B1"

t "B1: a body missing Verification FAILS"
  b=$(good_body | sed '/## Verification/,$d' | mk_body "$ADD_REPO" b1b.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Verification(missing)"

t "B1: a body missing Story FAILS"
  b=$(good_body | sed '/## Story/,/## Verification/{/## Verification/!d}' | mk_body "$ADD_REPO" b1c.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Story(missing)"

t "B1: a body missing Intent FAILS"
  b=$(good_body | sed '/## Intent/,/## Story/{/## Story/!d}' | mk_body "$ADD_REPO" b1d.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Intent(missing)"

t "B1: a section present but empty FAILS — a heading is not content"
  b=$(printf '## Intent\n\nfilled\n\n## Story\n\n## Verification\n\n- ok\n' | mk_body "$ADD_REPO" b1e.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Story(empty)"

t "B1: HTML comments alone do not count as content"
  b=$(printf '## Intent\n\n<!-- fill this in -->\n\n## Story\n\n- x\n\n## Verification\n\n- ok\n' | mk_body "$ADD_REPO" b1f.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Intent(empty)"

# --- B2: no account-gated session link --------------------------------------

t "B2: a claude.ai session URL FAILS — dead link for every reviewer but the author"
  b=$( { good_body; printf '\nClaude-Session: https://claude.ai/code/session_011Ng5\n'; } | mk_body "$ADD_REPO" b2a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "B2"

t "B2: a plain attribution footer is fine"
  b=$( { good_body; printf '\nGenerated by Claude Code\n'; } | mk_body "$ADD_REPO" b2b.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    B2"

t "B2: REGRESSION — incidental prose mentioning the pattern does not trip the check"
  # A changelog entry, or a PR explaining why the link is banned, quotes the
  # bare host+path back without a scheme. Only an actual clickable link
  # (scheme immediately before the host) should trigger B2.
  b=$( { good_body; printf '\nNo session link (claude.ai/code/session_...) should appear in the body.\n'; } | mk_body "$ADD_REPO" b2c.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    B2"

# --- B3: a breaking claim needs a version bump ------------------------------

t "B3: claiming a breaking change with no version bump FAILS"
  b=$( { good_body; printf '\n**Breaking**: renames a required file.\n'; } | mk_body "$ADD_REPO" b3a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "no \"version\" bump"

t "B3: a breaking change alongside a version bump passes"
  b=$( { good_body; printf '\n**Breaking**: renames a required file.\n'; } | mk_body "$BUMP_REPO" b3b.md)
  run_pr_guard "$BUMP_REPO" "$b" "$BUMP_BASE"
  expect_exit 0
  expect_out "ok    B3"

t "B3: a body making no breaking claim never runs the check"
  b=$(good_body | mk_body "$ADD_REPO" b3c.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_no_out "B3"

t "B3: REGRESSION — incidental prose mentioning 'breaking' does not trip the check"
  # A Story beat describing risk/breaking status as "a pure function of the
  # diff" is not a claim that THIS PR is breaking. Only the bolded callout
  # § 1.2 specifies ("**Breaking**: ...") should trigger B3.
  b=$( { good_body; printf '\n- breaking status is a pure function of the diff\n'; } | mk_body "$ADD_REPO" b3d.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_no_out "B3"

# --- W*: judgment checks warn, they never block -----------------------------

t "W1: a heading with nothing under it warns but still exits 0"
  b=$( { good_body; printf '\n## Rollout\n\n## Done\n'; } | mk_body "$ADD_REPO" w1a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "WARN  W1"

t "W1: no warning when every heading has content"
  b=$(good_body | mk_body "$ADD_REPO" w1b.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_no_out "WARN  W1"

t "W2: an unfilled template placeholder warns"
  b=$( { good_body; printf '\n## Notes\n\n- <what>\n'; } | mk_body "$ADD_REPO" w2a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "WARN  W2"

t "warnings alone never fail the gate"
  b=$( { good_body; printf '\n## Notes\n\nTODO\n'; } | mk_body "$ADD_REPO" w3a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "VERDICT: PASS"

# --- B4: the trust package (only with --require-trust-package) ---------------

# good_body plus a trust package with a filled "Not covered".
tp_body() {
  good_body
  cat <<'EOF'

## Trust package

- **Tests** — 10/10 (`build-verifier-agent`, phase 2).
- **Mutation** — 12/13 killed on the phase diff.

### Not covered
- retry path under concurrent writes — deferred to the reflection.
EOF
}

t "B4: without --require-trust-package, a body with no trust package still passes"
  b=$(good_body | mk_body "$ADD_REPO" b4a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_no_out "B4"

t "B4: with --require-trust-package, a full trust package passes"
  b=$(tp_body | mk_body "$ADD_REPO" b4b.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    B4"

t "B4: with --require-trust-package and no trust package, FAILS"
  b=$(good_body | mk_body "$ADD_REPO" b4c.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "no '## Trust package' section"

t "B4: a trust package with an empty 'Not covered' FAILS — green-only is an advert"
  b=$( { good_body; printf '\n## Trust package\n\n- **Tests** — 10/10.\n\n### Not covered\n'; } | mk_body "$ADD_REPO" b4d.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Not covered"

t "B4: a trust package that is only subheadings FAILS"
  b=$( { good_body; printf '\n## Trust package\n\n### Summary\n\n### Not covered\n'; } | mk_body "$ADD_REPO" b4e.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "empty apart from subheadings"

t "B4: the flag is not an override — B1 still fails a body missing Verification"
  b=$( { printf '## Intent\n\nx\n\n## Story\n\n- 🎯 **Goal** — x\n\n## Trust package\n\n- x\n\n### Not covered\n\n- y\n'; } | mk_body "$ADD_REPO" b4f.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "B1"

# --- regressions -------------------------------------------------------------

t "REGRESSION: a CRLF body does not false-fail every check"
  # Same shape as the commit-guard anchor bug: correct input, one invisible
  # character, gate fails closed. A body authored on Windows must pass.
  b=$(good_body | sed 's/$/\r/' | mk_body "$ADD_REPO" r1.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "VERDICT: PASS"

# --- the shipped close-out template --------------------------------------------
#
# /sparkle:close is now REQUIRED to run this guard over the body it composes
# (context/close/merge-and-pr.md Step 5A.3b), with no override. That makes the
# template it composes from a dependency of the gate: if the shipped shape
# cannot pass, every close-out run halts on a body the command itself wrote.
#
# The template's placeholders are prose in square brackets, which the guard is
# indifferent to — it checks structure, not content. What this pins is that the
# structure is the § 1.2 structure, so the pre-Phase-1b shape (What this changes
# / Summary / Implementation Phases / Risk Class) cannot come back unnoticed.

REPO_ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
TEMPLATE_SRC="$REPO_ROOT/context/close/merge-and-pr.md"

# The first fenced markdown block after the 5A.3 heading — the body template.
extract_closeout_template() {
  awk '
    /^#### 5A\.3: Generate PR Description/ { seen = 1 }
    seen && /^```markdown$/ && !grabbing { grabbing = 1; next }
    grabbing && /^```$/ { exit }
    grabbing { print }
  ' "$TEMPLATE_SRC"
}

t "close-out template: the 5A.3 block is still extractable"
  TEMPLATE=$(extract_closeout_template)
  OUTPUT="$TEMPLATE"; STATUS=0
  expect_out "## Intent"

t "close-out template: the shipped body shape PASSES the gate /sparkle:close must run"
  b=$(extract_closeout_template | mk_body "$ADD_REPO" tmpl1.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0

t "close-out template: PASSES with --require-trust-package (the flag close actually passes)"
  # close runs `pr-body-guard.sh --require-trust-package` — if the template's own
  # Trust package / Not covered shape cannot clear B4, every close-out halts.
  b=$(extract_closeout_template | mk_body "$ADD_REPO" tmpl1b.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    B4"

t "close-out template: carries § 2.1's Where it deviated beat"
  OUTPUT=$(extract_closeout_template); STATUS=0
  expect_out "## Where it deviated"

t "close-out template: no session URL — B2 would block the body it generates"
  OUTPUT=$(extract_closeout_template); STATUS=0
  expect_no_out "claude.ai/code/session_"

t "close-out template: the retired pre-Phase-1b sections are gone"
  OUTPUT=$(extract_closeout_template); STATUS=0
  expect_no_out "## Implementation Phases"
  expect_no_out "## Risk Class"
  expect_no_out "## What this changes"

t "close-out template: its breaking-change instructions do not themselves trip B3"
  # The template explains how to write the bolded Breaking sentence. If it spells
  # the literal token out, B3 fires on every body generated from it and demands a
  # version bump that most tasks have no reason to make.
  OUTPUT=$(extract_closeout_template); STATUS=0
  expect_no_out "**Breaking**:"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-69: the repo's own UNFILLED PR template fails B1 — a multi-line comment is not Intent"
  R69=$(mk_repo)
  B69=$(mk_body "$R69" tpl69.md < "$(cd "$(dirname "$ASSERT")/../.." && pwd)/.github/pull_request_template.md")
  run_pr_guard "$R69" "$B69" HEAD
  expect_exit 1
  expect_out "Intent(empty)"

t "BUG-69: a section holding only a multi-line comment is empty"
  B69b=$(mk_body "$R69" c69b.md <<'EOF2'
## Intent

<!--
  Plain language, 2-4 sentences.
-->

## Story

- 🎯 **Goal** — real beat

## Verification

- ✅ 3 passed
EOF2
)
  run_pr_guard "$R69" "$B69b" HEAD
  expect_exit 1
  expect_out "Intent(empty)"

t "BUG-69 control: prose AFTER a multi-line comment counts as content"
  B69c=$(mk_body "$R69" c69c.md <<'EOF2'
## Intent

<!--
  guidance
-->
Real intent, written below the guidance.

## Story

- 🎯 **Goal** — real beat

## Verification

- ✅ 3 passed
EOF2
)
  run_pr_guard "$R69" "$B69c" HEAD
  expect_exit 0

t "BUG-69 control: prose on the same line as a closing '-->' counts as content"
  B69d=$(mk_body "$R69" c69d.md <<'EOF2'
## Intent

<!-- guidance
 more --> Real intent.

## Story

- 🎯 **Goal** — real beat

## Verification

- ✅ 3 passed
EOF2
)
  run_pr_guard "$R69" "$B69d" HEAD
  expect_exit 0
