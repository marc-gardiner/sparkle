#!/usr/bin/env bash
# Repro tests for scripts/. See .untracked/bug-hunt-2026-08-28.md.
#
# BUG-04 and BUG-05 are fixed and their cases now run unconditionally. BUG-06,
# 07, 08, 09, 11, 12, 19 and 20 are still gated.

. "$(dirname "$0")/gate.sh"

# ---------------------------------------------------------------------------
# BUG-04  commit-guard.sh (C3) — FIXED, kept as a regression test
#
# C3 used to compare the --expect manifest against `git diff-tree --name-only`,
# which C-quotes any path with a non-ASCII byte ("caf\303\251.md"). The manifest
# carries the raw UTF-8 name, so grep -Fxq never matched and C3 reported a file
# that IS in the commit as missing. The gate has no override, so a phase that
# touched an accented filename could not pass it at all.
#
# Both branches now read `-z` NUL-terminated names and compare whole names.
# ---------------------------------------------------------------------------

t "BUG-04: C3 finds a committed file whose name is non-ASCII"
  repo=$(mk_bare_repo "nonascii")
  printf 'x\n' > "$repo/café.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "phase commit" >/dev/null 2>&1
  printf 'café.md\n' > "$TEST_TMP/expect-nonascii.txt"
  run_guard "$repo" HEAD --expect "$TEST_TMP/expect-nonascii.txt"
  expect_exit 0
  expect_out "PASS"

t "BUG-04 control: the same shape with an ASCII name passes"
  repo=$(mk_bare_repo "ascii")
  printf 'x\n' > "$repo/cafe.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "phase commit" >/dev/null 2>&1
  printf 'cafe.md\n' > "$TEST_TMP/expect-ascii.txt"
  run_guard "$repo" HEAD --expect "$TEST_TMP/expect-ascii.txt"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-05  glossary-hash.sh — FIXED, kept as a regression test
#
# The file list came from `git ls-files`, which C-quotes non-ASCII paths, and
# the quoted string was then handed to awk as a filename. awk could not open it,
# the error was swallowed, and the document's Terms contributed NOTHING to the
# digest. The hash is the staleness signal doctor's C14 reads, so a glossary
# that WAS stale reported fresh -- the check disappearing rather than failing.
#
# The list is now read `-z` NUL-terminated.
# ---------------------------------------------------------------------------

t "BUG-05: adding a non-ASCII c4 doc with new terms changes the glossary hash"
  repo=$(mk_bare_repo "glossary")
  mkdir -p "$repo/.sparkle/c4/code"
  printf '## Terms\n- alpha\n' > "$repo/.sparkle/c4/code/c4-code-plain.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "first c4 doc" >/dev/null 2>&1
  before=$(bash "$GLOSSARY_HASH" "$repo" 2>/dev/null)

  printf '## Terms\n- brand-new-term\n' > "$repo/.sparkle/c4/code/c4-code-café.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "second c4 doc" >/dev/null 2>&1
  after=$(bash "$GLOSSARY_HASH" "$repo" 2>/dev/null)

  if [ "$before" != "$after" ]; then
    STATUS=0
  else
    STATUS=1
  fi
  OUTPUT="before=$before after=$after"
  expect_exit 0

t "BUG-05 control: an ASCII c4 doc with new terms does change the hash"
  repo=$(mk_bare_repo "glossary2")
  mkdir -p "$repo/.sparkle/c4/code"
  printf '## Terms\n- alpha\n' > "$repo/.sparkle/c4/code/c4-code-plain.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "first c4 doc" >/dev/null 2>&1
  before=$(bash "$GLOSSARY_HASH" "$repo" 2>/dev/null)

  printf '## Terms\n- brand-new-term\n' > "$repo/.sparkle/c4/code/c4-code-cafe.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "second c4 doc" >/dev/null 2>&1
  after=$(bash "$GLOSSARY_HASH" "$repo" 2>/dev/null)

  [ "$before" != "$after" ] && STATUS=0 || STATUS=1
  OUTPUT="before=$before after=$after"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-06  worktree-setup.sh:74
#
# The worktree path is the branch name with '/' replaced by '-', which is not
# injective: feature/add-auth and feature-add-auth both flatten to
# feature-add-auth. The second worktree cannot be created, and the failure
# surfaces as git's opaque "already exists" rather than a name collision.
# ---------------------------------------------------------------------------

