#!/usr/bin/env bash
# The gate on repairing a failing pull-request check (ROADMAP.md Phase 93;
# docs/quality-programme-design.md § Repairing a failing pull-request check). Tier 0: it reads git and GitHub, runs no model, and has
# no override flag. context/ci-repair.md is the procedure that calls it; /sparkle:go is what
# offers that procedure when the plan view shows `checks: failing`.
#
# Two jobs. BEFORE a repair it says whether one may start, and fetches the failing log to
# investigate. AFTER the repair commit it says whether the commit is a repair Sparkle may push.
#
# The attempt count lives in git, not in a cache. Each repair commit ends with the trailer
#
#     Sparkle-CI-Repair: attempt <n> of 3 (<check names>)
#
# and the count is how many commits in <base>..<branch> carry one. A fresh clone, another
# worktree or a deleted .sparkle/.local reads the same number, because the commits are the
# record. The cap is 3 attempts per PR. A fourth is refused here, before anything is fetched.
# CI attempts are NOT counted against a spend budget: Phase 43 (the spend circuit breaker) is
# not built; when it is, repair attempts go in the same ledger (docs/quality-programme-design.md
# § Repairing a failing pull-request check).
#
# Usage:
#   ci-repair-gate.sh --base <ref> [--branch <name>] [--root <dir>] [--out <dir>]
#   ci-repair-gate.sh --base <ref> --after <sha> [--branch <name>] [--root <dir>]
#     --base <ref>     the PR's base, e.g. origin/main (required; must exist)
#     --branch <name>  the PR's head branch (default: the branch checked out in --root)
#     --root <dir>     the repository (default: .)
#     --out <dir>      where the failing logs are written (default <root>/.sparkle/.local/ci-repair,
#                      the gitignored cache); each is the last 2000 lines of
#                      `gh run view <run> --log-failed`
#     --after <sha>    the verification mode: <sha> is the branch tip BEFORE the repair commit
#
# BEFORE (no --after). One line leads, then the evidence:
#   `ci-repair-gate: BLOCKED <kind> — you: <what the human has to do>`   (exit 1)
#       cap-spent     3 repair commits are already in <base>..<branch>
#       no-pr         no open pull request for the branch (a closed or merged one is not read)
#       stale         the local HEAD is not the PR's head commit, so the checks and logs are of
#                     another commit
#       outside-repo  every failing check is one a code change cannot fix: it is not a GitHub
#                     Actions run of this repository (an external service, a required status
#                     from elsewhere), its log names a runner or network failure (the
#                     signatures are in OUTSIDE_RE below), or its log names no file the
#                     repository tracks. The last is deliberately conservative: a log that
#                     points at nothing in the repo is one this script cannot show is the
#                     repo's. A human decides.
#       red-on-base   every failing check's workflow also failed on its latest run on the base
#                     branch, so it failed before this PR existed (out of scope)
#       no-log        a failing check's log could not be fetched (expired, still running)
#   `ci-repair-gate: PROCEED attempt <n> of 3` (exit 0), then
#       failing: <check> TAB <run id> TAB <log file>     one per repairable check
#       outside: <check> TAB <why>                       checks left to the human; the repair's
#                                                        report must say so
#       note: <text>                                     a reading that could not be made
#   `ci-repair-gate: NOTHING-TO-REPAIR <why>`   (exit 3)  no check failed (passing, pending, or
#                     only cancelled: a cancelled check needs a re-run, not a code change)
#   exit 2: it could not run (usage, base ref missing, gh not installed or not logged in, gh
#                     failed). Never read as permission.
#
# AFTER (--after <sha>). Prints `ci-repair-gate: AFTER ok attempt <n> of 3` (exit 0), or exit 1
# with one line per violation:
#   A1 grew        <sha> is an ancestor of HEAD and HEAD is not <sha>: the repair is a new commit
#                  on top, history not rewritten
#   A2 trailer     <sha>..HEAD carries exactly one Sparkle-CI-Repair trailer, numbered one more
#                  than the count at <sha>, and not above 3
#   A3 pushable    origin/<branch>, when it exists, is an ancestor of HEAD, so a plain `git push`
#                  works. Where it is not, the push would need --force: refused
#
# gh is looked up on PATH, so a test puts a stub first (tests/scripts/ci-repair-gate.test.sh).
# Flags used: gh pr view --json, gh pr checks --json (name, bucket, link, workflow:
# https://cli.github.com/manual/gh_pr_checks), gh run view <run> --log-failed
# (https://cli.github.com/manual/gh_run_view), gh run list --branch --workflow --limit --json
# (https://cli.github.com/manual/gh_run_list). The calls run with prompts off and stdin closed.

