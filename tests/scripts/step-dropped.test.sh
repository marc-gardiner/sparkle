#!/usr/bin/env bash
# Tests for scripts/step-dropped.sh (ROADMAP.md Phase 101 -- did Scout's approved graph drop a
# step, and why). /sparkle:close and /sparkle:verify ask it about `verify`.
#
# The property worth pinning: the answer comes only from the approved graph, wherever it
# is. A line in the task file never counts, because a model can write it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

GUARD="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/step-dropped.sh"

# mk_task <slug> [<task-file-extra>] -- a repo on task/<slug> whose task file names feat-x.
mk_task() {
  local repo
  repo=$(mk_repo)
  git -C "$repo" checkout -qb "task/$1"
  mkdir -p "$repo/.sparkle/tasks"
  { printf -- '---\nslug: %s\nfeature: feat-x\nstatus: INITIALIZED\n' "$1"
    [ -z "${2:-}" ] || printf '%s\n' "$2"
    printf -- '---\n\n# t\n'; } > "$repo/.sparkle/tasks/$1.md"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "task($1)"
  printf '%s' "$repo"
}

# graph_in_tree <repo> <slug> <dropped> -- commits a feat-x graph into the current branch.
graph_in_tree() {
  mkdir -p "$1/.sparkle/roadmap"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: other\n    dropped: [verify: not this one]\n  - slug: %s\n    dropped: %s\n---\n\n# Feature\n' \
    "$2" "$3" > "$1/.sparkle/roadmap/feat-x.md"
  git -C "$1" add -A; git -C "$1" commit -qm graph
}

# graph_on_branch <repo> <branch> <slug> <dropped> -- the same graph on another branch cut
# from before the task branch's tip, then back to the task branch.
graph_on_branch() {
  local cur
  cur=$(git -C "$1" rev-parse --abbrev-ref HEAD)
  git -C "$1" checkout -qb "$2" "$cur~1"
  graph_in_tree "$1" "$3" "$4"
  git -C "$1" checkout -q "$cur"
}

t "usage: too few arguments exits 2"
  run_guard "$TEST_TMP" demo
  expect_exit 2
  expect_out "usage"

t "usage: a step name with a path or flag in it exits 2"
  R=$(mk_task demo)
  run_guard "$R" demo "--all"
  expect_exit 2
  expect_out "not a step name"

t "usage: a slug with a path in it exits 2"
  R=$(mk_task demo)
  run_guard "$R" "../demo" verify
  expect_exit 2
  expect_out "not a task slug"

t "dropped: the graph in the tree drops verify with a reason -> exit 0 and the reason is printed"
  R=$(mk_task demo)
  graph_in_tree "$R" demo "[spec: tiny; verify: docs only, nothing to run]"
  run_guard "$R" demo verify
  expect_exit 0
  expect_out "docs only, nothing to run"

t "dropped: a reason with a colon in it is printed whole"
  R=$(mk_task demo)
  graph_in_tree "$R" demo "[verify: see note: docs only]"
  run_guard "$R" demo verify
  expect_exit 0
  expect_out "see note: docs only"

t "kept: the graph keeps verify -> exit 1, nothing printed"
  R=$(mk_task demo)
  graph_in_tree "$R" demo "[spec: tiny]"
  run_guard "$R" demo verify
  expect_exit 1
  expect_no_out "tiny"

t "kept: another task's drop of verify does not count for this one"
  R=$(mk_task demo)
  graph_in_tree "$R" demo "[]"
  run_guard "$R" demo verify
  expect_exit 1

t "kept: verify named with no reason is not dropped"
  R=$(mk_task demo)
  graph_in_tree "$R" demo "[verify]"
  run_guard "$R" demo verify
  expect_exit 1

t "kept: verify named with an empty reason is not dropped"
  R=$(mk_task demo)
  graph_in_tree "$R" demo "[verify: ; spec: tiny]"
  run_guard "$R" demo verify
  expect_exit 1

t "kept: another step's drop is not verify's (a reason that mentions verify does not count)"
  R=$(mk_task demo)
  graph_in_tree "$R" demo "[spec: verify is not needed here]"
  run_guard "$R" demo verify
  expect_exit 1

t "asks about any step, not only verify"
  R=$(mk_task demo)
  graph_in_tree "$R" demo "[adversarial: a rename]"
  run_guard "$R" demo adversarial
  expect_exit 0
  expect_out "a rename"

