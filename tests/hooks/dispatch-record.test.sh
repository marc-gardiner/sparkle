#!/usr/bin/env bash
# Tests for hooks/dispatch-record.sh — the PostToolUse hook that records every
# subagent dispatch that ran, for scripts/commit-guard.sh's workers-dispatched (ROADMAP.md Phase 96).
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
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "write the tests")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-tdd-agent	fix-auth"

t "a branch outside scripts/lib/task-branch.sh's prefixes is not a task's: task/, wip/, the old feature/"
  for b in task/fix-auth wip/fix-auth feature/fix-auth; do
    repo=$(on_branch "$b")
    fire "$repo" "$(agent_call sparkle:build-tdd-agent "write the tests")"
    expect_exit 0
    OUTPUT=$(dispatch_log "$repo" | awk -F'	' '{print "slug=[" $3 "]"}'); STATUS=$?
    expect_out "slug=[]"
  done

t "the admin and learning branches are not a task's either: sparkle is not a type"
  for b in sparkle/admin sparkle/learning; do
    repo=$(on_branch "$b")
    fire "$repo" "$(agent_call sparkle:build-tdd-agent "write the tests")"
    OUTPUT=$(dispatch_log "$repo" | awk -F'	' '{print "slug=[" $3 "]"}'); STATUS=$?
    expect_out "slug=[]"
  done

t "an admin or learning branch named in the prompt gives no slug: they are not tasks"
  for b in sparkle/admin sparkle/learning; do
    repo=$(on_branch main-work)
    fire "$repo" "$(agent_call sparkle:build-tdd-agent "the rules are on $b")"
    OUTPUT=$(dispatch_log "$repo" | awk -F'	' '{print "slug=[" $3 "]"}'); STATUS=$?
    expect_out "slug=[]"
  done

t "control: a task branch named in the prompt does give its slug"
  repo=$(on_branch main-work)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "the rules are on chore/tidy-rules")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'	' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[tidy-rules]"

t "every task-branch prefix gives its slug: fix/, refactor/, docs/, chore/"
  for p in fix refactor docs chore; do
    repo=$(on_branch "$p/fix-auth")
    fire "$repo" "$(agent_call sparkle:build-tdd-agent "write the tests")"
    OUTPUT=$(dispatch_log "$repo" | awk -F'	' '{print "slug=[" $3 "]"}'); STATUS=$?
    expect_out "slug=[fix-auth]"
  done

t "a task/<slug> or feature/<slug> name in the prompt is not a slug either"
  repo=$(on_branch main-work)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "branch: task/fix-auth, was feature/fix-auth")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo" | awk -F'	' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[]"

t "a fix/<slug> name in the prompt is the loose match's slug (control)"
  repo=$(on_branch main-work)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "branch: fix/fix-auth")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'	' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[fix-auth]"

t "the record's first field is a clock reading the hook took, not text from the call"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '$1 ~ /^[0-9]+$/ {print "numeric"}'); STATUS=$?
  expect_out "numeric"

t "the record's fourth field is the session that dispatched, for the close-out's token count"
  repo=$(on_branch feat/fix-auth)
  json=$(agent_call sparkle:build-tdd-agent "x" | jq -c '. + {session_id:"8a41bace-7639-4a25"}')
  fire "$repo" "$json"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $3 "|" $4}'); STATUS=$?
  expect_out "4|fix-auth|8a41bace-7639-4a25"

t "a session id that could forge a log line is left out, and the line stays one line"
  repo=$(on_branch feat/fix-auth)
  json=$(agent_call sparkle:build-tdd-agent "x" | jq -c --arg s "$(printf 'a\nb\tc')" '. + {session_id:$s}')
  fire "$repo" "$json"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NR "|" NF "|[" $4 "]"}'); STATUS=$?
  expect_out "1|4|[]"
  expect_no_out "2|"

t "a feat/ branch gives its slug the same way"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-standards-agent "check it")"
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-standards-agent	fix-auth"

t "the old tool name, Task, is recorded like Agent"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-verifier-agent "run it" Task)"
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-verifier-agent	fix-auth"

t "a dispatch from a cwd that is not on the item's branch takes its slug from the prompt"
  repo=$(mk_repo)
  fire "$repo" "$(agent_call sparkle:build-verifier-agent "slug: fix-auth
branch: feat/fix-auth")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-verifier-agent	fix-auth"

# --- which slug wins (v16.4.0) ----------------------------------------------------
# The /sparkle:build session dispatches from the main checkout, which can sit on
# another task's branch. A prompt line that is only `slug: <slug>` names the item
# the dispatcher meant, so it beats the cwd's branch.

t "a 'slug:' line beats the cwd's branch: a build dispatched from another task's checkout is filed under the build"
  repo=$(on_branch feat/other)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "WORKTREE (write ALL files here, absolute paths only): /wt/feat-build-slug
slug: build-slug
Write the tests.")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[build-slug]"
  expect_no_out "slug=[other]"

t "with no 'slug:' line, the cwd's task branch still names the item"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "write the tests")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[fix-auth]"

t "a loose mention in the prompt does not beat the cwd's task branch"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "compare with feat/other and its slug: other")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[fix-auth]"

t "a YAML list item '- slug: x' is not the slug line; the line that is only 'slug: <slug>' wins"
  repo=$(on_branch feat/other)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "earlier tasks:
- slug: not-this-one
  slug: build-slug")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[build-slug]"

t "an indented 'slug:' line counts; 'slug:' inside a sentence does not"
  repo=$(on_branch feat/other)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "the old slug: stale-one was renamed
	slug: build-slug")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[build-slug]"

