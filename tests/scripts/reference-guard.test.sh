#!/usr/bin/env bash
# Tests for scripts/reference-guard.sh — the Tier 0 check that every path the
# plugin's prose points at actually exists.
#
# The failure this guards is quiet by construction: a step says "read
# ${CLAUDE_PLUGIN_ROOT}/context/foo.md", the file isn't there, and the agent
# improvises instead of erroring. Two such paths sat in the repo long enough to
# be found by a human reading carefully (ROADMAP.md Phase 4) — one of them was
# the benchmark harness a shipped skill drove, which didn't exist until
# ROADMAP.md Phase 14 built it.
#
# Fixtures are throwaway repo roots. One case at the end runs against the real
# repo, because "every path Sparkle's prose names resolves" is the property.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GUARD_SH="$REPO_ROOT/scripts/reference-guard.sh"

run_ref() { run_cmd bash "$GUARD_SH" "$@"; }

# mk_root — a fixture repo root with the directories the guard knows about.
mk_root() {
  local d
  d=$(mktemp -d "$TEST_TMP/root.XXXXXX")
  mkdir -p "$d/context" "$d/agents" "$d/commands" "$d/scripts" "$d/templates"
  printf '# Placeholder\n' > "$d/context/real.md"
  printf '%s' "$d"
}

md() { printf '%s\n' "$3" > "$1/$2"; }

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: a nonexistent root exits 2"
  run_ref "$TEST_TMP/no-such-root"
  expect_exit 2
  expect_out "not a directory"

t "usage: a root with no markdown at all exits 2"
  empty=$(mktemp -d "$TEST_TMP/empty.XXXXXX")
  run_ref "$empty"
  expect_exit 2
  expect_out "no markdown files"

# ---------------------------------------------------------------------------
# plugin-path — ${CLAUDE_PLUGIN_ROOT} references
# ---------------------------------------------------------------------------

t "plugin-path: a reference to a file that exists passes"
  root=$(mk_root)
  md "$root" commands/go.md 'Read `${CLAUDE_PLUGIN_ROOT}/context/real.md` first.'
  run_ref "$root"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "plugin-path: a reference to a file that does not exist fails"
  root=$(mk_root)
  md "$root" commands/go.md 'Read `${CLAUDE_PLUGIN_ROOT}/context/ghost.md` first.'
  run_ref "$root"
  expect_exit 1
  expect_out "context/ghost.md does not exist"

# The exact shape of both bugs Phase 4 named: agents live at agents/, and prose
# pointed at context/agents/ — a directory that has never existed.
t "plugin-path: a reference to a directory that does not exist fails"
  root=$(mk_root)
  md "$root" context/eco.md '### Subagents (`${CLAUDE_PLUGIN_ROOT}/context/agents/`)'
  run_ref "$root"
  expect_exit 1
  expect_out "context/agents/ does not exist"

t "plugin-path: a glob reference passes when at least one file matches"
  root=$(mk_root)
  printf '# a\n' > "$root/agents/build-tdd-agent.md"
  md "$root" templates/CLAUDE-template.md 'See (`${CLAUDE_PLUGIN_ROOT}/agents/build-*.md`).'
  run_ref "$root"
  expect_exit 0

t "plugin-path: a glob reference matching nothing fails"
  root=$(mk_root)
  md "$root" templates/CLAUDE-template.md 'See (`${CLAUDE_PLUGIN_ROOT}/context/agents/build-*.md`).'
  run_ref "$root"
  expect_exit 1
  expect_out "does not exist"

# Prose puts references mid-sentence, so the trailing punctuation must not become
# part of the path — otherwise every reference at the end of a sentence false-fails,
# which is the failure mode that gets a check deleted.
t "plugin-path: trailing sentence punctuation is not treated as part of the path"
  root=$(mk_root)
  md "$root" commands/go.md 'Load ${CLAUDE_PLUGIN_ROOT}/context/real.md, then continue. Also ${CLAUDE_PLUGIN_ROOT}/context/real.md.'
  run_ref "$root"
  expect_exit 0
  expect_no_out "does not exist"

t "plugin-path: every offending reference is reported, not just the first"
  root=$(mk_root)
  md "$root" commands/go.md 'Read `${CLAUDE_PLUGIN_ROOT}/context/ghost-one.md` and `${CLAUDE_PLUGIN_ROOT}/context/ghost-two.md`.'
  run_ref "$root"
  expect_exit 1
  expect_out "ghost-one.md"
  expect_out "ghost-two.md"

