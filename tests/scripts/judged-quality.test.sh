#!/usr/bin/env bash
# Tests for scripts/judged-quality.sh, the quality.md a change is judged by, and the prose that
# hands it to the quality scripts as --quality. It wraps scripts/lib/metadata-branch.sh's
# mb_base_quality, the reader commit-guard's `lenses-delivered` check, scripts/standards-report-check.sh and Scout's `quality` check
# use, so the Lenses block a session builds and the checks that judge the dispatch agree.
#
# Bug hunt 2026-11-13, BUG-520: the standards check's Lenses block read the worktree's quality.md, the report
# check and commit-guard's `lenses-delivered` check read origin/HEAD's, and the verifier and the Sparkle-files update read the metadata branch's. In a dev/main
# layout every phase commit was refused. The ruling: the metadata branch's copy, through one
# helper.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
JQ_SH="$REPO_ROOT/scripts/judged-quality.sh"
LENSES="$REPO_ROOT/scripts/quality-lenses.sh"
SRC="$REPO_ROOT/scripts/standards-report-check.sh"
# shellcheck source=../../scripts/lib/lens-block.sh
. "$REPO_ROOT/scripts/lib/lens-block.sh"

QADV='# Quality

```yaml
dimensions:
  - id: observability
    mode: advise
```'
QOFF='# Quality

```yaml
dimensions:
  - id: observability
    mode: off
```'

run_jq() { run_cmd bash "$JQ_SH" "$@"; }

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: no arguments exits 2"
  run_jq
  expect_exit 2
  expect_out "usage"

t "usage: a flag is refused"
  run_jq --quality x
  expect_exit 2

t "usage: a non-git path exits 2"
  run_jq "$TEST_TMP" "$TEST_TMP/q.md"
  expect_exit 2
  expect_out "not a git checkout"

# ---------------------------------------------------------------------------
# Which copy
# ---------------------------------------------------------------------------

# layout <metadata-branch-name|-> -- R: main holds a config naming <name> (no config for -) and a
# quality.md with observability advise; branch dev sets it off; origin/HEAD is main; the
# checkout is on feat, cut from dev, whose own quality.md has no entries.
layout() {
  R=$(mk_repo jq)
  git -C "$R" checkout -q -B main
  mkdir -p "$R/.sparkle"
  [ "$1" = - ] || printf '# Config\n\n```yaml\nmetadata_branch: %s\n```\n' "$1" > "$R/.sparkle/sparkle-config.md"
  printf '%s\n' "$QADV" > "$R/.sparkle/quality.md"
  git -C "$R" add -A && git -C "$R" commit -qm main
  set_origin_head "$R" main
  git -C "$R" checkout -qb dev
  printf '%s\n' "$QOFF" > "$R/.sparkle/quality.md"
  git -C "$R" add -A && git -C "$R" commit -qm dev
  git -C "$R" checkout -qb feat
  printf '# Quality\n\n```yaml\ndimensions:\n```\n' > "$R/.sparkle/quality.md"
}

t "the metadata branch origin/HEAD's config names is read, not origin/HEAD's or the checkout's"
  layout dev
  run_jq "$R" "$TEST_TMP/q1.md"
  expect_exit 0
  expect_out "quality: the metadata branch dev ("
  OUTPUT=$(cat "$TEST_TMP/q1.md"); STATUS=0
  expect_out "mode: off"

t "origin/HEAD with no config: origin/HEAD's own copy"
  layout -
  run_jq "$R" "$TEST_TMP/q2.md"
  expect_exit 0
  expect_out "quality: origin/HEAD ("
  OUTPUT=$(cat "$TEST_TMP/q2.md"); STATUS=0
  expect_out "mode: advise"

t "a metadata branch that is not here fails closed, with the fetch"
  layout gone
  run_jq "$R" "$TEST_TMP/q3.md"
  expect_exit 2
  expect_out "git fetch origin gone"

t "a metadata_branch value that is not a branch name fails closed"
  layout 'a b'
  run_jq "$R" "$TEST_TMP/q4.md"
  expect_exit 2
  expect_out "not a plain branch name"

t "an origin remote with no origin/HEAD fails closed, with the fix"
  R=$(mk_repo jq)
  git -C "$R" remote add origin "$TEST_TMP/no-such-remote"
  run_jq "$R" "$TEST_TMP/q5.md"
  expect_exit 2
  expect_out "git remote set-head origin --auto"

t "no origin remote: the checkout's own quality.md"
  R=$(mk_repo jq)
  mkdir -p "$R/.sparkle"; printf '%s\n' "$QOFF" > "$R/.sparkle/quality.md"
  run_jq "$R" "$TEST_TMP/q6.md"
  expect_exit 0
  expect_out "the checkout's own .sparkle/quality.md"
  OUTPUT=$(cat "$TEST_TMP/q6.md"); STATUS=0
  expect_out "mode: off"

