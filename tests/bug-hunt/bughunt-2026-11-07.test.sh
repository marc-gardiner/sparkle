#!/usr/bin/env bash
# Bug hunt 2026-11-07: repros for the quality gates, the CI verdict and the hooks.
# See docs/bug-hunt-2026-11-07.md for each bug's mechanism and fix.
#
# Each gated case asserts the gate's DOCUMENTED invariant, so it fails while the
# bug is unfixed and becomes a regression test the moment it is. Gated: see gate.sh.

# shellcheck source=gate.sh
. "$(dirname "$0")/gate.sh"

QE="$BUGHUNT_ROOT/scripts/quality-evidence.sh"
QCV="$BUGHUNT_ROOT/scripts/quality-ci-verdict.sh"
SS="$BUGHUNT_ROOT/scripts/structure-scan.sh"
SRC="$BUGHUNT_ROOT/scripts/standards-report-check.sh"
PBG="$BUGHUNT_ROOT/hooks/protected-branch-guard.sh"
SSG="$BUGHUNT_ROOT/hooks/secrets-scan-guard.sh"

# shellcheck source=../../scripts/lib/lens-block.sh
. "$BUGHUNT_ROOT/scripts/lib/lens-block.sh"

# ---------------------------------------------------------------------------
# BUG-270  scripts/quality-evidence.sh LOCATE_AWK (~lines 182-187) and measure()
#          (~lines 238-254)
#
# quality-evidence.sh reads "which step was dropped" from a line the build session
# (a model) writes into the task file: `- standards: skipped — <any words>`. It never
# asks Scout's approved graph, which is the only place a drop is approved (commit-guard
# C6 reads the graph for exactly this reason, BUG-104). So a task whose graph keeps
# the standards step, or a task with no graph and no `dropped:` line at all, can write
# that one line and every standards dimension -- code-security, fault-tolerance and the
# rest, all enforced -- reads `skipped — standards dropped`. scripts/quality-profile.sh
# then passes a skipped line over as "did not apply", so a Blocker the standards agent
# really found never reaches the verdict.
# ---------------------------------------------------------------------------

# mk_qe_task <standards line> -- a git repo holding a no-spec task file with no `dropped:`
# frontmatter and no Scout graph, so no step was approved as dropped. Sets QT.
mk_qe_task() {
  local r
  r=$(mk_repo qe)
  mkdir -p "$r/.sparkle/tasks"
  QT="$r/.sparkle/tasks/demo.md"
  printf -- '---\nslug: demo\n---\n# Task: demo\n\n## Quality Steps\n\n- tests-first: ran\n- verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n%s\n- adversarial: CLEAN {guard: pass}\n\n## Notes\n\nx\n' "$1" > "$QT"
}

t "BUG-270 control: a standards line that is not 'skipped' does not skip code-security"
  mk_qe_task '- standards: no Blockers {security: blocking-1}'
  run_cmd bash -c "cd '$(dirname "$QT")' && bash '$QE' '$QT' --no-spec"
  OUTPUT=$(grep 'code-security |' "$QT")
  expect_no_out "skipped — standards dropped"

t "BUG-270: a 'standards: skipped' line no graph approved does not skip the enforced standards dimensions"
if ! bug_gate BUG-270; then
  mk_qe_task '- standards: skipped — I would rather not'
  run_cmd bash -c "cd '$(dirname "$QT")' && bash '$QE' '$QT' --no-spec"
  # Correct: the drop is not approved anywhere (no graph, no dropped: line), so the line is not
  # a skip. Refusing to write (exit 1) or writing `not covered` are both correct; `skipped` is not.
  if [ "$STATUS" -eq 0 ]; then OUTPUT=$(grep 'code-security |' "$QT"); fi
  expect_no_out "skipped — standards dropped"
fi