# ---------------------------------------------------------------------------
# repo-path — repo-relative backticked paths
# ---------------------------------------------------------------------------

t "repo-path: a backticked script path that exists passes"
  root=$(mk_root)
  printf '#!/bin/sh\n' > "$root/scripts/real-guard.sh"
  md "$root" commands/go.md 'Run `scripts/real-guard.sh` and obey the exit code.'
  run_ref "$root"
  expect_exit 0

t "repo-path: a backticked script path that does not exist fails"
  root=$(mk_root)
  md "$root" commands/go.md 'Run `scripts/ghost-guard.sh` and obey the exit code.'
  run_ref "$root"
  expect_exit 1
  expect_out "scripts/ghost-guard.sh\` does not exist"

# ---------------------------------------------------------------------------
# section-cite — named-section citations, scoped to SECTION_CITE_SCOPE
#
# The `/sparkle:ignite` command family replaced numbered "Step N.M" headings with
# named sections (2026-09-11) precisely because a stale numeric citation is
# invisible — renumbering broke a live cross-reference during that cleanup and
# nothing caught it. section-cite is the backstop: every `§ Heading` / `path § Heading`
# citation in a scoped file must resolve to a real heading in the file it names.
# ---------------------------------------------------------------------------

t "section-cite: a same-file section citation that resolves passes"
  root=$(mk_root); mkdir -p "$root/context/ignite"
  md "$root" context/ignite/ignite-flow.md '## Verify Memory Exists

Proceed to `§ Git Environment Detection`.

### Git Environment Detection

Body.'
  run_ref "$root"
  expect_exit 0

t "section-cite: a same-file section citation to a heading that does not exist fails"
  root=$(mk_root); mkdir -p "$root/context/ignite"
  md "$root" context/ignite/ignite-flow.md 'Proceed to `§ Ghost Section`.'
  run_ref "$root"
  expect_exit 1
  expect_out "no heading in context/ignite/ignite-flow.md contains \"Ghost Section\""

t "section-cite: a cross-file section citation that resolves passes"
  root=$(mk_root); mkdir -p "$root/context/ignite"
  md "$root" context/ignite/refresh.md 'Skip to `context/ignite/ignite-flow.md § Final Summary`.'
  md "$root" context/ignite/ignite-flow.md '### Final Summary

Body.'
  run_ref "$root"
  expect_exit 0

t "section-cite: a cross-file citation whose target file does not exist fails"
  root=$(mk_root); mkdir -p "$root/context/ignite"
  md "$root" context/ignite/refresh.md 'Skip to `context/ignite/ghost-flow.md § Anything`.'
  run_ref "$root"
  expect_exit 1
  expect_out "target file context/ignite/ghost-flow.md does not exist"

t "section-cite: a citation may quote a shortened prefix of a long heading"
  root=$(mk_root); mkdir -p "$root/context/ignite"
  md "$root" context/ignite/ignite-flow.md 'Proceed to `§ Optional C4 Architecture`.

### Optional C4 Architecture Documentation (Brownfield Only)

Body.'
  run_ref "$root"
  expect_exit 0

t "section-cite: the checker strips backticks from the heading before comparing"
  root=$(mk_root); mkdir -p "$root/context/ignite"
  md "$root" context/ignite/ignite-flow.md 'Proceed to `§ Configure .claude/settings.local.json`.

### Configure `.claude/settings.local.json` (Hooks)

Body.'
  run_ref "$root"
  expect_exit 0

# A `§` in plain prose that happens to sit between two backtick spans on one line
# is not a citation. The old pattern, grep -o '`[^`]*§[^`]*`', started a match at
# the CLOSING backtick of the first span and ran to the OPENING backtick of the
# second, so it read the prose between them as a citation and failed it: commands/
# doctor.md had two lines reworded on 2026-11-05 to get round exactly this. The same
# misreading used up the second span's opening backtick, so a real citation later on
# that line was never checked at all — the second case below.
t "section-cite: a § in prose between two backtick spans is not a citation"
  root=$(mk_root); mkdir -p "$root/context/ignite"
  md "$root" context/ignite/ignite-flow.md 'Run `--dry-run` per the design doc § 16, then `git status`.'
  run_ref "$root"
  expect_exit 0
  expect_no_out "  - section-cite "

