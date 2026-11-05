#!/usr/bin/env bash
# Tests for hooks/dispatch-record.sh — the PostToolUse hook that records every
# subagent dispatch that ran, for scripts/commit-guard.sh C6 (ROADMAP.md Phase 96).
#
# The record is the evidence that the TDD, verifier, standards and adversarial
# agents actually ran, rather than the build session doing their steps itself and
# saying so. These cases moved here from workflow-transition-guard.test.sh when the
# record left that hook (ROADMAP.md Phase 97), and run against the same JSON a
# PostToolUse event carries (https://code.claude.com/docs/en/hooks#posttooluse-input).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
DHOOK="${DISPATCH_HOOK:-$ROOT/hooks/dispatch-record.sh}"

# fire <cwd> <json> — pipe a hook payload in from <cwd>. Sets STATUS and OUTPUT.
fire() {
  OUTPUT=$(cd "$1" && printf '%s' "$2" | bash "$DHOOK" 2>&1)
  STATUS=$?
}

# agent_call <subagent_type> <prompt> [tool_name] — a PostToolUse payload for one dispatch.
agent_call() {
  jq -cn --arg a "$1" --arg p "$2" --arg t "${3:-Agent}" \
    '{hook_event_name:"PostToolUse", tool_name:$t, tool_input:{subagent_type:$a, prompt:$p}, tool_response:{}}'
}

# dispatch_log <repo> — the log the hook keeps, or nothing.
dispatch_log() { cat "$1/.git/sparkle-dispatches.log" 2>/dev/null; }

# on_branch <branch> — a repo checked out on <branch>.
on_branch() {
  local repo
  repo=$(mk_repo)
  git -C "$repo" checkout -qb "$1"
  printf '%s' "$repo"
}

# --- what is recorded ----------------------------------------------------------

t "a dispatch is recorded: agent and the branch's slug"
  repo=$(on_branch task/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "write the tests")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-tdd-agent	fix-auth"

t "the record's first field is a clock reading the hook took, not text from the call"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '$1 ~ /^[0-9]+$/ {print "numeric"}'); STATUS=$?
  expect_out "numeric"

t "the record's fourth field is the session that dispatched, for the close-out's token count"
  repo=$(on_branch task/fix-auth)
  json=$(agent_call sparkle:build-tdd-agent "x" | jq -c '. + {session_id:"8a41bace-7639-4a25"}')
  fire "$repo" "$json"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $3 "|" $4}'); STATUS=$?
  expect_out "4|fix-auth|8a41bace-7639-4a25"

t "a session id that could forge a log line is left out, and the line stays one line"
  repo=$(on_branch task/fix-auth)
  json=$(agent_call sparkle:build-tdd-agent "x" | jq -c --arg s "$(printf 'a\nb\tc')" '. + {session_id:$s}')
  fire "$repo" "$json"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NR "|" NF "|[" $4 "]"}'); STATUS=$?
  expect_out "1|4|[]"
  expect_no_out "2|"

t "a feature/ branch gives its slug the same way"
  repo=$(on_branch feature/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-standards-agent "check it")"
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-standards-agent	fix-auth"

t "the old tool name, Task, is recorded like Agent"
  repo=$(on_branch task/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-verifier-agent "run it" Task)"
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-verifier-agent	fix-auth"

t "a dispatch from a cwd that is not on the item's branch takes its slug from the prompt"
  repo=$(mk_repo)
  fire "$repo" "$(agent_call sparkle:build-verifier-agent "slug: fix-auth
branch: task/fix-auth")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-verifier-agent	fix-auth"

# --- which slug wins (v16.4.0) ----------------------------------------------------
# The /sparkle:build session dispatches from the main checkout, which can sit on
# another task's branch. A prompt line that is only `slug: <slug>` names the item
# the dispatcher meant, so it beats the cwd's branch.

t "a 'slug:' line beats the cwd's branch: a build dispatched from another task's checkout is filed under the build"
  repo=$(on_branch task/other)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "WORKTREE (write ALL files here, absolute paths only): /wt/feature-build-slug
slug: build-slug
Write the tests.")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[build-slug]"
  expect_no_out "slug=[other]"

t "with no 'slug:' line, the cwd's task branch still names the item"
  repo=$(on_branch task/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "write the tests")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[fix-auth]"

t "a loose mention in the prompt does not beat the cwd's task branch"
  repo=$(on_branch task/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "compare with feature/other and its slug: other")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[fix-auth]"

t "a YAML list item '- slug: x' is not the slug line; the line that is only 'slug: <slug>' wins"
  repo=$(on_branch task/other)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "earlier tasks:
- slug: not-this-one
  slug: build-slug")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[build-slug]"

