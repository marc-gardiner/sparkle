#!/usr/bin/env bash
# Tests for scripts/step-dropped.sh (ROADMAP.md Phase 101 -- did Scout's approved graph drop a
# step, and why). /sparkle:close and /sparkle:verify ask it about `verify`.
#
# The property worth pinning: the answer comes only from the approved graph, on the metadata
# branch or the admin tip. A line in the task file never counts, because a model can write it,
# and nor does a graph in the checked commit's own tree, for the same reason (bug hunt
# 2026-11-06, BUG-104).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

GUARD="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/step-dropped.sh"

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

# graph_on_meta <repo> <slug> <dropped> -- the same graph committed on the metadata branch that
# the checked-out sparkle-config.md names (the approved graph's home), then back.
graph_on_meta() {
  local cur mb
  cur=$(git -C "$1" rev-parse --abbrev-ref HEAD)
  mb=$(awk '/^metadata_branch:/ { print $2; exit }' "$1/.sparkle/sparkle-config.md")
  git -C "$1" checkout -q "$mb"
  graph_in_tree "$1" "$2" "$3"
  git -C "$1" checkout -q "$cur"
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

t "dropped: the approved graph drops verify with a reason -> exit 0 and the reason is printed"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[spec: tiny; verify: docs only, nothing to run]"
  run_guard "$R" demo verify
  expect_exit 0
  expect_out "docs only, nothing to run"

t "dropped: a reason with a colon in it is printed whole"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify: see note: docs only]"
  run_guard "$R" demo verify
  expect_exit 0
  expect_out "see note: docs only"

t "kept: the graph keeps verify -> exit 1, nothing printed"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[spec: tiny]"
  run_guard "$R" demo verify
  expect_exit 1
  expect_no_out "tiny"

t "kept: another task's drop of verify does not count for this one"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[]"
  run_guard "$R" demo verify
  expect_exit 1

t "kept: verify named with no reason is not dropped"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify]"
  run_guard "$R" demo verify
  expect_exit 1

t "kept: verify named with an empty reason is not dropped"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify: ; spec: tiny]"
  run_guard "$R" demo verify
  expect_exit 1

t "kept: another step's drop is not verify's (a reason that mentions verify does not count)"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[spec: verify is not needed here]"
  run_guard "$R" demo verify
  expect_exit 1

t "asks about any step, not only verify"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[adversarial: a rename]"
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
  graph_on_meta "$R" demo "[]"
  run_guard "$R" demo verify
  expect_exit 1

t "a task file with no feature: key has no graph to read -> exit 1"
  R=$(mk_task demo)
  printf -- '---\nslug: demo\n---\n\n# t\n' > "$R/.sparkle/tasks/demo.md"
  git -C "$R" add -A; git -C "$R" commit -qm "no feature"
  graph_on_meta "$R" demo "[verify: docs only]"
  run_guard "$R" demo verify
  expect_exit 1

t "no task file at all -> exit 1"
  R=$(mk_repo)
  run_guard "$R" demo verify
  expect_exit 1

# A graph still waiting on the admin PR is not in the task branch's tree (context/scout.md § Commit).
t "a graph only on the admin branch is read"
  R=$(mk_task demo)
  graph_on_branch "$R" sparkle/admin demo "[verify: docs only]"
  run_guard "$R" demo verify
  expect_exit 0
  expect_out "docs only"

t "the remote-tracking admin ref is read too"
  R=$(mk_task demo)
  graph_on_branch "$R" sparkle/admin demo "[verify: docs only]"
  git -C "$R" update-ref refs/remotes/origin/sparkle/admin sparkle/admin
  git -C "$R" branch -q -D sparkle/admin
  run_guard "$R" demo verify
  expect_exit 0

t "a graph only on the metadata branch (named in origin/HEAD's sparkle-config.md) is read"
  R=$(mk_task demo)
  default_config "$R" 'metadata_branch: dev    # truth lives here'
  graph_on_branch "$R" dev demo "[verify: docs only]"
  run_guard "$R" demo verify
  expect_exit 0