t "section-cite: a real citation after a § in prose between spans is still checked"
  root=$(mk_root); mkdir -p "$root/context/ignite"
  md "$root" context/ignite/ignite-flow.md 'Run `--dry-run` per the design doc § 16, then `§ Ghost Section`.'
  run_ref "$root"
  expect_exit 1
  expect_out "no heading in context/ignite/ignite-flow.md contains \"Ghost Section\""

t "section-cite: text after a backtick that nothing closes is not a span"
  root=$(mk_root); mkdir -p "$root/context/ignite"
  md "$root" context/ignite/ignite-flow.md 'One stray `tick, then the design doc § 16 in plain prose.'
  run_ref "$root"
  expect_exit 0
  expect_no_out "  - section-cite "

t "section-cite control: a real citation beside other backtick spans on one line is still caught"
  root=$(mk_root); mkdir -p "$root/context/ignite"
  md "$root" context/ignite/ignite-flow.md 'Run `--dry-run`, then see `context/ignite/ignite-flow.md § Ghost Section` and `git status`.'
  run_ref "$root"
  expect_exit 1
  expect_out "no heading in context/ignite/ignite-flow.md contains \"Ghost Section\""

t "section-cite: a section citation outside SECTION_CITE_SCOPE is not checked"
  root=$(mk_root); mkdir -p "$root/tools/status"
  md "$root" tools/status/README.md 'See `context/real.md § Ghost Section` for context.'
  run_ref "$root"
  expect_exit 0
  expect_no_out "  - section-cite "

# The scope is the plugin's own prose: every folder below, and README.md and CLAUDE.md. Each case
# cites a heading that does not exist, and is caught in that place (the case above is its twin).
t "section-cite: a stale citation is caught in commands/, agents/, context/ and templates/"
  root=$(mk_root)
  md "$root" commands/a.md 'See `context/real.md § Ghost Section`.'
  md "$root" agents/a.md 'See `context/real.md § Ghost Section`.'
  md "$root" context/a.md 'See `context/real.md § Ghost Section`.'
  md "$root" templates/a.md 'See `context/real.md § Ghost Section`.'
  run_ref "$root"
  expect_exit 1
  expect_out "section-cite commands/a.md:"
  expect_out "section-cite agents/a.md:"
  expect_out "section-cite context/a.md:"
  expect_out "section-cite templates/a.md:"

t "section-cite: a stale citation is caught in README.md, CLAUDE.md, .claude/ and .github/"
  root=$(mk_root); mkdir -p "$root/.claude/skills/x" "$root/.github"
  md "$root" README.md 'See `context/real.md § Ghost Section`.'
  md "$root" CLAUDE.md 'See `context/real.md § Ghost Section`.'
  md "$root" .claude/skills/x/SKILL.md 'See `context/real.md § Ghost Section`.'
  md "$root" .github/pull_request_template.md 'See `context/real.md § Ghost Section`.'
  run_ref "$root"
  expect_exit 1
  expect_out "section-cite README.md:"
  expect_out "section-cite CLAUDE.md:"
  expect_out "section-cite .claude/skills/x/SKILL.md:"
  expect_out "section-cite .github/pull_request_template.md:"

# A citation of a file only a project that ran /sparkle:ignite holds has no path here.
t "section-cite: a citation of a target project's profile.md or a .sparkle/ file is not checked"
  root=$(mk_root)
  md "$root" agents/a.md 'Read `profile.md § Personas`, then `.sparkle/profile.md § Architecture` and `Source: profile.md § External systems`.
Also `.sparkle/quality.md § Dimensions`.'
  run_ref "$root"
  expect_exit 0
  expect_no_out "  - section-cite "

t "section-cite control: a citation of any other file that is not there is still caught"
  root=$(mk_root)
  md "$root" agents/a.md 'Read `product.md § Key Personas`, and `my-profile.md § Personas`.'
  run_ref "$root"
  expect_exit 1
  expect_out "target file product.md does not exist"
  expect_out "target file my-profile.md does not exist"

# A cross-file citation names the file from the repo root, with the plugin-root prefix, or from
# the citing file's own folder.
t "section-cite: the plugin-root prefix and a path from the citing file's folder resolve"
  root=$(mk_root); mkdir -p "$root/context/verify"
  md "$root" context/verify/a.md 'See `${CLAUDE_PLUGIN_ROOT}/context/real.md § Real Part` and `b.md § Part B`.'
  md "$root" context/c.md 'See `verify/b.md § Part B`.'
  md "$root" context/verify/b.md '## Part B'
  md "$root" context/real.md '## Real Part'
  run_ref "$root"
  expect_exit 0
  expect_no_out "  - section-cite "

