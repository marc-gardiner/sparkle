#!/usr/bin/env bash
# Deterministic commit-integrity gate for /sparkle:build Step 11.
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. The build
# orchestrator runs this and obeys the exit code; it does not decide.
#
# Usage:
#   commit-guard.sh <worktree> [ref] [--expect <file-with-newline-list>]
#     <worktree>        absolute path to the feature worktree
#     ref               commit to check (default HEAD)
#     --expect <file>   newline list of files the phase's subagents reported writing (C3)
#
# There is deliberately NO override/skip flag: a gate the caller can self-waive is not a gate.
# That property is only real if every unusable argument is REJECTED rather than absorbed, so
# each of these exits 2 rather than running a weakened check (ROADMAP.md Phase 2):
#   * a flag in --expect's value position (`--expect --test-optional` once set EXPECT to the
#     flag, found no such file, skipped C3, and printed PASS — the self-waive the design forbids)
#   * --expect with no value at all
#   * an --expect manifest that does not exist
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
#   C6 workers-dispatched  on a spec task's build (feature/* or task/* branch whose task file
#                       has an `## Implementation Roadmap`), the TDD, verifier, standards and
#                       adversarial agents each have a dispatch recorded for this item -- by
#                       hooks/dispatch-record.sh, not by anything the model writes. On a no-spec
#                       task (a task/* branch whose task file has no Implementation Roadmap)
#                       the same agents are required for each quality step the task keeps; a
#                       step it dropped WITH A REASON is not demanded (ROADMAP.md Phase 100).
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

