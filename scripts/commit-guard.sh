#!/usr/bin/env bash
# Deterministic commit-integrity gate for /sparkle:build's phase commit.
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. The /sparkle:build
# session (the whole of it, and the pass that runs for a task whose graph entry drops `spec`) runs
# this and obeys the exit code; it does not decide.
#
# Usage:
#   commit-guard.sh <worktree> [ref] [--expect <file-with-newline-list>] [--pending]
#     <worktree>        absolute path to the feature worktree
#     ref               commit to check (default HEAD)
#     --expect <file>   newline list of files the phase's subagents reported writing (C3)
#     --pending         <ref> is a commit hooks/task-commit-guard.sh built from the work tree for a
#                       `git commit` that has not run yet, so the work tree is not clean against
#                       HEAD by design. C1 then asks the stricter question: is <ref>'s tree the
#                       work tree exactly, as `git add -A` would stage it (untracked files
#                       included)? Every other check runs as without it. It turns no check off.
#
# There is deliberately NO override/skip flag: a gate the caller can self-waive is not a gate.
# That property is only real if every unusable argument is REJECTED rather than absorbed, so
# each of these exits 2 rather than running a weakened check (ROADMAP.md Phase 2):
#   * a flag in --expect's value position (`--expect --test-optional` once set EXPECT to the
#     flag, found no such file, skipped C3, and printed PASS — the self-waive the design forbids)
#   * --expect with no value at all
#   * an --expect manifest that does not exist (a relative path is read from <worktree>)
#   * an --expect manifest with a line that cannot be a repo path, such as a source file
#     passed by mistake
#   * a third positional argument (it used to silently replace the ref, so the guard checked a
#     commit the caller never named)
#
# Checks:
#   C1 clean-tree       no uncommitted changes to TRACKED files remain (else a tracked file was
#                       modified outside the phase commit). Untracked files are ignored on purpose:
#                       pre-existing operator scratch (?? entries) is not the phase's signal, and
#                       conflating it caused a 100% false-positive rate. C3 --expect still catches
#                       an expected-but-missing (forgotten git add) file.
#   C3 reported-present every --expect file appears in the commit
#   C5 no-session-link  the commit message carries no account-gated claude.ai/code/session_
#                       link (ROADMAP.md Phase 2). scripts/pr-body-guard.sh B2 already checks PR
#                       bodies for this; a commit message is more permanent -- baked into history
#                       rather than editable after the fact -- so it gets the same check. (C2 and
#                       C4 are deliberately not reused here: C2 was the removed test-presence
#                       check, see the note below; C4 is reserved in ROADMAP.md for the
#                       not-yet-built characterization check, so this is C5 to avoid a collision.)
#   C6 workers-dispatched  on a spec task's build (a task branch whose task file
#                       has an `## Implementation Roadmap` -- in the working tree, the commit or
#                       its first parent, so the phase cannot rename it away, BUG-275), the
#                       TDD, verifier, standards and
#                       adversarial agents each have a dispatch recorded for this item since
#                       the commit this one is built on, i.e. in this phase -- by
#                       hooks/dispatch-record.sh, not by anything the model writes. A background
#                       dispatch is recorded when its agent finishes (SubagentStop), so one that
#                       was launched and never finished fails, named as launched. On a task
#                       that drops `spec` (a task branch whose task file has no
#                       Implementation Roadmap, and whose entry in Scout's approved graph does
#                       not keep `spec`, or has no graph entry to read) the same agents are
#                       required for each quality step the task keeps; a step it dropped WITH A
#                       REASON is not demanded (ROADMAP.md Phase 100). The branch name is no
#                       proof of anything: every task is on <type>/<slug>. A task branch is
#                       one scripts/lib/task-branch.sh names (every type in Scout's closed set,
#                       not the admin branches), so C6-C10 run on fix/<slug> as on feat/<slug>.
#                       On a detached HEAD (INFO-3, fail closed): when task branches of exactly
#                       one task hold the commit, C6-C10 run as on that task's branch; when none
#                       or more than one do, the guard cannot tell which task it is and FAILS,
#                       saying to check out the task's branch.
#   C7 lenses-delivered  wherever C6 demands the standards agent and a standards dispatch is
#                       recorded in this phase, the LAST one carried every lens
#                       scripts/quality-lenses.sh lists as `load` for this commit's files, at
#                       the hash of the lens file on disk -- as hooks/dispatch-record.sh
#                       re-hashed it from the prompt that was sent (docs/quality-programme-design.md
#                       § The lenses are pasted). With no standards dispatch at all, C6 already refuses. The
#                       loader needs bash 4 (the rest of this guard runs under macOS's bash
#                       3.2); under an older `bash` on PATH it exits 2 and C7 FAILS, never passes.
#   C8 report-agrees    wherever C7 runs and a standards dispatch is recorded in this phase, the
#                       report hooks/dispatch-record.sh kept for the LAST one agrees with itself:
#                       scripts/standards-report-check.sh's rules SR1-SR10 (each lens's
#                       `Lens results:` value against the findings tagged with it, by the lens's
#                       mode; no finding under a lens the dispatch did not carry; a key for every
#                       carried lens and none other; strict finding headings; naming-glossary
#                       against glossary-lint.sh's RENAMEs). No report, or one that does not
#                       parse, FAILS (docs/quality-programme-design.md § The standards report is kept, and
#                       § The standards report check).
#   C9 rules-delivered  wherever C6 demands the TDD or the standards agent and a dispatch of it
#                       is recorded in this phase, the LAST one carried every agent rule
#                       scripts/agent-rules-select.sh selects now for this commit's files and
#                       task file, at the hash of the rule file on disk and marked `:ok` -- as
#                       hooks/dispatch-record.sh re-hashed it into the dispatch's `rules=` field
#                       (docs/quality-programme-design.md § Agent rules picked by a script, and
#                       § The rules a dispatch carried). It fails on a selected
#                       rule missing, a hash that differs, a rule marked `:altered`, a rule the
#                       standards dispatch carried that the selector does not select now (a stale
#                       paste; the TDD dispatch may carry extras, since the tests-first step selects from Scout's
#                       planned files for the whole task, a superset of one phase's), and a
#                       dispatch with no `rules=` field (no block at all; `rules=none`, the empty
#                       block, passes only when the selector selects nothing -- a project with no
#                       rules still pastes the empty block). A selector that refuses (exit 1: the
#                       index is missing or stale) or cannot run (exit 2) FAILS, naming the fix.
#   C10 tests-proven    wherever C6 demands the TDD agent (the task keeps `tests-first`), the test
#                       runs hooks/test-run-record.sh logged for this item in this phase (since
#                       the commit it is built on, as C6 counts) show a failing run before a
#                       passing one (RED, then GREEN), and the LAST run passed on the code this
#                       commit holds: its code hash (scripts/lib/code-hash.sh, `.sparkle/` left
#                       out) equals the commit's. A run by the TDD agent or by the session counts
#                       alike. No log, no run, no failing run before a passing one, a last run
#                       that failed, or a last pass on other code each FAIL. A task that dropped
#                       `tests-first` with a reason is not asked.
# Exit 0 = PASS, 1 = FAIL (prints offending files), 2 = usage/error.
#
# NOTE (2026-08-08, Marc): the prior C2 check ("any production file in the commit
# requires >=1 test file") was removed on purpose, not renumbered away. Sparkle
# trusts the TDD mandate and the quality engineering strategy
# (docs/quality-engineering-strategy.md) to keep tests paired with code, backed by
# a human watching the work rather than a script classifying file types. C1 and C3
# keep their original labels — there is deliberately no "C2" here now, so the gap
# in the numbering isn't mistaken for a bug.

