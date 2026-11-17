#!/usr/bin/env bash
# The plan view: where every task in Scout's graph stands (ROADMAP.md Phases 89, 97).
#
# Reads a roadmap feature file's `tasks:` list and says, for each task, whether
# it is done, in progress, ready to start, or blocked. Git answers it; nothing
# records it:
#
#   done         its close-out document, .sparkle/completed/<slug>-closeout.md, is on
#                <ref>. That is what /sparkle:close writes when the task lands. The name
#                is matched exactly: a prefix match would count `login` done the moment
#                `login-form` closed out. Done wins over a branch that lingers.
#   in-progress  not done, and a <type>/<slug> branch exists, local or on origin (a
#                remote-tracking ref: this script does not fetch; the caller's discovery
#                step has). The types are scripts/lib/task-branch.sh's (tb_find); a branch
#                with any other prefix is not looked at. Local before origin. A slug on
#                two types' branches (feat/x and fix/x) is exit 2, naming both: never a
#                silent pick.
#   closed       not done, a branch exists, and the branch tip holds the task's close-out
#                document: /sparkle:close has run and opened the task's pull request, and
#                the work waits only on that PR's merge ("closed, PR open"). It is not done,
#                so a task it blocks stays blocked until the merge lands the close-out on
#                <ref>. Git only: no gh call is needed to say it. When close routes its
#                close-out to the admin branch instead (a split setup), the task branch
#                has none and the row stays in-progress at step close.
#   ready        not done, no branch, and every task in its blocked_by is done.
#   blocked      not done, no branch, and some task in its blocked_by is not done.
#
# For an in-progress or closed task it also says who owns it and which step it is at.
#
#   owner  the author of the branch's latest commit that is not on <base>
#          (context/discovery.md § Owner Attribution), shown by its git author name.
#          A branch with no commits of its own shows the tip author and, when --base
#          was given, says "(no branch commits yet)". Without --base there is nothing
#          to count from, so it says nothing.
#   step   the command to run next, worked out from what is on the branch tip. The
#          first word is always the command; the rest says why. First rule that
#          matches wins:
#            a task that keeps spec
#              spec                         no task file, or no phase that is not
#                                           the template's placeholder
#              spec                         an open design (## Design Decisions) and
#                                           no .sparkle/design/<slug>-* document (one
#                                           a longer slug in the graph prefixes,
#                                           <slug>-form-*, is that task's): run the
#                                           spec command again, it resumes at the
#                                           options stage
#              build missing-evidence <n>   phase n is ticked with no Trust Ledger block
#              build gate <n>               phase n's phase_gate is not answered
#              build changes-requested <n>  phase n's gate answer was no
#              build phase <n>/<total>      phase n is the first not built
#              verify                       no .sparkle/reflection/<slug>-capture.md
#                                           (verify writes it last, once it passed or
#                                           was dropped with a reason)
#              close                        otherwise
#            a task that keeps spec and drops build (a design question: a decision, no code)
#              spec                         no .sparkle/design/<slug>-* document yet
#                                           (same ownership rule as above)
#              verify                       a document, and verify not dropped, no capture
#              close                        otherwise
#            a task that drops spec
#              build                        no commit in <base>..<branch> touches
#                                           anything outside .sparkle/
#              verify                       no capture
#              close                        otherwise
#          The phase rules read the task file with scripts/lib/task-phases.awk, the
#          parser scripts/phase-approval-check.sh uses, so the step named here and the
#          gate that command runs agree.
#
# Every step word printed is the name of a command that exists: spec, build, verify, close.
# A step the task dropped (its `dropped:` list in the graph, ROADMAP.md Phase 100) is never
# the next step: with `build` dropped the phase rules are skipped, and with `verify` dropped
# a task that has finished building is at close. The rest of the list is not read here;
# scripts/scout-graph-check.sh is what checks it. Whether `spec` is dropped picks which rule
# list applies (the graph has no route field since Phase 100).
#
# For a done task it also says how the task was done, from its close-out on <ref>:
#
#   model   the close-out's `- Models:` line (most tokens first)
#   tokens  the first number on its `- Tokens used:` line
#
# Both come from scripts/closeout-usage.sh, which /sparkle:close runs. A close-out
# written before those lines, or one that says `unknown`, shows -.
#
# With --checks, for an in-progress or closed task it also says what its pull request's checks say
# (ROADMAP.md Phase 93). Two calls: `gh pr view <branch> --json number,state` finds the
# PR, then `gh pr checks <number> --json name,bucket` reads it
# (https://cli.github.com/manual/gh_pr_checks: each check's bucket is pass, fail,
# pending, skipping or cancel). The PR is found first because, for a branch with no open
# PR, gh falls back to the newest closed or merged one (its finder sorts OPEN first and
# takes the first match: pkg/cmd/pr/shared/finder.go, findForRefs, cli/cli v2.86.0), and
# that PR's old checks are not this task's. Only an OPEN PR is read. Read-only, and never
# a gate:
#
#   passing             at least one check passed and none failed, was cancelled or is
#                       still running. A skipped check counts for nothing either way:
#                       GitHub counts `skipped` as a successful status (docs.github.com,
#                       "Troubleshooting required status checks"), so it never makes a
#                       row failing, but it is not a pass either.
#   failing: <names>    some check failed or was cancelled, named in gh's order, a
#                       cancelled one marked "(cancelled)". Cancelled is failing because
#                       nothing proved the code passes and only a re-run clears it.
#   pending             none failed, and some check is still running or queued.
#   unknown — <why>     the state could not be read, so it is not claimed: gh is not
#                       installed, not logged in (gh's exit 4,
#                       https://cli.github.com/manual/gh_help_exit-codes), the PR has
#                       no checks, every check was skipped, gh gave a bucket this script
#                       does not know, or gh failed (offline, say), with its first line.
#   -                   no pull request to read: the repository has no remote, gh
#                       finds no PR for the branch, or the one it finds is closed or
#                       merged. Not unknown, because a branch with
#                       no PR yet is the ordinary state of most in-progress tasks, and
#                       a row of warnings for it would be noise. Also every row without
#                       --checks, and every row that is not in progress.
#
# --checks is opt-in because it goes to the network, twice per in-progress task. Only
# /sparkle:go asks for it; the other callers (discovery runs in every command's
# preflight) stay offline and as fast as before.
#
# Fails closed: only gh's own buckets make `passing`, never an error or silence. gh
# is looked up on PATH, so a test puts a stub `gh` first on PATH. The call runs with
# prompts off and stdin closed, so it cannot stop to ask a question.
#
# With --outcomes --as-of <YYYY-MM-DD>, a done row also says what git recorded after the task
# merged (ROADMAP.md Phase 22), from ONE scripts/outcome-git.sh run over <ref> for every closed
# task: was one of its commits reverted, or did a fix commit touch its files, within 14 days of
# its merge, judged against the date passed. This script never reads the clock. The value is
# outcome-git.sh's result, " — ", then its detail, word for word:
#
#   reverted — <detail>          a later commit reverts one of the task's commits; the detail
#                                names the revert and its date
#   refixed — <detail>           a later fix commit touches the task's files; the detail names
#                                the commit, its date, its subject and the files
#   reverted,refixed — <detail>  both, findings oldest first
#   clean — <detail>             neither, and the window has closed. Git recorded nothing; that
#                                is not proof the work was right
#   open — <detail>              nothing yet, but the window has not closed by --as-of: never
#                                read as clean
#   unknown — <why>              the task cannot be tied to its code (split routing, a
#                                fast-forward or a rebase merge), or outcome-git.sh gave no
#                                line for it
#   not-closed — <why>           its close-out landed after --as-of (asked with --slug, the one
#                                case the full run leaves out)
#   -                            every row without --outcomes, and every row whose task
#                                never closed
#
# A row that is not done shows an outcome too when its task did close once: reverting a
# task's merge deletes its close-out, so the row reads ready or blocked again, and
# `reverted — ...` in this column is why.
#
# --outcomes is opt-in, like --checks: only /sparkle:go asks for it, so every other caller's
# rows are as before. It stays offline (git only). --outcomes without --as-of, --as-of without
# --outcomes, and an --as-of outcome-git.sh refuses all exit 2.
#
# Usage:
#   scout-ready.sh [--root <dir>] [--ref <git-ref>] [--base <git-ref>] [--checks]
#                  [--outcomes --as-of <YYYY-MM-DD>] <graph-file>
#     --root <dir>   the repository (default: git top level of the current directory)
#     --ref <ref>    where close-out documents are read from (default: HEAD). Callers
#                    pass the metadata branch, since that is where completed state lives.
#     --base <ref>   what a branch's own commits are counted from, for its owner and the
#                    change check for a task that drops spec (default: --ref). Callers pass
#                    origin/<pr_target>; when that is the metadata branch, --ref covers it.
#     --checks       fill the checks column of in-progress rows from gh (above)
#     --outcomes     fill the outcome column of done rows from scripts/outcome-git.sh (above)
#     --as-of <date> the date --outcomes judges the window against; required with it
#
# Output, tab-separated, one line per task in file order:
#   <slug>  done|in-progress|ready|blocked  entry  <blocked-by slugs not done, or ->
#           <branch or ->  <owner or ->  <step or ->  <model or ->  <tokens or ->
#           <dropped steps, comma-separated, or ->  <checks, or ->  <outcome, or ->
# entry is the command that starts the task: `spec` when the task keeps spec, `build` when
# it drops it. (This column held the graph's `route`, fast or full, before Phase 100.)
# Columns are only ever appended, so a reader of the first ones keeps working.
# then one line:
#   next  <slug of the first ready task, or ->
# An in-progress or closed task is never `next`: somebody has started it.
# then, for the ready tasks that can be built at the same time, one line per group:
#   together  <slug,slug,...>
# The rule: ready tasks are already unordered (each one's blocked_by is all done), so two of them
# can run together when their `files` lists share no file. Groups are built in file order: a task
# joins the first group none of whose members it shares a file with, else starts a new group. Only
# a group of two or more is printed. A task with no `files` shares nothing, so it joins the first
# group. It is a hint for anyone who runs builders in parallel; it never blocks, and running one
# task at a time is always allowed.
# then, for each closed task (its pull request is open) that has dependents not yet done, one line:
#   merge  <slug>  unblocks <slug,slug,...>
# What to merge first. A dependent is a task not done whose own `blocked_by` names the closed one.
# The closed task with the most dependents comes first; two with the same count stay in graph file
# order, and a task's dependents are listed in file order. A closed task nothing waits on gets no
# line, and no other state does: an in-progress, ready, blocked or done task never gets one.
# /sparkle:go and /sparkle:close paste these lines, so both say the same thing. The lines come
# last, after any `together` lines.
#
# The graph's `max_parallel: N` (scripts/scout-graph-check.sh's `parallel` check; absent, or not a positive
# whole number, reads as 1) caps the tasks in flight: the in-progress rows count against it (a
# `closed` row does not: it waits on a merge, nobody is building it). A group never has more than
# N minus the in-progress count, so a `together` line is printed only when that leaves room for
# two or more, and at N = 1 never. A group that is full takes no more members, and a task that
# does not fit starts the next group.
#
# What counts as sharing a file: the same path in both `files` lists, or both lists holding a
# dependency manifest or lockfile (the Manifest and Lockfiles columns of
# context/licence-sbom-tools.md's table, in any folder), or both holding a path under a
# `migrations` folder (any case). Two such tasks change the same dependency graph or take the
# same next migration number, whatever the paths say, so neither the `together` grouping nor
# the warning below treats them as apart.
#
# Advisory, on stderr: one `warning:` line for each pair of tasks not yet done that share a
# file in the sense above and that no `blocked_by` chain orders, so two sessions could run them
# at once and collide at merge. It names both tasks and the shared files (a manifest or a
# migrations file is named as `[any dependency manifest or lockfile]` or
# `[any file under a migrations folder]`). Never a block: the rows and the exit code do not
# change.
#
# A query, not a gate: it does not validate the graph (scripts/scout-graph-check.sh
# does that). Exit 0 = answered, 2 = usage/error.

