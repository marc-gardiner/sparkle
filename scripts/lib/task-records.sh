# shellcheck shell=bash
# Readers for the records a task leaves behind. Sourced, not run.
#
# Shared by scripts/capture-facts.sh (the capture's numbers, which counts what these print)
# and scripts/sparkle-findings.sh (what Sparkle itself should learn from the task, which lists
# it), so the two cannot read the same record two ways.
#
#   tr_ledger <task-file>      the Trust Ledger, as 12 numbers on one line (below)
#   tr_guard_entries <task-file>  each `## Guard & Recovery Log` entry, one per line
#   tr_fix_logs <root>         one line per fix-loop iteration log under <root>/.sparkle/.test-logs
#   tr_log_check_failure <check> <dir> <text> [<slug>]  a check that just failed records itself
#   tr_check_failures <root> <slug>  the recorded failures of one task, one line per failed run

# tr_ledger <task-file> -- one awk pass over the `## Trust Ledger` yaml blocks. Prints, space
# separated: phases, approved, changes-requested, verifier lines, tests passing, tests total,
# mutation lines, killed, mutants total, adversarial tests kept, standards lines, rule
# violations fixed.
# A block is a numeric `phase:` or `phase: -` (the one block of a task that drops `spec`, which has
# no phases: it counts as one unit built); the template's example (`- phase: [N]`) is not.
# A mutant that survived is one that was not killed, so survivors = total - killed; the
# free-text survivor list is not parsed (build's Sparkle-files update writes it inline, and counting commas
# in prose would be a guess).
tr_ledger() {
  awk '
    { sub(/\r$/, "") }
    /^## / { sec = $0; sub(/^## +/, "", sec); sub(/[[:space:]]+$/, "", sec); next }
    sec != "Trust Ledger" { next }
    /^[[:space:]]*-[[:space:]]+phase:[[:space:]]*([0-9]+|-)([[:space:]]|$)/ { phases++ }
    phases == 0 { next }
    /verifier:/ && match($0, /tests:[[:space:]]*[0-9]+\/[0-9]+/) {
      s = substr($0, RSTART, RLENGTH); sub(/tests:[[:space:]]*/, "", s); split(s, a, "/")
      pass += a[1]; tot += a[2]; vers++
    }
    /mutation:/ && match($0, /[0-9]+\/[0-9]+ killed/) {
      s = substr($0, RSTART, RLENGTH); sub(/ killed/, "", s); split(s, a, "/")
      kill += a[1]; mt += a[2]; muts++
    }
    /adversarial_tests_kept:/ { k = $0; sub(/^.*kept:[[:space:]]*/, "", k); kept += k + 0 }
    /rule_violations_fixed:/ && match($0, /rule_violations_fixed:[[:space:]]*[0-9]+/) {
      r = substr($0, RSTART, RLENGTH); sub(/^.*:[[:space:]]*/, "", r); fixed += r + 0; stds++
    }
    /verdict:/ {
      v = $0; sub(/^.*verdict:[[:space:]]*/, "", v); sub(/[,}[:space:]].*$/, "", v)
      if (v == "approved") ok++; else if (v == "changes-requested") cr++
    }
    END { print phases+0, ok+0, cr+0, vers+0, pass+0, tot+0, muts+0, kill+0, mt+0, kept+0, stds+0, fixed+0 }
  ' "$1"
}

# tr_guard_entries <task-file> -- the `## Guard & Recovery Log` entries (commands/build.md: one
# line per commit-guard FAIL or recovery-ladder firing), each without its leading `- `. The
# lines are model-written: a caller that prints more than a count reads only the shapes it
# knows from them.
tr_guard_entries() {
  awk '
    { sub(/\r$/, "") }
    /^## / { insec = ($0 ~ /^## +Guard & Recovery Log[[:space:]]*$/); next }
    insec && /^[[:space:]]*-[[:space:]]+[^[:space:]]/ { sub(/^[[:space:]]*-[[:space:]]+/, ""); print }
  ' "$1"
}