t "section-cite control: a folder-relative or prefixed citation still needs its heading"
  root=$(mk_root); mkdir -p "$root/context/verify"
  md "$root" context/verify/a.md 'See `b.md § Ghost Section` and `${CLAUDE_PLUGIN_ROOT}/context/real.md § Ghost Section`.'
  md "$root" context/verify/b.md '## Part B'
  run_ref "$root"
  expect_exit 1
  expect_out "no heading in b.md contains \"Ghost Section\""
  expect_out "no heading in context/real.md contains \"Ghost Section\""

# ---------------------------------------------------------------------------
# Scope — which files are read
#
# docs/, ROADMAP.md and CHANGELOG.md name paths that are gone or not yet built.
# That is what those files are FOR, so scanning them would make the guard fire on
# correct prose and force it to be turned off.
# ---------------------------------------------------------------------------

t "scope: a dangling reference inside docs/ is not a failure"
  root=$(mk_root); mkdir -p "$root/docs"
  md "$root" docs/design-record.md 'We removed `scripts/old-thing.sh` in v2.'
  run_ref "$root"
  expect_exit 0

t "scope: a dangling reference inside ROADMAP.md is not a failure"
  root=$(mk_root)
  md "$root" ROADMAP.md 'Build `scripts/not-yet-written.sh` in Phase 9.'
  run_ref "$root"
  expect_exit 0

t "scope: a dangling reference inside .untracked/ is not a failure"
  # .untracked/ is gitignored local scratch, so a stale path in there is not a
  # defect in the plugin's instructions. The guard was walking it anyway, which
  # is why it reported FAIL on a clean checkout (ROADMAP.md Phase 52, PR1).
  root=$(mk_root); mkdir -p "$root/.untracked"
  md "$root" .untracked/scratch-notes.md 'Old analysis of `commands/does-not-exist.md`.'
  run_ref "$root"
  expect_exit 0

# The main checkout holds Claude Code's own git worktrees at .claude/worktrees/<name>,
# untracked there. Each is a whole second copy of the repo at some other commit, so
# its stale paths are not this repo's, and scanning them made the guard FAIL in the
# main checkout while it passed inside any worktree. A directory with its own `.git`
# (a file for a worktree, a directory for a clone) is another repo, and is skipped.
# mk_nested_fixture — an outer git repo with a linked worktree at
# .claude/worktrees/wt whose own copy of commands/ points at a file that is gone.
mk_nested_fixture() {
  local root
  root=$(mk_root)
  md "$root" commands/go.md 'See `context/real.md`.'
  git -C "$root" init -q
  git -C "$root" config user.email "test@example.invalid"
  git -C "$root" config user.name "Sparkle Test"
  git -C "$root" add -A
  git -C "$root" commit -qm baseline
  git -C "$root" worktree add -q "$root/.claude/worktrees/wt" -b wt-branch 2>/dev/null
  md "$root/.claude/worktrees/wt" commands/stale.md 'Run `scripts/gone-from-this-branch.sh`.'
  printf '%s' "$root"
}

t "scope: a git worktree nested inside the repo is not scanned"
  root=$(mk_nested_fixture)
  [ -f "$root/.claude/worktrees/wt/.git" ] || _no "fixture: the nested worktree has no .git file"
  run_ref "$root"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "scope: a nested checkout with its own .git directory is not scanned"
  root=$(mk_root); mkdir -p "$root/vendor/other-repo/.git" "$root/vendor/other-repo/commands"
  md "$root" commands/go.md 'See `context/real.md`.'
  md "$root" vendor/other-repo/commands/x.md 'Run `scripts/not-ours.sh`.'
  run_ref "$root"
  expect_exit 0

t "scope control: a dangling reference in the outer repo still fails beside a nested worktree"
  root=$(mk_nested_fixture)
  md "$root" commands/broken.md 'Run `scripts/really-missing.sh`.'
  run_ref "$root"
  expect_exit 1
  expect_out "repo-path commands/broken.md: \`scripts/really-missing.sh\` does not exist"
  expect_no_out "gone-from-this-branch"