set -uo pipefail

die() { printf 'scout-ready: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT=""; REF="HEAD"; BASE=""; BASE_GIVEN=0; GRAPH=""; CHECKS=0; OUTCOMES=0; ASOF=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root) [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --ref)  [ $# -ge 2 ] || die "--ref requires a git ref"; REF="$2"; shift 2 ;;
    --base) [ $# -ge 2 ] || die "--base requires a git ref"; BASE="$2"; BASE_GIVEN=1; shift 2 ;;
    --checks) CHECKS=1; shift ;;
    --outcomes) OUTCOMES=1; shift ;;
    --as-of) [ $# -ge 2 ] || die "--as-of requires a date"; ASOF="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the flags are --root, --ref, --base, --checks, --outcomes and --as-of" ;;
    *) [ -z "$GRAPH" ] || die "one graph file only"; GRAPH="$1"; shift ;;
  esac
done
[ -n "$GRAPH" ] || die "usage: scout-ready.sh [--root <dir>] [--ref <git-ref>] [--base <git-ref>] [--checks] [--outcomes --as-of <YYYY-MM-DD>] <graph-file>"
if [ "$OUTCOMES" = 1 ] && [ -z "$ASOF" ]; then die "--outcomes needs --as-of <YYYY-MM-DD>: the window is judged against the date you pass, never the clock"; fi
if [ "$OUTCOMES" = 0 ] && [ -n "$ASOF" ]; then die "--as-of is read only with --outcomes"; fi
[ -f "$GRAPH" ] || die "graph file not found: $GRAPH"
if [ -z "$ROOT" ]; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"
fi
git -C "$ROOT" rev-parse --verify --quiet "$REF^{commit}" >/dev/null || die "not a commit in $ROOT: $REF"
[ -n "$BASE" ] || BASE="$REF"
git -C "$ROOT" rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || die "not a commit in $ROOT: $BASE"
# shellcheck source=lib/task-branch.sh
. "$SCRIPT_DIR/lib/task-branch.sh"
tb_load || die "$TB_WHY"