# Git for Windows' sed drops a CR before a newline by itself, so on Windows this
# passes with or without the hook's `tr -d '\r'`; on Linux the `tr` is what passes it
# (tests/mutants/fold3-orchestrator.tsv marks that break only:linux).
t "a CRLF prompt still matches the 'slug:' line"
  repo=$(on_branch feat/other)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "$(printf 'slug: build-slug\r\nWrite the tests.\r\n')")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[build-slug]"

t "the first 'slug:' line wins over a later one"
  repo=$(on_branch feat/other)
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
  repo=$(on_branch feat/fix-auth)
  git -C "$repo" worktree add -q "$TEST_TMP/wt-dispatch" -b scratch/other >/dev/null 2>&1
  fire "$TEST_TMP/wt-dispatch" "$(agent_call sparkle:build-tdd-agent "slug: fix-auth")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-tdd-agent	fix-auth"

t "the payload's cwd wins over the directory the hook process starts in"
  repo=$(on_branch feat/fix-auth)
  elsewhere=$(mk_repo)
  json=$(jq -cn --arg c "$repo" '{tool_name:"Agent", tool_input:{subagent_type:"sparkle:build-tdd-agent", prompt:"x"}, cwd:$c}')
  fire "$elsewhere" "$json"
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-tdd-agent	fix-auth"
  OUTPUT=$(dispatch_log "$elsewhere"); STATUS=$?
  expect_no_out "build-tdd-agent"

# --- what is not recorded --------------------------------------------------------

t "a Bash call or a write leaves no dispatch record"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/tasks/fix-auth.md"}}'
  expect_exit 0
  fire "$repo" '{"tool_name":"Bash","tool_input":{"command":"git commit -m x"}}'
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_no_out "fix-auth"

t "a dispatch with no agent type leaves no record"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call "" "do something")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_no_out "fix-auth"

t "an agent name that could forge a log line is not recorded"
  # A tab in the name would let one dispatch write a second, made-up record
  # (`x<TAB>build-tdd-agent<TAB>fix-auth`). Agent names are [a-z0-9-] by convention
  # (scripts/agent-registry-guard.sh's agent-frontmatter), so anything else is not a Sparkle agent.
  repo=$(on_branch feat/fix-auth)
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
  repo=$(on_branch feat/fix-auth)
  mkdir -p "$repo/.git/sparkle-dispatches.log"   # a directory where the file should be
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "x")"
  expect_exit 0

t "a payload jq cannot parse is allowed"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" 'not json'
  expect_exit 0

# --- the lens blocks a standards dispatch carried (docs/quality-programme-design.md § The lenses are pasted)
#
# The session pastes `scripts/quality-lenses.sh --inject` into the standards dispatch. The hook
# sees the prompt that was actually sent, re-hashes each pasted lens and records
# <id>:<hash>:ok (or :altered when the text no longer matches its header) as a fifth field.
# scripts/commit-guard.sh's lenses-delivered compares that with the lens files.

# sha <stdin> -- hex SHA-256, independent of the hook's own helper.
sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi; }
LT=$(printf '# Lens: demo\n\nCheck the thing.\n')
LH=$(printf '%s\n' "$LT" | sha)
# lens_prompt <header-hash> <body> -- a dispatch prompt carrying one lens block.
lens_prompt() { printf 'slug: fix-auth\n\nCheck it.\n\n=== LENS demo sha256:%s ===\n%s\n=== END LENS demo ===\n' "$1" "$2"; }

t "lenses: a pasted lens block is recorded as a fifth field, with the hash of the text that was sent"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$(lens_prompt "$LH" "$LT")")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $2 "|" $5}'); STATUS=$?
  expect_out "5|build-standards-agent|lenses=demo:$LH:ok"

t "lenses: text changed after the header was printed is recorded as altered, with the new text's hash"
  repo=$(on_branch feat/fix-auth)
  edited=$(printf '# Lens: demo\n\nCheck nothing.\n')
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$(lens_prompt "$LH" "$edited")")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}'); STATUS=$?
  expect_out "lenses=demo:$(printf '%s\n' "$edited" | sha):altered"
  expect_no_out ":ok"

t "lenses: CRLF line endings and trailing spaces in the paste do not change the hash"
  repo=$(on_branch feat/fix-auth)
  crlf=$(printf '# Lens: demo   \r\n\r\nCheck the thing.\r\n')
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$(lens_prompt "$LH" "$crlf")")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}'); STATUS=$?
  expect_out "lenses=demo:$LH:ok"

t "lenses: a lens file checked out with CRLF line endings injects a block that records as ok"
  # A Windows checkout can give the lens file CRLF endings. The header hash --inject prints
  # must be the hash of the text without the CRs, or the pasted block is called altered.
  repo=$(on_branch feat/fix-auth)
  printf '# Lens: demo\r\n\r\nCheck the thing.\r\n' > "$repo/demo-crlf.md"
  block=$(bash -c '. "$1"; lens_print_block demo "$2"' _ "$ROOT/scripts/lib/lens-block.sh" "$repo/demo-crlf.md")
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$(printf 'slug: fix-auth\n\n%s\n' "$block")")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}'); STATUS=$?
  expect_out "lenses=demo:$LH:ok"
  expect_no_out "altered"

t "lenses: a block with no END line is not counted"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$(printf 'slug: fix-auth\n=== LENS demo sha256:%s ===\n%s\n' "$LH" "$LT")")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF}'); STATUS=$?
  expect_out "4"
  expect_no_out "5"

t "lenses: two blocks are both recorded, in the order they were pasted"
  repo=$(on_branch feat/fix-auth)
  two="$(lens_prompt "$LH" "$LT")
=== LENS other sha256:$LH ===
$LT
=== END LENS other ===
"
  fire "$repo" "$(agent_call sparkle:build-standards-agent "$two")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}'); STATUS=$?
  expect_out "lenses=demo:$LH:ok,other:$LH:ok"