set -o pipefail

WT=""; REF="HEAD"; EXPECT=""; wt_set=0; ref_set=0; PENDING=0
while [ $# -gt 0 ]; do
  case "$1" in
    --pending) PENDING=1 ;;
    --expect)
      # Never absorb the next argument blindly: a flag here is a caller trying to disable C3.
      case "${2:-}" in
        "") echo "commit-guard: --expect requires a file path" >&2; exit 2 ;;
        -*) echo "commit-guard: --expect requires a file path, got flag $2" >&2; exit 2 ;;
      esac
      EXPECT="$2"; shift ;;
    -*) echo "commit-guard: unknown flag $1" >&2; exit 2 ;;
    *)
      if [ "$wt_set" -eq 0 ]; then WT="$1"; wt_set=1
      elif [ "$ref_set" -eq 0 ]; then REF="$1"; ref_set=1
      else echo "commit-guard: unexpected extra argument: $1 (usage: <worktree> [ref] [--expect <file>] [--pending])" >&2; exit 2
      fi ;;
  esac
  shift
done
[ -z "$WT" ] && { echo "commit-guard: usage: commit-guard.sh <worktree> [ref] [--expect <file>] [--pending]" >&2; exit 2; }

# The graph lookup C6 uses, shared with scripts/step-dropped.sh (reads $WT and $REF).
# shellcheck source=lib/approved-graph.sh
. "$(dirname "$0")/lib/approved-graph.sh"
# The code hash C1 --pending and C10 compare.
# shellcheck source=lib/code-hash.sh
. "$(dirname "$0")/lib/code-hash.sh"

# Parent count first: it validates the ref (a bad one exits 2 here) AND decides how to read the
# commit. `git diff-tree <merge>` prints NOTHING for a merge commit, so every check downstream
# would see an empty file list — C3 would fail every --expect entry, or check nothing at all.
# Sparkle lands work through PR merges, so that is normal operation, not an edge case. For a
# merge, diff against the FIRST parent: the files the merge actually brought in. (`-m` is not
# the fix — it prints the union of the diffs against every parent, i.e. the other side's files
# too. The explicit two-tree diff is the one that answers "what did this commit land?".)
parents=$(git -C "$WT" rev-list --parents -n 1 "$REF" 2>/dev/null) || { echo "commit-guard: cannot read commit $REF in $WT" >&2; exit 2; }
[ -z "$parents" ] && { echo "commit-guard: cannot read commit $REF in $WT" >&2; exit 2; }
# One word is the commit itself; the rest are parents.
nparents=$(( $(printf '%s' "$parents" | wc -w) - 1 ))

# `-z`, and a temp file rather than a variable. git C-QUOTES any path carrying a non-ASCII
# byte — café.md comes back as the literal string "caf\303\251.md", the surrounding
# double quotes included — while the --expect manifest carries the raw UTF-8
# name, so C3 reported a file that IS in the commit as missing, on a gate with no override
# to escape through. `-z` emits raw NUL-terminated names, which also survives a path
# containing a newline (legal on POSIX); `core.quotepath=false` alone fixes the first and
# not the second, so it is belt-and-braces here, not the fix. The list goes to a file
# because bash's $(...) discards NUL bytes outright.
CHANGED_FILE=$(mktemp "${TMPDIR:-/tmp}/commit-guard.XXXXXX") || { echo "commit-guard: cannot create a temp file" >&2; exit 2; }
BASE_QUALITY=$(mktemp "${TMPDIR:-/tmp}/commit-guard-quality.XXXXXX") || { rm -f "$CHANGED_FILE"; echo "commit-guard: cannot create a temp file" >&2; exit 2; }
trap 'rm -f "$CHANGED_FILE" "$BASE_QUALITY"' EXIT
if [ "$nparents" -gt 1 ]; then
  git -C "$WT" -c core.quotepath=false diff-tree --no-commit-id --name-only -r -z "$REF^1" "$REF" > "$CHANGED_FILE" 2>/dev/null || { echo "commit-guard: cannot read commit $REF in $WT" >&2; exit 2; }
else
  git -C "$WT" -c core.quotepath=false diff-tree --no-commit-id --name-only -r -z "$REF" > "$CHANGED_FILE" 2>/dev/null || { echo "commit-guard: cannot read commit $REF in $WT" >&2; exit 2; }
fi
# --untracked-files=no: C1 fails only on uncommitted changes to TRACKED files. Pre-existing untracked
# scratch (?? entries) is unrelated operator noise, not the phase's signal, and was a 100% false-positive.
dirty=$(git -C "$WT" status --porcelain --untracked-files=no 2>/dev/null)