declare -A VAL
N=0
# MAXPAR: how many tasks may run at once, from the graph's `max_parallel:`. Absent, or anything
# but a positive whole number (the gate's `parallel` check fails it), reads as 1: this script is a query, and
# when the limit is unclear the safe answer is one task at a time. The first line wins.
MAXPAR=1; MAXPAR_SEEN=0
while IFS=$'\t' read -r kind a b c d; do
  case "$kind" in
    NOFM) die "no frontmatter in $GRAPH" ;;
    BAD)  die "cannot read line $a of $GRAPH — run scripts/scout-graph-check.sh" ;;
    F)    [ "$a" -gt "$N" ] && N="$a"; VAL[$a:$c]="$d" ;;
    MP)   if [ "$MAXPAR_SEEN" = 0 ]; then
            MAXPAR_SEEN=1
            [[ "$b" =~ ^[1-9][0-9]*$ ]] && MAXPAR="$b"
          fi ;;
  esac
done < <(awk -f "$SCRIPT_DIR/lib/scout-graph-parse.awk" "$GRAPH")
[ "$N" -gt 0 ] || die "no tasks in $GRAPH"

# Close-out documents on REF, as bare file names.
declare -A DONE
completed=$(git -C "$ROOT" ls-tree --name-only "$REF" .sparkle/completed/ 2>/dev/null | sed 's#.*/##')
for ((i = 1; i <= N; i++)); do
  s="${VAL[$i:slug]:-}"
  [ -n "$s" ] || continue
  while IFS= read -r name; do
    # shellcheck disable=SC1081,SC1069  # DONE is the array declared above, not the loop keyword
    [ "$name" = "$s-closeout.md" ] && DONE[$s]=1
  done <<< "$completed"
