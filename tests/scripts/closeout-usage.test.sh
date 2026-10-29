#!/usr/bin/env bash
# Tests for scripts/closeout-usage.sh — the close-out's "how the task was done" lines
# (ROADMAP.md Phase 97). The token sums themselves are tested in
# tests/python/test_claude_telemetry_usage.py; this file tests what the script adds:
# Scout's numbers from the graph, and the dispatch log from the git common dir.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

GUARD="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/closeout-usage.sh"

mk_task_repo() {
  local r
  r=$(mk_repo)
  mkdir -p "$r/.sparkle/roadmap"
  printf -- '---\nversion: next\ntasks:\n  - slug: login\n    goal: g\n    blocked_by: []\n    route: fast\n    est_context_tokens: 10000\n    measured_tokens: 4200\n  - slug: bare\n    goal: g\n    blocked_by: []\n    route: fast\ncreated: 2026-10-29\n---\n' \
    > "$r/.sparkle/roadmap/feat.md"
  git -C "$r" add -A && git -C "$r" commit -qm graph
  printf '%s' "$r"
}

# transcript <config-dir> <session> <input-tokens>
transcript() {
  mkdir -p "$1/projects/p"
  printf '{"type":"assistant","message":{"id":"%s-m","model":"claude-opus-5-5","usage":{"input_tokens":%s,"output_tokens":0}}}\n' \
    "$2" "$3" > "$1/projects/p/$2.jsonl"
}

r=$(mk_task_repo)
F="$r/.sparkle/roadmap/feat.md"
CFG="$TEST_TMP/config"
transcript "$CFG" s1 2000
printf '1\tbuild-tdd-agent\tlogin\ts1\n' > "$r/.git/sparkle-dispatches.log"

t "U1: Scout's estimate and measurement come from the task's graph entry"
CLAUDE_CONFIG_DIR="$CFG" CLAUDE_CODE_SESSION_ID="" run_guard --root "$r" login "$F"
expect_exit 0
expect_out "- Scout estimate: 10000 (peak context 0.20x the estimate)"
expect_out "- Scout measured: 4200"

t "U1: tokens come from the sessions the repo's dispatch log names"
expect_out "- Tokens used: 2000 ("
expect_out "- Models: claude-opus-5-5"

t "U2: the log is found from a worktree too, through the git common dir"
git -C "$r" worktree add -q "$TEST_TMP/wt" -b task/login >/dev/null 2>&1
CLAUDE_CONFIG_DIR="$CFG" CLAUDE_CODE_SESSION_ID="" run_guard --root "$TEST_TMP/wt" login "$F"
expect_exit 0
expect_out "- Tokens used: 2000 ("

t "U3: a task with no Scout numbers in its entry says - for them"
CLAUDE_CONFIG_DIR="$CFG" CLAUDE_CODE_SESSION_ID="" run_guard --root "$r" bare "$F"
expect_exit 0
expect_out "- Scout estimate: -"
expect_out "- Scout measured: -"

t "U4: a slug that is not in the graph is a usage error"
CLAUDE_CONFIG_DIR="$CFG" run_guard --root "$r" nope "$F"
expect_exit 2
expect_out "not in"

t "U5: no dispatch log yet still answers, from this session alone"
r2=$(mk_task_repo)
transcript "$CFG" s5 30
CLAUDE_CONFIG_DIR="$CFG" CLAUDE_CODE_SESSION_ID=s5 run_guard --root "$r2" login "$r2/.sparkle/roadmap/feat.md"
expect_exit 0
expect_out "- Tokens used: 30 ("

t "U6: a missing argument is a usage error"
run_guard --root "$r" login
expect_exit 2