t "lenses: the real loader's --inject output, pasted whole, records every lens as ok"
  repo=$(on_branch feat/fix-auth)
  { printf 'slug: fix-auth\n'; (cd "$repo" && bash "$ROOT/scripts/quality-lenses.sh" --inject 2>/dev/null); } > "$repo/prompt.txt"
  # --rawfile, not --arg: 30 KB of lens text is past Windows' command-line limit.
  fire "$repo" "$(jq -cn --rawfile p "$repo/prompt.txt" \
    '{hook_event_name:"PostToolUse", tool_name:"Agent", tool_input:{subagent_type:"sparkle:build-standards-agent", prompt:$p}, tool_response:{}}')"
  # Count the blocks the loader actually pasted rather than fixing a number: how many lenses
  # load without --task moves whenever a lens gains a condition of its own (docs/quality-programme-design.md § Lenses decide their own n/a took it
  # 14 -> 12).
  pasted=$(grep -c '^=== LENS ' "$repo/prompt.txt")
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' -v want="$pasted" '{n = split($5, a, ","); bad = 0; for (i = 1; i <= n; i++) if (a[i] !~ /:ok$/) bad++; print (want > 0 ? "pasted" : "none") "|" (n == want ? "same" : n "/" want) "|" bad}'); STATUS=$?
  expect_out "pasted|same|0"

# --- the standards report it keeps (docs/quality-programme-design.md § The standards report is kept)
#
# A foreground Agent call's PostToolUse payload carries the subagent's final text in
# tool_response.content and the run's id in tool_response.agentId. A subagent that reports
# through SubagentHandback (auto mode) leaves only a short note there; the report is that
# call's tool_input.message, seen by a PostToolUse hook on SubagentHandback, which fires inside
# the subagent with its agent_id and agent_type
# (https://code.claude.com/docs/en/hooks#posttooluse-input). The hook keeps the standards
# agent's report, from whichever path carried it, for the check that compares its findings
# with its own Lens results line.

# std_done <subagent_type> <prompt> <agentId> <text>... -- a completed foreground dispatch whose
# content holds one text block per <text>.
std_done() {
  local a="$1" p="$2" id="$3"; shift 3
  jq -cn --arg a "$a" --arg p "$p" --arg id "$id" \
    '{hook_event_name:"PostToolUse", tool_name:"Agent", tool_input:{subagent_type:$a, prompt:$p},
      tool_response:{status:"completed", agentId:$id, content:[$ARGS.positional[] | {type:"text", text:.}]}}' \
    --args "$@"
}
# handback <agent_type> <agent_id> <message> -- the PostToolUse payload of a SubagentHandback call.
handback() {
  jq -cn --arg a "$1" --arg id "$2" --arg m "$3" \
    '{hook_event_name:"PostToolUse", tool_name:"SubagentHandback", agent_id:$id, agent_type:$a,
      tool_input:{message:$m}, tool_response:{}}'
}
# launch <subagent_type> <prompt> <agentId> [status] -- the Agent call's PostToolUse payload for a
# background launch: the call returns when the agent starts (probe, Claude Code 2.1.325).
launch() {
  jq -cn --arg a "$1" --arg p "$2" --arg id "$3" --arg st "${4:-async_launched}" \
    '{hook_event_name:"PostToolUse", tool_name:"Agent", session_id:"s-1", tool_input:{subagent_type:$a, prompt:$p, run_in_background:true},
      tool_response:{isAsync:true, status:$st, agentId:$id, description:"d", prompt:$p}}'
}
# stop <agent_type> <agent_id> [last_assistant_message] -- the SubagentStop payload when that
# agent finishes. With no third argument the field is left out, as when the agent ended on a
# hand-back with no closing text (probe, Claude Code 2.1.325).
stop() {
  if [ $# -ge 3 ]; then
    jq -cn --arg a "$1" --arg id "$2" --arg m "$3" \
      '{hook_event_name:"SubagentStop", stop_hook_active:false, agent_id:$id, agent_type:$a, last_assistant_message:$m, background_tasks:[], session_crons:[]}'
  else
    jq -cn --arg a "$1" --arg id "$2" \
      '{hook_event_name:"SubagentStop", stop_hook_active:false, agent_id:$id, agent_type:$a, background_tasks:[], session_crons:[]}'
  fi
}
# report_of <repo> <slug> <agentId> -- the report the hook kept, or nothing.
report_of() { cat "$1/.git/sparkle-reports/$2/$3.md" 2>/dev/null; }
NOTE="This agent's report was delivered to you as a message from \"a1b2c3\" (its SubagentHandback call). Read it there; it is not repeated here."

t "report: a standards report in tool_response.content is kept under its slug and agentId"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  expect_exit 0
  OUTPUT=$(report_of "$repo" fix-auth a1b2c3); STATUS=$?
  expect_out "STANDARDS CHECK: PASS"

t "report: the log line names it in a report= field"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $3 "|" $5}'); STATUS=$?
  expect_out "5|fix-auth|report=a1b2c3"

t "report: several text blocks are kept, in order"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "part one" "part two")"
  OUTPUT=$(report_of "$repo" fix-auth a1b2c3 | tr '\n' '|'); STATUS=$?
  expect_out "part one|part two|"

t "report: on the hand-back path the SubagentHandback message is kept, not the note in content"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(handback sparkle:build-standards-agent a1b2c3 "STANDARDS CHECK: CHANGES REQUIRED")"
  expect_exit 0
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "$NOTE")"
  OUTPUT=$(report_of "$repo" fix-auth a1b2c3); STATUS=$?
  expect_out "STANDARDS CHECK: CHANGES REQUIRED"
  expect_no_out "delivered to you"