# ---------------------------------------------------------------------------
# BUG-271  scripts/quality-ci-verdict.sh:71 -> scripts/quality-profile.sh:122
#          (the topology check's default .sparkle/quality.md, from the cwd)
#
# The CI verdict runs from the pull request's own checkout, and quality-profile.sh
# reads the effective topology from `.sparkle/quality.md` in the current directory:
# the PULL REQUEST'S copy. A pull request that edits quality.md to set its enforced
# dimensions to `advise` is judged by that edit: the verdict counts only enforce, so
# a code-security reading of 2 Blockers on the metadata branch stops failing it.
# docs/quality-programme-design.md § 29 and § 39 already refuse to read the
# metadata-branch name and the context budget from the commit under check, for this
# reason; ROADMAP.md Wave 3a names the same hole for Scout's G16 only.
# ---------------------------------------------------------------------------

ADVISE_ALL=$(printf '# Quality\n\n```yaml\ndimensions:\n'
  for d in functional-correctness functional-completeness regression-safety resource-use fault-tolerance \
           observability operability code-security api-security llm-security structure-drift \
           documentation-accuracy test-effectiveness process-integrity; do
    printf '  - id: %s\n    mode: advise\n' "$d"
  done
  printf '```\n')

# mk_verdict_pr <with-quality-edit 0|1> -- an upstream whose main holds a task with a failing
# code-security reading, and a clone detached at a pull request's head with no local branch,
# as actions/checkout leaves a pull_request run. Sets PRC.
mk_verdict_pr() {
  local up
  up=$(mk_repo up)
  git -C "$up" branch -qM main
  mkdir -p "$up/.sparkle/tasks"
  printf -- '# Task\n\n## Quality Steps\n\n- quality:   # dimension | mode | checker | measured | threshold | result\n  - code-security | enforce | context/lenses/code-security.md | 2 | 0 | fail\n- quality_off_by_default: 36\n' \
    > "$up/.sparkle/tasks/old.md"
  git -C "$up" add -A && git -C "$up" commit -qm "a task with a failing reading"
  PRC=$(mktemp -d "$TEST_TMP/prc.XXXXXX")
  git clone -q -c core.autocrlf=false "$up" "$PRC"
  git -C "$PRC" config user.email t@example.invalid; git -C "$PRC" config user.name t
  git -C "$PRC" checkout -qb pr
  printf 'x\n' > "$PRC/app.js"
  [ "$1" = 0 ] || printf '%s\n' "$ADVISE_ALL" > "$PRC/.sparkle/quality.md"
  git -C "$PRC" add -A && git -C "$PRC" commit -qm pr
  git -C "$PRC" checkout -q --detach && git -C "$PRC" branch -qD pr main
}

t "BUG-271 control: a pull request that leaves quality.md alone does not sparkle (code-security measured 2, target 0)"
  mk_verdict_pr 0
  run_cmd bash -c "cd '$PRC' && bash '$QCV' --ref main --base main"
  expect_exit 1
  expect_out "code-security"

t "BUG-271: a pull request cannot loosen its own verdict by editing .sparkle/quality.md"
if ! bug_gate BUG-271; then
  mk_verdict_pr 1
  run_cmd bash -c "cd '$PRC' && bash '$QCV' --ref main --base main"
  # Correct: the topology comes from the base or metadata branch (still fails, exit 1), or the
  # step refuses a pull request that changes quality.md (exit 2). Never exit 0.
  [ "$STATUS" -ne 0 ] && _ok || _no "the PR's own quality.md made the verdict pass (exit 0)" "$OUTPUT"
fi

# ---------------------------------------------------------------------------
# BUG-272  scripts/structure-scan.sh is_source() (~lines 119-125), used by --per-file
#
# is_source lists the file kinds the scan measures. It has no `.vue` (and no `.mts` or
# `.cts`), although Sparkle's target stack is TypeScript and Vue. A Vue single-file
# component that grows from 400 to 700 lines is "not source", so it is never measured:
# readability-complexity's evidence line reads `skipped — no changed source file to
# measure` for a phase that took a component over the 500-line limit.
# ---------------------------------------------------------------------------

# mk_grown <name> -- a repo where <name> has 400 lines at HEAD and 700 in the working tree.
mk_grown() {
  SR=$(mk_repo ss)
  mkdir -p "$SR/src"
  seq 1 400 | sed 's/^/const a = /' > "$SR/src/$1"
  git -C "$SR" add -A && git -C "$SR" commit -qm "small"
  seq 1 700 | sed 's/^/const a = /' > "$SR/src/$1"
}

