#!/usr/bin/env bash
# Tests for scripts/task-model.sh (ROADMAP.md Phase 89 -- the task's model and effort from
# Scout's graph, and a warning when the user's settings override them).
#
# The properties worth pinning: the values come only from the approved graph, on the metadata
# branch or the admin tip, never the checked commit's own tree (bug hunt 2026-11-06, BUG-104);
# no usable entry means exit 1, so the agent runs at its frontmatter; and a warning never
# changes the exit code.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

SCRIPT="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/task-model.sh"
run_script() {
  run_cmd env -u CLAUDE_CODE_EFFORT_LEVEL -u CLAUDE_CODE_SUBAGENT_MODEL -u CLAUDE_CODE_SUBAGENT_MODEL_FORCE \
    "$@"
}

# mk_task <slug> [<task-file-extra>] -- a repo on feat/<slug> whose task file names feat-x. The
# repo's first branch is origin/HEAD (set_origin_head), and its sparkle-config.md names itself
# as the metadata branch: the name is read there, never from the task branch (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD).
mk_task() {
  local repo base
  repo=$(mk_repo)
  base=$(git -C "$repo" symbolic-ref --short HEAD)
  mkdir -p "$repo/.sparkle/tasks"
  printf 'metadata_branch: %s\n' "$base" > "$repo/.sparkle/sparkle-config.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm config
  set_origin_head "$repo" "$base"
  git -C "$repo" checkout -qb "feat/$1"
  { printf -- '---\nslug: %s\nfeature: feat-x\n' "$1"
    [ -z "${2:-}" ] || printf '%s\n' "$2"
    printf -- '---\n\n# t\n'; } > "$repo/.sparkle/tasks/$1.md"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "task($1)"
  printf '%s' "$repo"
}

# graph_in_tree <repo> <slug> <model> <effort> -- commits a feat-x graph to the current branch.
graph_in_tree() {
  mkdir -p "$1/.sparkle/roadmap"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: other\n    model: sonnet\n    effort: low\n  - slug: %s\n    model: %s\n    effort: %s\n---\n\n# Feature\n' \
    "$2" "$3" "$4" > "$1/.sparkle/roadmap/feat-x.md"
  git -C "$1" add -A; git -C "$1" commit -qm graph
}

# default_config <repo> <text> -- commits <text> as the sparkle-config.md on origin/HEAD's
# branch (where the metadata branch's name is read), then returns to the branch it was on.
default_config() {
  local cur def
  cur=$(git -C "$1" rev-parse --abbrev-ref HEAD)
  def=$(git -C "$1" symbolic-ref --short refs/remotes/origin/HEAD)
  git -C "$1" checkout -q "$def"
  printf '%s\n' "$2" > "$1/.sparkle/sparkle-config.md"
  git -C "$1" add -A; git -C "$1" commit -qm "default config"
  git -C "$1" checkout -q "$cur"
}

# graph_on_meta <repo> <slug> <model> <effort> -- the same graph committed on the metadata branch
# the checked-out sparkle-config.md names, then back.
graph_on_meta() {
  local cur mb
  cur=$(git -C "$1" rev-parse --abbrev-ref HEAD)
  mb=$(awk '/^metadata_branch:/ { print $2; exit }' "$1/.sparkle/sparkle-config.md")
  git -C "$1" checkout -q "$mb"
  graph_in_tree "$1" "$2" "$3" "$4"
  git -C "$1" checkout -q "$cur"
}

# graph_on_branch <repo> <branch> <slug> <model> <effort> -- the same graph on another branch.
graph_on_branch() {
  local cur
  cur=$(git -C "$1" rev-parse --abbrev-ref HEAD)
  git -C "$1" checkout -qb "$2" "$cur~1"
  graph_in_tree "$1" "$3" "$4" "$5"
  git -C "$1" checkout -q "$cur"
}

t "usage: too few arguments exits 2"
  run_script bash "$SCRIPT" "$TEST_TMP"
  expect_exit 2
  expect_out "usage"

t "usage: a slug with a path in it exits 2"
  R=$(mk_task demo)
  run_script bash "$SCRIPT" "$R" "../demo"
  expect_exit 2
  expect_out "not a task slug"

t "usage: a ref that resolves to nothing exits 2"
  R=$(mk_task demo)
  run_script bash "$SCRIPT" "$R" demo no-such-ref
  expect_exit 2
  expect_out "not a commit"

t "no-override: the script has no flags"
  R=$(mk_task demo)
  run_script bash "$SCRIPT" "$R" demo --force
  expect_exit 2