t "report: the hand-back is moved, not copied: nothing is left waiting"
  OUTPUT=$(ls -A "$repo/.git/sparkle-reports/.pending" 2>/dev/null | wc -l | tr -d ' '); STATUS=$?
  expect_out "0"

t "report: a hand-back writes no log line of its own; the dispatch does"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(handback sparkle:build-standards-agent a1b2c3 "the report")"
  OUTPUT=$(dispatch_log "$repo" | wc -l | tr -d ' '); STATUS=$?
  expect_out "0"

t "report: a hand-back is taken only by the dispatch with its agentId"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(handback sparkle:build-standards-agent a9f9f9 "SOMEONE ELSE'S REPORT")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "MY REPORT")"
  OUTPUT=$(report_of "$repo" fix-auth a1b2c3); STATUS=$?
  expect_out "MY REPORT"
  expect_no_out "SOMEONE ELSE"

t "report: the hand-back with the other agentId is still waiting for its own dispatch"
  OUTPUT=$(cat "$repo/.git/sparkle-reports/.pending/a9f9f9.md" 2>/dev/null); STATUS=$?
  expect_out "SOMEONE ELSE'S REPORT"

t "report: another agent's hand-back is not kept"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(handback sparkle:build-tdd-agent a1b2c3 "tdd report")"
  expect_exit 0
  OUTPUT=$(ls -A "$repo/.git/sparkle-reports/.pending" 2>/dev/null | wc -l | tr -d ' '); STATUS=$?
  expect_out "0"

t "report: another agent's dispatch keeps no report and gets no report field"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(std_done sparkle:build-tdd-agent "slug: fix-auth" a1b2c3 "TDD COMPLETE")"
  OUTPUT=$( { [ -e "$repo/.git/sparkle-reports" ] && echo "kept"; dispatch_log "$repo" | awk -F'\t' '{print "NF=" NF}'; } ); STATUS=$?
  expect_out "NF=4"
  expect_no_out "kept"

t "report: an agentId that could leave the folder is refused, on both paths"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(handback sparkle:build-standards-agent "../../escape" "x")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" "../../escape" "y")"
  expect_exit 0
  OUTPUT=$( { find "$repo/.git" -name 'escape*' 2>/dev/null; [ -e "$repo/escape.md" ] && echo "escaped"; dispatch_log "$repo" | awk -F'\t' '{print "NF=" NF}'; } ); STATUS=$?
  expect_out "NF=4"
  expect_no_out "escape"

t "report: a dispatch with no slug keeps no report; it counts for nothing"
  repo=$(mk_repo)
  fire "$repo" "$(std_done sparkle:build-standards-agent "check it" a1b2c3 "STANDARDS CHECK: PASS")"
  OUTPUT=$( { [ -e "$repo/.git/sparkle-reports" ] && echo "kept"; dispatch_log "$repo" | awk -F'\t' '{print "NF=" NF "|slug=[" $3 "]"}'; } ); STATUS=$?
  expect_out "NF=4|slug=[]"
  expect_no_out "kept"

t "report: a background launch carries no report, and none is kept"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(launch sparkle:build-standards-agent "slug: fix-auth" a1b2c3)"
  OUTPUT=$( { [ -e "$repo/.git/sparkle-reports/fix-auth" ] && echo "kept"; dispatch_log "$repo" | awk -F'\t' '{print "NF=" NF}'; echo end; } ); STATUS=$?
  expect_out "end"
  expect_no_out "NF="
  expect_no_out "kept"

t "report: with lens blocks too, lenses= is the fifth field and report= the sixth"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(std_done sparkle:build-standards-agent "$(lens_prompt "$LH" "$LT")" a1b2c3 "STANDARDS CHECK: PASS")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $5 "|" $6}'); STATUS=$?
  expect_out "6|lenses=demo:$LH:ok|report=a1b2c3"

t "lens_last_standards finds lenses= by its key, not by position"
  log="$TEST_TMP/keyed.log"
  printf '100\tbuild-standards-agent\tfix-auth\ts1\treport=a1\n' > "$log"
  OUTPUT="[$(bash -c '. "$1"; lens_last_standards "$2" fix-auth 0' _ "$ROOT/scripts/lib/lens-block.sh" "$log")]"; STATUS=0
  [ "$OUTPUT" = "[]" ] && _ok || _no "a line with no lenses= field gave lenses" "$OUTPUT"
  printf '200\tbuild-standards-agent\tfix-auth\ts1\treport=a2\tlenses=demo:%s:ok\n' "$LH" >> "$log"
  OUTPUT="[$(bash -c '. "$1"; lens_last_standards "$2" fix-auth 0' _ "$ROOT/scripts/lib/lens-block.sh" "$log")]"; STATUS=0
  [ "$OUTPUT" = "[demo:$LH:ok]" ] && _ok || _no "expected the lenses after report=" "$OUTPUT"

# --- the rules block a dispatch carried (ROADMAP.md Phase 56, item 56a) ------------------
#
# A dispatch can carry `scripts/agent-rules-select.sh --inject`'s rules block. The hook
# re-hashes each rule block and records <rule>:<hash>:ok (or :altered) in a last field
# `rules=...`, and `rules=none` for a block with no rule in it. The lens record is unchanged.

RT=$(printf -- '---\nname: naming\npriority: high\n---\n\nName things plainly.\n')
RH=$(printf '%s\n' "$RT" | sha)
# rules_prompt <header-hash> <body> -- a dispatch prompt carrying a rules block of one rule.
rules_prompt() { printf 'slug: fix-auth\n\nBuild it.\n\n=== RULES 1 ===\n=== RULE _learned/naming.md sha256:%s ===\n%s\n=== END RULE _learned/naming.md ===\n=== END RULES ===\n' "$1" "$2"; }