set -uo pipefail

MAX=3
TRAILER_RE='^Sparkle-CI-Repair: attempt ([0-9]+) of 3'
# A log that says one of these is the runner, the network or the credentials, not the code.
OUTSIDE_RE='The runner has received a shutdown signal|lost communication with the server|hosted runner|No space left on device|Could not resolve host|Temporary failure in name resolution|Resource not accessible by integration|Bad credentials|Input required and not supplied|Error: HttpError: 5[0-9][0-9]|rate limit exceeded|503 Service Unavailable|502 Bad Gateway'

die() { printf 'ci-repair-gate: %s\n' "$1" >&2; exit 2; }

BASE="" BRANCH="" ROOT="." OUT="" AFTER=""
while [ $# -gt 0 ]; do
  case "$1" in
    --base)   [ $# -ge 2 ] || die "--base needs a ref";   BASE="$2"; shift 2 ;;
    --branch) [ $# -ge 2 ] || die "--branch needs a name"; BRANCH="$2"; shift 2 ;;
    --root)   [ $# -ge 2 ] || die "--root needs a dir";   ROOT="$2"; shift 2 ;;
    --out)    [ $# -ge 2 ] || die "--out needs a dir";    OUT="$2"; shift 2 ;;
    --after)  [ $# -ge 2 ] || die "--after needs a sha";  AFTER="$2"; shift 2 ;;
    *) die "unknown argument '$1' — this gate has no override flags" ;;
  esac
done
[ -n "$BASE" ] || die "usage: ci-repair-gate.sh --base <ref> [--branch <name>] [--root <dir>] [--out <dir>] [--after <sha>]"
[ -d "$ROOT" ] || die "no such directory: $ROOT"
git -C "$ROOT" rev-parse --verify -q "$BASE^{commit}" >/dev/null || die "base ref not found: $BASE"
if [ -z "$BRANCH" ]; then
  BRANCH=$(git -C "$ROOT" symbolic-ref --short -q HEAD) || die "HEAD is detached; pass --branch"
fi
[ -n "$OUT" ] || OUT="$ROOT/.sparkle/.local/ci-repair"

# trailers_in <range> — how many commits in <range> carry a Sparkle-CI-Repair trailer line.
trailers_in() {
  git -C "$ROOT" log --format='%x1e%B' "$1" 2>/dev/null | awk -v re="$TRAILER_RE" '
    /\x1e/ { if (hit) n++; hit = 0; sub(/\x1e/, "") }
    $0 ~ re { hit = 1 }
    END { if (hit) n++; print n + 0 }'
}