t "BUG-06: two distinct branches get two distinct worktree paths"
if ! bug_gate BUG-06; then
  repo=$(mk_bare_repo "worktree")
  git -C "$repo" branch "feature/add-auth" >/dev/null 2>&1
  git -C "$repo" branch "feature-add-auth" >/dev/null 2>&1
  run_cmd bash "$WORKTREE_SETUP" "$repo" "$TEST_TMP/wt-$$" "feature/add-auth"
  first="$OUTPUT"
  run_cmd bash "$WORKTREE_SETUP" "$repo" "$TEST_TMP/wt-$$" "feature-add-auth"
  expect_exit 0
  expect_no_out "already exists"
fi

# ---------------------------------------------------------------------------
# BUG-07  pr-body-guard.sh:80,101
#
# B1 matches headings with an exact string compare, so "## Intent " (one
# trailing space -- legal, invisible markdown) is read as a missing section and
# the body is BLOCKED. This is a no-override gate, so the author has no way
# past it and no hint that whitespace is what did it.
# ---------------------------------------------------------------------------

pr_body_verdict() { # pr_body_verdict <body-content>
  local repo
  repo=$(mk_bare_repo "prbody")
  printf '%s' "$1" > "$repo/body.md"
  OUTPUT=$(cd "$repo" && bash "$PR_GUARD" body.md "$(current_branch "$repo")" 2>&1)
  STATUS=$?
}

# SP is spelled as an escape, never typed literally: a trailing space in this
# file is exactly the kind of thing an editor or a formatter strips, which
# would silently turn this repro into its own control.
BODY_TRAILING_WS=$(printf '## Intent\x20\nreal intent\n\n## Story\nreal story\n\n## Verification\nran the suite\n')
BODY_CLEAN=$(printf '## Intent\nreal intent\n\n## Story\nreal story\n\n## Verification\nran the suite\n')

t "BUG-07: a heading with trailing whitespace still counts as present"
if ! bug_gate BUG-07; then
  pr_body_verdict "$BODY_TRAILING_WS"
  expect_exit 0
  expect_no_out "Intent(missing)"
fi

t "BUG-07 control: the same body without the trailing space passes"
if ! bug_gate BUG-07; then
  pr_body_verdict "$BODY_CLEAN"
  expect_exit 0
fi

# ---------------------------------------------------------------------------
# BUG-08  pr-body-guard.sh:36,144
#
# `shopt -s nocasematch` is set once at the top of the file and never unset, so
# it leaks into every later [[ ]] -- including W2's placeholder scan. The
# ordinary English word "todo" in prose is then reported as an unfilled
# template placeholder. W2 is a warning, so this misinforms rather than blocks.
# ---------------------------------------------------------------------------

t "BUG-08: the ordinary word 'todo' in prose is not a template placeholder"
if ! bug_gate BUG-08; then
  pr_body_verdict '## Intent
we removed the old todo list rendering

## Story
one commit

## Verification
ran the suite
'
  expect_no_out "W2"
fi

t "BUG-08 control: a real '<what>' placeholder still warns"
if ! bug_gate BUG-08; then
  pr_body_verdict '## Intent
<what> this changes

## Story
one commit

## Verification
ran the suite
'
  expect_out "W2"
fi

# ---------------------------------------------------------------------------
# BUG-09  placeholder-scan.sh:63
#
# has_placeholder is documented as excluding markdown links: "a [bracketed]
# span not immediately followed by '(', so a markdown link [text](url) is not
# mistaken for one". The regex is `\[[^]]+\](\(|$|[^(])` -- whose first
# alternative is the very '(' the comment says to exclude, so it matches
# everything. Code and comment say opposite things.
# ---------------------------------------------------------------------------

t "BUG-09: a markdown link is not counted as an unfilled placeholder"
if ! bug_gate BUG-09; then
  mkdir -p "$TEST_TMP/ps"
  printf '# Doc\n\nSee [the guide](https://example.com/guide) for details.\n' \
    > "$TEST_TMP/ps/x-template.md"
  cp "$TEST_TMP/ps/x-template.md" "$TEST_TMP/ps/x.md"
  run_cmd bash "$PLACEHOLDER_SCAN" "$TEST_TMP/ps/x.md" "$TEST_TMP/ps/x-template.md"
  expect_exit 0
  expect_out "no unfilled template lines"
fi

t "BUG-09 control: a real bracketed placeholder is still counted"
if ! bug_gate BUG-09; then
  mkdir -p "$TEST_TMP/ps2"
  printf '# Doc\n\n**Uptime Target**: [SLA, e.g. 99.9%%]\n' > "$TEST_TMP/ps2/y-template.md"
  cp "$TEST_TMP/ps2/y-template.md" "$TEST_TMP/ps2/y.md"
  run_cmd bash "$PLACEHOLDER_SCAN" "$TEST_TMP/ps2/y.md" "$TEST_TMP/ps2/y-template.md"
  expect_exit 1