t "rules: a pasted rules block is recorded as a rules= field, with the hash of the text that was sent"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "$(rules_prompt "$RH" "$RT")")"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $2 "|" $5}'); STATUS=$?
  expect_out "5|build-tdd-agent|rules=_learned/naming.md:$RH:ok"

t "rules: a rule's text changed after its header was printed is recorded as altered"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "$(rules_prompt "$RH" "Name nothing.")")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}'); STATUS=$?
  expect_out "rules=_learned/naming.md:$(printf 'Name nothing.\n' | sha):altered"
  expect_no_out ":ok"

t "rules: an empty block is recorded as rules=none"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "$(printf 'slug: fix-auth\n=== RULES 0 ===\n=== END RULES ===\n')")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $5}'); STATUS=$?
  expect_out "5|rules=none"

t "rules: control -- a dispatch with no rules block gets no rules field"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "slug: fix-auth")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF}'); STATUS=$?
  expect_out "4"
  expect_no_out "rules="

t "rules: a block with no END RULES line is not counted"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "$(rules_prompt "$RH" "$RT" | sed '/^=== END RULES ===$/d')")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF}'); STATUS=$?
  expect_out "4"

t "rules: a block holding fewer rules than its header declares is not counted"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "$(rules_prompt "$RH" "$RT" | sed 's/^=== RULES 1 ===$/=== RULES 2 ===/')")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF}'); STATUS=$?
  expect_out "4"

t "rules: a rule block outside a RULES block is not counted, even with an empty block after it"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "$(rules_prompt "$RH" "$RT" | sed '/^=== RULES 1 ===$/d; /^=== END RULES ===$/d'; printf '=== RULES 0 ===\n=== END RULES ===\n')")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $5}'); STATUS=$?
  expect_out "5|rules=none"
  expect_no_out "naming.md"

t "rules: a rule name that could forge a log entry is not counted"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(agent_call sparkle:build-tdd-agent "$(rules_prompt "$RH" "$RT" | sed 's/_learned\/naming.md/a,b:c.md/g')")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $5}'); STATUS=$?
  expect_out "4|"
  expect_no_out "a,b"

t "rules: with lens blocks and a report too, the lens and report fields stay as they were and rules= comes last"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(std_done sparkle:build-standards-agent "$(lens_prompt "$LH" "$LT")
$(rules_prompt "$RH" "$RT")" a1b2c3 "STANDARDS CHECK: PASS")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $5 "|" $6 "|" $7}'); STATUS=$?
  expect_out "7|lenses=demo:$LH:ok|report=a1b2c3|rules=_learned/naming.md:$RH:ok"

t "rules: the real selector's --inject output, pasted whole, records every rule as ok"
  repo=$(on_branch feat/fix-auth)
  mkdir -p "$repo/.sparkle/agent-rules/_learned"
  printf -- '---\nname: a\npriority: high\nglobs: ["*.ts"]\n---\n\nUse four spaces.   \r\n' > "$repo/.sparkle/agent-rules/a.md"
  printf -- '---\nname: b\npriority: low\nglobs: ["src/**"]\n---\n\nKeep files short.\n' > "$repo/.sparkle/agent-rules/_learned/b.md"
  bash "$ROOT/scripts/rules-index.sh" "$repo/.sparkle" >/dev/null 2>&1
  { printf 'slug: fix-auth\n'; bash "$ROOT/scripts/agent-rules-select.sh" --root "$repo" --inject src/x.ts 2>/dev/null; } > "$repo/prompt.txt"
  fire "$repo" "$(jq -cn --rawfile p "$repo/prompt.txt" \
    '{hook_event_name:"PostToolUse", tool_name:"Agent", tool_input:{subagent_type:"sparkle:build-tdd-agent", prompt:$p}, tool_response:{}}')"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}' | sed 's/:[0-9a-f]\{64\}:/:H:/g'); STATUS=$?
  expect_out "rules=a.md:H:ok,_learned/b.md:H:ok"

# --- background dispatches (B6-1) ----------------------------------------------------
#
# A background agent's Agent call returns when it starts (`status: async_launched`), so a line
# written then would claim an agent ran that may never finish. The line is parked at
# <git common dir>/sparkle-launches/<agentId>.launch and written when SubagentStop fires with
# that agent_id, which a probe on Claude Code 2.1.325 showed is the launch's agentId. Each case
# that now writes a line has a twin that the unsafe case near it still writes none.

t "background: a launch alone writes no line -- the agent has only started"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(launch sparkle:build-tdd-agent "slug: fix-auth" a1b2c3)"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo" | wc -l | tr -d ' '); STATUS=$?
  expect_out "0"

t "background: its finish writes the launch's line, with the launch's slug and session"
  fire "$repo" "$(stop sparkle:build-tdd-agent a1b2c3)"
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NR "|" NF "|" $2 "|" $3 "|" $4}'); STATUS=$?
  expect_out "1|4|build-tdd-agent|fix-auth|s-1"

t "background: the pair is used up -- nothing is left parked"
  OUTPUT="[$(ls -A "$repo/.git/sparkle-launches" 2>/dev/null)]"; STATUS=0
  expect_out "[]"

t "background: a second finish of the same run writes no second line"
  fire "$repo" "$(stop sparkle:build-tdd-agent a1b2c3)"
  OUTPUT=$(dispatch_log "$repo" | wc -l | tr -d ' '); STATUS=$?
  expect_out "1"

t "background: the finish can come before the launch's hook, and the line is written once"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(stop sparkle:build-tdd-agent a1b2c3)"
  OUTPUT=$(dispatch_log "$repo" | wc -l | tr -d ' '); STATUS=$?
  expect_out "0"
  fire "$repo" "$(launch sparkle:build-tdd-agent "slug: fix-auth" a1b2c3)"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NR "|" $2 "|" $3}'); STATUS=$?
  expect_out "1|build-tdd-agent|fix-auth"
  expect_no_out "2|"