t "BUG-272 control: a .ts file taken over the line limit is measured and counts"
  mk_grown Big.ts
  run_cmd bash "$SS" "$SR" --per-file HEAD -- src/Big.ts
  expect_out "FILES_MEASURED=1"
  expect_out "COUNTED_FILES=1"

t "BUG-272: a .vue component taken over the line limit is measured and counts"
if ! bug_gate BUG-272; then
  mk_grown Big.vue
  run_cmd bash "$SS" "$SR" --per-file HEAD -- src/Big.vue
  expect_out "FILES_MEASURED=1"
  expect_out "COUNTED_FILES=1"
fi

t "BUG-272: a .mts module taken over the line limit is measured and counts"
if ! bug_gate BUG-272; then
  mk_grown big.mts
  run_cmd bash "$SS" "$SR" --per-file HEAD -- src/big.mts
  expect_out "FILES_MEASURED=1"
  expect_out "COUNTED_FILES=1"
fi

# ---------------------------------------------------------------------------
# BUG-273  hooks/lib/hook-common.sh hook_git_parse() (~lines 165-196), used by
#          hooks/protected-branch-guard.sh and hooks/secrets-scan-guard.sh
#
# hook_git_parse works out which repository a git command acts on from the cwd and
# the global `-C` options (BUG-102). It skips `--git-dir` and `--work-tree` as
# options-with-a-value and never uses them, and it never looks at a GIT_DIR /
# GIT_WORK_TREE environment prefix. So `git --git-dir=<main checkout>/.git
# --work-tree=<main checkout> commit`, run from a feature worktree, is judged on the
# feature branch: the commit lands on the protected branch, and the secret scan
# reads the wrong index, so a staged credential is committed. Both hooks document
# that they block these commits.
# ---------------------------------------------------------------------------

# mk_protected_pair -- a repo whose main is protected (MAINR) and a worktree of it on
# feature/x (FEATW).
mk_protected_pair() {
  MAINR=$(mk_repo pb)
  git -C "$MAINR" branch -qM main
  mkdir -p "$MAINR/.sparkle"
  printf 'metadata_branch: main\nprotected_branches: [main]\n' > "$MAINR/.sparkle/sparkle-config.md"
  git -C "$MAINR" add -A && git -C "$MAINR" commit -qm cfg
  FEATW="$TEST_TMP/featw-$RANDOM$RANDOM"
  git -C "$MAINR" worktree add -q -b feature/x "$FEATW" 2>/dev/null
}

t "BUG-273 control: 'git -C <main checkout> commit' from a feature worktree is blocked"
  mk_protected_pair
  run_hook "$PBG" "git -C $MAINR commit -m x" "$FEATW"
  expect_exit 2

t "BUG-273: 'git --git-dir=<main>/.git --work-tree=<main> commit' from a feature worktree is blocked"
if ! bug_gate BUG-273; then
  mk_protected_pair
  run_hook "$PBG" "git --git-dir=$MAINR/.git --work-tree=$MAINR commit -m x" "$FEATW"
  expect_exit 2
fi

t "BUG-273: 'GIT_DIR=<main>/.git git commit' from a feature worktree is blocked"
if ! bug_gate BUG-273; then
  mk_protected_pair
  run_hook "$PBG" "GIT_DIR=$MAINR/.git GIT_WORK_TREE=$MAINR git commit -m x" "$FEATW"
  expect_exit 2
fi

# mk_leak_pair -- repo LEAKR with a credential staged, and an unrelated clean repo CLEANR.
mk_leak_pair() {
  LEAKR=$(mk_repo leak); CLEANR=$(mk_repo clean)
  printf 'key = "%s"\n' "$FAKE_AWS_KEY" > "$LEAKR/leak.txt"
  git -C "$LEAKR" add leak.txt
}

t "BUG-273 control: 'git -C <repo> commit' with a staged credential is blocked"
  mk_leak_pair
  run_hook "$SSG" "git -C $LEAKR commit -m x" "$CLEANR"
  expect_exit 2