fi

# ---------------------------------------------------------------------------
# BUG-11  investigation-guard.sh:185
#
# The I8 sort key is built with `printf '%05d' "$n"`, and bash's printf reads a
# zero-padded argument as octal -- so iteration 08 and 09 are rejected as
# "invalid octal number", collapse to 0, and sort BEFORE every earlier
# iteration. I8 then names the wrong log as the offender, which is the one
# thing the operator acts on: it says escalate at iteration 7 when iteration 8
# is what re-broke.
# ---------------------------------------------------------------------------

write_iter_log() { # write_iter_log <path> <repro>
  printf 'Fix Applied: yes\nRoot Cause: a stale cache entry\nFalsifying Observation: the cache key differs\nReproduction: %s\n' \
    "$2" > "$1"
}

t "BUG-11: I8 names the later iteration, not the earlier one, and logs no printf error"
if ! bug_gate BUG-11; then
  mkdir -p "$TEST_TMP/iter"
  write_iter_log "$TEST_TMP/iter/loop-iter-07.md" "pytest -k alpha"
  write_iter_log "$TEST_TMP/iter/loop-iter-08.md" "pytest -k alpha"
  run_cmd bash "$INVESTIGATION_GUARD" \
    "$TEST_TMP/iter/loop-iter-07.md" "$TEST_TMP/iter/loop-iter-08.md"
  expect_exit 1
  expect_out "loop-iter-08.md reproduces the identical failure"
  expect_no_out "invalid octal number"
fi

t "BUG-11 control: unpadded iteration numbers name the later log correctly"
if ! bug_gate BUG-11; then
  mkdir -p "$TEST_TMP/iter2"
  write_iter_log "$TEST_TMP/iter2/loop-iter-7.md" "pytest -k alpha"
  write_iter_log "$TEST_TMP/iter2/loop-iter-8.md" "pytest -k alpha"
  run_cmd bash "$INVESTIGATION_GUARD" \
    "$TEST_TMP/iter2/loop-iter-7.md" "$TEST_TMP/iter2/loop-iter-8.md"
  expect_out "loop-iter-8.md reproduces the identical failure"
fi

# ---------------------------------------------------------------------------
# BUG-12  workflow-position.sh:63-72 and provenance-validator.sh:70-79
#
# Both scripts share an extract() whose `seeking` flag is never cleared at the
# next "## " heading, so when the Workflow Provenance section carries no fenced
# block the extractor walks on and returns the NEXT fenced block in the file,
# from an unrelated section. A task that has not started is then reported as
# sitting mid-lane, and the fail-closed gate judges a ledger the task does not
# have.
# ---------------------------------------------------------------------------