t "background: a finish for another run's agent id writes nothing for this launch"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(launch sparkle:build-tdd-agent "slug: fix-auth" a1b2c3)"
  fire "$repo" "$(stop sparkle:build-tdd-agent a9f9f9)"
  OUTPUT=$(dispatch_log "$repo" | wc -l | tr -d ' '); STATUS=$?
  expect_out "0"

t "background: a finish whose agent type is not the launch's writes nothing"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(launch sparkle:build-tdd-agent "slug: fix-auth" a1b2c3)"
  fire "$repo" "$(stop sparkle:build-standards-agent a1b2c3)"
  OUTPUT=$(dispatch_log "$repo" | wc -l | tr -d ' '); STATUS=$?
  expect_out "0"

t "background: a launch with no agentId cannot be tied to a finish, and parks nothing"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(launch sparkle:build-tdd-agent "slug: fix-auth" "")"
  fire "$repo" "$(stop sparkle:build-tdd-agent "")"
  expect_exit 0
  OUTPUT="[$(dispatch_log "$repo")$(ls -A "$repo/.git/sparkle-launches" 2>/dev/null)]"; STATUS=0
  expect_out "[]"

t "background: a status other than completed is a launch, not a finish"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(launch sparkle:build-tdd-agent "slug: fix-auth" a1b2c3 running)"
  OUTPUT=$(dispatch_log "$repo" | wc -l | tr -d ' '); STATUS=$?
  expect_out "0"
  fire "$repo" "$(stop sparkle:build-tdd-agent a1b2c3)"
  OUTPUT=$(dispatch_log "$repo" | wc -l | tr -d ' '); STATUS=$?
  expect_out "1"

t "background: an agent id that could leave the folder is refused at the finish"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(stop sparkle:build-standards-agent "../../escape" "report text")"
  expect_exit 0
  OUTPUT=$( { find "$repo/.git" -name '*escape*' 2>/dev/null; [ -e "$repo/escape.stop" ] && echo "escaped"; echo end; } ); STATUS=$?
  expect_out "end"
  expect_no_out "escape"

t "background: a finish outside a git repository allows and writes nothing"
  dir="$TEST_TMP/not-a-repo-stop"; mkdir -p "$dir"
  fire "$dir" "$(stop sparkle:build-tdd-agent a1b2c3)"
  expect_exit 0

t "background: the launch's lens and rules fields are written on the finish's line, in order"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(launch sparkle:build-standards-agent "$(lens_prompt "$LH" "$LT")
$(rules_prompt "$RH" "$RT")" a1b2c3)"
  fire "$repo" "$(handback sparkle:build-standards-agent a1b2c3 "STANDARDS CHECK: PASS")"
  fire "$repo" "$(stop sparkle:build-standards-agent a1b2c3)"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NF "|" $5 "|" $6 "|" $7}'); STATUS=$?
  expect_out "7|lenses=demo:$LH:ok|report=a1b2c3|rules=_learned/naming.md:$RH:ok"

t "background report, auto mode: the hand-back is filed under the slug at the finish, with no hand edit"
  repo=$(on_branch main-work)
  fire "$repo" "$(launch sparkle:build-standards-agent "slug: fix-auth" a1b2c3)"
  fire "$repo" "$(handback sparkle:build-standards-agent a1b2c3 "STANDARDS CHECK: CHANGES REQUIRED")"
  OUTPUT="[$(report_of "$repo" fix-auth a1b2c3)]"; STATUS=0
  expect_out "[]"
  fire "$repo" "$(stop sparkle:build-standards-agent a1b2c3)"
  OUTPUT=$(report_of "$repo" fix-auth a1b2c3); STATUS=$?
  expect_out "STANDARDS CHECK: CHANGES REQUIRED"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $3 "|" $5}'); STATUS=$?
  expect_out "fix-auth|report=a1b2c3"

t "background report, no hand-back: the finish's last_assistant_message is the report"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(launch sparkle:build-standards-agent "slug: fix-auth" a1b2c3)"
  fire "$repo" "$(stop sparkle:build-standards-agent a1b2c3 "STANDARDS CHECK: PASS")"
  OUTPUT=$(report_of "$repo" fix-auth a1b2c3); STATUS=$?
  expect_out "STANDARDS CHECK: PASS"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $5}'); STATUS=$?
  expect_out "report=a1b2c3"

t "background report: closing text after a hand-back does not replace the hand-back"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(launch sparkle:build-standards-agent "slug: fix-auth" a1b2c3)"
  fire "$repo" "$(handback sparkle:build-standards-agent a1b2c3 "THE REPORT")"
  fire "$repo" "$(stop sparkle:build-standards-agent a1b2c3 "Report delivered.")"
  OUTPUT=$(report_of "$repo" fix-auth a1b2c3); STATUS=$?
  expect_out "THE REPORT"
  expect_no_out "Report delivered"

t "background report: a launch that never finishes files no report and writes no line"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(launch sparkle:build-standards-agent "slug: fix-auth" a1b2c3)"
  fire "$repo" "$(handback sparkle:build-standards-agent a1b2c3 "THE REPORT")"
  OUTPUT=$( { [ -e "$repo/.git/sparkle-reports/fix-auth" ] && echo "kept"; dispatch_log "$repo"; echo end; } ); STATUS=$?
  expect_out "end"
  expect_no_out "kept"
  expect_no_out "build-standards-agent"

t "background: dispatch_launched names the parked launch by agent and slug, and only that one"
  # Still parked from the case above.
  OUTPUT=$(bash -c '. "$1"; dispatch_launched "$2" build-standards-agent fix-auth; echo "other=[$(dispatch_launched "$2" build-standards-agent other)]"; echo "tdd=[$(dispatch_launched "$2" build-tdd-agent fix-auth)]"' \
    _ "$ROOT/scripts/lib/lens-block.sh" "$repo/.git"); STATUS=$?
  expect_out "a1b2c3"
  expect_out "other=[]"
  expect_out "tdd=[]"