# tr_fix_logs <root> -- one tab-separated line per iteration log, `<root>/.sparkle/.test-logs/
# <loop>-iter-<N>.md` (agents/build-tdd-agent.md), in name order:
#   <loop> TAB <yes|no> TAB <step>
# <yes> when a `Fix Applied: yes` line is in it. <loop> is the file name before `-iter-`, or `?`
# when that is not [a-z0-9-]. <step> is what the `Trigger:` line begins with, `verifier` or
# `review finding` (the ceiling check's reading), or `-`. Nothing else from the log is printed: it is model-written.
tr_fix_logs() {
  local dir="$1/.sparkle/.test-logs" f name loop fix step
  [ -d "$dir" ] || return 0
  while IFS= read -r f; do
    name="${f##*/}"; loop="${name%-iter-*}"
    case "$loop" in ""|*[!a-z0-9-]*) loop="?" ;; esac
    fix=no
    grep -qE '^[[:space:]]*Fix Applied:[[:space:]]*yes' "$f" 2>/dev/null && fix=yes
    step=$(sed -nE 's/^[[:space:]]*Trigger:[[:space:]]*(verifier|review finding)([[:space:]].*)?$/\1/p' "$f" 2>/dev/null | head -1 | tr -d '\r')
    printf '%s\t%s\t%s\n' "$loop" "$fix" "${step:--}"
  done < <(find "$dir" -maxdepth 1 -type f -name '*-iter-*.md' 2>/dev/null | sort)
}

# tr_log_check_failure <check> <dir> <text> [<slug>] -- called by a check (standards-report-check,
# investigation-guard, adversarial-guard) when it is about to exit 1, so sparkle-findings.sh can
# read what no other record holds. Appends one line to <git common dir>/sparkle-check-failures.log
# (a sibling of sparkle-dispatches.log):
#   <epoch> TAB <check> TAB <slug> TAB <check names>
# <dir> is any directory inside the task's checkout. <slug> is its branch's task slug unless the
# caller passes it. <text> is the check's failure output; only the check names at the start of
# its lines (readable, root-cause, kept-clean) are kept, because the rest is free text. Never fails and prints nothing:
# a check's exit code is the gate, and a log that cannot be written must not change it.
tr_log_check_failure() {
  local check="$1" dir="$2" text="$3" slug="${4:-}" common branch ids
  common=$(git -C "$dir" rev-parse --git-common-dir 2>/dev/null) || return 0
  case "$common" in /*|[A-Za-z]:*) ;; *) common="$dir/$common" ;; esac
  if [ -z "$slug" ]; then
    # shellcheck source=task-branch.sh
    . "$(dirname "${BASH_SOURCE[0]}")/task-branch.sh" 2>/dev/null || true
    branch=$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null)
    tb_load >/dev/null 2>&1
    slug=$(tb_slug_of "$branch" 2>/dev/null) || slug=""
  fi
  ids=$(printf '%s\n' "$text" | sed -nE 's/^[[:space:]-]*(FAIL[[:space:]]+)?([a-z][a-z0-9]*(-[a-z0-9]+)*):.*$/\2/p' | sort -u | paste -sd, -)
  printf '%s\t%s\t%s\t%s\n' "$(date +%s)" "$check" "${slug:--}" "${ids:--}" \
    >> "$common/sparkle-check-failures.log" 2>/dev/null
  return 0
}

# tr_check_failures <root> <slug> -- the failures tr_log_check_failure recorded for <slug>, read
# from the log beside <root>'s git common dir, one line per failed run: `<check> TAB <check names>`.
tr_check_failures() {
  local root="$1" slug="$2" common
  common=$(git -C "$root" rev-parse --git-common-dir 2>/dev/null) || return 0
  case "$common" in /*|[A-Za-z]:*) ;; *) common="$root/$common" ;; esac
  [ -f "$common/sparkle-check-failures.log" ] || return 0
  awk -F'\t' -v s="$slug" '$3 == s { print $2 "\t" $4 }' "$common/sparkle-check-failures.log"
}