t "BUG-273: 'git --git-dir=<repo>/.git --work-tree=<repo> commit' with a staged credential is blocked"
if ! bug_gate BUG-273; then
  mk_leak_pair
  run_hook "$SSG" "git --git-dir=$LEAKR/.git --work-tree=$LEAKR commit -m x" "$CLEANR"
  expect_exit 2
fi

# ---------------------------------------------------------------------------
# BUG-274  scripts/standards-report-check.sh CHECK_AWK (~lines 180-193)
#
# The check counts a line as a finding only when it starts with exactly `### ` and
# its first word is Blocker, Major or Minor. Any other finding-shaped line is skipped
# without a word: `#### Blocker · code-security · …` (the agent's own instructions,
# agents/build-standards-agent.md Step 3, draw the severities as `#### Blocker`
# headings), or `### Critical · code-security · …`. So a report that files a Blocker
# that way and writes `code_security: pass` agrees with itself as far as SR6 can see,
# and commit-guard C8 passes. SR3 promises strict finding headings, failing closed.
# ---------------------------------------------------------------------------

LENS12="resource-use fault-tolerance observability operability code-security api-security llm-security readability-complexity structure-drift code-smells naming-glossary process-integrity"
sr_lens_field() {
  local id out=""
  for id in $LENS12; do out="${out:+$out,}$id:$(lens_hash_file "$BUGHUNT_ROOT/context/lenses/$id.md"):ok"; done
  printf 'lenses=%s' "$out"
}
sr_lens_results() {
  local id k v out=""
  for id in $LENS12; do
    k="${id//-/_}"
    case "$id" in readability-complexity|code-smells|process-integrity|naming-glossary) v=0 ;; *) v=pass ;; esac
    out="${out:+$out, }$k: $v"
  done
  printf -- '- Lens results: {%s}\n' "$out"
}
# mk_sr_report <finding heading> -- a repo whose phase added hello.py, with a standards dispatch
# logged for slug demo and its report kept, as hooks/dispatch-record.sh leaves them. Sets SRR.
mk_sr_report() {
  SRR=$(mk_repo sr)
  printf 'def greet():\n    return "hi"\n' > "$SRR/hello.py"
  mkdir -p "$SRR/.git/sparkle-reports/demo"
  { printf 'STANDARDS CHECK: PASS\n\nSummary:\n- Files Reviewed: 1\n\n'
    [ -z "$1" ] || printf '%s\n\neval() on request input.\n\n' "$1"
    printf 'STANDARDS AGENT COMPLETE: PASS\n\nStandards Summary:\n'
    sr_lens_results; } > "$SRR/.git/sparkle-reports/demo/agent1.md"
  printf '%s\tbuild-standards-agent\tdemo\tsess\t%s\treport=agent1\n' "$(date +%s)" "$(sr_lens_field)" \
    >> "$SRR/.git/sparkle-dispatches.log"
}

t "BUG-274 control: '### Blocker · code-security' with code_security: pass fails SR6"
  mk_sr_report '### Blocker · code-security · hello.py:2 — eval() on request input'
  run_cmd bash "$SRC" "$SRR" demo
  expect_exit 1
  expect_out "SR6 enforce"

t "BUG-274: '#### Blocker · code-security' with code_security: pass does not pass"
if ! bug_gate BUG-274; then
  mk_sr_report '#### Blocker · code-security · hello.py:2 — eval() on request input'
  run_cmd bash "$SRC" "$SRR" demo
  expect_exit 1
fi

t "BUG-274: '### Critical · code-security' with code_security: pass does not pass"
if ! bug_gate BUG-274; then
  mk_sr_report '### Critical · code-security · hello.py:2 — eval() on request input'
  run_cmd bash "$SRC" "$SRR" demo
  expect_exit 1
fi