WT=""; REF="HEAD"; EXPECT=""; wt_set=0; ref_set=0
while [ $# -gt 0 ]; do
  case "$1" in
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
      else echo "commit-guard: unexpected extra argument: $1 (usage: <worktree> [ref] [--expect <file>])" >&2; exit 2
      fi ;;
  esac
  shift
done
[ -z "$WT" ] && { echo "commit-guard: usage: commit-guard.sh <worktree> [ref] [--expect <file>]" >&2; exit 2; }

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
trap 'rm -f "$CHANGED_FILE"' EXIT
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

[ -n "$dirty" ] && add_fail "C1 clean-tree: uncommitted changes to tracked files remain after the phase commit (modified outside the phase commit?): $(printf '%s' "$dirty" | tr '\n' ' ' | cut -c1-200)"

if [ -n "$EXPECT" ]; then
  # A manifest written to the wrong path used to skip C3 silently and print PASS — the check
  # disappearing rather than failing. An unusable argument is an error, like any other.
  [ -f "$EXPECT" ] || { echo "commit-guard: --expect file not found: $EXPECT" >&2; exit 2; }
  # The commit's names are read ONCE, into a single string with a unit separator
  # (\037) around every name. C3 used to re-read the whole NUL-delimited list for every
  # manifest line — expected × changed iterations of a bash `read`, so a 2,000-file
  # phase took minutes on a gate that runs at every Step 11. Membership is now one
  # substring test, and the name is QUOTED inside the pattern, so a glob character in a
  # path is matched literally: the same whole-name equality as before. A string rather
  # than `declare -A` because this gate runs under macOS's bash 3.2.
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
# <git common dir>/sparkle-dispatches.log. Require one line per worker for this item.
# The first live `--full` run (ROADMAP.md Phase 96) had the orchestrator do all four
# steps itself and write a ledger saying they ran; the ledger validator accepted it
# because it checks the ledger's shape, not that work happened.
#
# Scope, deliberately narrow: only a feature/* or task/* branch with a task file.
#   * spec task -- the task file has an `## Implementation Roadmap` heading, the kind
#     /sparkle:build runs. All four workers are required.
#   * no-spec task -- a task/* branch whose task file has no Implementation Roadmap, the kind
#     /sparkle:task runs (ROADMAP.md Phase 100). The workers are required for the quality
#     steps the task KEEPS; see c6_demanded_workers below.
# A commit in any other repo or on any other branch is untouched. This reads no workflow
# ledger (ROADMAP.md Phase 97).
# The record is per ITEM, not per phase: it proves each worker ran at least once, not once
# per phase. A missing log fails (fail closed) -- the hooks did not run, so nothing can be
# shown. This check has no override, like the rest.
WORKERS="build-tdd-agent build-verifier-agent build-standards-agent build-adversarial-verifier-agent"

# c6_check_workers <slug> <common-dir> <worker>... -- one add_fail per worker with no record.
c6_check_workers() {
  local slug="$1" common="$2" w log; shift 2
  log="$common/sparkle-dispatches.log"
  for w in "$@"; do
    if [ ! -f "$log" ]; then
      add_fail "C6 workers-dispatched: no dispatch log at $log, so no dispatch of $w can be shown (are the plugin hooks running? they need jq)"
    elif ! awk -F'\t' -v a="$w" -v s="$slug" '$2==a && $3==s {f=1} END{exit !f}' "$log"; then
      add_fail "C6 workers-dispatched: no dispatch of $w is recorded for $slug -- the phase did that step itself instead of dispatching the agent"
    fi
  done
}

# c6_excused_steps -- stdin: a `dropped` value like `[spec: why; adversarial: why]`.
# Prints each step dropped WITH a non-empty reason, one per line. A step named with no
# reason excuses nothing: scripts/scout-graph-check.sh G13 refuses that graph, so the
# guard must not treat it as approved either.
c6_excused_steps() {
  sed -e 's/^[[:space:]]*\[//' -e 's/\][[:space:]]*$//' | awk -v RS=';' '
    { i = index($0, ":"); if (i == 0) next
      st = substr($0, 1, i - 1); rs = substr($0, i + 1)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", st); gsub(/^[[:space:]]+|[[:space:]]+$/, "", rs)
      if (rs != "") print st }'
}

# c6_frontmatter_value <key> -- stdin: a file; prints the value of `<key>:` from its frontmatter.
c6_frontmatter_value() {
  awk -v k="$1" '
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    index($0, k ":") == 1 { v = substr($0, length(k) + 2); sub(/^[[:space:]]+/, "", v); sub(/[[:space:]]+$/, "", v); print v; exit }'
}

# c6_graph_dropped <slug> -- stdin: a roadmap feature file. Prints the `dropped` value of the
# entry for <slug> (exit 0), or prints nothing and exits 1 when the file has no such entry.
c6_graph_dropped() {
  awk -f "$(dirname "$0")/lib/scout-graph-parse.awk" 2>/dev/null \
    | awk -F'\t' -v s="$1" '
        $1 == "F" && $4 == "slug" && $5 == s { want[$2] = 1 }
        $1 == "F" && $4 == "dropped" { d[$2] = $5 }
        END { for (i in want) if (i in d) { print d[i]; exit } exit 1 }'
}

# c6_approved_dropped <slug> <feature> -- the `dropped` value from Scout's graph, wherever the
# graph is. Prints it and exits 0, or exits 1 when no graph has an entry for <slug>.
# Looked up in the same places the other readers look (commands/task.md Step 1, context/scout.md S6):
#   1. the checked commit's own tree
#   2. the metadata branch (its name is `metadata_branch:` in the tree's sparkle-config.md)
#   3. the chore/sparkle-admin tip, where a graph waits until its admin PR merges
# For 2 and 3 the remote-tracking ref is tried first because it is the fresher one.
c6_approved_dropped() {
  local slug="$1" feature="$2" mb ref gf out
  mb=$(git -C "$WT" show "$REF:.sparkle/sparkle-config.md" 2>/dev/null | tr -d '\r' \
    | awk '/^metadata_branch:/ { v = $2; sub(/#.*/, "", v); print v; exit }')
  case "$mb" in ""|*[!A-Za-z0-9._/-]*) mb="" ;; esac
  for ref in "$REF" ${mb:+"origin/$mb" "$mb"} origin/chore/sparkle-admin chore/sparkle-admin; do
    # Resolve the name to a commit id first. Under Git Bash on Windows, an argument like
    # `chore/sparkle-admin:.sparkle/roadmap/x.md` (a slash before the colon) is rewritten as a
    # path list before git sees it, so `git show` of a slashed branch name fails there. A
    # commit id has no slash, so `<id>:<path>` is passed through untouched.
    ref=$(git -C "$WT" rev-parse --verify --quiet "$ref^{commit}" 2>/dev/null) || continue
    gf=$(git -C "$WT" show "$ref:.sparkle/roadmap/$feature.md" 2>/dev/null | tr -d '\r')
    [ -n "$gf" ] || continue
    if out=$(printf '%s\n' "$gf" | c6_graph_dropped "$slug") && [ -n "$out" ]; then
      printf '%s\n' "$out"; return 0
    fi
  done
  return 1
}

