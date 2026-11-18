#!/usr/bin/env bash
# Tests for hooks/session-notice.sh -- the UserPromptSubmit and PostModelSwitch hook that warns,
# in one line, about a reused session and about a model that differs from the command's
# recommendation.
#
# Payloads have the fields Claude Code sent in a probe on 2.1.325 (hooks/session-notice.sh
# header): UserPromptSubmit carries session_id, transcript_path, cwd and prompt; PostModelSwitch
# carries from_model and to_model. The hook is piped each one against throwaway git repos. It
# warns and never blocks, so every case also checks exit 0.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
HOOK="${SESSION_NOTICE_HOOK:-$ROOT/hooks/session-notice.sh}"

# prompt <session> <cwd> <prompt> [transcript] -- a UserPromptSubmit payload.
prompt() {
  jq -cn --arg s "$1" --arg d "$2" --arg p "$3" --arg t "${4:-}" \
    '{hook_event_name:"UserPromptSubmit", session_id:$s, cwd:$d, prompt:$p, prompt_id:"p1", permission_mode:"default"}
     + (if $t == "" then {} else {transcript_path:$t} end)'
}
# switch <session> <cwd> <to_model> -- a PostModelSwitch payload.
switch() {
  jq -cn --arg s "$1" --arg d "$2" --arg m "$3" \
    '{hook_event_name:"PostModelSwitch", session_id:$s, cwd:$d, from_model:"claude-haiku-5-5", to_model:$m, requested_model:"x", source:"command"}'
}
# fire <payload> -- runs the hook. Sets STATUS and OUTPUT.
fire() { OUTPUT=$(printf '%s' "$1" | bash "$HOOK" 2>&1); STATUS=$?; }
# msg -- the systemMessage in OUTPUT, or nothing.
msg() { printf '%s' "$OUTPUT" | jq -r '.systemMessage // empty' 2>/dev/null; }
log() { cat "$1/.git/sparkle-sessions.log" 2>/dev/null; }

# transcript <file> <model> -- a transcript whose last assistant message ran on <model>.
transcript() {
  printf '%s\n' '{"type":"user","message":{"content":"hi"}}' \
    "{\"type\":\"assistant\",\"message\":{\"model\":\"$2\",\"content\":\"ok\"}}" > "$1"
}

# mk_task <slug> <model> -- a repo on feat/<slug>, with the graph on the metadata branch giving
# the task <model> (as tests/scripts/task-model.test.sh builds it).
mk_task() {
  local repo base
  repo=$(mk_repo)
  base=$(git -C "$repo" symbolic-ref --short HEAD)
  mkdir -p "$repo/.sparkle/tasks" "$repo/.sparkle/roadmap"
  printf 'metadata_branch: %s\n' "$base" > "$repo/.sparkle/sparkle-config.md"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: %s\n    model: %s\n    effort: medium\n---\n\n# Feature\n' \
    "$1" "$2" > "$repo/.sparkle/roadmap/feat-x.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm config
  set_origin_head "$repo" "$base"
  git -C "$repo" checkout -qb "feat/$1"
  printf -- '---\nslug: %s\nfeature: feat-x\n---\n\n# t\n' "$1" > "$repo/.sparkle/tasks/$1.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm "task($1)"
  printf '%s' "$repo"
}

t "hooks.json runs the hook on UserPromptSubmit and on PostModelSwitch, and nowhere that can block"
  for ev in UserPromptSubmit PostModelSwitch; do
    OUTPUT=$(jq -r --arg e "$ev" '.hooks[$e][]?.hooks[]? | select(.command | test("session-notice\\.sh")) | .command' "$ROOT/hooks/hooks.json")
    expect_out "hooks/session-notice.sh"
  done
  OUTPUT=$(jq -r '[.hooks.PreToolUse[]?.hooks[]? | select(.command | test("session-notice"))] | length' "$ROOT/hooks/hooks.json")
  expect_out "0"

R=$(mk_repo)

t "the first Sparkle command of a session prints nothing, exits 0, and is recorded"
  fire "$(prompt s1 "$R" '/sparkle:spec add-login')"
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"
  OUTPUT=$(log "$R" | awk -F'\t' '{print $2 "|" $3 "|" $4 "|" $5}'); STATUS=0
  expect_out "s1|command|spec|add-login"

t "the second Sparkle command in the same session warns once, naming the first, and exits 0"
  fire "$(prompt s1 "$R" '/sparkle:build add-login')"
  expect_exit 0
  OUTPUT=$(msg); expect_out "this session already ran /sparkle:spec"
  [ "$(printf '%s\n' "$OUTPUT" | wc -l)" -eq 1 ] && _ok || _no "expected one line" "$OUTPUT"