t "the metadata branch is read before the admin tip"
  R=$(mk_task demo)
  default_config "$R" 'metadata_branch: dev'
  graph_on_branch "$R" dev demo "[]"
  git -C "$R" checkout -q feat/demo
  graph_on_branch "$R" sparkle/admin demo "[verify: docs only]"
  run_guard "$R" demo verify
  expect_exit 1

t "an explicit ref reads that commit's task file, not HEAD's"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify: docs only]"
  first=$(git -C "$R" rev-parse HEAD)
  sed 's/^feature: feat-x$/feature: feat-y/' "$R/.sparkle/tasks/demo.md" > "$R/t.tmp"
  mv "$R/t.tmp" "$R/.sparkle/tasks/demo.md"
  git -C "$R" add -A; git -C "$R" commit -qm "move to feat-y"
  run_guard "$R" demo verify "$first"
  expect_exit 0
  run_guard "$R" demo verify HEAD
  expect_exit 1

t "a CRLF graph file is read"
  R=$(mk_task demo)
  git -C "$R" checkout -q "$(awk '/^metadata_branch:/ { print $2; exit }' "$R/.sparkle/sparkle-config.md")"
  mkdir -p "$R/.sparkle/roadmap"
  printf -- '---\r\nversion: next\r\ntasks:\r\n  - slug: demo\r\n    dropped: [verify: docs only]\r\n---\r\n\r\n# F\r\n' > "$R/.sparkle/roadmap/feat-x.md"
  git -C "$R" add -A; git -C "$R" commit -qm graph
  git -C "$R" checkout -q feat/demo
  run_guard "$R" demo verify
  expect_exit 0
  expect_out "docs only"

t "no-override: the script has no flag that reports a step as dropped"
  R=$(mk_task demo)
  run_guard "$R" demo verify --force
  expect_exit 2

# --- bug hunt 2026-11-06 ------------------------------------------------------------------
#
# BUG-104: the graph was read from the checked commit's own tree first, so a task branch's own
# commit could rewrite its entry to drop `verify`, and /sparkle:close and /sparkle:verify then
# asked for no verify report. The graph is written only through the sparkle/admin PR
# (context/scout.md), so a copy in the task branch's tree is never the approved one.

t "BUG-104: a graph in the checked commit's own tree that drops verify does not drop it"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[]"
  graph_in_tree "$R" demo "[verify: nothing to run]"
  run_guard "$R" demo verify
  expect_exit 1

t "BUG-104 control: the same drop on the metadata branch does drop verify"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify: nothing to run]"
  run_guard "$R" demo verify
  expect_exit 0
  expect_out "nothing to run"

# --- origin/HEAD names the metadata branch: the metadata branch's name comes from origin/HEAD ------------------------------
#
# BUG-104 stopped the graph being read from the checked commit's own tree, but the NAME of the
# branch it is read from still came from that commit's sparkle-config.md. A task commit could
# point metadata_branch at its own branch (or one it made), whose graph drops verify. The name
# is now read from origin/HEAD's config, which only a merged PR changes
# (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD).

t "origin/HEAD names the metadata branch: a task commit that points metadata_branch at its own branch does not drop verify"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[]"
  printf 'metadata_branch: feat/demo\n' > "$R/.sparkle/sparkle-config.md"
  graph_in_tree "$R" demo "[verify: nothing to run]"
  run_guard "$R" demo verify
  expect_exit 1

t "origin/HEAD names the metadata branch: a task commit that points metadata_branch at a branch it made does not drop verify"
  R=$(mk_task demo)
  graph_on_branch "$R" evil demo "[verify: nothing to run]"
  printf 'metadata_branch: evil\n' > "$R/.sparkle/sparkle-config.md"
  git -C "$R" add -A; git -C "$R" commit -qm "repoint"
  run_guard "$R" demo verify
  expect_exit 1