done

# Outcomes (--outcomes): one scripts/outcome-git.sh run over REF answers for every closed task.
# Its exit 2 (a date it refuses, say) is this script's usage error too.
declare -A OUTCOME
if [ "$OUTCOMES" = 1 ]; then
  og_out=$(bash "$SCRIPT_DIR/outcome-git.sh" --root "$ROOT" --ref "$REF" --as-of "$ASOF" 2>&1) \
    || die "$(printf '%s\n' "$og_out" | tail -n 1)"
  while IFS=$'\t' read -r o_slug o_res _ o_det; do
    [ -n "$o_slug" ] && [ -n "$o_res" ] && OUTCOME[$o_slug]="$o_res — $o_det"
  done <<< "$og_out"
fi

# outcome_of <slug> [done] — the row's outcome column, one of the values in the header. Any
# row the full run has a line for shows it: a task whose merge was reverted lost its close-out,
# so its row is ready or blocked again, and the outcome is why. A done task the full run left
# out is asked about by itself, which says why; any other row is -.
outcome_of() {
  local line res det
  [ "$OUTCOMES" = 1 ] || { printf -- '-'; return; }
  if [ -n "${OUTCOME[$1]+x}" ]; then printf '%s' "${OUTCOME[$1]}"; return; fi
  [ "${2:-}" = "done" ] || { printf -- '-'; return; }
  line=$(bash "$SCRIPT_DIR/outcome-git.sh" --root "$ROOT" --ref "$REF" --as-of "$ASOF" --slug "$1" 2>/dev/null)
  IFS=$'\t' read -r _ res _ det <<< "$line"
  if [ -n "$res" ]; then printf '%s — %s' "$res" "$det"; else printf 'unknown — outcome-git.sh gave no line for it'; fi
}

# show_at <ref> <path> — the file's text at <ref>; exit 1 when it is not there.
# Not `git show <ref>:<path>`: Git Bash rewrites an argument shaped like
# `fix/x:.sparkle/y` as a Windows path list, and git then finds no such revision.
show_at() {
  local oid
  oid=$(git -C "$ROOT" ls-tree "$1" -- "$2" 2>/dev/null | awk '$2 == "blob" { print $3 }')
  [ -n "$oid" ] && git -C "$ROOT" cat-file blob "$oid"
}

# dropped_of <task-index> — the names of the steps the task drops, comma-separated, or -.
# The graph's `dropped:` value is `[step: reason; step: reason]`; only the names are wanted.
dropped_of() {
  local v="${VAL[$1:dropped]:-}" entry out="" name
  local -a parts=()
  v="${v#[}"; v="${v%]}"
  IFS=';' read -r -a parts <<< "$v"
  for entry in "${parts[@]}"; do
    name="${entry%%:*}"
    name="${name#"${name%%[![:space:]]*}"}"; name="${name%"${name##*[![:space:]]}"}"
    [ -n "$name" ] && out="${out:+$out,}$name"
  done
  printf '%s' "${out:--}"
}

# is_dropped <csv> <step> — whether <step> is among the comma-separated names.
is_dropped() { case ",$1," in *",$2,"*) return 0 ;; esac; return 1; }