t "foreground, no hand-back: the finish comes first, the Agent call writes one line and leaves nothing parked"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(stop sparkle:build-standards-agent a1b2c3 "STANDARDS CHECK: PASS")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print NR "|" $5}'); STATUS=$?
  expect_out "1|report=a1b2c3"
  expect_no_out "2|"
  OUTPUT="[$(ls -A "$repo/.git/sparkle-launches" 2>/dev/null)$(ls -A "$repo/.git/sparkle-reports/.pending" 2>/dev/null)]"; STATUS=0
  expect_out "[]"
# --- what the standards agent read (reads) ---------------------------------------------
#
# When the standards agent stops, the hook lists the files it opened with Read from the agent's own
# transcript (SubagentStop's `agent_transcript_path`) and files the list beside its report, for
# scripts/standards-report-check.sh's reads check. Shape from a probe on Claude Code 2.1.325: one JSON line
# per message; a tool call is a `tool_use` block (name, id, input) in an assistant line and its
# result a `tool_result` block (tool_use_id, optional is_error) in the next user line.

# tcall <id> <tool> <input json> -- an assistant line holding one tool call; tres <id> [error] --
# the user line holding its result.
tcall() { jq -cn --arg id "$1" --arg n "$2" --argjson i "$3" '{type:"assistant", message:{content:[{type:"tool_use", id:$id, name:$n, input:$i}]}}'; }
tres() { jq -cn --arg id "$1" --arg e "${2:-}" '{type:"user", message:{content:[{type:"tool_result", tool_use_id:$id, content:"x"} + (if $e == "" then {} else {is_error:true} end)]}}'; }
# rread <id> <path> [error] -- a Read call and its result.
rread() { tcall "$1" Read "$(jq -cn --arg p "$2" '{file_path:$p}')"; tres "$1" "${3:-}"; }
# stop_t <agent_type> <agent_id> <transcript path> -- the SubagentStop payload with its transcript.
stop_t() {
  jq -cn --arg a "$1" --arg id "$2" --arg tp "$3" \
    '{hook_event_name:"SubagentStop", stop_hook_active:false, agent_id:$id, agent_type:$a, agent_transcript_path:$tp, background_tasks:[], session_crons:[]}'
}
# transcript <agentId> -- the path a transcript for that agent has: .../subagents/agent-<id>.jsonl.
transcript() { mkdir -p "$TEST_TMP/sess/subagents"; printf '%s' "$TEST_TMP/sess/subagents/agent-$1.jsonl"; }
# reads_of <repo> <slug> <agentId> -- the list the hook kept, or nothing.
reads_of() { cat "$1/.git/sparkle-reports/$2/$3.reads" 2>/dev/null; }

t "reads: the files the standards agent opened with Read are filed beside its report"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a1b2c3)
  { rread t1 "C:/w/src/a.py"; rread t2 "C:/w/src/b.py"; } > "$tp"
  fire "$repo" "$(stop_t sparkle:build-standards-agent a1b2c3 "$tp")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  OUTPUT=$(reads_of "$repo" fix-auth a1b2c3 | tr '\n' '|'); STATUS=$?
  expect_out "C:/w/src/a.py|C:/w/src/b.py|"

t "reads: the list is moved, not copied: nothing is left waiting"
  OUTPUT=$(ls -A "$repo/.git/sparkle-reports/.pending" 2>/dev/null | wc -l | tr -d ' '); STATUS=$?
  expect_out "0"

t "reads: a Grep, a Glob and a shell command over a file are not a Read of it"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a1b2c3)
  { tcall g1 Grep '{"pattern":"x","path":"C:/w/src/grep.py"}'; tres g1
    tcall g2 Glob '{"pattern":"*.py","path":"C:/w/src/glob"}'; tres g2
    tcall g3 Bash '{"command":"cat /w/src/cat.py"}'; tres g3
    rread r1 "C:/w/src/read.py"; } > "$tp"
  fire "$repo" "$(stop_t sparkle:build-standards-agent a1b2c3 "$tp")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  OUTPUT=$(reads_of "$repo" fix-auth a1b2c3 | tr '\n' '|'); STATUS=$?
  expect_out "C:/w/src/read.py|"
  expect_no_out "grep.py"
  expect_no_out "glob"
  expect_no_out "cat.py"

t "reads: a Read that failed, and a Read with no result, opened nothing"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a1b2c3)
  { rread r1 "C:/w/src/missing.py" error
    tcall r2 Read '{"file_path":"C:/w/src/unanswered.py"}'
    rread r3 "C:/w/src/ok.py"; } > "$tp"
  fire "$repo" "$(stop_t sparkle:build-standards-agent a1b2c3 "$tp")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  OUTPUT=$(reads_of "$repo" fix-auth a1b2c3 | tr '\n' '|'); STATUS=$?
  expect_out "C:/w/src/ok.py|"
  expect_no_out "missing.py"
  expect_no_out "unanswered.py"

t "reads: a Windows path is kept as the tool call spelled it, and a half-written last line is skipped"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a1b2c3)
  { rread t1 'C:\Users\m\proj\a.py'; printf '{"type":"assistant","message":{"content":[{"type":"tool_u'; } > "$tp"
  fire "$repo" "$(stop_t sparkle:build-standards-agent a1b2c3 "$tp")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  OUTPUT=$(reads_of "$repo" fix-auth a1b2c3 | tr '\n' '|'); STATUS=$?
  expect_out 'C:\Users\m\proj\a.py|'