t "an indented 'slug:' line counts; 'slug:' inside a sentence does not"
  repo=$(on_branch task/other)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "the old slug: stale-one was renamed
	slug: build-slug")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[build-slug]"

# Git for Windows' sed drops a CR before a newline by itself, so on Windows this
# passes with or without the hook's `tr -d '\r'`; on Linux the `tr` is what passes it
# (tests/mutants/fold3-orchestrator.tsv marks that break only:linux).
t "a CRLF prompt still matches the 'slug:' line"
  repo=$(on_branch task/other)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "$(printf 'slug: build-slug\r\nWrite the tests.\r\n')")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[build-slug]"

t "the first 'slug:' line wins over a later one"
  repo=$(on_branch task/other)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "slug: build-slug
context from an earlier dispatch:
slug: later-slug")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[build-slug]"

t "a dispatch that names no item is recorded with no slug"
  repo=$(mk_repo)
  fire "$repo" "$(agent_call sparkle:build-verifier-agent "run the tests")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[]"

t "a record is shared by every worktree of the repo"
  repo=$(on_branch task/fix-auth)
  git -C "$repo" worktree add -q "$TEST_TMP/wt-dispatch" -b scratch/other >/dev/null 2>&1
  fire "$TEST_TMP/wt-dispatch" "$(agent_call sparkle:build-tdd-agent "slug: fix-auth")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-tdd-agent	fix-auth"

t "the payload's cwd wins over the directory the hook process starts in"
  repo=$(on_branch task/fix-auth)
  elsewhere=$(mk_repo)
  json=$(jq -cn --arg c "$repo" '{tool_name:"Agent", tool_input:{subagent_type:"sparkle:build-tdd-agent", prompt:"x"}, cwd:$c}')
  fire "$elsewhere" "$json"
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-tdd-agent	fix-auth"
  OUTPUT=$(dispatch_log "$elsewhere"); STATUS=$?
  expect_no_out "build-tdd-agent"

# --- what is not recorded --------------------------------------------------------

t "a Bash call or a write leaves no dispatch record"
  repo=$(on_branch task/fix-auth)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/tasks/fix-auth.md"}}'
  expect_exit 0
  fire "$repo" '{"tool_name":"Bash","tool_input":{"command":"git commit -m x"}}'
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_no_out "fix-auth"

t "a dispatch with no agent type leaves no record"
  repo=$(on_branch task/fix-auth)
  fire "$repo" "$(agent_call "" "do something")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_no_out "fix-auth"

t "an agent name that could forge a log line is not recorded"
  # A tab in the name would let one dispatch write a second, made-up record
  # (`x<TAB>build-tdd-agent<TAB>fix-auth`). Agent names are [a-z0-9-] by convention
  # (scripts/agent-registry-guard.sh A1), so anything else is not a Sparkle agent.
  repo=$(on_branch task/fix-auth)
  fire "$repo" "$(agent_call "$(printf 'x\tbuild-tdd-agent')" "slug: fix-auth")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_no_out "build-tdd-agent"

# --- it never blocks -----------------------------------------------------------

t "outside a git repository it allows and writes nothing"
  dir="$TEST_TMP/not-a-repo"; mkdir -p "$dir"
  fire "$dir" "$(agent_call sparkle:build-tdd-agent "slug: fix-auth")"
  expect_exit 0

t "an unwritable log does not block the call"
  repo=$(on_branch task/fix-auth)
  mkdir -p "$repo/.git/sparkle-dispatches.log"   # a directory where the file should be
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "x")"
  expect_exit 0

t "a payload jq cannot parse is allowed"
  repo=$(on_branch task/fix-auth)
  fire "$repo" 'not json'
  expect_exit 0

# --- the lens blocks a standards dispatch carried (docs/quality-programme-design.md § 20) ----
#
# The session pastes `scripts/quality-lenses.sh --inject` into the standards dispatch. The hook
# sees the prompt that was actually sent, re-hashes each pasted lens and records
# <id>:<hash>:ok (or :altered when the text no longer matches its header) as a fifth field.
# scripts/commit-guard.sh C7 compares that with the lens files.

# sha <stdin> -- hex SHA-256, independent of the hook's own helper.
sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi; }
LT=$(printf '# Lens: demo\n\nCheck the thing.\n')
LH=$(printf '%s\n' "$LT" | sha)
# lens_prompt <header-hash> <body> -- a dispatch prompt carrying one lens block.
lens_prompt() { printf 'slug: fix-auth\n\nCheck it.\n\n=== LENS demo sha256:%s ===\n%s\n=== END LENS demo ===\n' "$1" "$2"; }