# branch_of <slug> — the task's branch, as a short ref name (`fix/x`, or `origin/fix/x` when it
# is only on origin), or nothing. Exit 2, the reason on stderr, when two types hold the slug.
branch_of() {
  local b rc
  b=$(tb_find "$ROOT" "$1"); rc=$?
  [ "$rc" -le 1 ] || return 2
  printf '%s' "$b"
}

# owner_of <branch>
owner_of() {
  local line note=""
  line=$(git -C "$ROOT" log -1 --format='%ae|%an' "$BASE..$1" 2>/dev/null)
  if [ -z "$line" ]; then
    line=$(git -C "$ROOT" log -1 --format='%ae|%an' "$1")
    # Without --base the base is the ref itself, so every branch would read as having no commits.
    [ "$BASE_GIVEN" -eq 0 ] || note=" (no branch commits yet)"
  fi
  printf '%s%s' "${line#*|}" "$note"
}

# longer_slugs <slug> <branch> — the other task slugs that start with "<slug>-", space-separated:
# the graph's, and every .sparkle/tasks/<name>.md on <branch> (another feature's task, BUG-444).
longer_slugs() {
  local j out="" name
  for ((j = 1; j <= N; j++)); do
    case "${VAL[$j:slug]:-}" in "$1"-?*) out="$out ${VAL[$j:slug]}" ;; esac
  done
  while IFS= read -r name; do
    name="${name##*/}"; name="${name%.md}"
    case "$name" in "$1"-?*) out="$out $name" ;; esac
  done < <(git -C "$ROOT" ls-tree --name-only "$2" .sparkle/tasks/ 2>/dev/null)
  printf '%s' "${out# }"
}

# has_design_doc <slug> <branch> — whether <branch> holds a .sparkle/design/<slug>-* document.
# A design file is <slug>-*, and the longest task slug that prefixes its name owns it
# (context/slug-rules.md § Journey and design files): login-form-sso-architecture.md is login-form's,
# never login's (bug hunt 2026-11-06, BUG-203).
has_design_doc() {
  git -C "$ROOT" ls-tree --name-only "$2" .sparkle/design/ 2>/dev/null \
    | sed 's#.*/##' | awk -v p="$1-" -v others="$(longer_slugs "$1" "$2")" '
        BEGIN { n = split(others, o, " ") }
        index($0, p) == 1 {
          mine = 1
          for (i = 1; i <= n; i++) if (o[i] != "" && index($0, o[i] "-") == 1) mine = 0
          if (mine) f = 1
        }
        END { exit (f ? 0 : 1) }'
}

# step_of <slug> <entry> <branch> <dropped> — the rules are in the header, in the same order.
step_of() {
  local s="$1" entry="$2" b="$3" dropped="${4:--}"
  if [ "$entry" = build ]; then
    if [ -z "$(git -C "$ROOT" log --format= --name-only "$BASE..$b" -- . ':(exclude).sparkle' 2>/dev/null)" ]; then
      printf 'build'; return
    fi
  elif is_dropped "$dropped" build; then
    # A design question: it keeps spec and close, and the decision is the work.
    if ! has_design_doc "$s" "$b"; then printf 'spec'; return; fi
  else
    local task kind a c d n real=0 design=0 first_open=""
    local -a order=()
    local -A ticked=() block=() verdict=()
    task=$(show_at "$b" ".sparkle/tasks/$s.md") || { printf 'spec'; return; }
    while IFS=$'\t' read -r kind a c d; do
      case "$kind" in
        P) order+=("$a"); ticked[$a]="$c"; [ "$d" = 1 ] || real=1 ;;
        B) block[$a]=1 ;;
        V) verdict[$a]="$c" ;;
        D) design=1 ;;
      esac
    done < <(printf '%s\n' "$task" | awk -f "$SCRIPT_DIR/lib/task-phases.awk")
    [ "$real" = 1 ] || { printf 'spec'; return; }
    # An open design with no design document: the spec command resumes at the options stage.
    if [ "$design" = 1 ] && ! has_design_doc "$s" "$b"; then printf 'spec'; return; fi
    for n in "${order[@]}"; do
      if [ "${ticked[$n]}" = 1 ]; then
        if [ -z "${block[$n]+x}" ]; then printf 'build missing-evidence %s' "$n"; return; fi
        case "${verdict[$n]-}" in
          approved) ;;
          changes-requested) printf 'build changes-requested %s' "$n"; return ;;
          *) printf 'build gate %s' "$n"; return ;;
        esac
      elif [ -z "$first_open" ]; then
        first_open="$n"
      fi
    done
    [ -z "$first_open" ] || { printf 'build phase %s/%s' "$first_open" "${#order[@]}"; return; }
  fi
  if is_dropped "$dropped" verify || [ -n "$(git -C "$ROOT" ls-tree --name-only "$b" -- ".sparkle/reflection/$s-capture.md" 2>/dev/null)" ]; then
    printf 'close'
  else
    printf 'verify'
  fi
}

