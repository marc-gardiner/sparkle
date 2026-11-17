#!/usr/bin/env bash
# The git outcome questions (ROADMAP.md Phase 22): after a closed task merged, did git
# record that we got it wrong? Report-only; it gates nothing.
#
# For each closed task (or the one --slug names) it asks git alone, within --days N after
# the task landed, judged against the --as-of date the caller passes. A closed task is one
# whose close-out a commit on <ref>'s first-parent line added, even if a later commit deleted
# it: reverting a task's merge deletes its close-out too, and that is the case to report.
# A task that landed after --as-of was not closed as of that date, so a full run leaves it out.
#
#   reverted  a later commit reverts one of the task's commits: its message carries
#             git revert's "This reverts commit <id>" (the full id by default, an
#             abbreviated one with --reference: https://git-scm.com/docs/git-revert),
#             and <id> is the landing commit or a commit it brought in. A revert of a
#             merge commit names the merge commit, so it counts.
#   refixed   a later fix commit touches a file the task changed. A fix commit is one whose
#             subject has the Conventional Commits type `fix` (scope and `!` allowed, any
#             case: https://www.conventionalcommits.org/en/v1.0.0/ says types are not
#             case-sensitive), the convention context/pr-conventions.md names, or `hotfix`.
#             Merge commits are skipped; the commits a merge brings in are read one by one.
#
# How a task is tied to its commits. /sparkle:close writes .sparkle/completed/<slug>-closeout.md
# and, when pr_target is the metadata branch (the default, context/branch-routing.md § Collapse
# rule), it rides the task's own pull request. So the commit on <ref>'s first-parent line that
# added the close-out is the one that landed the task (`git log --first-parent` reads a merge
# against its first parent: https://git-scm.com/docs/git-log). The task's commits are that
# commit and every commit it brought in (`git rev-list <landing> ^<landing>^1`), and its files
# are what it changed against its first parent, leaving out .sparkle/ (every close touches
# Sparkle's own records; those are not the task's code). This holds for a merge commit (a
# GitHub merge, or /sparkle:close's local `git merge --no-ff`) and a squash merge. It does not
# hold when the code landed somewhere else: split routing (pr_target is not the metadata branch,
# so the close-out lands through sparkle/admin), a fast-forward, or a rebase merge whose
# last commit holds only the close-out. Then the landing commit changes nothing outside .sparkle/
# and the task reads `unknown`, never clean. A rebase merge whose last commit also holds code is
# read as that one commit only.
#
# The window. --days N (default 14: two weeks is long enough for a follow-up fix to land after
# a release or a sprint review, and short enough that ordinary later work on the same files is
# not counted as a fix of this one; docs/quality-programme-design.md § The git outcome questions). Days are UTC days
# of git's committer date. The window runs from the landing day to the landing day + N,
# inclusive. --as-of <date> means the end of that UTC day: a commit dated after it is not seen,
# so the same repository and date give the same answer however many commits arrive later. The
# window has closed when --as-of is on or after its last day. There is no clock read anywhere.
#
# Output: one line per task, slugs in name order, tab-separated, four fields:
#   <slug> TAB <result> TAB <landed> TAB <detail>
#     result  reverted | refixed | reverted,refixed | clean | open | unknown | not-closed
#     landed  `<landing commit, 12 chars> <YYYY-MM-DD>`, or - when there is none
#     detail  reverted   `reverted by <commit> on <date>`
#             refixed    `<commit> on <date> "<subject>" touches <file>, <file>`
#                        (findings oldest first, joined by "; "; while the window is open,
#                        the last one is followed by "; window open until <date>")
#             clean      `no revert and no fix commit on its <n> file(s) <from>..<to>`
#             open       `nothing by <as-of>; window closes <date>` -- not clean: it is
#                        too early to say
#             unknown    `<why>`: the task could not be tied to its commits
#             not-closed `<why>`: no commit on <ref> ever added its close-out, or it
#                        landed after --as-of (only --slug prints this line)
#   A run that finds no close-out at all prints nothing.
#
# Usage:
#   outcome-git.sh --as-of <YYYY-MM-DD> [--days <n>] [--root <dir>] [--ref <git-ref>] [--slug <slug>]
#     --as-of <date>  required: the date the window is judged against (never the clock)
#     --days <n>      the window, in days after the landing day (default 14; 1 to 9999)
#     --root <dir>    the repository (default: git top level of the current directory)
#     --ref <ref>     where the close-outs, and the commits after them, are read
#                     (default HEAD). Callers pass the metadata branch.
#     --slug <slug>   one task only; prints its line even when it is not closed
#
# Exit 0 = reported, whatever it found: a revert is a finding, not a failure. Exit 2 = bad
# usage, or a repository or --ref that cannot be read. There is no override flag.

