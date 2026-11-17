#!/usr/bin/env bash
# Tests for scripts/quality-ci-verdict.sh, the step the generated CI's sparkle-verdict job runs
# (ROADMAP.md Phase 87, Wave 3c; docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step).
#
# Each case builds what a pull request's runner holds: an upstream repo with the metadata
# branch, and a clone of it checked out detached at the pull request's head, with no local
# branch, as actions/checkout leaves a pull_request run. The script finds the task file the
# pull request adds or changes and runs scripts/quality-profile.sh --verdict. Most cases run a
# copy of the script beside a stub quality-profile.sh that prints the arguments it was given,
# so the case reads exactly what the verdict was asked; the last runs the real profile.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# A copy of the script, with the real metadata-branch reader and a stub profile.
SP=$(mktemp -d "$TEST_TMP/sparkle.XXXXXX")
mkdir -p "$SP/scripts/lib"
cp "$REPO_ROOT/scripts/quality-ci-verdict.sh" "$SP/scripts/"
cp "$REPO_ROOT/scripts/lib/metadata-branch.sh" "$SP/scripts/lib/"
cp "$REPO_ROOT/scripts/lib/readings.sh" "$SP/scripts/lib/"
cat > "$SP/scripts/quality-profile.sh" <<'EOF'
printf 'profile:'; printf ' %s' "$@"; printf '\n'
exit "${STUB_EXIT:-0}"
EOF
VERDICT="$SP/scripts/quality-ci-verdict.sh"

# new_pr -- an upstream repo whose main holds a task file already, and a clone of it on a pull
# request branch, detached, with its local main deleted; sets UP and PR.
new_pr() {
  UP=$(mk_repo up)
  git -C "$UP" branch -qM main
  mkdir -p "$UP/.sparkle/tasks"
  printf 'old\n' > "$UP/.sparkle/tasks/old.md"
  git -C "$UP" add -A && git -C "$UP" commit -qm "a task on main"
  PR=$(mktemp -d "$TEST_TMP/pr.XXXXXX")
  git clone -q -c core.autocrlf=false "$UP" "$PR"
  git -C "$PR" config user.email "test@example.invalid"
  git -C "$PR" config user.name "Sparkle Test"
  git -C "$PR" config core.autocrlf false
  git -C "$PR" checkout -qb pr
}

# pr_commit <path>... -- write each path in the PR clone and commit them.
pr_commit() {
  local p
  for p in "$@"; do mkdir -p "$PR/$(dirname "$p")"; printf 'new\n' > "$PR/$p"; done
  git -C "$PR" add -A && git -C "$PR" commit -qm "pr"
}

# runner -- detach at the PR head and drop every local branch, as a pull_request run has it.
runner() {
  git -C "$PR" checkout -q --detach
  git -C "$PR" branch -qD pr main
}

# run_v <args>... -- run the script from the PR clone's root, with the run's date as the
# generated step passes it (docs/quality-programme-design.md § Scheduled readings get a home). run_v_bare passes only what it is given.
run_v() { OUTPUT=$(cd "$PR" && bash "$VERDICT" "$@" --as-of 2026-11-07 2>&1); STATUS=$?; }
run_v_bare() { OUTPUT=$(cd "$PR" && bash "$VERDICT" "$@" 2>&1); STATUS=$?; }

main_id() { git -C "$UP" rev-parse main; }

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: --ref and --base are both needed"
  new_pr; runner
  run_v --ref main
  expect_exit 2
  expect_out "usage:"

t "usage: an override flag is refused"
  new_pr; runner
  run_v --ref main --base main --force
  expect_exit 2
  expect_out "no override flags"

t "usage: a metadata branch the checkout does not have names fetch-depth"
  new_pr; runner
  run_v --ref nope --base main
  expect_exit 2
  expect_out "metadata branch 'nope' not found"
  expect_out "fetch-depth: 0"

t "usage: a base branch the checkout does not have names fetch-depth"
  new_pr; runner
  run_v --ref main --base nope
  expect_exit 2
  expect_out "base branch 'nope' not found"

# ---------------------------------------------------------------------------
# Finding the pull request's task file
# ---------------------------------------------------------------------------

t "task file: one added task file is laid over the metadata branch as --task"
  new_pr; pr_commit .sparkle/tasks/new.md src/app.js; runner
  run_v --ref main --base main
  expect_exit 0
  expect_out "task file .sparkle/tasks/new.md"
  expect_out "profile: --ref $(main_id) --verdict --task .sparkle/tasks/new.md"