# c6_demanded_workers <slug> -- the workers a no-spec task owes: every quality step's worker,
# unless the task dropped that step with a reason. A task that dropped `build` with a reason
# dropped the quality steps with it (context/scout.md "Steps"). The dropped list comes from,
# in order:
#   1. the task's entry in Scout's graph (its roadmap feature file), read from the checked
#      commit's tree, then the metadata branch, then the chore/sparkle-admin tip -- see
#      c6_approved_dropped. A human approved that graph, so it wins over the task file.
#   2. only when no graph has the entry anywhere: the `dropped:` line in the task file's
#      frontmatter, which /sparkle:task copied from the graph entry. The model wrote that
#      copy, so it is the fallback and never the first choice. A step in it still needs a
#      reason (c6_excused_steps).
#   3. neither: nothing was dropped, so all four are demanded -- a task with no graph
#      entry keeps all four
c6_demanded_workers() {
  local slug="$1" tf feature dropped="" excused
  tf=$(git -C "$WT" show "$REF:.sparkle/tasks/$slug.md" 2>/dev/null | tr -d '\r')
  feature=$(printf '%s\n' "$tf" | c6_frontmatter_value feature)
  case "$feature" in ""|*[!a-z0-9-]*) feature="" ;; esac
  if [ -n "$feature" ]; then
    dropped=$(c6_approved_dropped "$slug" "$feature") || dropped=""
  fi
  [ -n "$dropped" ] || dropped=$(printf '%s\n' "$tf" | c6_frontmatter_value dropped)
  excused=" $(printf '%s' "$dropped" | c6_excused_steps | tr '\n' ' ') "
  case "$excused" in *" build "*) return 0 ;; esac
  case "$excused" in *" tests-first "*) ;; *) echo build-tdd-agent ;; esac
  case "$excused" in *" verifier "*) ;; *) echo build-verifier-agent ;; esac
  case "$excused" in *" standards "*) ;; *) echo build-standards-agent ;; esac
  case "$excused" in *" adversarial "*) ;; *) echo build-adversarial-verifier-agent ;; esac
}

c6_branch=$(git -C "$WT" branch --show-current 2>/dev/null)
case "$c6_branch" in
  feature/*|task/*)
    c6_slug="${c6_branch#*/}"
    c6_root=$(git -C "$WT" rev-parse --show-toplevel 2>/dev/null)
    c6_task="$c6_root/.sparkle/tasks/$c6_slug.md"
    c6_common=$(git -C "$WT" rev-parse --git-common-dir 2>/dev/null)
    case "$c6_common" in /*|[A-Za-z]:*) ;; *) c6_common="$WT/$c6_common" ;; esac
    if [ -f "$c6_task" ] && grep -q '^## Implementation Roadmap[[:space:]]*$' "$c6_task"; then
      c6_check_workers "$c6_slug" "$c6_common" $WORKERS
    elif [ "${c6_branch#task/}" != "$c6_branch" ] && git -C "$WT" cat-file -e "$REF:.sparkle/tasks/$c6_slug.md" 2>/dev/null; then
      # shellcheck disable=SC2046  # one worker name per word is the point
      c6_check_workers "$c6_slug" "$c6_common" $(c6_demanded_workers "$c6_slug")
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