t "reads: a transcript with no Read gives an empty list, which is not the same as no list"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a1b2c3)
  { tcall g1 Grep '{"pattern":"x","path":"C:/w/a.py"}'; tres g1; } > "$tp"
  fire "$repo" "$(stop_t sparkle:build-standards-agent a1b2c3 "$tp")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  [ -f "$repo/.git/sparkle-reports/fix-auth/a1b2c3.reads" ] && [ ! -s "$repo/.git/sparkle-reports/fix-auth/a1b2c3.reads" ] && _ok || _no "empty list" "expected an empty a1b2c3.reads"

t "reads: no transcript path in the payload writes no list (standards-report-check's reads then fails closed)"
  repo=$(on_branch feat/fix-auth)
  fire "$repo" "$(stop sparkle:build-standards-agent a1b2c3)"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  expect_exit 0
  [ ! -e "$repo/.git/sparkle-reports/fix-auth/a1b2c3.reads" ] && _ok || _no "list" "a list was written with no transcript"
  OUTPUT=$(report_of "$repo" fix-auth a1b2c3); STATUS=$?
  expect_out "STANDARDS CHECK: PASS"

t "reads: a transcript that cannot be read writes no list"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a1b2c3); rm -f "$tp"
  fire "$repo" "$(stop_t sparkle:build-standards-agent a1b2c3 "$tp")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  [ ! -e "$repo/.git/sparkle-reports/fix-auth/a1b2c3.reads" ] && _ok || _no "list" "a list was written for a missing transcript"

t "reads: a transcript that is not this agent's (agent-<id>.jsonl) writes no list"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a9f9f9)
  rread t1 "C:/w/src/a.py" > "$tp"
  fire "$repo" "$(stop_t sparkle:build-standards-agent a1b2c3 "$tp")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  [ ! -e "$repo/.git/sparkle-reports/fix-auth/a1b2c3.reads" ] && _ok || _no "list" "a list was written from another agent's transcript"

t "reads: control, the same transcript under the agent's own name is listed"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a1b2c3)
  rread t1 "C:/w/src/a.py" > "$tp"
  fire "$repo" "$(stop_t sparkle:build-standards-agent a1b2c3 "$tp")"
  fire "$repo" "$(std_done sparkle:build-standards-agent "slug: fix-auth" a1b2c3 "STANDARDS CHECK: PASS")"
  OUTPUT=$(reads_of "$repo" fix-auth a1b2c3); STATUS=$?
  expect_out "C:/w/src/a.py"

t "reads: only the standards agent's reads are kept; another agent's finish files none"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a1b2c3)
  rread t1 "C:/w/src/a.py" > "$tp"
  fire "$repo" "$(launch sparkle:build-tdd-agent "slug: fix-auth" a1b2c3)"
  fire "$repo" "$(stop_t sparkle:build-tdd-agent a1b2c3 "$tp")"
  OUTPUT="[$(ls -A "$repo/.git/sparkle-reports" 2>/dev/null)]"; STATUS=0
  expect_out "[]"

t "reads: a background run's list is filed when its finish pairs with its launch"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a1b2c3)
  rread t1 "C:/w/src/a.py" > "$tp"
  fire "$repo" "$(launch sparkle:build-standards-agent "slug: fix-auth" a1b2c3)"
  fire "$repo" "$(handback sparkle:build-standards-agent a1b2c3 "STANDARDS CHECK: PASS")"
  fire "$repo" "$(stop_t sparkle:build-standards-agent a1b2c3 "$tp")"
  OUTPUT=$(reads_of "$repo" fix-auth a1b2c3; report_of "$repo" fix-auth a1b2c3); STATUS=$?
  expect_out "C:/w/src/a.py"
  expect_out "STANDARDS CHECK: PASS"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print $2 "|" $5}'); STATUS=$?
  expect_out "build-standards-agent|report=a1b2c3"

t "reads: a launch that never finishes files no list and no line (twin: the finish above files both)"
  repo=$(on_branch feat/fix-auth)
  tp=$(transcript a1b2c3)
  rread t1 "C:/w/src/a.py" > "$tp"
  fire "$repo" "$(launch sparkle:build-standards-agent "slug: fix-auth" a1b2c3)"
  [ ! -e "$repo/.git/sparkle-reports/fix-auth/a1b2c3.reads" ] && _ok || _no "list" "a list was filed before the agent finished"
  OUTPUT=$(dispatch_log "$repo" | wc -l | tr -d ' '); STATUS=$?
  expect_out "0"

# --- how it is wired -----------------------------------------------------------

t "hooks.json runs it on SubagentStop, for Sparkle's agents, where a background dispatch finishes"
  OUTPUT=$(jq -r '.hooks.SubagentStop[]? | select(.hooks[].command | test("dispatch-record\\.sh")) | .matcher' \
    "$ROOT/hooks/hooks.json" 2>&1); STATUS=$?
  expect_out "^sparkle:"
  # The matcher is a regular expression (https://code.claude.com/docs/en/hooks#subagentstop):
  # it must match a plugin agent's type and not an internal agent's empty one.
  m=$(jq -r '.hooks.SubagentStop[]? | select(.hooks[].command | test("dispatch-record\\.sh")) | .matcher' "$ROOT/hooks/hooks.json")
  OUTPUT="$(printf 'sparkle:build-tdd-agent\n' | grep -cE "$m")|$(printf '\n' | grep -cE "$m")"; STATUS=0
  expect_out "1|0"

t "hooks.json runs it on PostToolUse for SubagentHandback, where an auto-mode report arrives"
  OUTPUT=$(jq -r '.hooks.PostToolUse[]? | select(.hooks[].command | test("dispatch-record\\.sh")) | .matcher' \
    "$ROOT/hooks/hooks.json" 2>&1); STATUS=$?
  expect_out "SubagentHandback"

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
