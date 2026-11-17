#!/usr/bin/env bash
# Tests for scripts/release-rollup.sh, the per-version rollup of per-task quality evidence
# (ROADMAP.md Phase 87, Wave 4; docs/quality-programme-design.md § The release rollup).
#
# Every case runs in a REAL throwaway git repo (tests/lib/assert.sh's mk_repo) with the version,
# feature, task and close-out files committed to a real `dev` branch (the metadata branch) and
# the working tree emptied afterwards, so a script that read the working tree would find nothing.
#
# The fixture's known shape, version v1.0.0 (features feat-a, feat-b):
#   t1  closed  phase 1: functional-correctness fail; phase 2: functional-correctness pass,
#               observability pass, llm-security skipped  (the later phase wins: met)
#   t2  closed  spec dropped: functional-correctness pass, observability fail, api-security not covered
#   t5  closed  a task file with no evidence line at all
#   t6  closed  no task file on the branch at all
#   t3  open    a task file with a line, but no close-out: never counted
# and version v2.0.0 (feature feat-c, task t7 closed with a fail) to prove versions do not mix.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
RR="$REPO_ROOT/scripts/release-rollup.sh"

# run_rr <repo> <args>... -- from the project root, as the roadmap command does.
run_rr() { local r="$1"; shift; OUTPUT=$(cd "$r" && bash "$RR" "$@" 2>&1); STATUS=$?; }

L() { printf '    - %s\n' "$1"; }

ledger_task() { # ledger_task <file> <phase-blocks...>: each block is "N|lines"
  local f="$1" b ph body; shift
  { printf '# Task\n\n## Specification\n\nx\n\n## Trust Ledger\n\n```yaml\n'
    for b in "$@"; do
      ph="${b%%|*}" body="${b#*|}"
      printf -- '- phase: %s\n  quality:   # dimension | mode | checker | measured | threshold | result\n%s\n  phase_gate: {verdict: approved}\n' "$ph" "$body"
    done
    printf '```\n'
  } > "$f"
}

nospec_task() { # nospec_task <file> <lines>: a task that drops spec, its one `phase: -` block
  { printf '# Task\n\n## Trust Ledger\n\n```yaml\n'
    printf -- '- phase: -\n  quality:   # dimension | mode | checker | measured | threshold | result\n%s\n  phase_gate: {verdict: n/a — spec dropped}\n```\n' "$2"
  } > "$1"
}

feature_file() { # feature_file <file> <version> <slugs...>
  local f="$1" v="$2" s; shift 2
  { printf -- '---\nversion: %s\nstatus: in_progress\npriority: medium\ncreated: 2026-11-01\ntasks:\n' "$v"
    for s in "$@"; do printf '  - slug: %s\n    goal: g\n' "$s"; done
    printf -- '---\n\n# F\n'
  } > "$f"
}

version_file() { # version_file <file> <status> <features...>
  local f="$1" st="$2" s; shift 2
  { printf -- '---\nstatus: %s\ntarget_date:\nrelease_date:\nfeatures:\n' "$st"
    for s in "$@"; do printf '  - %s\n' "$s"; done
    printf -- '---\n\n# V\n'
  } > "$f"
}

FC_FAIL="$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | no | yes | fail')"
FC_PASS="$(L 'functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass')"
T1P2="$FC_PASS
$(L 'observability | enforce | context/lenses/observability.md | 0 | 0 | pass')
$(L 'llm-security | enforce | context/lenses/llm-security.md | - | 0 | skipped — llm-surface: no')"
T2="$FC_PASS
$(L 'observability | enforce | context/lenses/observability.md | 1 | 0 | fail')
$(L 'api-security | enforce | context/lenses/api-security.md | - | 0 | not covered — no standards.api-security recorded for this task')"

QUALITY_MD='# Quality

## Topology

```yaml
dimensions:
  - id: privacy
    mode: "n/a — the product stores no personal data"
```
'

mk_rr_repo() {
  local r s
  r=$(mk_repo rollup)
  git -C "$r" checkout -q -b dev
  mkdir -p "$r/.sparkle/tasks" "$r/.sparkle/completed" "$r/.sparkle/roadmap/versions"
  printf '%s' "$QUALITY_MD" > "$r/.sparkle/quality.md"
  ledger_task "$r/.sparkle/tasks/t1.md" "1|$FC_FAIL" "2|$T1P2"
  nospec_task "$r/.sparkle/tasks/t2.md" "$T2"
  printf '# Task\n\nnothing recorded\n' > "$r/.sparkle/tasks/t5.md"
  nospec_task "$r/.sparkle/tasks/t3.md" "$FC_PASS"
  nospec_task "$r/.sparkle/tasks/t7.md" "$FC_FAIL"
  for s in t1 t2 t5 t6 t7; do printf '# closed\n' > "$r/.sparkle/completed/$s-closeout.md"; done
  feature_file "$r/.sparkle/roadmap/feat-a.md" v1.0.0 t1 t2
  feature_file "$r/.sparkle/roadmap/feat-b.md" v1.0.0 t3 t5 t6
  feature_file "$r/.sparkle/roadmap/feat-c.md" v2.0.0 t7
  version_file "$r/.sparkle/roadmap/versions/v1.0.0.md" released feat-a feat-b
  version_file "$r/.sparkle/roadmap/versions/v2.0.0.md" active feat-c
  version_file "$r/.sparkle/roadmap/versions/v3.0.0.md" planning feat-b
  git -C "$r" add -A && git -C "$r" commit -qm "metadata"
  git -C "$r" checkout -q -
  rm -rf "$r/.sparkle"
  printf '%s' "$r"
}

