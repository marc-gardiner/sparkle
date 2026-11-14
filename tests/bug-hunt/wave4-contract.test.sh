#!/usr/bin/env bash
# Repro cases from wave 4 of the 2026-11-13 bug hunt, hunter G: the contract between the prose
# (commands/, agents/, context/) and the scripts it tells the model to run. Each case runs a script
# the way the prose says and asserts what the prose expects. Not fixed yet. Gated by bug_gate
# (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/wave4-contract

. "$(dirname "$0")/gate.sh"

REPO_ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
LENSES="$REPO_ROOT/scripts/quality-lenses.sh"
SRC="$REPO_ROOT/scripts/standards-report-check.sh"
# shellcheck source=../../scripts/lib/lens-block.sh
. "$REPO_ROOT/scripts/lib/lens-block.sh"

# mk_task_repo -- R, a repo on main with hello.py and the demo task file; origin/HEAD is main.
mk_task_repo() {
  R=$(mk_repo)
  git -C "$R" checkout -q -B main
  printf 'def greet():\n    return "hi"\n' > "$R/hello.py"
  mkdir -p "$R/.sparkle/tasks"
  printf -- '---\nslug: demo\n---\n# demo\n' > "$R/.sparkle/tasks/demo.md"
  git -C "$R" add -A && git -C "$R" commit -qm "hello"
  set_origin_head "$R" main
}

# session_dispatch -- do what context/build-steps/step8a-standards-check.md § The Lenses block
# says (line 73: run quality-lenses.sh from the worktree, no --quality), then record a standards
# dispatch that carried exactly those lenses and a report whose Lens results give each lens the
# value its listed mode asks for (enforce: pass; advise and the count lenses: 0 findings).
session_dispatch() {
  local listed id mode k v lf="" lr=""
  listed=$(cd "$R" && bash "$LENSES" --task .sparkle/tasks/demo.md hello.py 2>/dev/null)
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
  printf '%s\tbuild-standards-agent\tdemo\tsess\tlenses=%s\treport=agent1\n' "$(date +%s)" "$lf" \
    >> "$R/.git/sparkle-dispatches.log"
}

# ---------------------------------------------------------------------------------------------
# Control (runs always): one branch, one quality.md. A standards dispatch built the way 8a says
# passes the report check.
# ---------------------------------------------------------------------------------------------
t "control: single-branch project, the 8a Lenses block as written passes the report check"
  mk_task_repo
  git -C "$R" checkout -q -b feat/demo
  printf 'def greet():\n    return "hello"\n' > "$R/hello.py"
  session_dispatch
  run_cmd bash "$SRC" "$R" demo
  expect_exit 0

# ---------------------------------------------------------------------------------------------
# BUG-520  context/build-steps/step8a-standards-check.md line 73 (and spec-dropped.md line 52)
#   bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-lenses.sh --inject --task .sparkle/tasks/<slug>.md <files>
#
# The session builds the standards prompt's Lenses block from the WORKTREE's .sparkle/quality.md
# (no --quality, so the topology check's default: the current directory's file). The report
# check (SR1/SR6) and commit-guard C7 judge the same dispatch by ORIGIN/HEAD's quality.md
# (scripts/lib/metadata-branch.sh mb_base_quality; docs/quality-programme-design.md § 42). Step 7,
# Step 10 and /sparkle:spec read a third copy, the metadata branch's.
# In the team layout templates/sparkle-config-template.md documents (metadata_branch: dev,
# pr_target: dev) with origin/HEAD on main, a quality.md change on dev reaches every task
# worktree but not origin/HEAD until release. dev sets observability to advise: the block
# carries it as advise, the agent reports `observability: 0` as told, and the check fails it as
# enforce (SR6). Re-dispatching cannot help: the same prose gives the same block. Every phase
# commit is refused until dev is released to main. (Turning a lens off on dev instead fails C7:
# the guard owes the lens the block left out.)
# ---------------------------------------------------------------------------------------------
t "BUG-520: dev/main layout, the 8a Lenses block as written passes the report check"
  if bug_gate "BUG-520"; then
    mk_task_repo
    git -C "$R" checkout -q -b dev
    printf '# Quality\n\n```yaml\ndimensions:\n  - id: observability\n    mode: advise\n```\n' > "$R/.sparkle/quality.md"
    git -C "$R" add -A && git -C "$R" commit -qm "quality: observability advise"
    git -C "$R" checkout -q -b feat/demo
    printf 'def greet():\n    return "hello"\n' > "$R/hello.py"
    session_dispatch
    run_cmd bash "$SRC" "$R" demo
    expect_exit 0
  fi

# ---------------------------------------------------------------------------------------------
# BUG-521  context/phase-gates.md line 262 and commands/verify.md line 72 run
#   bash ${CLAUDE_PLUGIN_ROOT}/scripts/step-dropped.sh . <slug> verify <branch>
# with the task branch's NAME, `<type>/<slug>`. step-dropped passes it as REF to
# scripts/lib/approved-graph.sh ag_task_feature (line 153), which runs
#   git show "$REF:.sparkle/tasks/<slug>.md"
# Under Git Bash on Windows an argument like `feat/demo:.sparkle/tasks/demo.md` is rewritten as a
# Windows path list (`feat\demo;.sparkle\tasks\demo.md`) before git sees it, so git fails, no
# feature is found, and the script exits 1: "the task keeps verify". phase-gates.md line 103
# already knows the trap and passes `$(git rev-parse <branch>)`; these two call sites do not.
# On Windows, a task whose approved graph drops verify is sent to a full verify run, and
# /sparkle:close check 2 fails it with "has no verify report". (Green on Linux: no rewriting.)
# ---------------------------------------------------------------------------------------------
STEP_DROPPED="$REPO_ROOT/scripts/step-dropped.sh"

# mk_dropped -- R, a repo on feat/demo whose task file names feat-x; origin/HEAD's branch is the
# metadata branch and holds a feat-x graph that drops verify for demo (as
# tests/scripts/step-dropped.test.sh builds it).
mk_dropped() {
  local base
  R=$(mk_repo)
  base=$(git -C "$R" symbolic-ref --short HEAD)
  mkdir -p "$R/.sparkle/tasks" "$R/.sparkle/roadmap"
  printf 'metadata_branch: %s\n' "$base" > "$R/.sparkle/sparkle-config.md"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: demo\n    dropped: [verify: a rename, nothing to run]\n---\n\n# Feature\n' \
    > "$R/.sparkle/roadmap/feat-x.md"
  git -C "$R" add -A; git -C "$R" commit -qm "config and graph"
  set_origin_head "$R" "$base"
  git -C "$R" checkout -qb feat/demo
  printf -- '---\nslug: demo\nfeature: feat-x\nstatus: INITIALIZED\n---\n\n# t\n' > "$R/.sparkle/tasks/demo.md"
  git -C "$R" add -A; git -C "$R" commit -qm "task(demo)"
}

t "control: step-dropped given the branch's commit id (phase-gates.md line 105) finds the drop"
  mk_dropped
  run_cmd bash "$STEP_DROPPED" "$R" demo verify "$(git -C "$R" rev-parse feat/demo)"
  expect_exit 0
t "control: and prints the approved reason"
  expect_out "a rename, nothing to run"

t "BUG-521: step-dropped given the branch name, as verify.md and phase-gates.md line 262 say, finds the drop"
  if bug_gate "BUG-521"; then
    mk_dropped
    run_cmd bash "$STEP_DROPPED" "$R" demo verify feat/demo
    expect_exit 0
  fi
