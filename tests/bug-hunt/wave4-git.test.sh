#!/usr/bin/env bash
# Repro cases from wave 4 of the 2026-11-13 bug hunt (hunter B: git state and branch routing).
# Not fixed yet. Gated by bug_gate (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/wave4-git

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
WTS="$ROOT/scripts/worktree-setup.sh"
SD="$ROOT/scripts/step-dropped.sh"
TM="$ROOT/scripts/task-model.sh"

# mk_origin -- R, a clone whose origin is a bare repo with one commit on main (origin/main and
# origin/HEAD set, as in a real clone).
mk_origin() {
  local d
  d=$(mktemp -d "$TEST_TMP/o.XXXXXX")
  git init -q --bare -b main "$d/origin.git"
  git init -q -b main "$d/work"
  git -C "$d/work" config user.email t@example.com
  git -C "$d/work" config user.name t
  git -C "$d/work" commit -q --allow-empty -m init
  git -C "$d/work" remote add origin "$d/origin.git"
  git -C "$d/work" push -q -u origin main 2>/dev/null
  git -C "$d/work" remote set-head origin main >/dev/null 2>&1
  R="$d/work"; RD="$d"
}

# mk_graph_repo <feature-line> <dropped> -- R, a repo on fix/demo whose task file's frontmatter
# carries <feature-line> verbatim; the metadata branch (main, named on origin/HEAD) holds the
# approved graph feat-x, whose `demo` entry drops <dropped>.
mk_graph_repo() {
  R=$(mk_repo)
  local base
  base=$(git -C "$R" symbolic-ref --short HEAD)
  mkdir -p "$R/.sparkle/tasks" "$R/.sparkle/roadmap"
  printf 'metadata_branch: %s\n' "$base" > "$R/.sparkle/sparkle-config.md"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: demo\n    model: sonnet\n    effort: medium\n    dropped: %s\n---\n\n# Feature\n' \
    "$2" > "$R/.sparkle/roadmap/feat-x.md"
  git -C "$R" add -A; git -C "$R" commit -qm "config + graph"
  set_origin_head "$R" "$base"
  git -C "$R" checkout -qb fix/demo
  printf -- '---\nslug: demo\n%s\nstatus: INITIALIZED\n---\n\n# demo\n' "$1" > "$R/.sparkle/tasks/demo.md"
  git -C "$R" add -A; git -C "$R" commit -qm "task(demo)"
}

# ---------------------------------------------------------------------------------------------
# Controls (run always).
# ---------------------------------------------------------------------------------------------
t "control: a task branch that exists only on origin tracks its own origin branch"
  mk_origin
  git -C "$R" push -q origin main:refs/heads/fix/remote-only 2>/dev/null
  git -C "$R" fetch -q origin
  run_cmd bash "$WTS" "$R" "$RD/wt" fix/remote-only
  expect_exit 0
t "control: ... and its upstream is refs/heads/fix/remote-only"
  [ "$(git -C "$R" config --get branch.fix/remote-only.merge)" = "refs/heads/fix/remote-only" ] \
    && _ok || _no "upstream is '$(git -C "$R" config --get branch.fix/remote-only.merge)'"

t "control: step-dropped with HEAD reads the graph's dropped verify"
  mk_graph_repo 'feature: feat-x' '[verify: nothing a user runs]'
  run_cmd bash "$SD" "$R" demo verify
  expect_exit 0
t "control: ... and prints the reason"
  expect_out "nothing a user runs"

# ---------------------------------------------------------------------------------------------
# BUG-420  scripts/worktree-setup.sh, the new-branch arm:
#          `git worktree add -b "$BRANCH" "$WORKTREE_PATH" "$BASE_REF"`
#
# A new task branch is cut from origin/<pr_target>. git's branch.autoSetupMerge (default true)
# makes a branch created from a remote-tracking ref track it, so fix/login's upstream is
# origin/main. Then a plain `git push` from the task (context/ci-repair.md step 7) fails with
# "The upstream branch of your current branch does not match the name of your current branch",
# and git's own hint is `git push origin HEAD:main`. With push.default=upstream the same plain
# push writes the task commit straight to main (observed). git status reads "ahead of
# origin/main", and discovery's "[origin/<branch>: gone]" stale signal can never fire.
# ---------------------------------------------------------------------------------------------
t "BUG-420: a new task branch cut from origin/main does not track origin/main"
  if bug_gate "BUG-420"; then
    mk_origin
    run_cmd bash "$WTS" "$R" "$RD/wt" fix/login origin/main
    expect_exit 0
    up=$(git -C "$R" config --get branch.fix/login.merge)
    [ "$up" != "refs/heads/main" ] && _ok || _no "fix/login's upstream is $up (origin/main)"
  fi