# usage_of <slug> — "<model>\t<tokens>" from the task's close-out on REF, - for either
# the close-out does not give.
usage_of() {
  show_at "$REF" ".sparkle/completed/$1-closeout.md" | awk '
    { sub(/\r$/, "") }
    /^- Models: / && model == "" { model = substr($0, 11) }
    /^- Tokens used: / && tokens == "" { tokens = substr($0, 16); sub(/[^0-9].*$/, "", tokens) }
    END {
      if (model == "" || model == "unknown") model = "-"
      if (tokens == "") tokens = "-"
      printf "%s\t%s", model, tokens
    }'
}

# gh_ask <args>... — gh run in the repository with prompts off and stdin closed, so it
# cannot stop to ask a question; stdout and stderr together.
gh_ask() {
  (cd "$ROOT" && GH_PROMPT_DISABLED=1 GH_NO_UPDATE_NOTIFIER=1 gh "$@" </dev/null 2>&1)
}

# checks_of <branch> — the PR's check state for <branch>, one of the values in the header.
checks_of() {
  local b="${1#origin/}" out rc
  [ "$CHECKS" = 1 ] || { printf -- '-'; return; }
  [ -n "$(git -C "$ROOT" remote 2>/dev/null)" ] || { printf -- '-'; return; }
  command -v gh >/dev/null 2>&1 || { printf 'unknown — gh not found'; return; }
  # The PR first: its number when it is open, its state when it is not. A closed or merged
  # PR is not this task's, so it shows - and its checks are never read.
  out=$(gh_ask pr view "$b" --json number,state --jq 'if .state == "OPEN" then .number else .state end')
  rc=$?
  case "$out" in CLOSED|MERGED) printf -- '-'; return ;; esac
  if [ "$rc" = 0 ] && printf '%s' "$out" | grep -Eq '^[0-9]+$'; then
    # gh's rows are "<bucket><tab><name>", which no message of its own looks like, so the
    # exit code is not relied on when rows came back.
    out=$(gh_ask pr checks "$out" --json name,bucket --jq '.[] | [.bucket, .name] | @tsv')
    rc=$?
  fi
  if printf '%s\n' "$out" | grep -Eq $'^[a-z]+\t'; then
    printf '%s\n' "$out" | awk -F'\t' '
      !/^[a-z]+\t/ { next }
      {
        b = $1; n = $2
        if (b == "fail" || b == "cancel") {
          if (b == "cancel") n = n " (cancelled)"
          if (!(n in seen)) { seen[n] = 1; failed = failed (failed == "" ? "" : ", ") n }
        }
        else if (b == "pending") pending = 1
        else if (b == "pass") passed = 1
        else if (b != "skipping" && odd == "") odd = b
      }
      END {
        if (failed != "") printf "failing: %s", failed
        else if (odd != "") printf "unknown — gh gave a bucket this script does not know: %s", odd
        else if (pending) printf "pending"
        else if (passed) printf "passing"
        else printf "unknown — every check was skipped"
      }'
    return
  fi
  case "$out" in
    *"no pull requests found"*) printf -- '-'; return ;;
    *"no checks reported"*) printf 'unknown — no checks reported'; return ;;
  esac
  if [ "$rc" = 4 ]; then printf 'unknown — gh not logged in'; return; fi
  if [ "$rc" = 0 ] && [ -z "$out" ]; then printf 'unknown — no checks reported'; return; fi
  out=$(printf '%s\n' "$out" | awk 'NF { print; exit }' | tr '\t\r' '  ' | cut -c1-80)
  printf 'unknown — gh failed (exit %s)%s' "$rc" "${out:+: $out}"
}