fail=0; reasons=""
add_fail() { fail=1; reasons="$reasons
  - $1"; }

if [ "$PENDING" -eq 1 ]; then
  # The commit has not been made yet, so the work tree differs from HEAD by design; what it must
  # equal is the commit under check, which stands for it (--pending, above).
  wt_tree=$(code_tree_worktree "$WT") || { echo "commit-guard: cannot read the work tree of $WT" >&2; exit 2; }
  ref_tree=$(git -C "$WT" rev-parse --verify --quiet "$REF^{tree}" 2>/dev/null)
  [ "$wt_tree" = "$ref_tree" ] || add_fail "C1 clean-tree: --pending, but $REF does not hold the work tree as git add -A would stage it (tree ${ref_tree:0:12}, the work tree's ${wt_tree:0:12})"
else
  [ -n "$dirty" ] && add_fail "C1 clean-tree: uncommitted changes to tracked files remain after the phase commit (modified outside the phase commit?): $(printf '%s' "$dirty" | tr '\n' ' ' | cut -c1-200)"
fi

if [ -n "$EXPECT" ]; then
  # A manifest written to the wrong path used to skip C3 silently and print PASS — the check
  # disappearing rather than failing. An unusable argument is an error, like any other.
  # A relative manifest path is read from the worktree being checked, not from the shell's
  # directory: the phase's files are written there, so that is where the caller means.
  case "$EXPECT" in
    /*|\\*|[A-Za-z]:*) ;;
    *) EXPECT="$WT/$EXPECT" ;;
  esac
  [ -f "$EXPECT" ] || { echo "commit-guard: --expect file not found: $EXPECT" >&2; exit 2; }
  # Every line must read as a repo path. A source file passed by mistake is read line by line
  # as a list of paths and floods the report with one C3 failure per code line; refuse it once,
  # at the first line that cannot be a path. A path that is indented, starts a comment or a
  # shebang, is absolute, climbs out with `..`, or holds one of { } ; < > | " ` cannot be. (`*`, `?` and `[ ]` can be: C3 matches them literally.)
  ef_n=0
  while IFS= read -r ef || [ -n "$ef" ]; do
    ef_n=$((ef_n + 1))
    ef="${ef%$'\r'}"
    [ -z "$ef" ] && continue
    case "$ef" in
      [[:space:]]*|'#'*|/*|[A-Za-z]:*|*'..'/*|*/'..'|'..'|*[\{\}\;\<\>\|\"\`]*)
        echo "commit-guard: --expect manifest $EXPECT line $ef_n is not a repo path: $(printf '%s' "$ef" | cut -c1-80)" >&2
        echo "commit-guard: --expect takes a file with one repo-relative path per line, not a source file." >&2
        exit 2 ;;
    esac
  done < "$EXPECT"
  # The commit's names are read ONCE, into a single string with a unit separator
  # (\037) around every name. C3 used to re-read the whole NUL-delimited list for every
  # manifest line — expected × changed iterations of a bash `read`, so a 2,000-file
  # phase took minutes on a gate that runs at every phase commit. Membership is now one
  # substring test, and the name is QUOTED inside the pattern, so a glob character in a
  # path is matched literally: the same whole-name equality as before. A string rather
  # than `declare -A` because this gate runs under macOS's bash 3.2. (C7's loader,
  # scripts/quality-lenses.sh, needs bash 4; under 3.2 it refuses and C7 fails -- see C7.)
  US=$'\037'
  IN_COMMIT="$US"
  while IFS= read -r -d '' cf; do IN_COMMIT+="$cf$US"; done < "$CHANGED_FILE"
  # `|| [ -n "$ef" ]`: a manifest with no trailing newline otherwise drops its last line, which
  # is the same disappearing-check failure one line at a time.
  while IFS= read -r ef || [ -n "$ef" ]; do
    # The comparison below matches the WHOLE name, trailing \r included, so a CRLF manifest
    # (Windows) false-fails every entry of a phase whose files are all present. Fail closed
    # on a real miss, never on a line ending.
    ef="${ef%$'\r'}"
    [ -z "$ef" ] && continue
    # Whole-name equality against the NUL-delimited list — what `grep -Fxq` gave us back
    # when both sides were newline-delimited text.
    case "$IN_COMMIT" in
      *"$US$ef$US"*) ;;
      *) add_fail "C3 reported-present: expected file not in commit: $ef" ;;
    esac
  done < "$EXPECT"
fi

commit_msg=$(git -C "$WT" log -1 --format=%B "$REF" 2>/dev/null)
case "$commit_msg" in
  *"claude.ai/code/session_"*) add_fail "C5 no-session-link: commit message contains an account-gated claude.ai/code/session_ link -- dead for every reviewer but the author, and permanent once merged" ;;
esac

# C6 workers-dispatched. A build phase dispatches the TDD, verifier, standards and
# adversarial-verifier agents; hooks/dispatch-record.sh logs each dispatch that ran to
# <git common dir>/sparkle-dispatches.log. Require one line per worker for this item, in this
# phase (see "Per PHASE" below).
# The first live `--full` run (ROADMAP.md Phase 96) had the orchestrator do all four
# steps itself and write a ledger saying they ran; the ledger validator accepted it
# because it checks the ledger's shape, not that work happened.
#
# Scope, deliberately narrow: only a task branch (scripts/lib/task-branch.sh) with a task file.
#   * spec task -- the task file has an `## Implementation Roadmap` heading, the kind
#     /sparkle:build runs phase by phase. All four workers are required.
#   * task that drops `spec` -- no Implementation Roadmap, and Scout's approved graph (read
#     through scripts/lib/approved-graph.sh, never from the commit under check) says the task
#     drops `spec`, or has no entry for it (fail closed: the graph could not clear it). The
#     kind /sparkle:build runs in one pass (ROADMAP.md Phases 100 and 110). The workers are
#     required for the quality steps the task KEEPS; see c6_demanded_workers below.
#   * no Implementation Roadmap, but the graph's entry KEEPS `spec` -- a spec task that lost (or
#     never wrote) its roadmap, the BUG-275 shape. The graph is what a human approved, so it
#     wins over the file: all four workers are required, as for a spec task.
# A commit in any other repo or on any other branch is untouched. This reads no workflow
# ledger (ROADMAP.md Phase 97).
# Per PHASE, not per item (v16.5.0, ROADMAP.md Phase 96). A phase is one commit: the phase
# commit makes it once, and every repair after a guard FAIL amends that commit rather than adding
# one (commands/build.md Recovery Ladder; context/build-steps/spec-dropped.md for a task that drops spec).
# So the phase began when the commit it is built on was made, and a dispatch counts only if
# the hook logged it at or after that commit's committer time. Before this, phase 1's four
# dispatches satisfied the check for every later phase of the same item, so phase 2 could
# skip a worker and pass. The boundary is a commit that exists before the phase starts and
# that the phase does not rewrite; the model would have to rewrite history to move it.
# Both times are read on one machine in the normal case; a parent made on a teammate's
# machine whose clock runs ahead could make a dispatch look early, which fails closed.
# A root commit has no parent and so no boundary. A missing log fails (fail closed) -- the
# hooks did not run, so nothing can be shown. This check has no override, like the rest.
WORKERS="build-tdd-agent build-verifier-agent build-standards-agent build-adversarial-verifier-agent"