t "the approved graph gives both values, for this task and not the one before it"
  R=$(mk_task demo)
  graph_on_meta "$R" demo opus high
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_out "model: opus"
  expect_out "effort: high"
  expect_no_out "low"
  expect_no_out "warning"

t "a task with no graph entry exits 1 and prints nothing: the agent runs at its frontmatter"
  R=$(mk_task demo)
  graph_on_meta "$R" someone-else opus high
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 1
  expect_no_out "model:"

t "no graph anywhere exits 1"
  R=$(mk_task demo)
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 1

t "no graph: values in the task file do not count"
  R=$(mk_task demo $'model: opus\neffort: high')
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 1
  expect_no_out "opus"

t "no task file at all exits 1"
  R=$(mk_repo)
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 1

t "a task file with no feature: key exits 1"
  R=$(mk_repo)
  mkdir -p "$R/.sparkle/tasks"
  printf -- '---\nslug: demo\n---\n\n# t\n' > "$R/.sparkle/tasks/demo.md"
  graph_in_tree "$R" demo opus high
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 1

t "a graph only on the admin tip is read"
  R=$(mk_task demo)
  graph_on_branch "$R" sparkle/admin demo opus high
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_out "model: opus"

t "a graph only on the metadata branch is read, ahead of the admin tip"
  R=$(mk_task demo)
  default_config "$R" 'metadata_branch: dev'
  graph_on_branch "$R" dev demo sonnet high
  git -C "$R" checkout -q feat/demo
  graph_on_branch "$R" sparkle/admin demo opus high
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_out "model: sonnet"

t "a branch name with a slash works as the ref (commands/build.md passes one)"
  R=$(mk_task demo)
  graph_on_meta "$R" demo opus high
  git -C "$R" checkout -q -b elsewhere HEAD~1
  run_script bash "$SCRIPT" "$R" demo feat/demo
  expect_exit 0
  expect_out "model: opus"

t "a CRLF graph gives clean values"
  R=$(mk_task demo)
  git -C "$R" checkout -q "$(awk '/^metadata_branch:/ { print $2; exit }' "$R/.sparkle/sparkle-config.md")"
  mkdir -p "$R/.sparkle/roadmap"
  printf -- '---\r\ntasks:\r\n  - slug: demo\r\n    model: opus\r\n    effort: high\r\n---\r\n' > "$R/.sparkle/roadmap/feat-x.md"
  git -C "$R" add -A; git -C "$R" commit -qm graph
  git -C "$R" checkout -q feat/demo
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_out "effort: high"

t "an entry with only one of the two fields does not take the other from another graph"
  R=$(mk_task demo)
  default_config "$R" 'metadata_branch: dev'
  git -C "$R" checkout -qb dev HEAD~1
  mkdir -p "$R/.sparkle/roadmap"
  printf -- '---\ntasks:\n  - slug: demo\n    model: sonnet\n---\n' > "$R/.sparkle/roadmap/feat-x.md"
  git -C "$R" add -A; git -C "$R" commit -qm partial
  git -C "$R" checkout -q feat/demo
  graph_on_branch "$R" sparkle/admin demo opus low
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_out "model: opus"
  expect_out "effort: low"

t "a model outside the closed set is refused with a warning, not passed to a dispatch"
  R=$(mk_task demo)
  graph_on_meta "$R" demo haiku high
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 1
  expect_out "warning:"
  expect_no_out "model: haiku"

t "an effort outside the closed set is refused the same way"
  R=$(mk_task demo)
  graph_on_meta "$R" demo sonnet "ludicrous"
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 1
  expect_out "warning:"

t "CLAUDE_CODE_EFFORT_LEVEL that differs warns, names both values, and still exits 0"
  R=$(mk_task demo)
  graph_on_meta "$R" demo sonnet high
  run_cmd env -u CLAUDE_CODE_SUBAGENT_MODEL_FORCE CLAUDE_CODE_EFFORT_LEVEL=low bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_out "effort: high"
  expect_out "recommended effort high"
  expect_out "CLAUDE_CODE_EFFORT_LEVEL=low"

t "CLAUDE_CODE_EFFORT_LEVEL that matches does not warn"
  R=$(mk_task demo)
  graph_on_meta "$R" demo sonnet high
  run_cmd env -u CLAUDE_CODE_SUBAGENT_MODEL_FORCE CLAUDE_CODE_EFFORT_LEVEL=high bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_no_out "warning"

