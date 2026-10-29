#!/usr/bin/env bash
# Tests for scripts/scout-ready.sh (ROADMAP.md Phase 89 — which task in Scout's graph is next).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

GUARD="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/scout-ready.sh"

entry() { # entry <slug> <blocked_by> <route>
  printf '  - slug: %s\n    goal: g\n    blocked_by: %s\n    route: %s\n' "$1" "$2" "$3"
}

# mk_graph_repo — a repo whose feature file chains a -> (b, c) -> d.
mk_graph_repo() {
  local r
  r=$(mk_repo)
  mkdir -p "$r/.sparkle/roadmap" "$r/.sparkle/completed"
  {
    printf -- '---\nversion: next\ntasks:\n'
    entry a-task '[]' fast
    entry b-task '[a-task]' full
    entry c-task '[a-task]' fast
    entry d-task '[b-task, c-task]' full
    printf -- 'created: 2026-10-29\n---\n'
  } > "$r/.sparkle/roadmap/feat.md"
  git -C "$r" add -A && git -C "$r" commit -qm "graph"
  printf '%s' "$r"
}

close_out() { # close_out <repo> <slug> — what /sparkle:ship leaves behind
  printf 'done\n' > "$1/.sparkle/completed/$2-closeout.md"
  git -C "$1" add -A && git -C "$1" commit -qm "close $2"
}

r=$(mk_graph_repo)
F="$r/.sparkle/roadmap/feat.md"

t "R1: with nothing done, only the unblocked task is ready"
run_guard --root "$r" "$F"
expect_exit 0
expect_out "a-task	ready	fast	-"
t "R1: b-task waits on a-task"
expect_out "b-task	blocked	full	a-task"
t "R1: next is a-task"
expect_out "next	a-task"

t "R2: a close-out document on the ref marks a task done and frees its dependents"
close_out "$r" a-task
run_guard --root "$r" "$F"
expect_out "a-task	done"
expect_out "b-task	ready"
expect_out "c-task	ready"
t "R2: next is the first ready task in file order"
expect_out "next	b-task"
t "R2: d-task still names both tasks it waits on"
expect_out "d-task	blocked	full	b-task,c-task"

t "R3: another task's close-out that starts with this slug does not mark it done"
# A task 'c-task' and some other task 'c-task-extra': the second one closing out
# must not count for the first.
printf 'x\n' > "$r/.sparkle/completed/c-task-extra-closeout.md"
git -C "$r" add -A && git -C "$r" commit -qm "noise"
run_guard --root "$r" "$F"
expect_out "c-task	ready"

t "R4: --ref reads completed state from that ref, not the working tree"
git -C "$r" branch -q before-b HEAD
close_out "$r" b-task
close_out "$r" c-task
run_guard --root "$r" --ref before-b "$F"
expect_out "d-task	blocked	full	b-task,c-task"
t "R4: at HEAD, d-task is ready"
run_guard --root "$r" "$F"
expect_out "d-task	ready"
expect_out "next	d-task"

t "R5: all done prints next -"
close_out "$r" d-task
run_guard --root "$r" "$F"
expect_out "next	-"

t "U1: a bad ref is a usage error"
run_guard --root "$r" --ref no-such-branch "$F"
expect_exit 2

t "U2: a file with no tasks is a usage error"
printf -- '---\nversion: next\n---\n' > "$r/empty.md"
run_guard --root "$r" "$r/empty.md"
expect_exit 2