# ---------------------------------------------------------------------------------------
# AFTER
# ---------------------------------------------------------------------------------------
if [ -n "$AFTER" ]; then
  git -C "$ROOT" rev-parse --verify -q "$AFTER^{commit}" >/dev/null || die "--after commit not found: $AFTER"
  bad=0
  report() { bad=$((bad + 1)); printf '  %s\n' "$1"; }
  head_sha=$(git -C "$ROOT" rev-parse HEAD)
  before_sha=$(git -C "$ROOT" rev-parse "$AFTER^{commit}")
  if [ "$head_sha" = "$before_sha" ]; then
    report "A1 grew: HEAD is still $AFTER, so there is no repair commit"
  elif ! git -C "$ROOT" merge-base --is-ancestor "$before_sha" "$head_sha"; then
    report "A1 grew: $AFTER is not an ancestor of HEAD, so history was rewritten; a repair is a new commit on top"
  fi
  before=$(trailers_in "$BASE..$before_sha")
  new=$(trailers_in "$before_sha..$head_sha")
  want=$((before + 1))
  got=$(git -C "$ROOT" log --format=%B "$before_sha..$head_sha" 2>/dev/null | grep -Eo "$TRAILER_RE" | sed -E 's/^Sparkle-CI-Repair: attempt ([0-9]+) of 3/\1/' | tr '\n' ' ')
  if [ "$new" -ne 1 ] || [ "${got% }" != "$want" ]; then
    report "A2 trailer: expected exactly one 'Sparkle-CI-Repair: attempt $want of 3 (...)' trailer in $AFTER..HEAD, found $new commit(s) with one (numbers: ${got:-none})"
  fi
  if [ "$want" -gt "$MAX" ]; then
    report "A2 trailer: attempt $want is over the cap of $MAX"
  fi
  if git -C "$ROOT" rev-parse --verify -q "refs/remotes/origin/$BRANCH" >/dev/null &&
     ! git -C "$ROOT" merge-base --is-ancestor "refs/remotes/origin/$BRANCH" "$head_sha"; then
    report "A3 pushable: origin/$BRANCH is not an ancestor of HEAD, so a push would need --force: refused"
  fi
  if [ "$bad" -gt 0 ]; then
    printf 'ci-repair-gate: AFTER FAIL (%s violation(s)) — do not push\n' "$bad"
    exit 1
  fi
  printf 'ci-repair-gate: AFTER ok attempt %s of %s\n' "$want" "$MAX"
  exit 0
fi

# ---------------------------------------------------------------------------------------
# BEFORE
# ---------------------------------------------------------------------------------------
blocked() { # blocked <kind> <what the human does> [detail lines...]
  local kind="$1" act="$2"; shift 2
  printf 'ci-repair-gate: BLOCKED %s — you: %s\n' "$kind" "$act"
  for l in "$@"; do printf '  %s\n' "$l"; done
  [ -z "${DETAIL:-}" ] || printf '%s' "$DETAIL" | sed 's/^/  /'
  exit 1
}

used=$(trailers_in "$BASE..HEAD")
if [ "$used" -ge "$MAX" ]; then
  blocked cap-spent "read the $MAX repair commits on $BRANCH (git log $BASE..HEAD --grep='^Sparkle-CI-Repair'), then fix the check by hand or close the PR; Sparkle will not try a fourth time" \
    "attempts used: $used of $MAX"
fi
attempt=$((used + 1))

command -v gh >/dev/null 2>&1 || die "gh not found, so the PR's checks cannot be read"

# gh_q <args>... — sets Q_OUT (stdout), Q_ERR (first stderr line) and Q_RC.
gh_q() {
  local ef
  ef=$(mktemp "${TMPDIR:-/tmp}/ci-repair-gate.XXXXXX")
  Q_OUT=$(cd "$ROOT" && GH_PROMPT_DISABLED=1 GH_NO_UPDATE_NOTIFIER=1 gh "$@" </dev/null 2>"$ef")
  Q_RC=$?
  Q_ERR=$(awk 'NF { print; exit }' "$ef" | tr '\t\r' '  ' | cut -c1-120)
  rm -f "$ef"
}
gh_fail() { # gh_fail <what> — exit 2 with gh's reason
  if [ "$Q_RC" = 4 ]; then die "gh is not logged in, so $1 cannot be read"; fi
  die "gh failed ($1, exit $Q_RC)${Q_ERR:+: $Q_ERR}"
}