t "BUG-420: a plain push from that task, with push.default=upstream, never moves origin/main"
  if bug_gate "BUG-420"; then
    mk_origin
    bash "$WTS" "$R" "$RD/wt" fix/push origin/main >/dev/null 2>&1
    before=$(git -C "$RD/origin.git" rev-parse main)
    git -C "$RD/wt/fix-push" commit -q --allow-empty -m "task work"
    git -C "$RD/wt/fix-push" -c push.default=upstream push -q >/dev/null 2>&1
    after=$(git -C "$RD/origin.git" rev-parse main)
    [ "$before" = "$after" ] && _ok || _no "origin/main moved to the task commit"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-421  scripts/step-dropped.sh: REF is passed to `git show "$REF:.sparkle/tasks/<slug>.md"`
#          (ag_task_feature) as typed, never resolved to a commit id.
#
# commands/verify.md Step 0.2 and context/phase-gates.md close check 2 both call it with the
# branch name: `step-dropped.sh . <slug> verify <branch>`. Under Git Bash an argument like
# `fix/demo:.sparkle/tasks/demo.md` is rewritten as a Windows path list before git sees it
# (observed: "ambiguous argument 'fix\demo;.sparkle\tasks\demo.md'"), so the task file is not
# found, the script exits 1 silently, and a verify the human-approved graph dropped is owed:
# close stops with "PHASE GATE FAILED: <slug> has no verify report". task-model.sh resolves REF
# to an id first; step-dropped does not. On Linux the call works, so this case is red only where
# MSYS rewrites arguments; elsewhere it passes either way.
# ---------------------------------------------------------------------------------------------
t "BUG-421: step-dropped with a slashed branch name as ref reads the graph's dropped verify"
  if bug_gate "BUG-421"; then
    mk_graph_repo 'feature: feat-x' '[verify: nothing a user runs]'
    run_cmd bash "$SD" "$R" demo verify fix/demo
    expect_exit 0
  fi

# ---------------------------------------------------------------------------------------------
# BUG-422  scripts/lib/approved-graph.sh ag_frontmatter_value: the value is everything after
#          `<key>:`, with no `# comment` removed and no quotes removed.
#
# templates/task-template.md's own line is `feature: [feat-slug]          # the feature whose
# Scout graph lists this task`, and /sparkle:spec fills the task file from that template. Filled
# in place, the value is `feat-x          # the feature …`, which fails `*[!a-z0-9-]*`, so
# feature reads as none. Then step-dropped says verify is owed (exit 1) for a graph that dropped
# it, task-model drops Scout's model and effort (agents run at their frontmatter), commit-guard
# C6 falls back to the task file's own `dropped:` line (or demands every worker), and
# phase-approval-check A0 fails "not read". A quoted `feature: "feat-x"` (valid YAML) does the
# same. mb_config_key (metadata-branch.sh) already strips both, after BUG-205.
# ---------------------------------------------------------------------------------------------
t "BUG-422: the template's commented feature line still names the feature (step-dropped)"
  if bug_gate "BUG-422"; then
    mk_graph_repo 'feature: feat-x          # the feature whose Scout graph lists this task' '[verify: nothing a user runs]'
    run_cmd bash "$SD" "$R" demo verify
    expect_exit 0
  fi
t "BUG-422: the template's commented feature line still names the feature (task-model)"
  if bug_gate "BUG-422"; then
    mk_graph_repo 'feature: feat-x          # the feature whose Scout graph lists this task' '[]'
    run_cmd bash "$TM" "$R" demo
    expect_exit 0
    expect_out "model: sonnet"
  fi
t "BUG-422: a quoted feature value names the feature (step-dropped)"
  if bug_gate "BUG-422"; then
    mk_graph_repo 'feature: "feat-x"' '[verify: nothing a user runs]'
    run_cmd bash "$SD" "$R" demo verify
    expect_exit 0
  fi
