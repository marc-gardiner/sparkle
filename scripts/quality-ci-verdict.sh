#!/usr/bin/env bash
# The sparkle verdict on a pull request's runner (ROADMAP.md Phase 87, Wave 3c; design record
# docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step). The workflow scripts/quality-ci.sh generates runs this
# from a second checkout of Sparkle, pinned at the release tag of the version that generated it,
# with the project checked out at the root with full history (fetch-depth: 0).
#
# It does three things, then hands over:
#   1. Finds the pull request's task file: the files under .sparkle/tasks/ the pull request adds
#      or changes, against the base branch (git diff --diff-filter=AM <base>...HEAD). One file is
#      laid over the metadata branch as --task, as the trust package does. None, or more than
#      one, gives no --task: the verdict reads the metadata branch alone, and the names are
#      printed, because --task takes one file.
#   2. Resolves both branches to commit ids with scripts/lib/metadata-branch.sh's mb_commit
#      (origin/<branch> first). A pull request's runner checks out a detached merge commit and
#      has no local branch, so `--ref <branch>` alone would not resolve there.
#   3. Reads the quality rules from the metadata branch's .sparkle/quality.md (the registry
#      defaults when it has none) and passes them as --quality, so the pull request is never
#      judged by its own copy (bug hunt 2026-11-07, BUG-271), and is judged by the copy every
#      other reader uses (bug hunt 2026-11-13, BUG-520).
# Then it runs scripts/quality-profile.sh --verdict and exits with its code: 0 sparkles,
# 1 does not (or the evidence fails its check), 2 could not run. It passes --as-of on, so a
# nightly or weekly reading on the sparkle-readings branch is judged against the run's own
# date (docs/quality-programme-design.md § Scheduled readings get a home).
#
# Usage, from the project root:
#   quality-ci-verdict.sh --ref <metadata_branch> --base <base_branch> --as-of <YYYY-MM-DD>
#     --ref    the metadata branch, written into the workflow from .sparkle/sparkle-config.md
#     --base   the pull request's base branch (github.base_ref)
#     --as-of  the run's UTC date: the generated step passes `date -u +%Y-%m-%d`, read on the
#              runner when the step starts. Required: no script here reads a clock, and the
#              pull request's head commit date is never used, because its author sets it
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = it sparkles, 1 = it does not, 2 = usage/error.

set -uo pipefail

die() { printf 'quality-ci-verdict: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/metadata-branch.sh
. "$SCRIPT_DIR/lib/metadata-branch.sh"
# shellcheck source=lib/readings.sh
. "$SCRIPT_DIR/lib/readings.sh"

USAGE="usage: quality-ci-verdict.sh --ref <metadata_branch> --base <base_branch> --as-of <YYYY-MM-DD>"
REF="" BASE="" AS_OF=""
while [ $# -gt 0 ]; do
  case "$1" in
    --ref|--base)
      [ $# -ge 2 ] && [ -n "$2" ] || die "$1 takes a branch"
      if [ "$1" = --ref ]; then REF="$2"; else BASE="$2"; fi
      shift 2 ;;
    --as-of)
      [ $# -ge 2 ] && [ -n "$2" ] || die "--as-of takes the run's UTC date, YYYY-MM-DD"
      AS_OF="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — this script takes --ref, --base and --as-of, and has no override flags" ;;
    *) die "unexpected argument '$1'" ;;
  esac
done
[ -n "$REF" ] && [ -n "$BASE" ] && [ -n "$AS_OF" ] || die "$USAGE"
readings_date_ok "$AS_OF" || die "--as-of '$AS_OF' is not a real date written YYYY-MM-DD"
git rev-parse --is-inside-work-tree > /dev/null 2>&1 || die "not a git checkout — run from the project root"

ref_id=$(mb_commit . "$REF") \
  || die "metadata branch '$REF' not found — check the project out with fetch-depth: 0, which fetches every branch"
base_id=$(mb_commit . "$BASE") \
  || die "base branch '$BASE' not found — check the project out with fetch-depth: 0, which fetches every branch"

tasks=$(git diff --name-only --no-renames --diff-filter=AM "$base_id...HEAD" -- '.sparkle/tasks/*.md') \
  || die "cannot diff HEAD against '$BASE' — check the project out with fetch-depth: 0"
tasks=$(printf '%s\n' "$tasks" | tr -d '\r' | grep -v '^$')
n=0
[ -z "$tasks" ] || n=$(printf '%s\n' "$tasks" | grep -c .)

printf 'quality-ci-verdict: metadata branch %s at %s\n' "$REF" "$ref_id"
printf "quality-ci-verdict: as of %s, the run's UTC date\n" "$AS_OF"
TASK=()
case "$n" in
  0) printf 'quality-ci-verdict: this pull request adds or changes no task file — the verdict reads the metadata branch alone\n' ;;
  1) TASK=(--task "$tasks")
     printf 'quality-ci-verdict: task file %s, laid over the metadata branch\n' "$tasks" ;;
  *) printf 'quality-ci-verdict: this pull request adds or changes %s task files, and only one can be laid over it — the verdict reads the metadata branch alone:\n' "$n"
     printf '%s\n' "$tasks" | sed 's/^/  /' ;;
esac

# The rules are the metadata branch's: its .sparkle/quality.md (or the registry defaults when it
# has none), never the pull request's own copy. quality-profile.sh used to read the checkout's
# quality.md, the pull request's tree, so a pull request that set its enforced dimensions to
# `advise` was judged by that edit and sparkled (bug hunt 2026-11-07, BUG-271). A change to
# quality.md takes effect from the next pull request, once it is merged. The metadata branch's
# copy, not the base's, because every other reader judges a change by it (commit-guard's `lenses-delivered` check, the
# standards report check, Scout's `quality` check and the prose steps, through mb_base_quality and
# scripts/judged-quality.sh): in a dev/main layout the base of a release pull request is main,
# and its quality.md lags dev's (bug hunt 2026-11-13, BUG-520).
BASE_QUALITY=$(mktemp "${TMPDIR:-/tmp}/quality-ci-verdict.XXXXXX") || die "cannot make a temp file"
trap 'rm -f "$BASE_QUALITY"' EXIT
mb_quality_at . "$ref_id" "$BASE_QUALITY"
if git cat-file -e "$ref_id:.sparkle/quality.md" 2>/dev/null; then
  printf "quality-ci-verdict: quality rules from %s's .sparkle/quality.md, not this pull request's\n" "$REF"
else
  printf 'quality-ci-verdict: %s has no .sparkle/quality.md — every dimension keeps its registry default\n' "$REF"
fi

bash "$SCRIPT_DIR/quality-profile.sh" --ref "$ref_id" --verdict ${TASK[@]+"${TASK[@]}"} --quality "$BASE_QUALITY" --as-of "$AS_OF"
exit $?