t "task file: a changed task file counts too"
  new_pr; pr_commit .sparkle/tasks/old.md; runner
  run_v --ref main --base main
  expect_out "profile: --ref $(main_id) --verdict --task .sparkle/tasks/old.md"

t "task file: none changed gives no --task, and says so"
  new_pr; pr_commit src/app.js; runner
  run_v --ref main --base main
  expect_exit 0
  expect_out "adds or changes no task file"
  expect_out "profile: --ref $(main_id) --verdict"
  expect_no_out "--task"

t "task file: a deleted task file is not one"
  new_pr; git -C "$PR" rm -q .sparkle/tasks/old.md; git -C "$PR" commit -qm rm; runner
  run_v --ref main --base main
  expect_no_out "--task"

t "task file: two give no --task, and both are named"
  new_pr; pr_commit .sparkle/tasks/a.md .sparkle/tasks/b.md; runner
  run_v --ref main --base main
  expect_out "adds or changes 2 task files"
  expect_out "  .sparkle/tasks/a.md"
  expect_out "  .sparkle/tasks/b.md"
  expect_no_out "--task"

t "task file: a file outside .sparkle/tasks/ is not one"
  new_pr; pr_commit .sparkle/design/x.md docs/tasks/y.md; runner
  run_v --ref main --base main
  expect_no_out "--task"

t "task file: only the pull request's own changes count, not what moved on the base since"
  new_pr; pr_commit .sparkle/tasks/mine.md
  printf 'changed on main\n' > "$UP/.sparkle/tasks/old.md"
  printf 'theirs\n' > "$UP/.sparkle/tasks/theirs.md"
  git -C "$UP" add -A && git -C "$UP" commit -qm "base moves on"
  git -C "$PR" fetch -q origin; runner
  run_v --ref main --base main
  expect_out "--task .sparkle/tasks/mine.md"

# ---------------------------------------------------------------------------
# --as-of: the run's date, required and passed on (docs/quality-programme-design.md § Scheduled readings get a home)
# ---------------------------------------------------------------------------

t "as-of: without --as-of the step cannot run, rather than read a clock"
  new_pr; runner
  run_v_bare --ref main --base main
  expect_exit 2
  expect_out "usage:"
  expect_out "--as-of <YYYY-MM-DD>"

t "as-of: a date that is not real is refused"
  new_pr; runner
  run_v_bare --ref main --base main --as-of 2026-02-30
  expect_exit 2
  expect_out "is not a real date"

t "as-of control: the date is printed and handed to the profile as given"
  new_pr; runner
  run_v --ref main --base main
  expect_exit 0
  expect_out "as of 2026-11-07, the run's UTC date"
  expect_out " --as-of 2026-11-07"

# ---------------------------------------------------------------------------
# The metadata branch, and the verdict's exit code
# ---------------------------------------------------------------------------

t "metadata branch: a metadata branch other than the base is read from origin"
  new_pr
  git -C "$UP" checkout -qb meta && printf 'm\n' > "$UP/m" && git -C "$UP" add -A && git -C "$UP" commit -qm meta
  meta=$(git -C "$UP" rev-parse meta)
  git -C "$PR" fetch -q origin; pr_commit src/app.js; runner
  run_v --ref meta --base main
  expect_out "profile: --ref $meta --verdict"
  expect_out "metadata branch meta at $meta"

t "exit: the verdict's 1 is the step's 1"
  new_pr; runner
  OUTPUT=$(cd "$PR" && STUB_EXIT=1 bash "$VERDICT" --ref main --base main --as-of 2026-11-07 2>&1); STATUS=$?
  expect_exit 1

t "exit: the verdict's 2 is the step's 2"
  new_pr; runner
  OUTPUT=$(cd "$PR" && STUB_EXIT=2 bash "$VERDICT" --ref main --base main --as-of 2026-11-07 2>&1); STATUS=$?
  expect_exit 2

# ---------------------------------------------------------------------------
# Against the real profile
# ---------------------------------------------------------------------------

t "real profile: the commit id it is given as --ref is one quality-profile.sh accepts"
  new_pr; pr_commit src/app.js; runner
  OUTPUT=$(cd "$PR" && bash "$REPO_ROOT/scripts/quality-ci-verdict.sh" --ref main --base main --as-of 2026-11-07 2>&1); STATUS=$?
  [ "$STATUS" != 2 ] && _ok || _no "quality-profile.sh could not run (exit 2)" "$OUTPUT"
  expect_out "quality-profile:"