t "the warning is a systemMessage and never a block"
  fire "$(prompt s1 "$R" '/sparkle:close add-login')"
  OUTPUT=$(printf '%s' "$OUTPUT" | jq -r 'keys | join(",")')
  expect_out "systemMessage"
  expect_no_out "decision"

t "another session's commands do not count"
  fire "$(prompt s2 "$R" '/sparkle:build add-login')"
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "go does not warn, and is not recorded"
  R2=$(mk_repo)
  fire "$(prompt g1 "$R2" '/sparkle:spec x')"
  fire "$(prompt g1 "$R2" '/sparkle:go')"
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output on go" "$OUTPUT"
  OUTPUT=$(log "$R2" | cut -f4 | tr '\n' ','); STATUS=0
  expect_out "spec,"
  expect_no_out "go"

t "doctor does not warn, and a command after go or doctor is a first command"
  R3=$(mk_repo)
  fire "$(prompt d1 "$R3" '/sparkle:go')"
  fire "$(prompt d1 "$R3" '/sparkle:doctor')"
  [ -z "$OUTPUT" ] && _ok || _no "expected no output on doctor" "$OUTPUT"
  fire "$(prompt d1 "$R3" '/sparkle:build x')"
  [ -z "$OUTPUT" ] && _ok || _no "expected no output on the first command after go and doctor" "$OUTPUT"

t "twin: build after build in one session warns (the same stage twice is a reused session)"
  fire "$(prompt d1 "$R3" '/sparkle:build x')"
  OUTPUT=$(msg); expect_out "already ran /sparkle:build"

t "a prompt that is not a Sparkle command prints nothing and is not recorded"
  R4=$(mk_repo)
  fire "$(prompt n1 "$R4" 'please run /sparkle:build later')"
  fire "$(prompt n1 "$R4" '/other:build x')"
  expect_exit 0
  [ -z "$OUTPUT" ] && [ -z "$(log "$R4")" ] && _ok || _no "expected nothing" "$OUTPUT"

t "outside a git repository: exit 0, no output, no error"
  D=$(mktemp -d "$TEST_TMP/nogit.XXXXXX")
  fire "$(prompt o1 "$D" '/sparkle:spec x')"
  fire "$(prompt o1 "$D" '/sparkle:build x')"
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "input that is not JSON, and an empty one, exit 0 and print nothing"
  fire 'not json at all'
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"
  fire ''
  expect_exit 0

# --- the model warning ------------------------------------------------------

t "spec on a session switched to Sonnet warns: the recommendation is Opus"
  M1=$(mk_repo)
  fire "$(switch m1 "$M1" claude-sonnet-5-5)"
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "a model switch prints nothing" "$OUTPUT"
  fire "$(prompt m1 "$M1" '/sparkle:spec x')"
  expect_exit 0
  OUTPUT=$(msg); expect_out "recommended on opus"
  expect_out "this session is on sonnet"

t "spec on a session that is on Opus prints nothing"
  fire "$(switch m2 "$M1" claude-opus-4-7)"
  fire "$(prompt m2 "$M1" '/sparkle:spec x')"
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "the newest PostModelSwitch wins over an older one"
  fire "$(switch m3 "$M1" claude-haiku-5-5)"
  fire "$(switch m3 "$M1" claude-opus-4-7)"
  fire "$(prompt m3 "$M1" '/sparkle:spec x')"
  [ -z "$OUTPUT" ] && _ok || _no "the session is on Opus now" "$OUTPUT"

t "reflect and roadmap recommend Sonnet: Opus warns, Sonnet does not"
  fire "$(switch m4 "$M1" claude-opus-4-7)"
  fire "$(prompt m4 "$M1" '/sparkle:reflect x')"
  OUTPUT=$(msg); expect_out "recommended on sonnet"
  fire "$(switch m5 "$M1" claude-sonnet-5-5)"
  fire "$(prompt m5 "$M1" '/sparkle:roadmap view')"
  [ -z "$OUTPUT" ] && _ok || _no "Sonnet matches" "$OUTPUT"

t "ignite and c4 recommend Sonnet, not pin it: Opus warns, Sonnet does not"
  fire "$(switch m6 "$M1" claude-opus-5-5)"
  fire "$(prompt m6 "$M1" '/sparkle:ignite')"
  OUTPUT=$(msg); expect_out "/sparkle:ignite is recommended on sonnet"
  fire "$(switch m7 "$M1" claude-opus-5-5)"
  fire "$(prompt m7 "$M1" '/sparkle:c4 --dry-run')"
  OUTPUT=$(msg); expect_out "/sparkle:c4 is recommended on sonnet"
  fire "$(switch m8 "$M1" claude-sonnet-5-5)"
  fire "$(prompt m8 "$M1" '/sparkle:ignite')"
  [ -z "$OUTPUT" ] && _ok || _no "Sonnet matches" "$OUTPUT"