t "scope control: a directory whose name merely contains .git is still scanned"
  root=$(mk_root); mkdir -p "$root/context/notes.git-style"
  md "$root" context/notes.git-style/n.md 'Run `scripts/missing-here.sh`.'
  run_ref "$root"
  expect_exit 1
  expect_out "missing-here.sh"

t "scope: .claude/skills/ IS scanned — the omission that hid the missing harness"
  root=$(mk_root); mkdir -p "$root/.claude/skills/thing"
  md "$root" .claude/skills/thing/SKILL.md 'Run `scripts/ghost-tool.sh` to compare.'
  run_ref "$root"
  expect_exit 1
  expect_out "ghost-tool.sh"

# ---------------------------------------------------------------------------
# DECLARED_MISSING — a tracked absence, not a skip list
# ---------------------------------------------------------------------------

# ROADMAP.md Phase 14's benchmark harness is built now, so DECLARED_MISSING
# in scripts/reference-guard.sh is empty (a stale claim isn't kept around for
# nostalgia). The stale-detection mechanism itself still needs exercising
# though: an entry is a claim about the repo, and a false claim must fail, or
# this stops being anything but a skip list. Tested against a throwaway copy
# of the guard with one fixture entry injected, rather than depending on the
# real (currently empty) list always having something to go stale.
t "declared-missing: an entry whose path now exists fails as stale"
  root=$(mk_root); mkdir -p "$root/sentinel-dir"
  md "$root" commands/go.md 'See `context/real.md`.'
  guard_copy="$TEST_TMP/guard-with-entry.sh"
  sed 's#^DECLARED_MISSING="$#DECLARED_MISSING="\nsentinel-dir/|test fixture entry#' "$GUARD_SH" > "$guard_copy"
  run_cmd bash "$guard_copy" "$root"
  expect_exit 1
  expect_out "declared-missing: entry is stale"

# ---------------------------------------------------------------------------
# The shipped plugin
# ---------------------------------------------------------------------------

t "shipped: every path Sparkle's live prose points at resolves"
  run_ref "$REPO_ROOT"
  expect_exit 0
  expect_out "VERDICT: PASS"
  expect_no_out "does not exist"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-76: the declared-missing check fires once a file matching a declared-missing PREFIX exists"
  R76=$(mk_root)
  md "$R76" README.md "# x"
  mkdir -p "$R76/benchmark/baselines"
  printf '{}\n' > "$R76/benchmark/baselines/hello-world-2026-09-01.json"
  # The real list is empty now the first baseline has landed, so inject the
  # prefix this bug was about into a throwaway copy of the guard.
  guard_copy="$TEST_TMP/guard-bug76.sh"
  sed 's#^DECLARED_MISSING="$#DECLARED_MISSING="\nbenchmark/baselines/hello-world-|test fixture entry#' "$GUARD_SH" > "$guard_copy"
  run_cmd bash "$guard_copy" "$R76"
  expect_exit 1
  expect_out "declared-missing: entry is stale: benchmark/baselines/hello-world-"

# Through the same injected copy: with the real, empty list the declared-missing loop never
# runs, so this control passed even with the glob's `*` removed (every entry
# then reads as stale). Found by tests/mutants/reference-guard.tsv, BUG-76-noglob.
t "BUG-76 control: an unrelated file in the same directory does not trip the declared-missing check"
  R76b=$(mk_root)
  md "$R76b" README.md "# x"
  mkdir -p "$R76b/benchmark/baselines"
  printf 'x\n' > "$R76b/benchmark/baselines/README.md"
  run_cmd bash "$guard_copy" "$R76b"
  expect_exit 0
  expect_no_out "declared-missing: entry is stale"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86): ENH-10, one extraction pass ---

t "ENH-10: several references on ONE line are each checked, duplicates once"
  R10=$(mk_root)
  md "$R10" commands/go.md 'See `context/gone-b.md` and `context/gone-a.md`, then `context/gone-a.md` again.'
  run_ref "$R10"
  expect_exit 1
  expect_out "repo-path commands/go.md: \`context/gone-a.md\` does not exist"
  expect_out "repo-path commands/go.md: \`context/gone-b.md\` does not exist"
  n10=$(printf '%s\n' "$OUTPUT" | grep -c 'gone-a.md')
  [ "$n10" -eq 1 ] && _ok || _no "expected gone-a.md reported once, got $n10"