gh_q pr view "$BRANCH" --json number,state,headRefOid --jq '[.number, .state, .headRefOid] | @tsv'
if [ "$Q_RC" != 0 ]; then
  case "$Q_ERR" in
    *"no pull requests found"*) blocked no-pr "open the pull request for $BRANCH first; a repair needs checks to read" ;;
  esac
  gh_fail "the PR for $BRANCH"
fi
IFS=$'\t' read -r PR_NUM PR_STATE PR_HEAD <<< "$Q_OUT"
if [ "$PR_STATE" != "OPEN" ]; then
  blocked no-pr "nothing: the newest pull request for $BRANCH is $PR_STATE, and only an open one is repaired"
fi
HEAD_SHA=$(git -C "$ROOT" rev-parse HEAD)
if [ "$HEAD_SHA" != "$PR_HEAD" ]; then
  blocked stale "bring $BRANCH level with the PR (git pull --ff-only, or push your commits and wait for the checks), then run it again" \
    "local HEAD $HEAD_SHA, PR #$PR_NUM head $PR_HEAD"
fi

gh_q pr checks "$PR_NUM" --json name,bucket,link,workflow --jq '.[] | [.bucket, .name, .link, .workflow] | @tsv'
# gh exits non-zero when a check failed (1) or is pending (8), so rows decide, not the code.
if ! printf '%s\n' "$Q_OUT" | grep -Eq $'^[a-z]+\t'; then
  case "$Q_ERR" in
    *"no checks reported"*) printf 'ci-repair-gate: NOTHING-TO-REPAIR PR #%s reports no checks\n' "$PR_NUM"; exit 3 ;;
  esac
  [ "$Q_RC" = 0 ] && { printf 'ci-repair-gate: NOTHING-TO-REPAIR PR #%s reports no checks\n' "$PR_NUM"; exit 3; }
  gh_fail "PR #$PR_NUM's checks"
fi
ROWS="$Q_OUT"
failed=$(printf '%s\n' "$ROWS" | awk -F'\t' '$1 == "fail"')
if [ -z "$failed" ]; then
  if printf '%s\n' "$ROWS" | awk -F'\t' '$1 == "cancel" { f = 1 } END { exit !f }'; then
    printf 'ci-repair-gate: NOTHING-TO-REPAIR no check failed; a cancelled one needs a re-run, not a code change\n'
  else
    printf 'ci-repair-gate: NOTHING-TO-REPAIR no check failed on PR #%s\n' "$PR_NUM"
  fi
  exit 3
fi

# Which repository is this? A check's link names its own owner/repo; it must be this one.
remote=$(git -C "$ROOT" remote get-url origin 2>/dev/null | tr 'A-Z' 'a-z')
# The remote's owner/repo, compared whole: acme/app is not acme/app-v2 (CR-2). Handles
# https://host/o/r(.git), git@host:o/r.git and ssh://git@host/o/r.git.
remote_slug=$(printf '%s' "$remote" | sed -E 's#/+$##; s#\.git$##; s#^.*[:/]([^/:]+/[^/:]+)$#\1#')
TRACKED=$(mktemp "${TMPDIR:-/tmp}/ci-repair-tracked.XXXXXX")
trap 'rm -f "$TRACKED"' EXIT
git -C "$ROOT" -c core.quotepath=off ls-files > "$TRACKED"
mkdir -p "$OUT" || die "cannot create $OUT"