write_leaky_task() { # write_leaky_task <path> <node-id>
  cat > "$1" <<EOF
# Task

## Workflow Provenance

_Nothing recorded yet._

## Notes

An example of what a ledger entry looks like:

\`\`\`yaml
provenance:
  - node: $2
    entered: 2026-01-01T00:00:00Z
\`\`\`
EOF
}

t "BUG-12: an empty Workflow Provenance section reports 'not started'"
if ! bug_gate BUG-12; then
  write_leaky_task "$TEST_TMP/leaky.md" "land.pr"
  run_cmd bash "$WORKFLOW_POSITION" "$TEST_TMP/leaky.md"
  expect_out "not started"
  expect_no_out "land.pr"
fi

t "BUG-12: the provenance gate does not judge another section's yaml"
if ! bug_gate BUG-12; then
  write_leaky_task "$TEST_TMP/leaky2.md" "totally.bogus-node"
  run_cmd bash "$PROVENANCE_VALIDATOR" "$TEST_TMP/leaky2.md"
  expect_no_out "totally.bogus-node"
fi

# ---------------------------------------------------------------------------
# BUG-18  lib/taxonomy-sets.sh — FIXED, kept as a regression test
#
# _tx_extract set seen_anchor at its section heading and never cleared it at
# the NEXT heading, so a section that did not carry its own block marker
# silently adopted the block of a LATER section. The load still succeeded --
# the "parsed zero entries" guard only fires on an EMPTY set, not a wrong one
# -- so the gate quietly enforced the wrong allow-list. canonical-taxonomy.md
# is documented as per-project editable, so this was reachable by design.
# Extraction now stops at the next "## ", which turns an absent block into an
# empty set -- exactly what the existing guard is there to catch loudly.
# ---------------------------------------------------------------------------

t "BUG-18: a section with no block of its own does not inherit a later section's"
  cat > "$TEST_TMP/tax.md" <<'EOF'
# Canonical Taxonomy

## `taxonomy://FEATURE_TYPE` — Feature Type Values

This project documents its values in prose, with no ALLOWED VALUES block.

## `taxonomy://AC_PRIORITY` — Priorities

```
ALLOWED VALUES (exact strings, case-sensitive):
  MUST
  SHOULD
  COULD
```
EOF
  cat > "$TEST_TMP/tax-probe.sh" <<EOF
. "$TAXONOMY_SETS"
taxonomy_load "$TEST_TMP/tax.md" probe FEATURE_TYPES 2>/dev/null
printf 'FEATURE_TYPES=[%s]\n' "\${FEATURE_TYPES[*]}"
EOF
  run_cmd bash "$TEST_TMP/tax-probe.sh"
  # MUST/SHOULD/COULD are AC priorities. They must never appear as Feature Types.
  expect_no_out "MUST"

# ---------------------------------------------------------------------------
# BUG-19  agent-registry-guard.sh:69
#
# A2 greps for `subagent_type: "sparkle:<name>"` -- the double-quoted form
# only. A single-quoted or unquoted dispatch is equally valid and is not
# scanned at all, so a dispatch naming an agent that does not exist passes
# clean. That is precisely the silent failure the guard exists to catch.
# ---------------------------------------------------------------------------

mk_agent_fixture() { # mk_agent_fixture <dispatch-line> -> prints root
  local root
  root=$(mktemp -d "$TEST_TMP/agentfix.XXXXXX")
  mkdir -p "$root/agents" "$root/commands"
  cat > "$root/agents/real-agent.md" <<'EOF'
---
name: real-agent
description: a real one
model: sonnet
tools: Read
---
body
EOF
  printf 'Dispatch it:\n\n  %s\n' "$1" > "$root/commands/go.md"
  printf '%s' "$root"
}

t "BUG-19: a single-quoted dispatch of a non-existent agent is caught"
if ! bug_gate BUG-19; then
  root=$(mk_agent_fixture "subagent_type: 'sparkle:ghost-agent'")
  run_cmd bash "$AGENT_REGISTRY_GUARD" "$root"
  expect_exit 1
  expect_out "ghost-agent"
fi

t "BUG-19: an unquoted dispatch of a non-existent agent is caught"
if ! bug_gate BUG-19; then
  root=$(mk_agent_fixture "subagent_type: sparkle:ghost-agent")
  run_cmd bash "$AGENT_REGISTRY_GUARD" "$root"
  expect_exit 1
  expect_out "ghost-agent"
fi

t "BUG-19 control: the double-quoted form IS caught"
if ! bug_gate BUG-19; then
  root=$(mk_agent_fixture 'subagent_type: "sparkle:ghost-agent"')
  run_cmd bash "$AGENT_REGISTRY_GUARD" "$root"
  expect_exit 1
fi

# ---------------------------------------------------------------------------
# BUG-20  reference-guard.sh:76-79
#
# The glob branch iterates `for m in $target` unquoted. Word splitting is
# deliberate (to expand the glob) but it also splits on the SPACES in the repo
# root, so under any install path containing a space every globbed reference is
# reported dangling. This gate has no override and the repo's own test helper
# (mk_repo_spacey) exists because that path shape is the common Windows case.
# ---------------------------------------------------------------------------

mk_reference_fixture() { # mk_reference_fixture <dir-infix> -> prints root
  local root
  root=$(mktemp -d "$TEST_TMP/${1}.XXXXXX")
  mkdir -p "$root/context" "$root/agents"
  printf -- '---\nname: build-alpha\n---\n' > "$root/agents/build-alpha.md"
  printf 'Read ${CLAUDE_PLUGIN_ROOT}/agents/build-*.md for the build family.\n' \
    > "$root/context/x.md"
  {
    git -C "$root" init -q
    git -C "$root" config user.email "test@example.invalid"
    git -C "$root" config user.name "Sparkle Test"
    git -C "$root" add -A
    git -C "$root" commit -qm baseline
  } >/dev/null 2>&1
  printf '%s' "$root"
}

t "BUG-20: a glob reference resolves under a repo root containing a space"
if ! bug_gate BUG-20; then
  root=$(mk_reference_fixture "plugin root")
  run_cmd bash "$REFERENCE_GUARD" "$root"
  expect_exit 0
  expect_out "all resolve"
fi

t "BUG-20 control: the identical tree under a space-free root passes"
if ! bug_gate BUG-20; then
  root=$(mk_reference_fixture "pluginroot")
  run_cmd bash "$REFERENCE_GUARD" "$root"
  expect_exit 0
fi