# The phase's start: the committer time of the commit this one is built on (first parent, as
# for the file list above). A root commit has none, so every logged dispatch counts.
PHASE_SINCE=$(git -C "$WT" log -1 --format=%ct "$REF^1" 2>/dev/null) || PHASE_SINCE=0
[ -n "$PHASE_SINCE" ] || PHASE_SINCE=0
PHASE_BASE=$(git -C "$WT" rev-parse --short "$REF^1" 2>/dev/null) || PHASE_BASE="none"

# c6_check_workers <slug> <common-dir> <worker>... -- one add_fail per worker with no record
# in this phase. awk exits 0 = logged in this phase, 2 = logged only before it, 1 = never.
# A background dispatch is logged only when the agent finishes (hooks/dispatch-record.sh, WHEN A
# LINE IS WRITTEN): one that was launched and has not finished has no line, so it fails like one
# never dispatched, and the failure names the launch (dispatch_launched, scripts/lib/lens-block.sh).
c6_check_workers() {
  local slug="$1" common="$2" w log rc pend; shift 2
  log="$common/sparkle-dispatches.log"
  for w in "$@"; do
    rc=1
    [ -f "$log" ] && { awk -F'\t' -v a="$w" -v s="$slug" -v t="$PHASE_SINCE" \
      '$2==a && $3==s { if ($1+0 >= t+0) now=1; else old=1 } END { exit now ? 0 : (old ? 2 : 1) }' "$log"; rc=$?; }
    [ "$rc" -eq 0 ] && continue
    pend=$(dispatch_launched "$common" "$w" "$slug" | head -n 1)
    if [ -n "$pend" ]; then
      add_fail "C6 workers-dispatched: $w was launched for $slug (agent $pend) but its finish is not on record -- a background dispatch counts once the agent finishes. Wait for its completion notification, or dispatch it again"
    elif [ ! -f "$log" ]; then
      add_fail "C6 workers-dispatched: no dispatch log at $log, so no dispatch of $w can be shown (are the plugin hooks running? they need jq)"
    elif [ "$rc" -eq 2 ]; then
      add_fail "C6 workers-dispatched: $w was dispatched for $slug only before this phase began (before $PHASE_BASE, the commit this phase is built on) -- each phase dispatches its own workers"
    elif [ "$rc" -ne 0 ]; then
      add_fail "C6 workers-dispatched: no dispatch of $w is recorded for $slug -- the phase did that step itself instead of dispatching the agent"
    fi
  done
}

# Which kind of task the phase commit is, and so whether C6, C7 and C8 run at all, used to be
# read from the commit under check alone: the working tree's task file for the
# `## Implementation Roadmap` heading, and `$REF:.sparkle/tasks/<slug>.md` for a task that drops spec. A
# phase commit that renamed that heading, or deleted its own task file, turned its own checks off
# and printed PASS with no dispatch on record (bug hunt 2026-11-07, BUG-275; BUG-104 is the same
# mistake for dropped steps). The commit it is built on, its first parent, is read too: the phase
# did not write that copy.

# c6_task_text <slug> -- the task file as the commit under check has it or, when that commit has
# none (it deleted it), as its first parent has it. Exit 1 when neither has one.
c6_task_text() {
  local rev id
  for rev in "$REF" "$REF^1"; do
    id=$(git -C "$WT" rev-parse --verify --quiet "$rev^{commit}" 2>/dev/null) || continue
    git -C "$WT" cat-file -e "$id:.sparkle/tasks/$1.md" 2>/dev/null || continue
    git -C "$WT" show "$id:.sparkle/tasks/$1.md" 2>/dev/null | tr -d '\r'
    return 0
  done
  return 1
}

# c6_base_text <slug> -- the task file the phase is built on: as the first parent has it, or, only
# when the parent has none, as the commit under check has it. The `feature:` and `dropped:` lines
# C6 reads come from this copy. Read from the commit first, a phase commit could delete its
# `feature:` line (or point it at a feature with no graph) and write its own `dropped:` line, and
# C6 then took that line as the excuse: no worker demanded, C7-C10 never run (BUG-400). The parent
# is the copy the phase did not write; build's task-file step commits the task file on its own before
# any code, so a phase commit always has it there.
c6_base_text() {
  local rev id
  for rev in "$REF^1" "$REF"; do
    id=$(git -C "$WT" rev-parse --verify --quiet "$rev^{commit}" 2>/dev/null) || continue
    git -C "$WT" cat-file -e "$id:.sparkle/tasks/$1.md" 2>/dev/null || continue
    git -C "$WT" show "$id:.sparkle/tasks/$1.md" 2>/dev/null | tr -d '\r'
    return 0
  done
  return 1
}