t "lenses: a pasted lens block is recorded as a fifth field, with the hash of the text that was sent"
  repo=$(on_branch task/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$(lens_prompt "$LH" "$LT")")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $2 "|" $5}'); STATUS=$?
  expect_out "5|build-standards-agent|lenses=demo:$LH:ok"

t "lenses: text changed after the header was printed is recorded as altered, with the new text's hash"
  repo=$(on_branch task/fix-auth)
  edited=$(printf '# Lens: demo\n\nCheck nothing.\n')
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$(lens_prompt "$LH" "$edited")")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}'); STATUS=$?
  expect_out "lenses=demo:$(printf '%s\n' "$edited" | sha):altered"
  expect_no_out ":ok"

t "lenses: CRLF line endings and trailing spaces in the paste do not change the hash"
  repo=$(on_branch task/fix-auth)
  crlf=$(printf '# Lens: demo   \r\n\r\nCheck the thing.\r\n')
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$(lens_prompt "$LH" "$crlf")")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}'); STATUS=$?
  expect_out "lenses=demo:$LH:ok"

t "lenses: a lens file checked out with CRLF line endings injects a block that records as ok"
  # A Windows checkout can give the lens file CRLF endings. The header hash --inject prints
  # must be the hash of the text without the CRs, or the pasted block is called altered.
  repo=$(on_branch task/fix-auth)
  printf '# Lens: demo\r\n\r\nCheck the thing.\r\n' > "$repo/demo-crlf.md"
  block=$(bash -c '. "$1"; lens_print_block demo "$2"' _ "$ROOT/scripts/lib/lens-block.sh" "$repo/demo-crlf.md")
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$(printf 'slug: fix-auth\n\n%s\n' "$block")")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}'); STATUS=$?
  expect_out "lenses=demo:$LH:ok"
  expect_no_out "altered"

t "lenses: a block with no END line is not counted"
  repo=$(on_branch task/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$(printf 'slug: fix-auth\n=== LENS demo sha256:%s ===\n%s\n' "$LH" "$LT")")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF}'); STATUS=$?
  expect_out "4"
  expect_no_out "5"

t "lenses: two blocks are both recorded, in the order they were pasted"
  repo=$(on_branch task/fix-auth)
  two="$(lens_prompt "$LH" "$LT")
=== LENS other sha256:$LH ===
$LT
=== END LENS other ===
"
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$two")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}'); STATUS=$?
  expect_out "lenses=demo:$LH:ok,other:$LH:ok"

t "lenses: the real loader's --inject output, pasted whole, records every lens as ok"
  repo=$(on_branch task/fix-auth)
  { printf 'slug: fix-auth\n'; (cd "$repo" && bash "$ROOT/scripts/quality-lenses.sh" --inject 2>/dev/null); } > "$repo/prompt.txt"
  # --rawfile, not --arg: 30 KB of lens text is past Windows' command-line limit.
  fire "$repo" "$(jq -cn --rawfile p "$repo/prompt.txt" \
    '{hook_event_name:"PostToolUse", tool_name:"Agent", tool_input:{subagent_type:"sparkle:build-standards-agent", prompt:$p}, tool_response:{}}')"
  # Count the blocks the loader actually pasted rather than fixing a number: how many lenses
  # load without --task moves whenever a lens gains a condition of its own (§ 21 took it 14 -> 12).
  pasted=$(grep -c '^=== LENS ' "$repo/prompt.txt")
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' -v want="$pasted" '{n = split($5, a, ","); bad = 0; for (i = 1; i <= n; i++) if (a[i] !~ /:ok$/) bad++; print (want > 0 ? "pasted" : "none") "|" (n == want ? "same" : n "/" want) "|" bad}'); STATUS=$?
  expect_out "pasted|same|0"

# --- how it is wired -----------------------------------------------------------

t "hooks.json runs it on PostToolUse for Agent and Task, so only a dispatch that ran is recorded"
  # PostToolUse fires only after a tool call succeeds; a blocked or failed dispatch
  # never reaches it (https://code.claude.com/docs/en/hooks#hook-lifecycle).
  OUTPUT=$(jq -r '.hooks.PostToolUse[]? | select(.hooks[].command | test("dispatch-record\\.sh")) | .matcher' \
    "$ROOT/hooks/hooks.json" 2>&1); STATUS=$?
  expect_out "Agent"
  expect_out "Task"

t "it is not also wired on PreToolUse, which would record dispatches that never ran"
  OUTPUT=$(jq -r '[.hooks.PreToolUse[]?.hooks[].command] | map(select(test("dispatch-record\\.sh"))) | length' \
    "$ROOT/hooks/hooks.json" 2>&1); STATUS=$?
  expect_out "0"