t "no origin remote and no quality.md: an empty list, the registry defaults"
  R=$(mk_repo jq)
  run_jq "$R" "$TEST_TMP/q7.md"
  expect_exit 0
  run_cmd bash "$REPO_ROOT/scripts/quality-topology-check.sh" --effective "$TEST_TMP/q7.md"
  expect_exit 0
  expect_out "observability	enforce	default"

# ---------------------------------------------------------------------------
# BUG-520: the standards check's Lenses block, built as the prose says, passes the report check
# ---------------------------------------------------------------------------

t "BUG-520: the standards check builds the Lenses block from judged-quality.sh's file"
  OUTPUT=$(cat "$REPO_ROOT/context/build-steps/standards-check.md"); STATUS=0
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-lenses.sh --inject --quality "$Q" --task .sparkle/tasks/<slug>.md'

# task_repo -- R on main with hello.py and the demo task file; origin/HEAD is main, whose config
# names dev as the metadata branch.
task_repo() {
  R=$(mk_repo jq520)
  git -C "$R" checkout -q -B main
  printf 'def greet():\n    return "hi"\n' > "$R/hello.py"
  mkdir -p "$R/.sparkle/tasks"
  printf -- '---\nslug: demo\n---\n# demo\n' > "$R/.sparkle/tasks/demo.md"
  printf '# Config\n\n```yaml\nmetadata_branch: %s\n```\n' "$1" > "$R/.sparkle/sparkle-config.md"
  git -C "$R" add -A && git -C "$R" commit -qm "hello"
  set_origin_head "$R" main
}

# session_dispatch -- what the standards check says: judged-quality.sh, then quality-lenses.sh with its file,
# from the worktree; then a standards dispatch that carried exactly those lenses and a report
# whose Lens results give each lens the value its listed mode asks for.
session_dispatch() {
  local listed id mode k v lf="" lr="" q="$TEST_TMP/q-standards-$RANDOM.md"
  (cd "$R" && bash "$JQ_SH" . "$q" > /dev/null)
  listed=$(cd "$R" && bash "$LENSES" --quality "$q" --task .sparkle/tasks/demo.md hello.py 2>/dev/null)
  while IFS=$'\t' read -r kind _ id mode _; do
    [ "$kind" = load ] || continue
    lf="${lf:+$lf,}$id:$(lens_hash_file "$REPO_ROOT/context/lenses/$id.md"):ok"
    k="${id//-/_}"
    case "$id" in readability-complexity|code-smells|process-integrity|naming-glossary) v=0 ;;
      *) if [ "$mode" = advise ]; then v=0; else v=pass; fi ;;
    esac
    lr="${lr:+$lr, }$k: $v"
  done <<< "$listed"
  mkdir -p "$R/.git/sparkle-reports/demo"
  printf 'STANDARDS CHECK: PASS\n\nSummary:\n- Files Reviewed: 1\n\nNo findings.\n\nSTANDARDS AGENT COMPLETE: PASS\n\nStandards Summary:\n- Lens results: {%s}\n' "$lr" \
    > "$R/.git/sparkle-reports/demo/agent1.md"
  # ...with the list of files the agent opened, every file the repo holds (standards-report-check's `reads` check).
  git -C "$R" ls-files --cached --others --exclude-standard | sed "s#^#$(git -C "$R" rev-parse --show-toplevel)/#" \
    > "$R/.git/sparkle-reports/demo/agent1.reads"
  printf '%s\tbuild-standards-agent\tdemo\tsess\tlenses=%s\treport=agent1\n' "$(date +%s)" "$lf" \
    >> "$R/.git/sparkle-dispatches.log"
}

t "BUG-520: dev/main layout, the standards check's Lenses block as written passes the report check"
  task_repo dev
  git -C "$R" checkout -q -b dev
  printf '%s\n' "$QADV" > "$R/.sparkle/quality.md"
  git -C "$R" add -A && git -C "$R" commit -qm "quality: observability advise"
  git -C "$R" checkout -q -b feat/demo
  printf 'def greet():\n    return "hello"\n' > "$R/hello.py"
  session_dispatch
  run_cmd bash "$SRC" "$R" demo
  expect_exit 0

t "BUG-520: a task that edits its own quality.md is still judged by the metadata branch's"
  task_repo main
  git -C "$R" checkout -q -b feat/demo
  printf '%s\n' "$QADV" > "$R/.sparkle/quality.md"
  printf 'def greet():\n    return "hello"\n' > "$R/hello.py"
  session_dispatch
  run_cmd bash "$SRC" "$R" demo
  expect_exit 0
  OUTPUT=$(cd "$R" && bash "$JQ_SH" . "$TEST_TMP/q-own.md" 2>&1; cat "$TEST_TMP/q-own.md"); STATUS=0
  expect_no_out "mode: advise"