# c6_graph_features <slug> -- every feature whose graph has an entry for <slug>, one per line,
# looked up in every roadmap file on the metadata branch (when it can be named) and the
# sparkle/admin tip, where ag_approved_field reads graphs, never in the commit under check.
# Prints nothing when no graph lists the slug. It is only used to add failures, so the admin tip
# is read even when the metadata branch cannot be named.
c6_graph_features() {
  local mb ref id f
  local -a refs=()
  mb=$(mb_name "$WT" 2>/dev/null) && refs=("origin/$mb" "$mb")
  for ref in ${refs[@]+"${refs[@]}"} origin/sparkle/admin sparkle/admin; do
    id=$(git -C "$WT" rev-parse --verify --quiet "$ref^{commit}" 2>/dev/null) || continue
    while IFS= read -r f; do
      case "$f" in *.md) ;; *) continue ;; esac
      git -C "$WT" show "$id:.sparkle/roadmap/$f" 2>/dev/null | tr -d '\r' | ag_graph_field "$1" slug >/dev/null \
        && printf '%s\n' "${f%.md}"
    done < <(git -C "$WT" -c core.quotepath=off ls-tree --name-only "$id:.sparkle/roadmap" 2>/dev/null)
  done | sort -u
}

# c6_is_spec <slug> <working-tree task file> -- true when the working tree's task file, the
# commit's or its first parent's has the `## Implementation Roadmap` heading of a spec task.
c6_is_spec() {
  local rev id text
  [ -f "$2" ] && grep -q '^## Implementation Roadmap[[:space:]]*$' "$2" && return 0
  for rev in "$REF^1" "$REF"; do
    id=$(git -C "$WT" rev-parse --verify --quiet "$rev^{commit}" 2>/dev/null) || continue
    text=$(git -C "$WT" show "$id:.sparkle/tasks/$1.md" 2>/dev/null) || continue
    grep -q '^## Implementation Roadmap[[:space:]]*$' <<< "$text" && return 0
  done
  return 1
}

# c6_demanded_workers <slug> -- the workers a task that drops spec owes: every quality step's worker,
# unless the task dropped that step with a reason. A task that dropped `build` with a reason
# dropped the quality steps with it (context/scout.md "Steps"). The dropped list comes from,
# in order:
#   1. the task's entry in Scout's graph (its roadmap feature file), read from the metadata
#      branch, then the sparkle/admin tip, never from the commit under check -- see
#      ag_approved_field (bug hunt 2026-11-06, BUG-104). A human approved that graph, so it
#      wins over the task file.
#   2. only when no graph has the entry anywhere: the `dropped:` line in the task file's
#      frontmatter, which /sparkle:build copied from the graph entry. The model wrote that
#      copy, so it is the fallback and never the first choice. A step in it still needs a
#      reason (ag_excused_steps).
#   3. neither: nothing was dropped, so all four are demanded -- a task with no graph
#      entry keeps all four
# When the task names a feature but the metadata branch cannot be named (origin/HEAD not set,
# or no `metadata_branch:` in its sparkle-config.md -- docs/quality-programme-design.md
# § The metadata branch's name comes from origin/HEAD),
# the graph was not read, so 2 is skipped too: the task file is the commit under check's own,
# and nothing is excused. c6_graph_unread says why, for the failure message.
c6_demanded_workers() {
  local slug="$1" tf excused
  tf=$(c6_base_text "$slug")
  excused=" $(ag_excused "$slug" "$tf" | tr '\n' ' ') "
  case "$excused" in *" build "*) return 0 ;; esac
  case "$excused" in *" tests-first "*) ;; *) echo build-tdd-agent ;; esac
  case "$excused" in *" verifier "*) ;; *) echo build-verifier-agent ;; esac
  case "$excused" in *" standards "*) ;; *) echo build-standards-agent ;; esac
  case "$excused" in *" adversarial "*) ;; *) echo build-adversarial-verifier-agent ;; esac
}

# c6_spec_kept <slug> -- exit 0 when Scout's approved graph has the task's entry and that entry
# does NOT drop `spec`: the task is a spec task, whatever its file says. Exit 1 in every other
# case: `spec` dropped with a reason, no graph entry anywhere, the task names no feature, or the
# metadata branch cannot be named -- then the task file's own roadmap heading is the only word
# on it, and its absence means a task that drops spec, which owes the workers it keeps. Read
# through ag_approved_field, never from the commit under check.
c6_spec_kept() {
  local feature dropped
  feature=$(c6_base_text "$1" | ag_frontmatter_value feature)
  case "$feature" in ""|*[!a-z0-9-]*) return 1 ;; esac
  dropped=$(ag_approved_field "$1" "$feature" dropped) || return 1
  case " $(printf '%s' "$dropped" | ag_excused_steps | tr '
' ' ') " in
    *" spec "*) return 1 ;;
  esac
  return 0
}

# c6_graph_unread <slug> -- mb_why's line when the task names a feature and the metadata branch
# cannot be named, so c6_demanded_workers excused nothing; nothing otherwise.
c6_graph_unread() {
  local feature
  feature=$(c6_base_text "$1" | ag_frontmatter_value feature)
  case "$feature" in ""|*[!a-z0-9-]*) return 0 ;; esac
  mb_why "$WT"
}

# C7 lenses-delivered. The standards agent used to be told to read its lens files, and on the
# stock prompt none of six dispatches read all of them while every report said `pass` (the
# 2026-11-05 investigation, docs/quality-programme-design.md § The lenses are pasted). Now the session pastes the
# loader's --inject output into the dispatch, and the hook records <id>:<hash>:<ok|altered> for
# each block it found. The loader runs here on the commit's own files and task file, so which
# lenses are owed is decided now, by the script, not copied from anything the model wrote. The
# LAST standards dispatch of the phase is the one whose verdict stands, so it is the one judged.
PLUGIN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib/lens-block.sh
. "$PLUGIN_ROOT/scripts/lib/lens-block.sh"