# --- bug hunt 2026-11-07 ----------------------------------------------------------
#
# BUG-271  scripts/quality-ci-verdict.sh -> scripts/quality-profile.sh --verdict
#
# The CI verdict runs from the pull request's own checkout, and quality-profile.sh read the
# effective topology from `.sparkle/quality.md` in the current directory: the PULL REQUEST'S
# copy. A pull request that edited quality.md to set its enforced dimensions to `advise` was
# judged by that edit: the verdict counts only enforce, so a code-security reading of 2
# Blockers on the metadata branch stopped failing it. The step now reads the base branch's
# quality.md (the registry defaults when it has none) and passes it as --quality.
# docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD and § Scout's context budget comes from origin/HEAD refuse to read the metadata-branch name and
# the context budget from the commit under check for the same reason.
# Red against the script as it stood (a gated repro in tests/bug-hunt/).
# ---------------------------------------------------------------------------

ADVISE_ALL=$(printf '# Quality\n\n```yaml\ndimensions:\n'
  for d in functional-correctness functional-completeness regression-safety resource-use fault-tolerance \
           observability operability code-security api-security llm-security structure-drift \
           documentation-accuracy test-effectiveness process-integrity; do
    printf '  - id: %s\n    mode: advise\n' "$d"
  done
  printf '```\n')

# mk_verdict_pr <with-quality-edit 0|1> [<base quality.md>] -- an upstream whose main holds a
# task with a failing code-security reading (and <base quality.md>, when given), and a clone
# detached at a pull request's head with no local branch, as actions/checkout leaves a
# pull_request run. Sets PRC.
mk_verdict_pr() {
  local up
  up=$(mk_repo up)
  git -C "$up" branch -qM main
  mkdir -p "$up/.sparkle/tasks"
  printf -- '# Task\n\n## Trust Ledger\n\n```yaml\n- phase: -\n  quality:   # dimension | mode | checker | measured | threshold | result\n    - code-security | enforce | context/lenses/code-security.md | 2 | 0 | fail\n  quality_off_by_default: 36\n  phase_gate: {verdict: n/a — spec dropped}\n```\n' \
    > "$up/.sparkle/tasks/old.md"
  [ -z "${2:-}" ] || printf '%s\n' "$2" > "$up/.sparkle/quality.md"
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

run_real_v() { OUTPUT=$(cd "$PRC" && bash "$REPO_ROOT/scripts/quality-ci-verdict.sh" "$@" --as-of 2026-11-07 2>&1); STATUS=$?; }

t "BUG-271 control: a pull request that leaves quality.md alone does not sparkle (code-security measured 2, target 0)"
  mk_verdict_pr 0
  run_real_v --ref main --base main
  expect_exit 1
  expect_out "code-security"
  expect_out "main has no .sparkle/quality.md — every dimension keeps its registry default"

t "BUG-271: a pull request cannot loosen its own verdict by editing .sparkle/quality.md"
  mk_verdict_pr 1
  run_real_v --ref main --base main
  expect_exit 1
  expect_out "code-security"

t "BUG-271: the base branch's own quality.md is the one the verdict reads"
  # The base sets every default-enforced dimension to advise, so the reading of 2 does not fail it;
  # the pull request leaves quality.md alone and is judged by the base's rules.
  mk_verdict_pr 0 "$ADVISE_ALL"
  run_real_v --ref main --base main
  expect_exit 0
  expect_out "quality rules from main's .sparkle/quality.md, not this pull request's"

t "BUG-271: the step hands the profile a --quality file, never leaving it to the checkout"
  new_pr; pr_commit src/app.js; runner
  run_v --ref main --base main
  expect_out "--verdict --quality "

# --- bug hunt 2026-11-13 ----------------------------------------------------------
#
# BUG-520: the rules are the metadata branch's quality.md, the copy commit-guard's `lenses-delivered` check, the standards
# report check, Scout's `quality` check and the prose steps read, not the base branch's. In a dev/main layout a
# release pull request into main was judged by main's older quality.md.

t "BUG-520: the verdict reads the metadata branch's quality.md, not the base branch's"
  # main (the base) has no quality.md, so code-security is enforced there and its reading of 2
  # fails; dev (the metadata branch) sets every default-enforced dimension to advise.
  mk_verdict_pr 0
  pr_head=$(git -C "$PRC" rev-parse HEAD)
  git -C "$PRC" checkout -q --detach origin/main
  printf '%s\n' "$ADVISE_ALL" > "$PRC/.sparkle/quality.md"
  git -C "$PRC" add -A && git -C "$PRC" commit -qm "dev: advise all"
  git -C "$PRC" update-ref refs/remotes/origin/dev HEAD
  git -C "$PRC" checkout -q --detach "$pr_head"
  run_real_v --ref dev --base main
  expect_exit 0
  expect_out "quality rules from dev's .sparkle/quality.md, not this pull request's"

# BUG-460: the `scheduled` check held the pull request's own (regenerated) workflows to the rules file the verdict
# hands the profile. A pull request that changed the topology, in a project that enforces a
# scheduled dimension, was failed by "the `scheduled` check … stale" whatever its evidence said.

# q460 <extra entries> -- a quality.md that enforces supply-chain (nightly), plus <extra entries>.
q460() { printf '# Quality\n\n```yaml\ndimensions:\n  - id: supply-chain\n    mode: enforce\n%s```\n' "$1"; }

# pr460 <topology|readme> -- R460: main enforces supply-chain with its workflows generated, `dev`
# is the metadata branch, and HEAD is a pull request branch off main that either adds an enforced
# code-smells entry and regenerates the workflows, or changes a README only.
pr460() {
  R460=$(mk_repo pr460)
  git -C "$R460" config core.autocrlf false
  git -C "$R460" branch -qM main
  mkdir -p "$R460/.sparkle"
  printf '# Sparkle config\n\n```yaml\nmetadata_branch: dev\npr_target: main\n```\n' > "$R460/.sparkle/sparkle-config.md"
  printf '# Project profile\n\n## Commands\n### Full Suite\n```bash\ntrue\n```\n' > "$R460/.sparkle/profile.md"
  q460 "" > "$R460/.sparkle/quality.md"
  (cd "$R460" && bash "$REPO_ROOT/scripts/quality-ci.sh" > /dev/null 2>&1)
  git -C "$R460" add -A && git -C "$R460" commit -qm "base: supply-chain enforced, workflows generated"
  git -C "$R460" branch -q dev
  git -C "$R460" checkout -qb feat
  case "$1" in
    topology)
      q460 $'  - id: code-smells\n    mode: enforce\n' > "$R460/.sparkle/quality.md"
      (cd "$R460" && bash "$REPO_ROOT/scripts/quality-ci.sh" > /dev/null 2>&1) ;;
    readme) printf 'readme\n' > "$R460/README.md" ;;
  esac
  git -C "$R460" add -A && git -C "$R460" commit -qm "pr"
}