t "BUG-520 control: single-branch project, the standards check's Lenses block passes the report check"
  task_repo main
  git -C "$R" checkout -q -b feat/demo
  printf 'def greet():\n    return "hello"\n' > "$R/hello.py"
  session_dispatch
  run_cmd bash "$SRC" "$R" demo
  expect_exit 0

# ---------------------------------------------------------------------------
# The ratchet: every prose step that hands a quality script a quality.md gets it from
# judged-quality.sh. /sparkle:ignite's reads are the exception: ignite writes quality.md and
# reads back the file it just wrote, before any change is judged by it.
# ---------------------------------------------------------------------------

# invocations <script> -- the prose lines (outside context/ignite/) that run <script>: a line that
# starts with `bash ${CLAUDE_PLUGIN_ROOT}/scripts/<script>`, in a fence or in backticks.
invocations() {
  grep -rn -E "^[[:space:]]*\`?bash \"?\\\$\\{CLAUDE_PLUGIN_ROOT\\}\"?/scripts/$1" \
    "$REPO_ROOT/commands" "$REPO_ROOT/agents" "$REPO_ROOT/context" --include='*.md' \
    | grep -v "/context/ignite/"
}

t "ratchet: the invocation finder sees the prose (the standards check's lenses call is found)"
  OUTPUT=$(invocations 'quality-lenses\.sh'); STATUS=0
  expect_out "build-steps/standards-check.md"

t "ratchet: no prose step fills a quality file by git show of the metadata branch"
  OUTPUT=$(grep -rn -E '(git show <metadata_branch>:|show-at\.sh" <metadata_branch> )\.sparkle/quality\.md >' "$REPO_ROOT/commands" "$REPO_ROOT/agents" "$REPO_ROOT/context" --include='*.md'); STATUS=0
  expect_no_out "quality.md"

t "ratchet: every quality-lenses.sh call passes the judged file"
  OUTPUT=$(invocations 'quality-lenses\.sh' | grep -v -- '--quality "\$Q"'); STATUS=0
  expect_no_out "quality-lenses.sh"

t "ratchet: every quality-evidence.sh write call (a phase or -) passes the judged file"
  OUTPUT=$(invocations 'quality-evidence\.sh' | grep -v -E -- '--guard-exit|--render|--verify' | grep -v -- '--quality "\$Q"'); STATUS=0
  expect_no_out "quality-evidence.sh"

t "ratchet: every quality-topology-check.sh --effective call passes the judged file"
  OUTPUT=$(invocations 'quality-topology-check\.sh --effective' | grep -v -- '--effective "\$Q"'); STATUS=0
  expect_no_out "--effective"

t "ratchet: every taxonomy-lint.sh call with a quality file passes the judged file"
  OUTPUT=$(invocations 'taxonomy-lint\.sh .*--quality' | grep -v -F -- '[--quality' | grep -v -- '--quality "\$Q"'); STATUS=0
  expect_no_out "taxonomy-lint.sh"

t "ratchet: every taxonomy-lint.sh call in the prose (not a usage line) passes the judged file"
  OUTPUT=$(invocations 'taxonomy-lint\.sh' | grep -v -F -- '[--quality' | grep -v -- '--quality "\$Q"'); STATUS=0
  expect_no_out "taxonomy-lint.sh"

t "ratchet: every quality-profile.sh call passes the judged file"
  OUTPUT=$(invocations 'quality-profile\.sh' | grep -v -- '--quality "\$Q"'); STATUS=0
  expect_no_out "quality-profile.sh"
  OUTPUT=$(invocations 'quality-profile\.sh'); STATUS=0
  expect_out "commands/go.md"
  expect_no_out "context/close/trust-package.md"

t "ratchet: every quality-evidence.sh --verify call passes the judged file"
  OUTPUT=$(invocations 'quality-evidence\.sh --verify' | grep -v -- '--quality "\$Q"'); STATUS=0
  expect_no_out "quality-evidence.sh"
  OUTPUT=$(invocations 'quality-evidence\.sh --verify'); STATUS=0
  expect_out "context/verify/capture.md"

t "ratchet: each prose call that passes the judged file runs judged-quality.sh just before it"
  OUTPUT=$(grep -rn -B1 -E -- '^[[:space:]]*bash .*(--quality|--effective) "\$Q"' \
      "$REPO_ROOT/commands" "$REPO_ROOT/agents" "$REPO_ROOT/context" --include='*.md' \
    | awk '/^--$/ { next } /\.md-[0-9]+-/ { prev = $0; next } { if (prev !~ /judged-quality\.sh"? \. "\$Q" &&/) print "no helper before: " $0; prev = "" }'); STATUS=0
  expect_no_out "no helper before"