c7_check_lenses() {
  local slug="$1" common="$2" last listed rc kind path id disk got fix
  local -a files=() qopt=()
  last=$(lens_last_standards "$common/sparkle-dispatches.log" "$slug" "$PHASE_SINCE") || return 0
  while IFS= read -r -d '' path; do files+=("$path"); done < "$CHANGED_FILE"
  # Which lenses are owed comes from the metadata branch's quality.md (mb_base_quality), never the
  # phase's own copy: setting a dimension off in the working tree must not shrink what C7 owes
  # (bug hunt 2026-11-07, CR-1). With no origin remote, the working tree's is read.
  mb_base_quality "$WT" "$BASE_QUALITY"; rc=$?
  case "$rc" in
    0) qopt=(--quality "$BASE_QUALITY") ;;
    1) ;;
    *) add_fail "C7 lenses-delivered: $MB_WHY"; return 0 ;;
  esac
  listed=$(cd "$WT" && bash "$PLUGIN_ROOT/scripts/quality-lenses.sh" ${qopt[@]+"${qopt[@]}"} --task ".sparkle/tasks/$slug.md" "${files[@]}" 2>&1 < /dev/null); rc=$?
  if [ "$rc" -ne 0 ]; then
    # Exit 1 is a quality.md that fails its check. Anything else is the loader unable to run at
    # all -- under macOS's bash 3.2 it exits 2 and says it needs bash 4 -- and that is not
    # fixed in quality.md.
    if [ "$rc" -eq 1 ]; then fix="fix .sparkle/quality.md until scripts/quality-topology-check.sh passes, then dispatch the standards agent again"
    else fix="fix what it reports (for bash, put bash 4 or later first on PATH), then run the guard again"; fi
    add_fail "C7 lenses-delivered: scripts/quality-lenses.sh could not list this phase's lenses (exit $rc: $(printf '%s\n' "$listed" | tr -d '\r' | tail -n 1 | cut -c1-160)) -- $fix"
    return 0
  fi
  while IFS=$'\t' read -r kind path _; do
    [ "$kind" = load ] || continue
    id="${path##*/}"; id="${id%.md}"
    disk=$(lens_hash_file "$PLUGIN_ROOT/$path")
    case ",$last," in
      *",$id:$disk:"*) ;;
      *",$id:"*)
        got=$(printf ',%s,' "$last" | sed -n "s/.*,$id:\([0-9a-f]*\):.*/\1/p" | head -n 1)
        add_fail "C7 lenses-delivered: lens $id reached the last standards dispatch for $slug with different text (sha256 ${got:0:12}, $path is ${disk:0:12}) -- paste scripts/quality-lenses.sh --inject's output unedited and dispatch the standards agent again" ;;
      *) add_fail "C7 lenses-delivered: lens $id ($path) was not in the last standards dispatch recorded for $slug in this phase -- paste the output of scripts/quality-lenses.sh --inject into the standards prompt (context/build-steps/standards-check.md) and dispatch it again" ;;
    esac
  done <<< "$(printf '%s\n' "$listed" | tr -d '\r')"
}

# C8 report-agrees. A report can carry every lens (C7) and still contradict itself: on the Item 7b
# small-cli run the agent filed a Major under documentation-accuracy and wrote
# `documentation_accuracy: pass` (docs/quality-programme-design.md § Lenses decide their own n/a). The hook keeps the
# report (§ The standards report is kept); scripts/standards-report-check.sh holds the rules
# (§ The standards report check) and reads the LAST
# standards dispatch of the phase, as C7 judges it. With no standards dispatch at all C8 adds
# nothing: C6 already refuses. The check runs the loader for the lenses' modes, so under a bash
# too old for it, it exits non-zero and C8 FAILS, as C7 does.
c8_check_report() {
  local slug="$1" common="$2" out rc line
  lens_last_standards "$common/sparkle-dispatches.log" "$slug" "$PHASE_SINCE" >/dev/null || return 0
  out=$(bash "$PLUGIN_ROOT/scripts/standards-report-check.sh" "$WT" "$slug" "$REF" 2>&1 < /dev/null); rc=$?
  [ "$rc" -eq 0 ] && return 0
  if [ "$rc" -eq 1 ]; then
    while IFS= read -r line; do
      case "$line" in "  - "*) add_fail "C8 report-agrees: ${line#  - } -- dispatch the standards agent again (context/build-steps/standards-check.md)" ;; esac
    done <<< "$(printf '%s\n' "$out" | tr -d '\r')"
  else
    add_fail "C8 report-agrees: scripts/standards-report-check.sh could not run (exit $rc: $(printf '%s\n' "$out" | tr -d '\r' | tail -n 1 | cut -c1-160))"
  fi
}

# C9 rules-delivered. The TDD and standards agents used to pick their own .sparkle/agent-rules/
# files from the index, and nothing recorded which ones they read (ROADMAP.md Phase 56). Now the
# session pastes scripts/agent-rules-select.sh --inject's block into each dispatch, and the hook
# records <rule>:<hash>:<ok|altered> for each rule it found, or `none` for the empty block. The
# selector runs here, once, on the commit's own files and task file, as C7's loader does, so
# which rules are owed is decided now by the script. The LAST dispatch of each agent in the phase
# is judged, as C7 judges the last standards dispatch: its work is what the commit holds, and the
# log only grows, so a dispatch that missed a rule is repaired by dispatching again.
C9_SELECTED=""; C9_STATE=""

# c9_select <slug> -- run the selector once; C9_STATE is ok, or the failure line to report.
c9_select() {
  local slug="$1" out rc path fix
  local -a files=()
  [ -z "$C9_STATE" ] || return 0
  while IFS= read -r -d '' path; do files+=("$path"); done < "$CHANGED_FILE"
  out=$(cd "$WT" && bash "$PLUGIN_ROOT/scripts/agent-rules-select.sh" --task ".sparkle/tasks/$slug.md" -- ${files[@]+"${files[@]}"} 2>&1 < /dev/null); rc=$?
  out=$(printf '%s\n' "$out" | tr -d '\r')
  if [ "$rc" -ne 0 ]; then
    if [ "$rc" = 1 ]; then fix="run scripts/rules-index.sh .sparkle, amend the phase commit with the new index, then run the guard again"
    else fix="fix what it reports, then run the guard again"; fi
    C9_STATE="scripts/agent-rules-select.sh could not select this phase's rules (exit $rc: $(printf '%s\n' "$out" | tail -n 1 | cut -c1-200)) -- $fix"
    return 0
  fi
  C9_SELECTED=$(printf '%s\n' "$out" | awk -F'\t' 'NF >= 3 && index($1, ".sparkle/agent-rules/") == 1 { print substr($1, 22) }')
  C9_STATE=ok
}

# c9_last_rules <log> <agent> <slug> <since> -- the `rules=` field (key included) of the LAST
# <agent> dispatch logged for <slug> at or after epoch <since>; nothing when that dispatch has no
# such field. Exit 1 when there is no such dispatch.
c9_last_rules() {
  local out
  [ -f "$1" ] || return 1
  out=$(awk -F'\t' -v a="$2" -v s="$3" -v t="$4" \
    '$2 == a && $3 == s && $1+0 >= t+0 { seen = 1; r = ""; for (i = 5; i <= NF; i++) if (index($i, "rules=") == 1) r = $i } END { if (seen) print "x" r }' "$1")
  [ -n "$out" ] || return 1
  printf '%s' "${out#x}"
}