# on_dev <repo> <command...> -- run a command on dev (to change the metadata), then come back.
on_dev() { local r="$1"; shift; ( cd "$r" && git checkout -q dev && "$@" && git add -A && git commit -qm x && git checkout -q - ); }

r=$(mk_rr_repo)

run_rr "$r" --ref dev v1.0.0
ALL="$OUTPUT"

t "R0: the fixture prints"
expect_exit 0

t "R1: header: status, features, closed of listed tasks, the open task named"
expect_out "# Release rollup: v1.0.0"
expect_out "- status: released"
expect_out "- features: feat-a, feat-b"
expect_out "- closed tasks: 4 of 5"
expect_out "- open tasks (not counted): t3"

t "R2: a later phase's reading wins, an open task is never counted; t5 and t6 have no evidence"
expect_out "| functional-correctness | 2 | 0 | 0 | 0 | 2 | - |"

t "R3: a fail is a miss, named; the passes elsewhere do not offset it"
expect_out "| observability | 1 | 1 | 0 | 0 | 2 | t2 |"

t "R4: a dimension skipped in the task is Skipped, not Met"
expect_out "| llm-security | 0 | 0 | 1 | 0 | 3 | - |"

t "R5: a 'not covered' line is Not covered, never Met or Missed"
expect_out "| api-security | 0 | 0 | 0 | 1 | 3 | - |"

t "R6: rows are sorted by dimension id"
OUTPUT=$(printf '%s\n' "$ALL" | grep '^| [a-z]' | cut -d'|' -f2 | tr -d ' ' | paste -sd,)
expect_out "api-security,functional-correctness,llm-security,observability"

t "R7: tasks with no evidence line anywhere are named, whether the file is empty or absent"
OUTPUT="$ALL"
expect_out "No evidence lines: t5, t6"

t "R8: a dimension the project marked n/a is listed apart from the table"
expect_out "n/a for this project: privacy (the product stores no personal data)"

t "R9: no total, no score"
expect_no_out "score"
expect_no_out "total"

t "V1: another version counts only its own tasks"
run_rr "$r" --ref dev v2.0.0
expect_exit 0
expect_out "- closed tasks: 1 of 1"
expect_out "| functional-correctness | 0 | 1 | 0 | 0 | 0 | t7 |"

t "V2: a version with closed tasks counts them; one with none says so and prints no table"
run_rr "$r" --ref dev v3.0.0
expect_exit 0
expect_out "closed tasks: 2 of 3"
r2=$(mk_rr_repo)
on_dev "$r2" git rm -q .sparkle/completed/t5-closeout.md .sparkle/completed/t6-closeout.md
run_rr "$r2" --ref dev v3.0.0
expect_exit 0
expect_out "No closed task in this version yet"
expect_no_out "| Dimension |"

t "E1: no --ref is a usage error"
run_rr "$r" v1.0.0
expect_exit 2

t "E2: no such version is a usage error"
run_rr "$r" --ref dev v9.9.9
expect_exit 2

t "E3: no such ref is a usage error"
run_rr "$r" --ref nope v1.0.0
expect_exit 2

t "E4: an unknown flag (no override) is refused"
run_rr "$r" --ref dev --force v1.0.0
expect_exit 2

t "E5: a listed feature that is not on the branch fails closed"
r3=$(mk_rr_repo)
on_dev "$r3" git rm -q .sparkle/roadmap/feat-a.md
run_rr "$r3" --ref dev v1.0.0
expect_exit 1

t "E6: a task whose evidence lines fail their check fails the rollup"
r4=$(mk_rr_repo)
on_dev "$r4" sh -c "printf '# Task\n\n## Trust Ledger\n\n- phase: -\n  quality:\n    - not-a-dimension | enforce | x | 1 | 1 | pass\n' > .sparkle/tasks/t2.md"
run_rr "$r4" --ref dev v1.0.0
expect_exit 1

t "W1: the working tree is never read (the fixture's has no .sparkle)"
if [ ! -e "$r/.sparkle" ]; then _ok; else _no "fixture left a working tree"; fi