t "CLAUDE_CODE_SUBAGENT_MODEL alone ranks below a per-call model, so it does not warn"
  R=$(mk_task demo)
  graph_on_meta "$R" demo opus high
  run_cmd env -u CLAUDE_CODE_EFFORT_LEVEL -u CLAUDE_CODE_SUBAGENT_MODEL_FORCE CLAUDE_CODE_SUBAGENT_MODEL=haiku bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_no_out "warning"

t "_FORCE with a different model warns and names that model"
  R=$(mk_task demo)
  graph_on_meta "$R" demo opus high
  run_cmd env -u CLAUDE_CODE_EFFORT_LEVEL CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1 CLAUDE_CODE_SUBAGENT_MODEL=haiku bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_out "recommended model opus"
  expect_out "every subagent on haiku"

t "_FORCE alone warns that the main conversation's model runs instead"
  R=$(mk_task demo)
  graph_on_meta "$R" demo opus high
  run_cmd env -u CLAUDE_CODE_EFFORT_LEVEL -u CLAUDE_CODE_SUBAGENT_MODEL CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1 bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_out "main conversation's model"

t "_FORCE with the recommended model does not warn"
  R=$(mk_task demo)
  graph_on_meta "$R" demo opus high
  run_cmd env -u CLAUDE_CODE_EFFORT_LEVEL CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1 CLAUDE_CODE_SUBAGENT_MODEL=opus bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_no_out "warning"

t "_FORCE switched off does not warn"
  R=$(mk_task demo)
  graph_on_meta "$R" demo opus high
  run_cmd env -u CLAUDE_CODE_EFFORT_LEVEL CLAUDE_CODE_SUBAGENT_MODEL_FORCE=0 CLAUDE_CODE_SUBAGENT_MODEL=haiku bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_no_out "warning"

t "no graph entry: nothing was recommended, so an override has nothing to warn about"
  R=$(mk_task demo)
  run_cmd env CLAUDE_CODE_EFFORT_LEVEL=low CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1 bash "$SCRIPT" "$R" demo
  expect_exit 1
  expect_no_out "warning"

# --- bug hunt 2026-11-06 ------------------------------------------------------------------
#
# BUG-104: the graph was read from the checked commit's own tree first, which the task branch
# writes. task-model is not a gate, but it shares the lookup with commit-guard's workers-dispatched check and
# step-dropped.sh, so the three cannot disagree about where the approved graph is.

t "BUG-104: a graph in the checked commit's own tree is not read"
  R=$(mk_task demo)
  graph_in_tree "$R" demo opus high
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 1
  expect_no_out "model: opus"

t "BUG-104 control: the same graph on the metadata branch is read"
  R=$(mk_task demo)
  graph_on_meta "$R" demo opus high
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_out "model: opus"

# --- origin/HEAD names the metadata branch: the metadata branch's name comes from origin/HEAD ------------------------------
#
# The name used to come from the checked commit's own sparkle-config.md, so a task commit could
# point it at a branch holding a graph it made (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD).

t "origin/HEAD names the metadata branch: a task commit that points metadata_branch at a branch it made is not read"
  R=$(mk_task demo)
  graph_on_branch "$R" evil demo opus high
  printf 'metadata_branch: evil\n' > "$R/.sparkle/sparkle-config.md"
  git -C "$R" add -A; git -C "$R" commit -qm repoint
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 1
  expect_no_out "model: opus"

t "origin/HEAD names the metadata branch: no origin/HEAD fails closed -- exit 1 with a warning that gives the fix"
  R=$(mk_task demo)
  graph_on_meta "$R" demo opus high
  git -C "$R" symbolic-ref --delete refs/remotes/origin/HEAD
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 1
  expect_no_out "model: opus"
  expect_out "warning: Scout's graph was not read for demo"
  expect_out "git remote set-head origin --auto"

# BUG-422: the task template's own `feature: <slug>   # comment` line must still name the feature,
# or Scout's model and effort are lost without a word.
t "BUG-422: the template's commented feature line still gives Scout's model and effort"
  R=$(mk_task demo)
  graph_on_meta "$R" demo opus high
  printf -- '---\nslug: demo\nfeature: feat-x          # the feature whose Scout graph lists this task\n---\n\n# t\n' > "$R/.sparkle/tasks/demo.md"
  git -C "$R" add -A; git -C "$R" commit -qm "task with a comment"
  run_script bash "$SCRIPT" "$R" demo
  expect_exit 0
  expect_out "model: opus"