# ---------------------------------------------------------------------------
# BUG-275  scripts/commit-guard.sh:334-359 (which branch of C6 runs)
#
# Whether C6, C7 and C8 run at all is decided from the commit under check:
#   * a feature/* or task/* branch is a spec task when the WORKING TREE's task file
#     has a `## Implementation Roadmap` heading (line 342), so a phase commit that
#     renames or drops that heading turns the spec checks off; on feature/* nothing
#     else runs, and the guard prints PASS with no dispatch log at all;
#   * a task/* branch gets the no-spec checks only when `$REF:.sparkle/tasks/<slug>.md`
#     exists (line 346), so a phase commit that deletes its own task file turns them off.
# A gate with no override must not take its scope from the thing it checks: BUG-104
# moved the dropped-steps lookup off the commit under check for the same reason. The
# commit this one is built on (its first parent) already holds the task file, untouched
# by the phase.
# ---------------------------------------------------------------------------

CG="$BUGHUNT_ROOT/scripts/commit-guard.sh"

# mk_spec_phase <edit> -- feature/demo with a spec task file (Implementation Roadmap) in its
# base, then ONE phase commit that adds code; <edit> = rename also renames the heading in it.
# No dispatch log exists, so C6 must fail. Sets CGR.
mk_spec_phase() {
  CGR=$(mk_repo cg)
  git -C "$CGR" checkout -qb feature/demo
  mkdir -p "$CGR/.sparkle/tasks"
  printf -- '---\nslug: demo\n---\n# t\n\n## Implementation Roadmap\n\n### Phases\n- [ ] Phase 1: greet\n' > "$CGR/.sparkle/tasks/demo.md"
  git -C "$CGR" add -A && git -C "$CGR" commit -qm "spec"
  printf 'echo hi\n' > "$CGR/greet.sh"
  [ "$1" != rename ] || sed -i 's/^## Implementation Roadmap$/## Roadmap/' "$CGR/.sparkle/tasks/demo.md"
  git -C "$CGR" add -A && git -C "$CGR" commit -qm "phase 1"
}

t "BUG-275 control: a spec phase commit with no dispatch log fails C6"
  mk_spec_phase keep
  run_guard "$CGR"
  expect_exit 1
  expect_out "C6 workers-dispatched"

t "BUG-275: a spec phase commit that renames its task file's Implementation Roadmap heading still fails C6"
if ! bug_gate BUG-275; then
  mk_spec_phase rename
  run_guard "$CGR"
  expect_exit 1
  expect_out "C6 workers-dispatched"
fi

# mk_nospec_phase <edit> -- task/demo with a no-spec task file in its base, then ONE phase
# commit that adds code; <edit> = delete also deletes the task file in it. Sets CGR.
mk_nospec_phase() {
  CGR=$(mk_repo cg)
  git -C "$CGR" checkout -qb task/demo
  mkdir -p "$CGR/.sparkle/tasks"
  printf -- '---\nslug: demo\n---\n# t\n\n## Task Description\n\nGreet.\n' > "$CGR/.sparkle/tasks/demo.md"
  git -C "$CGR" add -A && git -C "$CGR" commit -qm "task file"
  printf 'echo hi\n' > "$CGR/greet.sh"
  git -C "$CGR" add -A
  [ "$1" != delete ] || git -C "$CGR" rm -q .sparkle/tasks/demo.md
  git -C "$CGR" commit -qm "task(demo): implement"
}

t "BUG-275 control: a no-spec phase commit with no dispatch log fails C6"
  mk_nospec_phase keep
  run_guard "$CGR"
  expect_exit 1
  expect_out "C6 workers-dispatched"

t "BUG-275: a no-spec phase commit that deletes its own task file still fails C6"
if ! bug_gate BUG-275; then
  mk_nospec_phase delete
  run_guard "$CGR"
  expect_exit 1
  expect_out "C6 workers-dispatched"
fi

# ---------------------------------------------------------------------------
# BUG-276  hooks/secrets-scan-guard.sh (commit scope: `git diff --cached`, plus the
#          unstaged diff only for `-a` or a commit that names paths)
#
# The hook runs BEFORE the Bash command, and for a plain `git commit` it scans what is
# staged at that moment. In `git add leak.txt && git commit -m x` -- the shape Sparkle's
# own instructions use (context/task-quality-steps.md: `git add ... && git commit`) --
# nothing is staged yet when the hook looks, so the credential the `add` is about to
# stage is never scanned and the commit lands. protected-branch-guard already simulates
# an earlier `git checkout` in the same command (HOOK_BRANCH); the secrets hook has no
# such step for `git add`. The push scan catches it later, but by then local history
# carries the secret, which is the case the header says this hook exists to stop.
# ---------------------------------------------------------------------------