# The task file is not an answer. /sparkle:task copies `dropped` into it, but a model wrote the copy,
# and a human typed (or did not type) the old `**Verify dropped**` line.
t "no graph anywhere: a dropped line in the task file does not drop verify"
  R=$(mk_task demo "dropped: [verify: skipped]")
  run_guard "$R" demo verify
  expect_exit 1

t "no graph anywhere: the old **Verify dropped** line does not drop verify"
  R=$(mk_task demo)
  printf '\n**Verify dropped**: docs only\n' >> "$R/.sparkle/tasks/demo.md"
  git -C "$R" add -A; git -C "$R" commit -qm line
  run_guard "$R" demo verify
  expect_exit 1

t "the graph wins over a task file that claims verify was dropped"
  R=$(mk_task demo "dropped: [verify: skipped]")
  graph_in_tree "$R" demo "[]"
  run_guard "$R" demo verify
  expect_exit 1

t "a task file with no feature: key has no graph to read -> exit 1"
  R=$(mk_repo)
  git -C "$R" checkout -qb task/demo
  mkdir -p "$R/.sparkle/tasks"
  printf -- '---\nslug: demo\n---\n\n# t\n' > "$R/.sparkle/tasks/demo.md"
  graph_in_tree "$R" demo "[verify: docs only]"
  run_guard "$R" demo verify
  expect_exit 1

t "no task file at all -> exit 1"
  R=$(mk_repo)
  run_guard "$R" demo verify
  expect_exit 1

# A graph still waiting on the admin PR is not in the task branch's tree (context/scout.md S6).
t "a graph only on the admin branch is read"
  R=$(mk_task demo)
  graph_on_branch "$R" chore/sparkle-admin demo "[verify: docs only]"
  run_guard "$R" demo verify
  expect_exit 0
  expect_out "docs only"

t "the remote-tracking admin ref is read too"
  R=$(mk_task demo)
  graph_on_branch "$R" chore/sparkle-admin demo "[verify: docs only]"
  git -C "$R" update-ref refs/remotes/origin/chore/sparkle-admin chore/sparkle-admin
  git -C "$R" branch -q -D chore/sparkle-admin
  run_guard "$R" demo verify
  expect_exit 0

t "a graph only on the metadata branch (named in sparkle-config.md) is read"
  R=$(mk_task demo)
  printf 'metadata_branch: sparkle-metadata    # truth lives here\n' > "$R/.sparkle/sparkle-config.md"
  git -C "$R" add -A; git -C "$R" commit -qm config
  graph_on_branch "$R" sparkle-metadata demo "[verify: docs only]"
  run_guard "$R" demo verify
  expect_exit 0

t "the metadata branch is read before the admin tip"
  R=$(mk_task demo)
  printf 'metadata_branch: sparkle-metadata\n' > "$R/.sparkle/sparkle-config.md"
  git -C "$R" add -A; git -C "$R" commit -qm config
  graph_on_branch "$R" sparkle-metadata demo "[]"
  git -C "$R" checkout -q task/demo
  graph_on_branch "$R" chore/sparkle-admin demo "[verify: docs only]"
  run_guard "$R" demo verify
  expect_exit 1

t "an explicit ref reads that commit's tree, not HEAD's"
  R=$(mk_task demo)
  graph_in_tree "$R" demo "[]"
  first=$(git -C "$R" rev-parse HEAD)
  graph_in_tree "$R" demo "[verify: docs only]"
  run_guard "$R" demo verify "$first"
  expect_exit 1
  run_guard "$R" demo verify HEAD
  expect_exit 0

t "a CRLF graph file is read"
  R=$(mk_task demo)
  mkdir -p "$R/.sparkle/roadmap"
  printf -- '---\r\nversion: next\r\ntasks:\r\n  - slug: demo\r\n    dropped: [verify: docs only]\r\n---\r\n\r\n# F\r\n' > "$R/.sparkle/roadmap/feat-x.md"
  git -C "$R" add -A; git -C "$R" commit -qm graph
  run_guard "$R" demo verify
  expect_exit 0
  expect_out "docs only"

t "no-override: the script has no flag that reports a step as dropped"
  R=$(mk_task demo)
  run_guard "$R" demo verify --force
  expect_exit 2