t "origin/HEAD names the metadata branch, control: the same name merged into origin/HEAD's branch is read"
  R=$(mk_task demo)
  graph_on_branch "$R" evil demo "[verify: nothing to run]"
  default_config "$R" 'metadata_branch: evil'
  run_guard "$R" demo verify
  expect_exit 0
  expect_out "nothing to run"

t "origin/HEAD names the metadata branch: no origin/HEAD fails closed -- verify is owed, and the fix is printed"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify: docs only]"
  git -C "$R" symbolic-ref --delete refs/remotes/origin/HEAD
  run_guard "$R" demo verify
  expect_exit 1
  expect_out "origin/HEAD is not set"
  expect_out "git remote set-head origin --auto"
  expect_no_out "docs only"

t "origin/HEAD names the metadata branch: no origin/HEAD does not fall back to the admin tip either"
  R=$(mk_task demo)
  graph_on_branch "$R" sparkle/admin demo "[verify: docs only]"
  git -C "$R" symbolic-ref --delete refs/remotes/origin/HEAD
  run_guard "$R" demo verify
  expect_exit 1
  expect_out "git remote set-head origin --auto"

t "origin/HEAD names the metadata branch: origin/HEAD's config with no metadata_branch key fails closed, though the task branch names one"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify: docs only]"
  default_config "$R" 'pr_target: main'
  run_guard "$R" demo verify
  expect_exit 1
  expect_out "has no metadata_branch key"

# ---------------------------------------------------------------------------
# BUG-421 / BUG-521: a branch name as the ref. Under Git Bash, `fix/demo:.sparkle/tasks/demo.md`
# is rewritten as a Windows path list before git sees it, so the task's feature was never found
# and a verify the approved graph dropped was owed. The ref is resolved to a commit id first.
# BUG-422: the task template's own `feature: <slug>   # comment` line, and a quoted value.
# ---------------------------------------------------------------------------

t "BUG-421: a slashed branch name as the ref reads the graph's dropped verify"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify: nothing a user runs]"
  run_guard "$R" demo verify feat/demo
  expect_exit 0
  expect_out "nothing a user runs"

t "BUG-421: a ref that is no commit leaves verify owed"
  run_guard "$R" demo verify no/such-branch
  expect_exit 1

t "BUG-422: the template's commented feature line still names the feature"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify: nothing a user runs]"
  printf -- '---\nslug: demo\nfeature: feat-x          # the feature whose Scout graph lists this task\nstatus: INITIALIZED\n---\n\n# t\n' > "$R/.sparkle/tasks/demo.md"
  git -C "$R" add -A; git -C "$R" commit -qm "task with a comment"
  run_guard "$R" demo verify
  expect_exit 0

t "BUG-422: a quoted feature value names the feature"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify: nothing a user runs]"
  printf -- '---\nslug: demo\nfeature: "feat-x"\nstatus: INITIALIZED\n---\n\n# t\n' > "$R/.sparkle/tasks/demo.md"
  git -C "$R" add -A; git -C "$R" commit -qm "task with a quoted feature"
  run_guard "$R" demo verify
  expect_exit 0

t "BUG-422: the task template's own frontmatter, filled in place, names its feature"
  R=$(mk_task demo)
  graph_on_meta "$R" demo "[verify: nothing a user runs]"
  TEMPLATE="$(cd "$(dirname "$ASSERT")/../.." && pwd)/templates/task-template.md"
  sed -e 's/\[kebab-slug\]/demo/' -e 's/^feature: \[feat-slug\]/feature: feat-x/' "$TEMPLATE" > "$R/.sparkle/tasks/demo.md"
  git -C "$R" add -A; git -C "$R" commit -qm "task from the template"
  run_guard "$R" demo verify
  expect_exit 0

t "BUG-422: a # inside a bracketed dropped list is part of the reason, not a comment"
  # shellcheck source=../../scripts/lib/approved-graph.sh
  . "$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/lib/approved-graph.sh"
  got=$(printf -- '---\ndropped: [verify: see #12 for why]   # note\n---\n' | ag_frontmatter_value dropped)
  [ "$got" = "[verify: see #12 for why]" ] && _ok || _no "got: $got"