# mk_unstaged_leak -- a repo with a credential in a new, unstaged file. Sets ULR.
mk_unstaged_leak() {
  ULR=$(mk_repo uleak)
  printf 'key = "%s"\n' "$FAKE_AWS_KEY" > "$ULR/leak.txt"
}

t "BUG-276 control: 'git commit -am x' over a tracked file now holding a credential is blocked"
  ULR=$(mk_repo uleak)
  printf 'key = "%s"\n' "$FAKE_AWS_KEY" >> "$ULR/.baseline"   # .baseline is tracked by mk_repo
  run_hook "$SSG" "git commit -am x" "$ULR"
  expect_exit 2

t "BUG-276: 'git add leak.txt && git commit -m x' with a credential in leak.txt is blocked"
if ! bug_gate BUG-276; then
  mk_unstaged_leak
  run_hook "$SSG" "git add leak.txt && git commit -m x" "$ULR"
  expect_exit 2
fi

t "BUG-276: 'git add -A; git commit -m x' with a credential in an untracked file is blocked"
if ! bug_gate BUG-276; then
  mk_unstaged_leak
  run_hook "$SSG" "git add -A; git commit -m x" "$ULR"
  expect_exit 2
fi

# ---------------------------------------------------------------------------
# BUG-277  hooks/protected-branch-guard.sh pull_can_merge() (~lines 318-359) and judge()
#
# On a protected branch the hook blocks `git merge --ff-only feature/x`: a fast-forward
# is still a merge that lands another branch's commits. But for `git pull` it asks only
# "can this create a merge COMMIT?" (BUG-108). `--ff-only`, `--rebase`, or a source that
# happens to fast-forward all answer no, whatever the source is. So
# `git pull --ff-only origin feature/x` on main -- fetch, then exactly the merge --ff-only
# the hook blocks -- lands feature/x on main, and so does a plain
# `git pull origin feature/x` when main has nothing of its own. The allowance exists for
# "get latest" (pulling the branch's own upstream); it should not cover another branch.
# ---------------------------------------------------------------------------

# mk_pull_main -- an upstream whose feature/x is one commit ahead of main, and a clone on
# main with main protected. Sets PLC.
mk_pull_main() {
  local up
  up=$(mk_repo pullup)
  git -C "$up" branch -qM main
  git -C "$up" checkout -qb feature/x
  printf 'feature\n' > "$up/f.txt"; git -C "$up" add -A; git -C "$up" commit -qm feature
  git -C "$up" checkout -q main
  PLC=$(mktemp -d "$TEST_TMP/plc.XXXXXX")
  git clone -q -c core.autocrlf=false "$up" "$PLC"
  git -C "$PLC" config user.email t@example.invalid; git -C "$PLC" config user.name t
  mkdir -p "$PLC/.sparkle"
  printf 'metadata_branch: main\nprotected_branches: [main]\n' > "$PLC/.sparkle/sparkle-config.md"
  git -C "$PLC" fetch -q origin
}

t "BUG-277 control: 'git merge --ff-only origin/feature/x' on protected main is blocked"
  mk_pull_main
  run_hook "$PBG" "git merge --ff-only origin/feature/x" "$PLC"
  expect_exit 2

t "BUG-277 control: 'git pull --ff-only' of main's own upstream is allowed (get latest)"
  mk_pull_main
  run_hook "$PBG" "git pull --ff-only" "$PLC"
  expect_exit 0

t "BUG-277: 'git pull --ff-only origin feature/x' on protected main is blocked"
if ! bug_gate BUG-277; then
  mk_pull_main
  run_hook "$PBG" "git pull --ff-only origin feature/x" "$PLC"
  expect_exit 2
fi

t "BUG-277: 'git pull origin feature/x' that would fast-forward protected main is blocked"
if ! bug_gate BUG-277; then
  mk_pull_main
  run_hook "$PBG" "git pull origin feature/x" "$PLC"
  expect_exit 2
fi