set -uo pipefail
export LC_ALL=C

die() { printf 'outcome-git: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# readings_date_ok and readings_days: the same date arithmetic the quality profile uses.
# shellcheck source=lib/readings.sh
. "$SCRIPT_DIR/lib/readings.sh"

ROOT=""; REF="HEAD"; DAYS=14; ASOF=""; SLUG=""
while [ $# -gt 0 ]; do
  case "$1" in
    --as-of) [ $# -ge 2 ] || die "--as-of requires a date"; ASOF="$2"; shift 2 ;;
    --days)  [ $# -ge 2 ] || die "--days requires a number"; DAYS="$2"; shift 2 ;;
    --root)  [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --ref)   [ $# -ge 2 ] || die "--ref requires a git ref"; REF="$2"; shift 2 ;;
    --slug)  [ $# -ge 2 ] || die "--slug requires a slug"; SLUG="$2"; shift 2 ;;
    *) die "unknown argument '$1' — the flags are --as-of, --days, --root, --ref and --slug" ;;
  esac
done
[ -n "$ASOF" ] || die "--as-of <YYYY-MM-DD> is required: the window is judged against the date you pass, never the clock"
readings_date_ok "$ASOF" || die "--as-of '$ASOF' is not a real YYYY-MM-DD date"
[[ "$DAYS" =~ ^[1-9][0-9]{0,3}$ ]] || die "--days '$DAYS' is not a whole number from 1 to 9999"
if [ -n "$SLUG" ]; then
  [[ "$SLUG" =~ ^[a-z0-9][a-z0-9-]{0,59}$ ]] || die "--slug '$SLUG' is not a slug ([a-z0-9-], at most 60; context/slug-rules.md)"
fi
if [ -z "$ROOT" ]; then ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"; fi
git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1 || die "'$ROOT' is not a git repository"
# Resolved to an id first: under Git Bash a slashed name before a colon is mangled
# (scripts/lib/metadata-branch.sh, mb_commit).
TIP=$(git -C "$ROOT" rev-parse --verify --quiet "$REF^{commit}" 2>/dev/null) || die "--ref '$REF' does not name a commit in $ROOT"

ASOF_DAY=$(readings_days "$ASOF")

g() { git -C "$ROOT" -c core.quotepath=off "$@"; }

# og_date <day number> -- YYYY-MM-DD, by arithmetic (Howard Hinnant's civil_from_days, the
# inverse of readings_days).
og_date() {
  local z=$(( $1 + 719468 )) era doe yoe y doy mp d m
  era=$(( (z >= 0 ? z : z - 146096) / 146097 ))
  doe=$(( z - era * 146097 ))
  yoe=$(( (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365 ))
  y=$(( yoe + era * 400 ))
  doy=$(( doe - (365 * yoe + yoe / 4 - yoe / 100) ))
  mp=$(( (5 * doy + 2) / 153 ))
  d=$(( doy - (153 * mp + 2) / 5 + 1 ))
  if [ "$mp" -lt 10 ]; then m=$((mp + 3)); else m=$((mp - 9)); fi
  [ "$m" -le 2 ] && y=$((y + 1))
  printf '%04d-%02d-%02d\n' "$y" "$m" "$d"
}

# og_task <slug> -- prints the task's one line.
og_task() {
  local slug="$1" path landing ct parents p1 lday last ldate commits files nfiles
  local findings="" kinds="" h hct hday ids id c line
  path=".sparkle/completed/$slug-closeout.md"
  # Not `is it on <ref> now`: reverting a task's merge deletes its close-out too, and that is
  # the very case to report. The oldest landing wins.
  landing=$(g log --first-parent --diff-filter=A --format=%H "$TIP" -- "$path" | tail -n 1)
  if [ -z "$landing" ]; then
    printf '%s\tnot-closed\t-\tno commit on the first-parent line of %s adds %s\n' "$slug" "$REF" "$path"; return
  fi
  read -r ct parents <<< "$(g log -1 --format='%ct %P' "$landing")"
  p1=${parents%% *}
  lday=$(( ct / 86400 )); last=$(( lday + DAYS )); ldate=$(og_date "$lday")
  if [ "$ASOF_DAY" -lt "$lday" ]; then
    printf '%s\tnot-closed\t%s %s\tlanded %s, after --as-of %s\n' "$slug" "${landing:0:12}" "$ldate" "$ldate" "$ASOF"; return
  fi
  if [ -n "$p1" ]; then
    commits=$(g rev-list "$landing" "^$p1")
    files=$(g diff --name-only "$p1" "$landing" | grep -v '^\.sparkle/')
  else
    commits=$landing
    files=$(g diff-tree --root --no-commit-id --name-only -r "$landing" | grep -v '^\.sparkle/')
  fi
  if [ -z "$files" ]; then
    printf '%s\tunknown\t%s %s\tthe commit that landed its close-out changes nothing outside .sparkle/, so the task'"'"'s code landed elsewhere (split routing, a fast-forward or a rebase merge) and its commits cannot be named\n' "$slug" "${landing:0:12}" "$ldate"; return
  fi
  nfiles=$(printf '%s\n' "$files" | wc -l | tr -d ' ')

  # Reverts, oldest first: every later commit whose message names one of the task's commits.
  while IFS=' ' read -r h hct; do
    [ -n "$h" ] || continue
    hday=$(( hct / 86400 ))
    { [ "$hday" -ge "$lday" ] && [ "$hday" -le "$last" ] && [ "$hday" -le "$ASOF_DAY" ]; } || continue
    ids=$(g log -1 --format=%B "$h" | grep -oE 'This reverts commit [0-9a-f]{7,64}' | sed 's/.* //')
    for id in $ids; do
      for c in $commits; do
        case "$c" in
          "$id"*)
            findings="${findings:+$findings; }reverted by ${h:0:12} on $(og_date "$hday")"
            kinds=reverted
            continue 3 ;;
        esac
      done
    done
  done < <(g log --reverse --format='%H %ct' --grep='This reverts commit' "$TIP" "^$landing")

  # Fix commits, oldest first, that touch a task file inside the window.
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    findings="${findings:+$findings; }$line"
    case "$kinds" in *refixed*) ;; *) kinds="${kinds:+$kinds,}refixed" ;; esac
  done < <(g log --reverse --no-merges --format='%x01%H %ct %s' --name-only "$TIP" "^$landing" |
    OG_FILES="$files" awk -v lday="$lday" -v last="$last" -v asof="$ASOF_DAY" '
      function flush(   out, i) {
        if (h == "" || !isfix) return
        out = ""
        for (i = 1; i <= n; i++) out = out (out == "" ? "" : ", ") hit[i]
        if (out != "") printf "%s\t%s\t\"%s\" touches %s\n", substr(h, 1, 12), day, subj, out
      }
      BEGIN { k = split(ENVIRON["OG_FILES"], f, "\n"); for (i = 1; i <= k; i++) want[f[i]] = 1 }
      /^\001/ {
        flush()
        rest = substr($0, 2)
        h = rest; sub(/ .*/, "", h); rest = substr(rest, length(h) + 2)
        t = rest; sub(/ .*/, "", t); subj = substr(rest, length(t) + 2)
        gsub(/\t/, " ", subj)
        d = int(t / 86400)
        isfix = (tolower(subj) ~ /^(hot)?fix(\([^)]*\))?!?:( |$)/) && d >= lday && d <= last && d <= asof
        day = d; n = 0; delete seen
        next
      }
      $0 != "" && ($0 in want) && !($0 in seen) { seen[$0] = 1; hit[++n] = $0 }
      END { flush() }
    ' | while IFS=$'\t' read -r h hday line; do
          printf '%s on %s %s\n' "$h" "$(og_date "$hday")" "$line"
        done)

  if [ -n "$findings" ]; then
    [ "$ASOF_DAY" -lt "$last" ] && findings="$findings; window open until $(og_date "$last")"
    printf '%s\t%s\t%s %s\t%s\n' "$slug" "$kinds" "${landing:0:12}" "$ldate" "$findings"
  elif [ "$ASOF_DAY" -lt "$last" ]; then
    printf '%s\topen\t%s %s\tnothing by %s; window closes %s\n' "$slug" "${landing:0:12}" "$ldate" "$ASOF" "$(og_date "$last")"
  else
    printf '%s\tclean\t%s %s\tno revert and no fix commit on its %s file(s) %s..%s\n' "$slug" "${landing:0:12}" "$ldate" "$nfiles" "$ldate" "$(og_date "$last")"
  fi
}

if [ -n "$SLUG" ]; then
  og_task "$SLUG"
else
  # Every close-out ever added on the first-parent line, so a task whose revert deleted its
  # close-out is still listed. One that landed after --as-of is left out: it was not closed then.
  g log --first-parent --diff-filter=A --format= --name-only "$TIP" -- .sparkle/completed/ |
    sed -n 's|^\.sparkle/completed/\(.*\)-closeout\.md$|\1|p' |
    grep -vE -- '-phase[0-9]+$' | sort -u |
    while IFS= read -r s; do
      [[ "$s" =~ ^[a-z0-9][a-z0-9-]*$ ]] || continue
      og_task "$s"
    done | awk -F'\t' '$2 != "not-closed"'
fi
exit 0