t "BUG-460: a PR that changes the topology gets the profile's own verdict, not a scheduled-check failure"
  pr460 topology
  OUTPUT=$(cd "$R460" && bash "$REPO_ROOT/scripts/quality-ci-verdict.sh" --ref dev --base main --as-of 2026-11-13 2>&1); STATUS=$?
  expect_exit 0
  expect_no_out "scheduled "
  expect_out "nothing measured yet"

t "BUG-460: quality-lenses (the lens list commit-guard's lenses-delivered check reads) runs with another commit's quality.md in a checkout whose workflows the PR regenerated"
  pr460 topology
  git -C "$R460" show main:.sparkle/quality.md > "$TEST_TMP/base-quality-460.md"
  OUTPUT=$(cd "$R460" && bash "$REPO_ROOT/scripts/quality-lenses.sh" --quality "$TEST_TMP/base-quality-460.md" 2>&1); STATUS=$?
  expect_exit 0
  expect_no_out "scheduled "

t "BUG-460 control: a PR that changes no topology gets 'nothing measured yet', exit 0"
  pr460 readme
  OUTPUT=$(cd "$R460" && bash "$REPO_ROOT/scripts/quality-ci-verdict.sh" --ref dev --base main --as-of 2026-11-13 2>&1); STATUS=$?
  expect_exit 0
  expect_out "nothing measured yet"

t "BUG-460 control: the checkout's own quality.md is still held to its workflows (the scheduled check runs)"
  pr460 topology
  git -C "$R460" show main:.github/workflows/sparkle-quality-nightly.yml > "$R460/.github/workflows/sparkle-quality-nightly.yml"
  OUTPUT=$(cd "$R460" && bash "$REPO_ROOT/scripts/quality-topology-check.sh" .sparkle/quality.md 2>&1); STATUS=$?
  expect_exit 1
  expect_out "scheduled supply-chain"