t "bug-hunt and docs-review recommend Sonnet: Opus warns, Sonnet does not"
  fire "$(switch m9 "$M1" claude-opus-5-5)"
  fire "$(prompt m9 "$M1" '/sparkle:bug-hunt 3')"
  OUTPUT=$(msg); expect_out "/sparkle:bug-hunt is recommended on sonnet"
  fire "$(switch m10 "$M1" claude-opus-5-5)"
  fire "$(prompt m10 "$M1" '/sparkle:docs-review docs')"
  OUTPUT=$(msg); expect_out "/sparkle:docs-review is recommended on sonnet"
  fire "$(switch m11 "$M1" claude-sonnet-5-5)"
  fire "$(prompt m11 "$M1" '/sparkle:docs-review --scan-only')"
  [ -z "$OUTPUT" ] && _ok || _no "Sonnet matches" "$OUTPUT"

t "unknown model: no record and no transcript, so nothing is said"
  fire "$(prompt u1 "$M1" '/sparkle:spec x')"
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "an unknown model id is unknown, not a mismatch"
  fire "$(switch u2 "$M1" some-other-model)"
  fire "$(prompt u2 "$M1" '/sparkle:spec x')"
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "no transcript record: the last assistant message's model is the session's"
  transcript "$TEST_TMP/tr-sonnet.jsonl" claude-sonnet-5-5
  fire "$(prompt u3 "$M1" '/sparkle:spec x' "$TEST_TMP/tr-sonnet.jsonl")"
  OUTPUT=$(msg); expect_out "this session is on sonnet"
  transcript "$TEST_TMP/tr-opus.jsonl" claude-opus-4-7
  fire "$(prompt u4 "$M1" '/sparkle:spec x' "$TEST_TMP/tr-opus.jsonl")"
  [ -z "$OUTPUT" ] && _ok || _no "Opus matches" "$OUTPUT"

t "a switch record beats the transcript: the user switched after the last reply"
  fire "$(switch u5 "$M1" claude-opus-4-7)"
  fire "$(prompt u5 "$M1" '/sparkle:spec x' "$TEST_TMP/tr-sonnet.jsonl")"
  [ -z "$OUTPUT" ] && _ok || _no "the session is on Opus after the switch" "$OUTPUT"

t "a transcript that is missing is unknown, not an error"
  fire "$(prompt u6 "$M1" '/sparkle:spec x' "$TEST_TMP/no-such.jsonl")"
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "build recommends the task's model from Scout's graph: Opus session on a Sonnet task warns"
  T1=$(mk_task demo sonnet)
  fire "$(switch b1 "$T1" claude-opus-4-7)"
  fire "$(prompt b1 "$T1" '/sparkle:build demo')"
  expect_exit 0
  OUTPUT=$(msg); expect_out "recommended on sonnet for demo"
  expect_out "this session is on opus"

t "build on a session whose model matches the task's prints nothing"
  fire "$(switch b2 "$T1" claude-sonnet-5-5)"
  fire "$(prompt b2 "$T1" '/sparkle:verify demo')"
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "build with no slug, or a task with no graph entry: the task's model is unknown, nothing is said"
  fire "$(switch b3 "$T1" claude-opus-4-7)"
  fire "$(prompt b3 "$T1" '/sparkle:build')"
  [ -z "$OUTPUT" ] && _ok || _no "no slug" "$OUTPUT"
  fire "$(switch b4 "$T1" claude-opus-4-7)"
  fire "$(prompt b4 "$T1" '/sparkle:close other-task')"
  [ -z "$OUTPUT" ] && _ok || _no "no graph entry" "$OUTPUT"

t "a build from the main checkout finds the task's own work tree"
  T2=$(mk_task wt-demo opus)
  git -C "$T2" checkout -q "$(git -C "$T2" symbolic-ref refs/remotes/origin/HEAD | sed 's#^refs/heads/##')"
  git -C "$T2" worktree add -q "$TEST_TMP/wt-demo-tree" feat/wt-demo
  fire "$(switch b5 "$T2" claude-haiku-5-5)"
  fire "$(prompt b5 "$T2" '/sparkle:build wt-demo')"
  expect_exit 0
  OUTPUT=$(msg); expect_out "recommended on opus for wt-demo"

t "both warnings arrive as two lines of one message"
  fire "$(switch c1 "$M1" claude-sonnet-5-5)"
  fire "$(prompt c1 "$M1" '/sparkle:reflect x')"
  fire "$(prompt c1 "$M1" '/sparkle:spec x')"
  OUTPUT=$(msg)
  [ "$(printf '%s\n' "$OUTPUT" | wc -l)" -eq 2 ] && _ok || _no "expected two lines" "$OUTPUT"