t "ENH-10: reports keep their order — per file, plugin-path before repo-path, refs sorted"
  first=$(printf '%s\n' "$OUTPUT" | grep -n 'gone-a' | cut -d: -f1)
  second=$(printf '%s\n' "$OUTPUT" | grep -n 'gone-b' | cut -d: -f1)
  [ "$first" -lt "$second" ] && _ok || _no "expected gone-a before gone-b"

t "ENH-10: a file with no references still counts as scanned"
  R10b=$(mk_root)
  md "$R10b" commands/plain.md 'No references here.'
  run_ref "$R10b"
  expect_exit 0
  expect_out "across 2 files"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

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
  root=$(mk_reference_fixture "plugin root")
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 0
  expect_out "all resolve"

t "BUG-20 control: the identical tree under a space-free root passes"
  root=$(mk_reference_fixture "pluginroot")
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-43  scripts/reference-guard.sh:159-165 (plugin-path) vs :171-177 (repo-path) — FIXED,
#         kept as a regression test
#
# repo-path's loop calls `declared_missing "$ref"` before reporting a miss; plugin-path's
# loop used to have no such call — it reported immediately whenever
# `resolves "$path"` failed. The identical DECLARED_MISSING target
# (`benchmark/baselines/hello-world-`) was exempted when cited in repo-path's
# backtick form but NOT when cited in plugin-path's `${CLAUDE_PLUGIN_ROOT}/...` form —
# same path, same declared-missing status, opposite verdict purely from
# which of the two documented reference syntaxes was used. plugin-path now calls
# `declared_missing` too.
# ---------------------------------------------------------------------------

mk_refguard_fixture() { # mk_refguard_fixture <content> -> prints root
  local root
  root=$(mktemp -d "$TEST_TMP/refguard.XXXXXX")
  mkdir -p "$root/context"
  # The path BUG-44's fixtures cite must actually exist IN THE FIXTURE ROOT —
  # reference-guard.sh resolves against the root it's given, never the real
  # sparkle repo this test runs from.
  printf '# Preflight\n' > "$root/context/preflight.md"
  printf '%s' "$1" > "$root/context/probe.md"
  printf '%s' "$root"
}

# The real DECLARED_MISSING list is empty now the first benchmark baseline has
# landed (2026-10-28), so BUG-43's tests run a throwaway copy of the guard with the
# entry the bug was about injected.
guard_with_entry() {
  local copy="$TEST_TMP/guard-bug43.sh"
  sed 's#^DECLARED_MISSING="$#DECLARED_MISSING="\nbenchmark/baselines/hello-world-|test fixture entry#' "$GUARD_SH" > "$copy"
  printf '%s' "$copy"
}

t "BUG-43: a declared-missing path cited in \${CLAUDE_PLUGIN_ROOT} form is exempt, same as backtick form"
  root=$(mk_refguard_fixture 'See ${CLAUDE_PLUGIN_ROOT}/benchmark/baselines/hello-world-run1.json for the baseline.
')
  run_cmd bash "$(guard_with_entry)" "$root"
  expect_exit 0

t "BUG-43 control: the same declared-missing path in backtick (repo-path) form IS exempt"
  root=$(mk_refguard_fixture 'See `benchmark/baselines/hello-world-run1.json` for the baseline.
')
  run_cmd bash "$(guard_with_entry)" "$root"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-44  scripts/reference-guard.sh:162 — FIXED, kept as a regression test
#
# `path=${path%%[.,:;\`\)]}` is a bracket-expression suffix removal, which
# strips exactly ONE trailing character. The plugin-path grep charset
# (`[A-Za-z0-9._*/-]*`) includes '.', so a real reference immediately
# followed by an ellipsis in prose ("...see ${CLAUDE_PLUGIN_ROOT}/context/foo.md...")
# had all three dots captured as part of the match, and only one was
# stripped — leaving a path with two trailing dots that does not exist,
# even though the real file does. The strip now loops until nothing more
# comes off.
# ---------------------------------------------------------------------------

t "BUG-44: a real path immediately followed by an ellipsis still resolves"
  root=$(mk_refguard_fixture 'Read ${CLAUDE_PLUGIN_ROOT}/context/preflight.md... then continue.
')
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 0

t "BUG-44 control: the same path followed by a single period resolves"
  root=$(mk_refguard_fixture 'Read ${CLAUDE_PLUGIN_ROOT}/context/preflight.md.
')
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 0
