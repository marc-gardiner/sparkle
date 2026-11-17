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
# The blocking/warning split is deliberate and load-bearing: the blocking checks are facts
# (a missing section, a dead link, an unbacked breaking claim), the warnings are human
# judgment. A gate that blocks a teammate's hand-written body on formatting is
# a gate that gets disabled — taking the mandatory, no-session-link and breaking-bump checks with it.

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

# breaking-bump is scoped to .claude-plugin/plugin.json specifically (bug hunt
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

# --- mandatory: the three mandatory sections ----------------------------------------

t "mandatory: all three sections present and filled passes"
  b=$(good_body | mk_body "$ADD_REPO" b1a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    mandatory:"

t "mandatory: a body missing Verification FAILS"
  b=$(good_body | sed '/## Verification/,$d' | mk_body "$ADD_REPO" b1b.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Verification(missing)"

t "mandatory: a body missing Story FAILS"
  b=$(good_body | sed '/## Story/,/## Verification/{/## Verification/!d}' | mk_body "$ADD_REPO" b1c.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Story(missing)"

t "mandatory: a body missing Intent FAILS"
  b=$(good_body | sed '/## Intent/,/## Story/{/## Story/!d}' | mk_body "$ADD_REPO" b1d.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Intent(missing)"

t "mandatory: a section present but empty FAILS — a heading is not content"
  b=$(printf '## Intent\n\nfilled\n\n## Story\n\n## Verification\n\n- ok\n' | mk_body "$ADD_REPO" b1e.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Story(empty)"

t "mandatory: HTML comments alone do not count as content"
  b=$(printf '## Intent\n\n<!-- fill this in -->\n\n## Story\n\n- x\n\n## Verification\n\n- ok\n' | mk_body "$ADD_REPO" b1f.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Intent(empty)"

# --- no-session-link: no account-gated session link --------------------------------------

t "no-session-link: a claude.ai session URL FAILS — dead link for every reviewer but the author"
  b=$( { good_body; printf '\nClaude-Session: https://claude.ai/code/session_011Ng5\n'; } | mk_body "$ADD_REPO" b2a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "  no-session-link: "

t "no-session-link: a plain attribution footer is fine"
  b=$( { good_body; printf '\nGenerated by Claude Code\n'; } | mk_body "$ADD_REPO" b2b.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    no-session-link:"

t "no-session-link: REGRESSION — incidental prose mentioning the pattern does not trip the check"
  # A changelog entry, or a PR explaining why the link is banned, quotes the
  # bare host+path back without a scheme. Only an actual clickable link
  # (scheme immediately before the host) should trigger no-session-link.
  b=$( { good_body; printf '\nNo session link (claude.ai/code/session_...) should appear in the body.\n'; } | mk_body "$ADD_REPO" b2c.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    no-session-link:"

# --- breaking-bump: a breaking claim needs a version bump ------------------------------

t "breaking-bump: claiming a breaking change with no version bump FAILS"
  b=$( { good_body; printf '\n**Breaking**: renames a required file.\n'; } | mk_body "$ADD_REPO" b3a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "no \"version\" bump"

t "breaking-bump: a breaking change alongside a version bump passes"
  b=$( { good_body; printf '\n**Breaking**: renames a required file.\n'; } | mk_body "$BUMP_REPO" b3b.md)
  run_pr_guard "$BUMP_REPO" "$b" "$BUMP_BASE"
  expect_exit 0
  expect_out "ok    breaking-bump:"

t "breaking-bump: a body making no breaking claim never runs the check"
  b=$(good_body | mk_body "$ADD_REPO" b3c.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_no_out "  breaking-bump: "

t "breaking-bump: REGRESSION — incidental prose mentioning 'breaking' does not trip the check"
  # A Story beat describing risk/breaking status as "a pure function of the
  # diff" is not a claim that THIS PR is breaking. Only the bolded callout
  # the PR body section specifies ("**Breaking**: ...") should trigger breaking-bump.
  b=$( { good_body; printf '\n- breaking status is a pure function of the diff\n'; } | mk_body "$ADD_REPO" b3d.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_no_out "  breaking-bump: "

# --- warnings: judgment checks warn, they never block -----------------------------

t "no-empty: a heading with nothing under it warns but still exits 0"
  b=$( { good_body; printf '\n## Rollout\n\n## Done\n'; } | mk_body "$ADD_REPO" w1a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "WARN  no-empty:"

t "no-empty: no warning when every heading has content"
  b=$(good_body | mk_body "$ADD_REPO" w1b.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_no_out "WARN  no-empty:"

t "unfilled: an unfilled template placeholder warns"
  b=$( { good_body; printf '\n## Notes\n\n- <what>\n'; } | mk_body "$ADD_REPO" w2a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "WARN  unfilled:"

t "warnings alone never fail the gate"
  b=$( { good_body; printf '\n## Notes\n\nTODO\n'; } | mk_body "$ADD_REPO" w3a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "VERDICT: PASS"

# --- trust-package: the trust package (only with --require-trust-package) ---------------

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

t "trust-package: without --require-trust-package, a body with no trust package still passes"
  b=$(good_body | mk_body "$ADD_REPO" b4a.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_no_out "  trust-package: "

t "trust-package: with --require-trust-package, a full trust package passes"
  b=$(tp_body | mk_body "$ADD_REPO" b4b.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    trust-package:"

t "trust-package: with --require-trust-package and no trust package, FAILS"
  b=$(good_body | mk_body "$ADD_REPO" b4c.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "no '## Trust package' section"

t "trust-package: a trust package with an empty 'Not covered' FAILS — green-only is an advert"
  b=$( { good_body; printf '\n## Trust package\n\n- **Tests** — 10/10.\n\n### Not covered\n'; } | mk_body "$ADD_REPO" b4d.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Not covered"

t "trust-package: a trust package that is only subheadings FAILS"
  b=$( { good_body; printf '\n## Trust package\n\n### Summary\n\n### Not covered\n'; } | mk_body "$ADD_REPO" b4e.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "empty apart from subheadings"

t "trust-package: the flag is not an override — mandatory still fails a body missing Verification"
  b=$( { printf '## Intent\n\nx\n\n## Story\n\n- 🎯 **Goal** — x\n\n## Trust package\n\n- x\n\n### Not covered\n\n- y\n'; } | mk_body "$ADD_REPO" b4f.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "  mandatory: "

# --- mandatory and trust-package with a pointer-only Verification (context/pr-conventions.md § Beats that gain a link or citation) ---
#
# On a Sparkle PR the trust package states the evidence once, and Verification is a pointer to it.
# mandatory wants Verification non-empty, and a pointer is non-empty: it passes. What keeps the pointer
# honest is trust-package -- a pointer to a package that is missing or empty is refused.

# pointer_body [<trust package block>] -- good_body with its Verification replaced by the pointer.
pointer_body() {
  cat <<'EOF'
## Intent

One sentence of plain-language intent.

## Story

- 🎯 **Goal** — why this started.

## Verification

See Trust package below.
EOF
  [ -z "${1:-}" ] || printf '\n%s\n' "$1"
}

t "twin: a pointer-only Verification passes with --require-trust-package when the package is present"
  b=$(pointer_body "$(printf '## Trust package\n\n- **E2E** — pass.\n\n### Not covered\n\n- retry path — deferred.')" | mk_body "$ADD_REPO" d2a.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    mandatory:"
  expect_out "ok    trust-package:"

t "twin: a pointer-only Verification fails with --require-trust-package when the package is missing"
  b=$(pointer_body | mk_body "$ADD_REPO" d2b.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "no '## Trust package' section"

t "twin: a pointer-only Verification fails when the package is only subheadings"
  b=$(pointer_body "$(printf '## Trust package\n\n### Not covered\n')" | mk_body "$ADD_REPO" d2c.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "  trust-package: "

t "twin: an empty Verification still fails mandatory, pointer allowed or not"
  b=$( { printf '## Intent\n\nx\n\n## Story\n\n- 🎯 **Goal** — x\n\n## Verification\n\n'; printf '## Trust package\n\n- x\n\n### Not covered\n\n- y\n'; } | mk_body "$ADD_REPO" d2d.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Verification(empty)"

# --- deviations: Where it deviated carries the task file's facts (only with --task) ---------

# mk_dev_task <name> <earlier|none> -- a task file with three built phases whose second phase's gate
# was asked twice (earlier) or once (none). Echoes the path.
mk_dev_task() {
  local f="$ADD_REPO/$1-task.md"
  {
    printf '# Task: demo\n\n## Implementation Roadmap\n\n### Phases\n- [x] Phase 1: one\n- [x] Phase 2: two\n- [x] Phase 3: three\n\n'
    printf '## Trust Ledger\n\n```yaml\n- phase: 1\n  phase_gate: {verdict: approved, by: human, at: 2026-11-01T09:00:00Z}\n'
    if [ "$2" = earlier ]; then
      printf -- '- phase: 2\n  phase_gate: {verdict: approved, by: human, at: 2026-11-02T09:00:00Z, earlier: "changes-requested at 2026-11-01T10:00:00Z: add a null check"}\n'
    else
      printf -- '- phase: 2\n  phase_gate: {verdict: approved, by: human, at: 2026-11-02T09:00:00Z}\n'
    fi
    printf -- '- phase: 3\n  phase_gate: {verdict: approved, by: human, at: 2026-11-03T09:00:00Z}\n```\n'
  } > "$f"
  printf '%s' "$f"
}

# dev_body <the lines under "## Where it deviated"> -- a body with that section after Intent.
dev_body() {
  printf '## Intent\n\nOne sentence of plain-language intent.\n\n## Where it deviated\n\n%s\n\n' "$1"
  printf '## Story\n\n- 🎯 **Goal** — why this started.\n\n## Verification\n\nSee Trust package below.\n'
}

DEV_FACTS='- phases planned: 3
- phases built: 3
- phase 2 gate: changes-requested at 2026-11-01T10:00:00Z: add a null check'

t "deviations: the task file's lines pasted word for word, with prose after them, pass"
  tf=$(mk_dev_task b7a earlier)
  b=$(dev_body "$DEV_FACTS

Phase 2 was redone after review asked for a null check." | mk_body "$ADD_REPO" b7a.md)
  run_pr_guard "$ADD_REPO" --task "$tf" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    deviations:"

t "deviations: a task whose gates were all approved first time has two lines to paste, and passes"
  tf=$(mk_dev_task b7b none)
  b=$(dev_body "- phases planned: 3
- phases built: 3

No deviations: all 3 phases built as planned." | mk_body "$ADD_REPO" b7b.md)
  run_pr_guard "$ADD_REPO" --task "$tf" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    deviations:"

t "deviations twin: a body whose phase count differs from the task file fails"
  tf=$(mk_dev_task b7c earlier)
  b=$(dev_body "- phases planned: 4
- phases built: 3
- phase 2 gate: changes-requested at 2026-11-01T10:00:00Z: add a null check" | mk_body "$ADD_REPO" b7c.md)
  run_pr_guard "$ADD_REPO" --task "$tf" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "FAIL  deviations:"
  expect_out "phases planned: 3"

t "deviations twin: the right lines plus a second, wrong phase count fails"
  tf=$(mk_dev_task b7d earlier)
  b=$(dev_body "$DEV_FACTS
- phases planned: 4" | mk_body "$ADD_REPO" b7d.md)
  run_pr_guard "$ADD_REPO" --task "$tf" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "FAIL  deviations:"
  expect_out "phases planned: 4"

t "deviations twin: a gate answer left out of the body fails"
  tf=$(mk_dev_task b7e earlier)
  b=$(dev_body "- phases planned: 3
- phases built: 3

No deviations." | mk_body "$ADD_REPO" b7e.md)
  run_pr_guard "$ADD_REPO" --task "$tf" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "FAIL  deviations:"
  expect_out "changes-requested"

t "deviations twin: a gate answer the task file does not show fails"
  tf=$(mk_dev_task b7f none)
  b=$(dev_body "- phases planned: 3
- phases built: 3
- phase 1 gate: changes-requested at 2026-11-01T10:00:00Z: invented" | mk_body "$ADD_REPO" b7f.md)
  run_pr_guard "$ADD_REPO" --task "$tf" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "FAIL  deviations:"

t "deviations twin: a line that differs only in case does not count as pasted"
  tf=$(mk_dev_task b7g earlier)
  b=$(dev_body "- Phases planned: 3
- phases built: 3
- phase 2 gate: changes-requested at 2026-11-01T10:00:00Z: add a null check" | mk_body "$ADD_REPO" b7g.md)
  run_pr_guard "$ADD_REPO" --task "$tf" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "FAIL  deviations:"

t "deviations twin: a body with no Where it deviated section fails with --task"
  tf=$(mk_dev_task b7i none)
  b=$(good_body | mk_body "$ADD_REPO" b7i.md)
  run_pr_guard "$ADD_REPO" --task "$tf" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "no '## Where it deviated' section"

t "deviations twin: without --task the same body is not checked"
  b=$(good_body | mk_body "$ADD_REPO" b7j.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_no_out "  deviations: "

t "deviations twin: without --task a wrong phase count is not checked"
  b=$(dev_body "- phases planned: 4" | mk_body "$ADD_REPO" b7k.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_no_out "  deviations: "

t "deviations: --task is not an override -- mandatory still fails a body missing Verification"
  tf=$(mk_dev_task b7l none)
  b=$(dev_body "- phases planned: 3
- phases built: 3" | sed '/## Verification/,$d' | mk_body "$ADD_REPO" b7l.md)
  run_pr_guard "$ADD_REPO" --task "$tf" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Verification(missing)"

t "deviations usage: a task file that does not exist exits 2"
  b=$(dev_body "- phases planned: 3" | mk_body "$ADD_REPO" b7m.md)
  run_pr_guard "$ADD_REPO" --task "$ADD_REPO/no-such-task.md" "$b" "$ADD_BASE"
  expect_exit 2
  expect_out "task file not found"

t "deviations usage: --task with no value exits 2"
  run_pr_guard "$ADD_REPO" --task
  expect_exit 2
  expect_out "--task needs a task file"

t "deviations: --task goes with --require-trust-package, as close passes both"
  tf=$(mk_dev_task b7n none)
  b=$( { dev_body "- phases planned: 3
- phases built: 3"; printf '\n## Trust package\n\n- **E2E** — pass.\n\n### Not covered\n\n- retry path — deferred.\n'; } | mk_body "$ADD_REPO" b7n.md)
  run_pr_guard "$ADD_REPO" --require-trust-package --task "$tf" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    trust-package:"
  expect_out "ok    deviations:"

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
# (context/close/merge-and-pr.md § Check the Body Before Publishing It), with no override. That makes the
# template it composes from a dependency of the gate: if the shipped shape
# cannot pass, every close-out run halts on a body the command itself wrote.
#
# The template's placeholders are prose in square brackets, which the guard is
# indifferent to — it checks structure, not content. What this pins is that the
# structure is the PR body structure, so the pre-Phase-1b shape (What this changes
# / Summary / Implementation Phases / Risk Class) cannot come back unnoticed.

REPO_ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
TEMPLATE_SRC="$REPO_ROOT/context/close/merge-and-pr.md"

# The first fenced markdown block after the Generate PR Description heading — the body template.
extract_closeout_template() {
  awk '
    /^#### Generate PR Description/ { seen = 1 }
    seen && /^```markdown$/ && !grabbing { grabbing = 1; next }
    grabbing && /^```$/ { exit }
    grabbing { print }
  ' "$TEMPLATE_SRC"
}

t "close-out template: the Generate PR Description block is still extractable"
  TEMPLATE=$(extract_closeout_template)
  OUTPUT="$TEMPLATE"; STATUS=0
  expect_out "## Intent"

t "close-out template: the shipped body shape PASSES the gate /sparkle:close must run"
  b=$(extract_closeout_template | mk_body "$ADD_REPO" tmpl1.md)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0

t "close-out template: PASSES with --require-trust-package (the flag close actually passes)"
  # close runs `pr-body-guard.sh --require-trust-package` — if the template's own
  # Trust package / Not covered shape cannot clear trust-package, every close-out halts.
  b=$(extract_closeout_template | mk_body "$ADD_REPO" tmpl1b.md)
  run_pr_guard "$ADD_REPO" --require-trust-package "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    trust-package:"

t "close-out template: carries the Where it deviated beat"
  OUTPUT=$(extract_closeout_template); STATUS=0
  expect_out "## Where it deviated"

t "close-out template: no session URL — no-session-link would block the body it generates"
  OUTPUT=$(extract_closeout_template); STATUS=0
  expect_no_out "claude.ai/code/session_"

t "close-out template: the retired pre-Phase-1b sections are gone"
  OUTPUT=$(extract_closeout_template); STATUS=0
  expect_no_out "## Implementation Phases"
  expect_no_out "## Risk Class"
  expect_no_out "## What this changes"

t "close-out template: its breaking-change instructions do not themselves trip breaking-bump"
  # The template explains how to write the bolded Breaking sentence. If it spells
  # the literal token out, breaking-bump fires on every body generated from it and demands a
  # version bump that most tasks have no reason to make.
  OUTPUT=$(extract_closeout_template); STATUS=0
  expect_no_out "**Breaking**:"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-69: the repo's own UNFILLED PR template fails mandatory — a multi-line comment is not Intent"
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

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-07  pr-body-guard.sh:80,101
#
# mandatory matches headings with an exact string compare, so "## Intent " (one
# trailing space -- legal, invisible markdown) is read as a missing section and
# the body is BLOCKED. This is a no-override gate, so the author has no way
# past it and no hint that whitespace is what did it.
# ---------------------------------------------------------------------------

pr_body_verdict() { # pr_body_verdict <body-content>
  local repo
  repo=$(mk_repo "prbody")
  printf '%s' "$1" > "$repo/body.md"
  run_pr_guard "$repo" body.md "$(git -C "$repo" symbolic-ref --quiet --short HEAD)"
}

# SP is spelled as an escape, never typed literally: a trailing space in this
# file is exactly the kind of thing an editor or a formatter strips, which
# would silently turn this repro into its own control.
BODY_TRAILING_WS=$(printf '## Intent\x20\nreal intent\n\n## Story\nreal story\n\n## Verification\nran the suite\n')
BODY_CLEAN=$(printf '## Intent\nreal intent\n\n## Story\nreal story\n\n## Verification\nran the suite\n')

t "BUG-07: a heading with trailing whitespace still counts as present"
  pr_body_verdict "$BODY_TRAILING_WS"
  expect_exit 0
  expect_no_out "Intent(missing)"

t "BUG-07 control: the same body without the trailing space passes"
  pr_body_verdict "$BODY_CLEAN"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-08  pr-body-guard.sh:36,144
#
# `shopt -s nocasematch` is set once at the top of the file and never unset, so
# it leaks into every later [[ ]] -- including unfilled's placeholder scan. The
# ordinary English word "todo" in prose is then reported as an unfilled
# template placeholder. unfilled is a warning, so this misinforms rather than blocks.
# ---------------------------------------------------------------------------

t "BUG-08: the ordinary word 'todo' in prose is not a template placeholder"
  pr_body_verdict '## Intent
we removed the old todo list rendering

## Story
one commit

## Verification
ran the suite
'
  expect_no_out "  unfilled: "

t "BUG-08 control: a real '<what>' placeholder still warns"
  pr_body_verdict '## Intent
<what> this changes

## Story
one commit

## Verification
ran the suite
'
  expect_out "  unfilled: "

# ---------------------------------------------------------------------------
# BUG-56  scripts/pr-body-guard.sh, breaking-bump — FIXED, kept as a regression test
#
# breaking-bump's "breaking change carries a version bump" check used to scan every
# `*.json` file touched by the diff for any ADDED line containing the
# substring `"version"` — it never checked that `.claude-plugin/plugin.json`'s
# OWN `version` field changed, which is what CLAUDE.md's "Updating the
# Plugin" section actually requires. A PR that bumped an unrelated JSON
# file's own `"version"` key (a package-lock.json dependency, a fixture)
# satisfied breaking-bump without the plugin's real version stamp ever moving. breaking-bump is now
# scoped to `.claude-plugin/plugin.json` specifically.
# ---------------------------------------------------------------------------

mk_b3_fixture() { # -> prints repo path, two commits: baseline, then a "breaking"
                  # change to app.py plus an unrelated package-lock.json version bump
  local d
  d=$(mktemp -d "$TEST_TMP/b3.XXXXXX")
  {
    git -C "$d" init -q -b main
    git -C "$d" config user.email "test@example.invalid"
    git -C "$d" config user.name "Sparkle Test"
    git -C "$d" config commit.gpgsign false
    mkdir -p "$d/.claude-plugin"
    printf '{"name":"demo","version":"1.0.0"}\n' > "$d/.claude-plugin/plugin.json"
    printf '{"dependencies":{"foo":{"version":"1.0.0"}}}\n' > "$d/package-lock.json"
    git -C "$d" add -A
    git -C "$d" commit -qm baseline
    printf 'def f(): pass\n' > "$d/app.py"
    printf '{"dependencies":{"foo":{"version":"1.0.1"}}}\n' > "$d/package-lock.json"
    git -C "$d" add -A
    git -C "$d" commit -qm "breaking change to app.py"
  } >/dev/null 2>&1
  printf '%s' "$d"
}

t "BUG-56: an unrelated package-lock.json version bump does not satisfy breaking-bump"
  repo=$(mk_b3_fixture)
  body=$(mktemp "$TEST_TMP/b3-body.XXXXXX.md")
  printf '## Intent\nreal intent\n\n## Story\n**Breaking**: existing callers of f() must update.\n\n## Verification\nran the suite\n' > "$body"
  plugin_diff=$(git -C "$repo" diff main~1...HEAD -- .claude-plugin/plugin.json)
  if [ -n "$plugin_diff" ]; then
    OUTPUT="fixture no longer reproduces: plugin.json itself changed: $plugin_diff"
    STATUS=1
  else
    run_pr_guard "$repo" "$body" main~1
  fi
  # breaking-bump now names plugin.json specifically, not any *.json's "version" key.
  expect_exit 1
  expect_out "  breaking-bump: "

t "BUG-56 control: a breaking change with NO version bump anywhere is still caught"
  repo=$(mk_b3_fixture)
  # Undo the package-lock.json bump so nothing in the diff carries a version bump.
  git -C "$repo" show HEAD~1:package-lock.json > "$repo/package-lock.json"
  git -C "$repo" -c user.email=test@example.invalid -c user.name=t commit -qam "revert the version bump"
  body=$(mktemp "$TEST_TMP/b3-body-control.XXXXXX.md")
  printf '## Intent\nreal intent\n\n## Story\n**Breaking**: existing callers of f() must update.\n\n## Verification\nran the suite\n' > "$body"
  run_pr_guard "$repo" "$body" main~2
  expect_exit 1
  expect_out "  breaking-bump: "

# --- bug hunt 2026-11-06 (area A: hooks and commit gates) ---------------------
#
# Each case below was red against the gate as it stood (a gated repro, run with
# SPARKLE_BUGHUNT=1), and turned green with its fix. Each header says what was
# wrong; each keeps a control beside it.

PRG="$PR_GUARD"

# ---------------------------------------------------------------------------
# BUG-110  scripts/pr-body-guard.sh, breaking-bump (BREAKING_RE)
#
# breaking-bump fires only on the literal `**breaking**` (case-insensitive). The
# convention asks for "one bolded sentence" saying the change is breaking
# (context/pr-conventions.md § The PR body), and the common bold spellings
# `**Breaking:** ...` (colon inside the bold) and `**Breaking change**: ...`
# do not contain `**breaking**`, so a breaking claim with no version bump PASSES.
# ---------------------------------------------------------------------------

# pr_repo -- a repo on a branch off the baseline, with one unrelated commit; prints the repo.
pr_repo() {
  local d
  d=$(mk_repo)
  git -C "$d" branch base
  git -C "$d" checkout -qb feat/x
  printf 'x\n' > "$d/x.txt"; git -C "$d" add -A; git -C "$d" commit -qm x
  printf '%s' "$d"
}

# pr_body <repo> <intent-line> -- writes body.md (outside the repo) and runs the guard against base.
pr_body() {
  local body="$TEST_TMP/body.$RANDOM.md"
  printf '## Intent\n\n%s\n\n## Story\n\nA beat.\n\n## Verification\n\nRan it.\n' "$2" > "$body"
  OUTPUT=$(cd "$1" && bash "$PRG" "$body" base 2>&1)
  STATUS=$?
}

t "BUG-110: '**Breaking:** ...' with no version bump fails breaking-bump"
  R=$(pr_repo)
  pr_body "$R" "**Breaking:** existing installs must re-run ignite after this merges."
  expect_exit 1
  expect_out "FAIL  breaking-bump:"

t "BUG-110: '**Breaking change**: ...' with no version bump fails breaking-bump"
  R=$(pr_repo)
  pr_body "$R" "**Breaking change**: existing installs must re-run ignite after this merges."
  expect_exit 1
  expect_out "FAIL  breaking-bump:"

t "BUG-110 control: '**Breaking**: ...' with no version bump fails breaking-bump"
  R=$(pr_repo)
  pr_body "$R" "**Breaking**: existing installs must re-run ignite after this merges."
  expect_exit 1
  expect_out "FAIL  breaking-bump:"

t "BUG-110 control: prose that says a change is not breaking passes"
  R=$(pr_repo)
  pr_body "$R" "Nothing here is a breaking change for existing installs."
  expect_exit 0

# BUG-502 (bug hunt 2026-11-13): BUG-110's fix covered three spellings, not the shape. A bold
# span that starts with the word counts wherever it closes, so the whole bolded sentence the PR body section
# asks for, and Markdown's other bold (`__`), are breaking claims too.

t "BUG-502: a whole bolded breaking sentence with no version bump fails breaking-bump"
  R=$(pr_repo)
  pr_body "$R" "**Breaking: existing installs must re-run ignite after this merges.**"
  expect_exit 1
  expect_out "FAIL  breaking-bump:"

t "BUG-502: '__Breaking__: ...' (underscore bold) with no version bump fails breaking-bump"
  R=$(pr_repo)
  pr_body "$R" "__Breaking__: existing installs must re-run ignite."
  expect_exit 1
  expect_out "FAIL  breaking-bump:"

t "BUG-502 control: a bold label then the word in plain prose is not a claim"
  R=$(pr_repo)
  pr_body "$R" "**Risk:** breaking status is a pure function of the diff."
  expect_exit 0
  expect_no_out "  breaking-bump: "

# ---------------------------------------------------------------------------
# BUG-114  scripts/pr-body-guard.sh, trust-package
#
# trust-package must find a non-empty `### Not covered` IN the `## Trust package` section
# (its own message: "'## Trust package' has no non-empty '### Not covered'
# subsection"). The loop walks the whole of VISIBLE instead of $tp, so a
# `### Not covered` under any other `## ` heading satisfies it, and a trust
# package that lists only green passes.
# ---------------------------------------------------------------------------

t "BUG-114: a '### Not covered' outside the trust package does not satisfy trust-package"
  R=$(pr_repo)
  body="$TEST_TMP/b4.md"
  printf '## Intent\n\nI.\n\n## Story\n\nS.\n\n## Trust package\n\n- tests: 12/12 pass\n\n## Verification\n\nRan it.\n\n### Not covered\n\n- nothing about performance\n' > "$body"
  OUTPUT=$(cd "$R" && bash "$PRG" --require-trust-package "$body" base 2>&1); STATUS=$?
  expect_exit 1
  expect_out "FAIL  trust-package:"

t "BUG-114 control: a '### Not covered' inside the trust package satisfies trust-package"
  R=$(pr_repo)
  body="$TEST_TMP/b4ok.md"
  printf '## Intent\n\nI.\n\n## Story\n\nS.\n\n## Trust package\n\n- tests: 12/12 pass\n\n### Not covered\n\n- performance\n\n## Verification\n\nRan it.\n' > "$body"
  OUTPUT=$(cd "$R" && bash "$PRG" --require-trust-package "$body" base 2>&1); STATUS=$?
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-118  scripts/pr-body-guard.sh, breaking-bump
#
# The same porcelain-diff trap as BUG-107, on the blocking side: breaking-bump reads
# `git diff <base>...HEAD -- .claude-plugin/plugin.json | grep '^\+.*"version"'`.
# With `color.ui = always` every added line starts with an ANSI escape, the
# grep never matches, and a breaking PR that DID bump the version fails breaking-bump --
# on a gate with no override. `--no-color` makes the read independent of config.
# ---------------------------------------------------------------------------

# bump_repo -- pr_repo plus a committed version bump in .claude-plugin/plugin.json.
bump_repo() {
  local d
  d=$(mk_repo)
  mkdir -p "$d/.claude-plugin"
  printf '{\n  "name": "x",\n  "version": "1.0.0"\n}\n' > "$d/.claude-plugin/plugin.json"
  git -C "$d" add -A; git -C "$d" commit -qm "plugin"
  git -C "$d" branch base
  git -C "$d" checkout -qb feat/x
  printf '{\n  "name": "x",\n  "version": "2.0.0"\n}\n' > "$d/.claude-plugin/plugin.json"
  git -C "$d" add -A; git -C "$d" commit -qm "bump"
  printf '%s' "$d"
}

t "BUG-118: a breaking PR with a real version bump passes breaking-bump when the repo sets color.ui=always"
  R=$(bump_repo)
  git -C "$R" config color.ui always
  pr_body "$R" "**Breaking**: existing installs must re-run ignite after this merges."
  expect_exit 0

t "BUG-118 control: the same PR passes breaking-bump with default colour settings"
  R=$(bump_repo)
  pr_body "$R" "**Breaking**: existing installs must re-run ignite after this merges."
  expect_exit 0

# --- learned-review: every learned-rule change carries the review line ---------------------
#
# context/learning.md § The learning PR: a PR whose diff adds, changes or deletes a
# learned rule carries a `REVIEW: learned rules` line, because each rule reaches every
# matching task once it merges. learned-review reads that from the branch's diff of
# .sparkle/agent-rules/_learned/, not from the body's word. New rules count too. Each
# failing case has a control: the same change with the line passes.

LR_DIR=.sparkle/agent-rules/_learned

# lr_rule -- the baseline rule file every learned-review fixture starts from.
lr_rule() {
  cat <<'RULE'
---
derived_from: [task-a]
evidence_count: 1
last_validated: 2026-10-01
priority: low
globs: ["src/db/**"]
superseded_by: null
kind: judgment
---

# SQL

- **db** (`src/db/`): Use parameterised queries
- **db** (`src/db/`): Close cursors in a finally block
RULE
}

# lr_repo -- a repo whose `base` branch has the baseline rule, on feat/x; prints the path.
lr_repo() {
  local d
  d=$(mk_repo)
  mkdir -p "$d/$LR_DIR"
  lr_rule > "$d/$LR_DIR/sql.md"
  git -C "$d" add -A; git -C "$d" commit -qm "rule"
  git -C "$d" branch base
  git -C "$d" checkout -qb feat/x
  printf '%s' "$d"
}

# lr_stray -- a repo whose only commit shares nothing with lr_repo's. mk_repo's baseline commit is
# the same bytes in every repo made within one second (same tree, author and date), so two of
# them share history on a fast machine; this root commit holds a file no other repo has.
lr_stray() {
  local d
  d=$(mktemp -d "$TEST_TMP/stray.XXXXXX")
  _init_repo "$d"
  printf 'stray %s\n' "$d" > "$d/stray.txt"
  git -C "$d" add -A
  git -C "$d" commit -qm "stray root"
  printf '%s' "$d"
}

# lr_commit <repo> -- commits whatever the case changed.
lr_commit() { git -C "$1" add -A; git -C "$1" commit -qm "close-out"; }

# lr_body <repo> [extra-line] -- runs the guard with a good body, plus one extra line in Verification.
lr_body() {
  local body="$TEST_TMP/lr.$RANDOM.md"
  { good_body; [ -z "${2:-}" ] || printf '\n%s\n' "$2"; } > "$body"
  OUTPUT=$(cd "$1" && bash "$PR_GUARD" "$body" base 2>&1)
  STATUS=$?
}

LR_LINE='REVIEW: learned rules — each rule below reaches every matching task once this PR merges.'

t "learned-review: a pruned bullet with no REVIEW line fails"
  R=$(lr_repo)
  sed -i '/Close cursors/d' "$R/$LR_DIR/sql.md"; lr_commit "$R"
  lr_body "$R"
  expect_exit 1
  expect_out "FAIL  learned-review:"
  expect_out "sql.md changed"

t "learned-review control: the same prune with the REVIEW line passes"
  R=$(lr_repo)
  sed -i '/Close cursors/d' "$R/$LR_DIR/sql.md"; lr_commit "$R"
  lr_body "$R" "$LR_LINE"
  expect_exit 0
  expect_out "ok    learned-review:"

t "learned-review: a deleted rule file with no REVIEW line fails"
  R=$(lr_repo)
  git -C "$R" rm -q "$LR_DIR/sql.md"; lr_commit "$R"
  lr_body "$R"
  expect_exit 1
  expect_out "sql.md deleted"

t "learned-review control: the same deletion with the REVIEW line passes"
  R=$(lr_repo)
  git -C "$R" rm -q "$LR_DIR/sql.md"; lr_commit "$R"
  lr_body "$R" "$LR_LINE"
  expect_exit 0

t "learned-review: a renamed rule file fails with no REVIEW line, the old name read as deleted"
  R=$(lr_repo)
  git -C "$R" mv "$LR_DIR/sql.md" "$LR_DIR/sql-queries.md"; lr_commit "$R"
  lr_body "$R"
  expect_exit 1
  expect_out "sql.md deleted"
  expect_out "sql-queries.md added"

t "learned-review: new evidence on a rule (a bullet appended, its counts updated) needs the REVIEW line too"
  R=$(lr_repo)
  sed -i -e 's/^derived_from: \[task-a\]$/derived_from: [task-a, task-b]/' \
         -e 's/^evidence_count: 1$/evidence_count: 2/' "$R/$LR_DIR/sql.md"
  printf -- '- **db** (`src/db/`) high-stakes: Never build SQL from user input\n' >> "$R/$LR_DIR/sql.md"
  lr_commit "$R"
  lr_body "$R"
  expect_exit 1
  expect_out "sql.md changed"

t "learned-review: a new rule file with no REVIEW line fails: a new rule reaches every matching task once merged"
  R=$(lr_repo)
  printf -- '---\nderived_from: [task-b]\nevidence_count: 1\nglobs: ["src/api/**"]\n---\n\n- **api** (`src/api/`): Page results\n' > "$R/$LR_DIR/api.md"
  lr_commit "$R"
  lr_body "$R"
  expect_exit 1
  expect_out "FAIL  learned-review:"
  expect_out "api.md added"

t "learned-review control: the same new rule with the REVIEW line passes"
  R=$(lr_repo)
  printf -- '---\nderived_from: [task-b]\nevidence_count: 1\nglobs: ["src/api/**"]\n---\n\n- **api** (`src/api/`): Page results\n' > "$R/$LR_DIR/api.md"
  lr_commit "$R"
  lr_body "$R" "$LR_LINE"
  expect_exit 0
  expect_out "ok    learned-review:"
  expect_out "api.md added"

t "learned-review: the old review line does not count"
  R=$(lr_repo)
  sed -i '/Close cursors/d' "$R/$LR_DIR/sql.md"; lr_commit "$R"
  lr_body "$R" "REVIEW: mutating change — learning consolidation modified existing rules."
  expect_exit 1
  expect_out "FAIL  learned-review:"

t "learned-review: a REVIEW line inside an HTML comment does not count"
  R=$(lr_repo)
  sed -i '/Close cursors/d' "$R/$LR_DIR/sql.md"; lr_commit "$R"
  # Multi-line, as the repo's PR template writes its comments: the inner line starts with
  # REVIEW, so only reading the comment-free body keeps it out (BUG-69's shape, for mandatory).
  lr_body "$R" "<!--
$LR_LINE
-->"
  expect_exit 1
  expect_out "FAIL  learned-review:"

t "learned-review: a REVIEW line that does not start the line does not count"
  R=$(lr_repo)
  sed -i '/Close cursors/d' "$R/$LR_DIR/sql.md"; lr_commit "$R"
  lr_body "$R" "No REVIEW: learned rules line was needed, I think."
  expect_exit 1
  expect_out "FAIL  learned-review:"

t "learned-review control: a branch that changes no learned rule prints no learned-review line"
  R=$(lr_repo)
  printf 'x\n' > "$R/x.txt"; lr_commit "$R"
  lr_body "$R"
  expect_exit 0
  expect_no_out "  learned-review: "

t "learned-review: a base with no common history stops the gate (exit 2) instead of passing unread"
  R=$(lr_repo)
  sed -i '/Close cursors/d' "$R/$LR_DIR/sql.md"; lr_commit "$R"
  other=$(lr_stray)
  git -C "$R" fetch -q "$other" HEAD:stray
  body="$TEST_TMP/lr-stray.md"; good_body > "$body"
  OUTPUT=$(cd "$R" && bash "$PR_GUARD" "$body" stray 2>&1); STATUS=$?
  expect_exit 2
  expect_out "learned-review cannot read"

t "learned-review control: the same branch against its own base reads the diff and fails on the prune"
  R=$(lr_repo)
  sed -i '/Close cursors/d' "$R/$LR_DIR/sql.md"; lr_commit "$R"
  other=$(lr_stray)
  git -C "$R" fetch -q "$other" HEAD:stray
  lr_body "$R"
  expect_exit 1
  expect_out "FAIL  learned-review:"

# --- reference-docs: an added profile.md is named in Verification ----

# b6_run <repo> <body-text> -- runs the guard (against branch 'base') with the given body.
b6_run() {
  local body="$TEST_TMP/b6.$RANDOM.md"
  printf '%s\n' "$2" > "$body"
  OUTPUT=$(cd "$1" && bash "$PR_GUARD" "$body" base 2>&1)
  STATUS=$?
}

# b6_repo <file>... -- a repo whose feature branch adds the named files under .sparkle/.
b6_repo() {
  local d f
  d=$(lr_repo)
  mkdir -p "$d/.sparkle"
  for f in "$@"; do printf 'generated\n' > "$d/.sparkle/$f"; done
  lr_commit "$d"
  printf '%s' "$d"
}

B6_ALL="## Intent

Set up Sparkle.

## Story

- 🎯 **Goal** — init.

## Verification

- ✅ profile.md — built from README and the lint config; check the persona list and the test command"

t "reference-docs: an added profile the Verification section does not name fails"
  R=$(b6_repo profile.md)
  b6_run "$R" "$(good_body)"
  expect_exit 1
  expect_out "FAIL  reference-docs:"
  expect_out "profile.md"

t "reference-docs control: the same branch passes once Verification names it"
  R=$(b6_repo profile.md)
  b6_run "$R" "$B6_ALL"
  expect_exit 0
  expect_out "ok    reference-docs:"

t "reference-docs: the four files the profile replaced are not reference documents any more"
  R=$(b6_repo product.md standards.md architecture.md technology.md)
  b6_run "$R" "$(good_body)"
  expect_exit 0
  expect_no_out "  reference-docs: "

t "reference-docs: a name that appears only in Intent does not count"
  R=$(b6_repo profile.md)
  b6_run "$R" "## Intent

Adds profile.md.

## Story

- 🎯 **Goal** — init.

## Verification

- ✅ Tests pass."
  expect_exit 1
  expect_out "FAIL  reference-docs:"

t "reference-docs control: a branch that adds no reference document prints no reference-docs line"
  R=$(lr_repo)
  printf 'x\n' > "$R/x.txt"; lr_commit "$R"
  b6_run "$R" "$(good_body)"
  expect_exit 0
  expect_no_out "  reference-docs: "

t "reference-docs control: editing a reference document the base already has needs no naming"
  R=$(lr_repo)
  mkdir -p "$R/.sparkle"; printf 'one\n' > "$R/.sparkle/profile.md"; lr_commit "$R"
  git -C "$R" branch -f base HEAD
  printf 'two\n' > "$R/.sparkle/profile.md"; lr_commit "$R"
  b6_run "$R" "$(good_body)"
  expect_exit 0
  expect_no_out "  reference-docs: "

# --- the rolling admin PR body (context/pr-conventions.md § The rolling admin PR) ---------------------------------
# The admin body has the full shape: Intent, Story, then the running `## Changes` list, then
# Verification. The old shape (only the Changes list) is no longer an exception.

t "admin body: Intent, Story, Changes, Verification passes"
  b=$(mk_body "$ADD_REPO" admin-new.md <<'BODY'
## Intent

Roadmap changes for the newsletter feature, including its success criteria, which this PR approves.

## Story

- 🎯 **Goal** — add the newsletter feature to the roadmap.
- 🚀 **Impact** — the feature's tasks can be built once this merges.

## Changes

- Created roadmap feature: newsletter-distribution

## Verification

- ✅ The roadmap file parses — `scout-graph-check.sh` exit 0
BODY
)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 0
  expect_out "ok    mandatory:"
  expect_no_out "WARN"

t "admin body: the old shape, a bare Changes list with no Intent or Story, FAILS"
  b=$(mk_body "$ADD_REPO" admin-old.md <<'BODY'
## Changes

- Created roadmap feature: newsletter-distribution
BODY
)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Intent(missing)"
  expect_out "Story(missing)"
  expect_out "Verification(missing)"

t "admin body: the Changes list under the new shape does not stand in for Verification"
  b=$(mk_body "$ADD_REPO" admin-nover.md <<'BODY'
## Intent

Roadmap changes.

## Story

- 🎯 **Goal** — add a feature.

## Changes

- Created roadmap feature: newsletter-distribution
BODY
)
  run_pr_guard "$ADD_REPO" "$b" "$ADD_BASE"
  expect_exit 1
  expect_out "Verification(missing)"