# names_repo_file <log> — 0 when some token in the log is a file the repository tracks (a
# runner path such as /home/runner/work/r/r/src/a.ts matches by its repo-relative tail).
names_repo_file() {
  awk '
    NR == FNR { tracked[$0] = 1; next }
    {
      n = split($0, tok, /[^A-Za-z0-9_@.+\/-]+/)
      for (i = 1; i <= n; i++) {
        t = tok[i]; sub(/^\.\//, "", t)
        if (t == "") continue
        while (t != "") {
          if (t in tracked) { found = 1; exit }
          if (index(t, "/") == 0) break
          sub(/^[^\/]*\//, "", t)
        }
      }
    }
    END { exit !found }
  ' "$TRACKED" "$1"
}

base_branch="${BASE#origin/}"
repairable="" outside="" redbase=0 nolog=0 total=0 notes=""
declare -A SEEN_RUN=()
while IFS=$'\t' read -r _bucket name link workflow; do
  [ -n "$name" ] || continue
  total=$((total + 1))
  if [[ ! $link =~ ^https://github\.com/([^/]+/[^/]+)/actions/runs/([0-9]+) ]]; then
    outside+="outside: $name"$'\t'"not a GitHub Actions run of this repository (an external check)"$'\n'
    continue
  fi
  slug_link=$(printf '%s' "${BASH_REMATCH[1]}" | tr 'A-Z' 'a-z'); run="${BASH_REMATCH[2]}"
  if [ -n "$remote" ] && [ "$remote_slug" != "$slug_link" ]; then
    outside+="outside: $name"$'\t'"its run belongs to $slug_link, not this repository"$'\n'
    continue
  fi
  logf="$OUT/ci-$run.log"
  if [ -z "${SEEN_RUN[$run]+x}" ]; then
    SEEN_RUN[$run]=1
    gh_q run view "$run" --log-failed
    if [ "$Q_RC" = 0 ] && [ -n "$Q_OUT" ]; then
      printf '%s\n' "$Q_OUT" | tail -n 2000 > "$logf"
    else
      : > "$logf"
      notes+="note: run $run's failed log could not be fetched${Q_ERR:+: $Q_ERR}"$'\n'
    fi
  fi
  if [ ! -s "$logf" ]; then
    nolog=$((nolog + 1))
    outside+="outside: $name"$'\t'"its failed log could not be fetched (run $run)"$'\n'
    continue
  fi
  if grep -Eq "$OUTSIDE_RE" "$logf"; then
    outside+="outside: $name"$'\t'"its log names a runner, network or credentials failure"$'\n'
    continue
  fi
  if ! names_repo_file "$logf"; then
    outside+="outside: $name"$'\t'"its log names no file this repository tracks"$'\n'
    continue
  fi
  if [ -n "$workflow" ]; then
    gh_q run list --branch "$base_branch" --workflow "$workflow" --limit 1 --json conclusion --jq '.[0].conclusion // ""'
    if [ "$Q_RC" = 0 ]; then
      if [ "$Q_OUT" = failure ]; then
        redbase=$((redbase + 1))
        outside+="outside: $name"$'\t'"workflow '$workflow' also failed on $base_branch, before this PR"$'\n'
        continue
      fi
    else
      notes+="note: could not read $workflow's latest run on $base_branch, so 'failed before the PR' was not checked${Q_ERR:+: $Q_ERR}"$'\n'
    fi
  fi
  repairable+="failing: $name"$'\t'"$run"$'\t'"$logf"$'\n'
done <<< "$failed"

if [ -z "$repairable" ]; then
  kind="outside-repo"
  act="look at the failing check yourself: nothing in this repository's code is shown to cause it (an outage, a missing secret, a runner problem or an external service), so Sparkle will not change code for it"
  if [ "$redbase" -eq "$total" ]; then
    kind="red-on-base"
    act="fix $base_branch first: every failing check was already failing there before this PR"
  elif [ "$nolog" -gt 0 ] && [ "$nolog" -eq "$total" ]; then
    kind="no-log"
    act="open the failing run on GitHub and read it, or re-run it: its log could not be fetched"
  fi
  DETAIL="$outside"
  blocked "$kind" "$act"
fi

printf 'ci-repair-gate: PROCEED attempt %s of %s\n' "$attempt" "$MAX"
printf '%s' "$repairable" | sed 's/^/  /'
printf '%s' "$outside" | sed 's/^/  /'
printf '%s' "$notes" | sed 's/^/  /'
exit 0