next="-"
READY=()
CLOSED=()
INPROG=0
for ((i = 1; i <= N; i++)); do
  s="${VAL[$i:slug]:-task-$i}"
  dropped=$(dropped_of "$i")
  if is_dropped "$dropped" spec; then entry=build; else entry=spec; fi
  outcome=$(outcome_of "$s" "${DONE[$s]+done}")
  if [ -n "${DONE[$s]+x}" ]; then
    printf '%s\tdone\t%s\t-\t-\t-\t-\t%s\t%s\t-\t%s\n' "$s" "$entry" "$(usage_of "$s")" "$dropped" "$outcome"
    continue
  fi
  waiting=""
  deps="${VAL[$i:blocked_by]:-[]}"
  deps="${deps#[}"; deps="${deps%]}"
  IFS=',' read -r -a dep_list <<< "$deps"
  for dep in "${dep_list[@]}"; do
    dep="${dep#"${dep%%[![:space:]]*}"}"; dep="${dep%"${dep##*[![:space:]]}"}"
    # One pair of matching quotes off, as scout-graph-check.sh's list_items (BUG-201).
    case "$dep" in \"*\"|\'*\') dep="${dep#?}"; dep="${dep%?}" ;; esac
    [ -n "$dep" ] || continue
    [ -n "${DONE[$dep]+x}" ] || waiting="${waiting:+$waiting,}$dep"
  done
  branch=$(branch_of "$s") || exit 2
  if [ -n "$branch" ] && show_at "$branch" ".sparkle/completed/$s-closeout.md" >/dev/null; then
    CLOSED+=("$i")
    printf '%s\tclosed\t%s\t%s\t%s\t%s\t-\t-\t-\t%s\t%s\t%s\n' "$s" "$entry" "${waiting:--}" \
      "$branch" "$(owner_of "$branch")" "$dropped" "$(checks_of "$branch")" "$outcome"
  elif [ -n "$branch" ]; then
    INPROG=$((INPROG + 1))
    printf '%s\tin-progress\t%s\t%s\t%s\t%s\t%s\t-\t-\t%s\t%s\t%s\n' "$s" "$entry" "${waiting:--}" \
      "$branch" "$(owner_of "$branch")" "$(step_of "$s" "$entry" "$branch" "$dropped")" "$dropped" \
      "$(checks_of "$branch")" "$outcome"
  elif [ -z "$waiting" ]; then
    printf '%s\tready\t%s\t-\t-\t-\t-\t-\t-\t%s\t-\t%s\n' "$s" "$entry" "$dropped" "$outcome"
    [ "$next" = "-" ] && next="$s"
    READY+=("$i")
  else
    printf '%s\tblocked\t%s\t%s\t-\t-\t-\t-\t-\t%s\t-\t%s\n' "$s" "$entry" "$waiting" "$dropped" "$outcome"
  fi
done
printf 'next\t%s\n' "$next"

# --- file-overlap warning (advisory, stderr) ---------------------------------
# list_of <inline [a, b] list> — one item per line, outer quotes and blanks off.
list_of() {
  local v="${1#[}" item
  v="${v%]}"
  while IFS= read -r item; do
    item="${item#"${item%%[![:space:]]*}"}"; item="${item%"${item##*[![:space:]]}"}"
    case "$item" in \"*\"|\'*\') item="${item#?}"; item="${item%?}" ;; esac
    # scout-measure.sh takes a leading ./ off, so ./x.md and x.md are one file (BUG-446).
    while [[ "$item" == ./* ]]; do item="${item#./}"; done
    [ -n "$item" ] && printf '%s\n' "$item"
  done < <(printf '%s\n' "$v" | tr ',' '\n')
  return 0
}

# is_manifest <lower-case file name> — whether it is a dependency manifest or a lockfile: the
# Manifest and Lockfiles columns of context/licence-sbom-tools.md's table (tests/scripts/scout-ready.test.sh
# reads that table and checks every name in it is here). A `*` in the table is any run of characters.
is_manifest() {
  case "$1" in
    package.json|package-lock.json|npm-shrinkwrap.json|yarn.lock|pnpm-lock.yaml) return 0 ;;
    pyproject.toml|requirements.txt|setup.py|poetry.lock|uv.lock|pdm.lock) return 0 ;;
    go.mod|go.sum|cargo.toml|cargo.lock|pom.xml|build.gradle|gradle.lockfile) return 0 ;;
    gemfile|gemfile.lock|composer.json|composer.lock|bun.lock|bun.lockb) return 0 ;;
    *.sln|*.slnx|*.csproj|*.fsproj|*.vbproj|packages.config) return 0 ;;
    directory.packages.props|directory.build.props|directory.build.targets) return 0 ;;
    packages.lock.json|packages.*.lock.json) return 0 ;;
  esac
  return 1
}

# share_keys <inline [a, b] list> — what a task claims, one per line: each of its paths, and a
# stand-in for each kind of file two tasks cannot both change though their paths differ. Two tasks
# that both list a dependency manifest or lockfile (each rewrites the same dependency graph and
# its lockfile) or a file under a migrations folder (each takes the next number or timestamp)
# get the same stand-in, so they count as sharing a file. The folder name is matched in any case:
# EF Core's is `Migrations`.
MANIFEST_KEY='[any dependency manifest or lockfile]'
MIGRATIONS_KEY='[any file under a migrations folder]'
share_keys() {
  local f lc
  while IFS= read -r f; do
    printf '%s\n' "$f"
    lc="${f,,}"
    is_manifest "${lc##*/}" && printf '%s\n' "$MANIFEST_KEY"
    case "/$lc" in */migrations/*) printf '%s\n' "$MIGRATIONS_KEY" ;; esac
  done < <(list_of "$1")
  return 0
}
declare -A IDX
for ((i = 1; i <= N; i++)); do IDX[${VAL[$i:slug]:-task-$i}]=$i; done
# reaches <from-index> <to-slug> — 0 when <to-slug> is in <from>'s blocked_by chain, at any depth.
reaches() {
  local seen=" $1 " queue="$1" cur dep k
  while [ -n "$queue" ]; do
    cur="${queue%% *}"; queue="${queue#"$cur"}"; queue="${queue# }"
    while IFS= read -r dep; do
      [ "$dep" = "$2" ] && return 0
      k="${IDX[$dep]:-}"
      [ -n "$k" ] || continue
      case "$seen" in *" $k "*) continue ;; esac
      seen="$seen$k "; queue="${queue:+$queue }$k"
    done < <(list_of "${VAL[$cur:blocked_by]:-[]}")
  done
  return 1
}
for ((i = 1; i <= N; i++)); do
  si="${VAL[$i:slug]:-task-$i}"
  [ -n "${DONE[$si]+x}" ] && continue
  for ((j = i + 1; j <= N; j++)); do
    sj="${VAL[$j:slug]:-task-$j}"
    [ -n "${DONE[$sj]+x}" ] && continue
    shared=$(comm -12 <(share_keys "${VAL[$i:files]:-[]}" | sort -u) <(share_keys "${VAL[$j:files]:-[]}" | sort -u) | paste -sd, -)
    [ -n "$shared" ] || continue
    reaches "$i" "$sj" && continue
    reaches "$j" "$si" && continue
    printf 'scout-ready: warning: %s and %s share %s and no blocked_by orders them; run one after the other, or they collide when merged\n' "$si" "$sj" "${shared//,/, }" >&2
  done
done

# --- the ready tasks that can run together ----------------------------------
# Groups in file order; the rule is in the header.
GROUP_SLUGS=(); GROUP_FILES=(); GROUP_COUNT=()
# Room for new tasks: max_parallel minus what is already in progress (BUG-445).
ROOM=$(( MAXPAR - INPROG ))
for i in "${READY[@]}"; do
  [ "$ROOM" -ge 2 ] || break
  si="${VAL[$i:slug]:-task-$i}"
  my_files=$(share_keys "${VAL[$i:files]:-[]}" | sort -u)
  placed=0
  for g in "${!GROUP_SLUGS[@]}"; do
    # A group with ROOM members is full: nothing joins it.
    [ "${GROUP_COUNT[$g]}" -lt "$ROOM" ] || continue
    if [ -z "$(comm -12 <(printf '%s\n' "$my_files") <(printf '%s\n' "${GROUP_FILES[$g]}") | head -n 1)" ]; then
      GROUP_SLUGS[g]="${GROUP_SLUGS[$g]},$si"
      GROUP_COUNT[g]=$(( GROUP_COUNT[g] + 1 ))
      GROUP_FILES[g]=$(printf '%s\n%s\n' "${GROUP_FILES[$g]}" "$my_files" | sed '/^$/d' | sort -u)
      placed=1; break
    fi
  done
  if [ "$placed" = 0 ]; then GROUP_SLUGS+=("$si"); GROUP_FILES+=("$my_files"); GROUP_COUNT+=(1); fi
done
for g in "${!GROUP_SLUGS[@]}"; do
  case "${GROUP_SLUGS[$g]}" in *,*) printf 'together\t%s\n' "${GROUP_SLUGS[$g]}" ;; esac
done

# --- what to merge first ----------------------------------------------------
# One row per closed task that something waits on: the count, its file position, its slug and its
# dependents. The sort puts the most dependents first and keeps file order among equals.
MERGE_ROWS=""
for i in "${CLOSED[@]}"; do
  si="${VAL[$i:slug]:-task-$i}"
  waiting_on_si=""; count=0
  for ((j = 1; j <= N; j++)); do
    sj="${VAL[$j:slug]:-task-$j}"
    [ -z "${DONE[$sj]+x}" ] || continue
    while IFS= read -r dep; do
      if [ "$dep" = "$si" ]; then waiting_on_si="${waiting_on_si:+$waiting_on_si,}$sj"; count=$((count + 1)); break; fi
    done < <(list_of "${VAL[$j:blocked_by]:-[]}")
  done
  [ "$count" -gt 0 ] || continue
  MERGE_ROWS="${MERGE_ROWS}${count}"$'\t'"${i}"$'\t'"${si}"$'\t'"${waiting_on_si}"$'\n'
done
if [ -n "$MERGE_ROWS" ]; then
  printf '%s' "$MERGE_ROWS" | sort -t $'\t' -k1,1nr -k2,2n | awk -F'\t' '{ printf "merge\t%s\tunblocks %s\n", $3, $4 }'
fi
exit 0