# c9_check_rules <slug> <common-dir> <agent>... -- judge the last dispatch of each <agent>.
c9_check_rules() {
  local slug="$1" common="$2" agent field carried r disk e name rest h st found
  local -a entries
  shift 2
  for agent in "$@"; do
    field=$(c9_last_rules "$common/sparkle-dispatches.log" "$agent" "$slug" "$PHASE_SINCE") || continue
    c9_select "$slug"
    # A selector that refused is reported once, not once per agent.
    if [ "$C9_STATE" != ok ]; then add_fail "C9 rules-delivered: $C9_STATE"; return 0; fi
    carried="${field#rules=}"
    if [ -z "$field" ] || [ -z "$carried" ]; then
      add_fail "C9 rules-delivered: the last $agent dispatch recorded for $slug in this phase carried no rules block -- paste the output of scripts/agent-rules-select.sh --inject into its prompt (the empty block when it selects nothing) and dispatch it again"
      continue
    fi
    [ "$carried" = none ] && carried=""
    entries=()
    [ -z "$carried" ] || IFS=, read -r -a entries <<< "$carried"
    # Every selected rule: carried, at its file's hash, unedited.
    while IFS= read -r r; do
      [ -n "$r" ] || continue
      disk=""; [ -f "$WT/.sparkle/agent-rules/$r" ] && disk=$(lens_hash_file "$WT/.sparkle/agent-rules/$r")
      found=""
      for e in ${entries[@]+"${entries[@]}"}; do
        [ "${e%%:*}" = "$r" ] && { found="${e#*:}"; break; }
      done
      if [ -z "$found" ]; then
        add_fail "C9 rules-delivered: rule $r (.sparkle/agent-rules/$r) was not in the last $agent dispatch recorded for $slug in this phase -- paste the output of scripts/agent-rules-select.sh --inject into its prompt and dispatch it again"
        continue
      fi
      h="${found%%:*}"; st="${found#*:}"
      if [ "$st" = altered ]; then
        add_fail "C9 rules-delivered: rule $r reached the last $agent dispatch for $slug edited (its text is not what its block's header declares) -- paste scripts/agent-rules-select.sh --inject's output unedited and dispatch it again"
      elif [ "$h" != "$disk" ]; then
        add_fail "C9 rules-delivered: rule $r reached the last $agent dispatch for $slug with different text (sha256 ${h:0:12}, .sparkle/agent-rules/$r is ${disk:0:12}) -- the rule changed after the dispatch; dispatch it again with scripts/agent-rules-select.sh --inject's new block"
      elif [ "$st" != ok ]; then
        add_fail "C9 rules-delivered: rule $r has an unreadable record in the last $agent dispatch for $slug ($e) -- dispatch it again with scripts/agent-rules-select.sh --inject's block"
      fi
    done <<< "$C9_SELECTED"
    # Nothing carried that the selector does not select now: that block was made for other files.
    # The TDD dispatch is exempt: the tests-first step selects from Scout's planned files for the whole task, a
    # superset of what one phase changes, so an extra rule there is expected and harmless; a
    # missing one is still a fail above. The standards dispatch is given the changed files.
    [ "$agent" = build-tdd-agent ] && continue
    for e in ${entries[@]+"${entries[@]}"}; do
      name="${e%%:*}"; rest=$'\n'"$C9_SELECTED"$'\n'
      case "$rest" in
        *$'\n'"$name"$'\n'*) ;;
        *) add_fail "C9 rules-delivered: the last $agent dispatch for $slug carried rule $name, which scripts/agent-rules-select.sh does not select for this phase's files now -- a stale paste; paste the selector's --inject output for this phase and dispatch it again" ;;
      esac
    done
  done
}

# C10 tests-proven. The TDD agent used to prove RED and GREEN by printing `RED CONFIRMED:` and
# `GREEN:` lines, which build's tests-first step checked for: a number a model wrote. hooks/test-run-record.sh
# now logs each test run's pass or fail, from Claude Code's own PostToolUse/PostToolUseFailure
# event, with the code hash of the tree it ran on. The log is read in the order it was written,
# so a failing run and a passing run in the same second keep their order.
c10_check_runs() {
  local slug="$1" common="$2" log want out n red last hash who
  log="$common/sparkle-test-runs.log"
  if [ ! -f "$log" ]; then
    add_fail "C10 tests-proven: no test-run log at $log, so no failing-then-passing test run can be shown for $slug (are the plugin hooks running? they need jq)"
    return 0
  fi
  want=$(code_hash_tree "$WT" "$REF") || { add_fail "C10 tests-proven: cannot read the code of $REF to compare with the last test run"; return 0; }
  out=$(awk -F'\t' -v s="$slug" -v t="$PHASE_SINCE" '
    $3 == s && $1+0 >= t+0 && ($4 == "pass" || $4 == "fail") {
      n++
      if ($4 == "fail") fail = 1; else if (fail) red = 1
      last = $4; hash = $5; who = $2
    }
    END { printf "%d\t%d\t%s\t%s\t%s\n", n, red, last, hash, who }' "$log")
  IFS=$'\t' read -r n red last hash who <<< "$out"
  if [ "${n:-0}" -eq 0 ]; then
    add_fail "C10 tests-proven: no test run is recorded for $slug in this phase (since $PHASE_BASE) -- run the tests with the project's test command on its own (no pipe, \`;\` or \`||\` after it), so hooks/test-run-record.sh can record its exit code"
    return 0
  fi
  [ "${red:-0}" -eq 1 ] || add_fail "C10 tests-proven: no failing test run is recorded for $slug before a passing one in this phase -- the task keeps tests-first, so the new tests are run and fail (RED) before the code that passes them is written (GREEN)"
  if [ "$last" = fail ]; then
    add_fail "C10 tests-proven: the last test run recorded for $slug before this commit failed ($who) -- make the tests pass and run them again, then commit"
  elif [ "$hash" != "$want" ]; then
    add_fail "C10 tests-proven: the last passing test run for $slug ran on other code than this commit holds (code hash ${hash:0:12}, the commit's ${want:0:12}) -- a file changed after the tests ran; run the affected tests again, then commit"
  fi
}

# Which task this commit is for. The task branches are scripts/lib/task-branch.sh's to name: a
# second list of prefixes here is how a fix/<slug> build once would have skipped C6-C9.
# shellcheck source=lib/task-branch.sh
. "$(dirname "$0")/lib/task-branch.sh"
tb_load || { echo "commit-guard: cannot tell a task branch from any other: $TB_WHY" >&2; exit 2; }
c6_slug=""
c6_branch=$(git -C "$WT" branch --show-current 2>/dev/null)
if [ -n "$c6_branch" ]; then
  c6_slug=$(tb_slug_of "$c6_branch")
else
  # A detached HEAD (INFO-3). `branch --show-current` prints nothing, which once skipped
  # C6-C9 outright: detach, commit, run the guard. Fail closed instead.
  c6_held=$(tb_containing "$WT" "$REF")
  case "$(printf '%s' "$c6_held" | grep -c .)" in
    1) c6_slug=$c6_held ;;
    0) add_fail "C6 workers-dispatched: HEAD is detached and no task branch holds $REF, so the guard cannot tell which task it is for. Check out the task's branch (<type>/<slug>) and run it again" ;;
    *) add_fail "C6 workers-dispatched: HEAD is detached and task branches of more than one task hold $REF ($(printf '%s' "$c6_held" | tr '\n' ' ' | sed 's/ $//')), so the guard cannot tell which task it is for. Check out the task's branch (<type>/<slug>) and run it again" ;;
  esac
fi
case "$c6_slug" in
  ?*)
    c6_root=$(git -C "$WT" rev-parse --show-toplevel 2>/dev/null)
    c6_task="$c6_root/.sparkle/tasks/$c6_slug.md"
    c6_common=$(git -C "$WT" rev-parse --git-common-dir 2>/dev/null)
    case "$c6_common" in /*|[A-Za-z]:*) ;; *) c6_common="$WT/$c6_common" ;; esac
    # Whether Scout's graph lists this task, and under which feature. A branch whose slug no
    # graph lists keeps the checks below as before.
    c6_listed=$(c6_graph_features "$c6_slug")
    c6_named=$(c6_base_text "$c6_slug" | ag_frontmatter_value feature)
    if [ -n "$c6_listed" ] && ! c6_task_text "$c6_slug" >/dev/null; then
      # BUG-401: with no task file in the commit or its parent, every check below was skipped
      # and the guard printed PASS with no dispatch and no test run, though the graph lists the
      # task. Build's task-file step commits the task file before any code.
      add_fail "C6 workers-dispatched: ${c6_branch:-$REF} is Scout's task $c6_slug (feature $(printf '%s' "$c6_listed" | head -n 1)), but no task file is committed for it, so no check of its steps can run -- run /sparkle:build $c6_slug"
    elif [ -n "$c6_listed" ] && ! printf '%s\n' "$c6_listed" | grep -qxF -- "$c6_named"; then
      # BUG-400: the task file names the graph C6 reads its dropped steps from. One that names
      # no feature, or a feature whose graph does not list the task, would have C6 fall back to
      # the task file's own `dropped:` line. The parent's copy is read first (c6_base_text); this
      # catches a task file born in the same commit as the code.
      add_fail "C6 workers-dispatched: the task file of $c6_slug names feature '${c6_named:-<none>}', but Scout's graph lists $c6_slug under $(printf '%s' "$c6_listed" | tr '\n' ' ' | sed 's/ $//') -- copy the feature: line from the graph entry (build's task-file step), so C6 reads the steps the graph approved"
    elif c6_is_spec "$c6_slug" "$c6_task" || { c6_task_text "$c6_slug" >/dev/null && c6_spec_kept "$c6_slug"; }; then
      c6_check_workers "$c6_slug" "$c6_common" $WORKERS
      c7_check_lenses "$c6_slug" "$c6_common"
      c8_check_report "$c6_slug" "$c6_common"
      c9_check_rules "$c6_slug" "$c6_common" build-tdd-agent build-standards-agent
      c10_check_runs "$c6_slug" "$c6_common"
    elif c6_task_text "$c6_slug" >/dev/null; then
      # No Implementation Roadmap, and the graph does not say the spec is kept: a task that
      # drops `spec`, or one the graph could not clear (workers owed unless the graph, or
      # failing that the task file, excuses a step). The branch name proves nothing.
      c6_before="$reasons"
      # shellcheck disable=SC2046  # one worker name per word is the point
      c6_check_workers "$c6_slug" "$c6_common" $(c6_demanded_workers "$c6_slug")
      if [ "$reasons" != "$c6_before" ]; then
        c6_why=$(c6_graph_unread "$c6_slug")
        [ -z "$c6_why" ] || add_fail "C6 workers-dispatched: no step of $c6_slug was excused, because Scout's graph was not read: $c6_why"
      fi
      case " $(c6_demanded_workers "$c6_slug" | tr '\n' ' ') " in
        *" build-standards-agent "*) c7_check_lenses "$c6_slug" "$c6_common"; c8_check_report "$c6_slug" "$c6_common" ;;
      esac
      # C9 judges whichever of the two rule-carrying agents the task keeps.
      c9_owed=$(c6_demanded_workers "$c6_slug" | grep -x -e build-tdd-agent -e build-standards-agent)
      # shellcheck disable=SC2086  # one agent name per word
      [ -z "$c9_owed" ] || c9_check_rules "$c6_slug" "$c6_common" $c9_owed
      # C10 asks only a task that keeps tests-first.
      case " $(printf '%s' "$c9_owed" | tr '\n' ' ') " in *" build-tdd-agent "*) c10_check_runs "$c6_slug" "$c6_common" ;; esac
    fi
    ;;
esac

echo "commit-guard: ref=$REF"
if [ "$fail" -eq 1 ]; then
  echo "VERDICT: FAIL"
  printf '%s\n' "$reasons" | sed '/^$/d'
  exit 1
fi
echo "VERDICT: PASS"
exit 0
