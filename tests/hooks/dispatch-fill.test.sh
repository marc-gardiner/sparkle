#!/usr/bin/env bash
# Tests for hooks/dispatch-fill.sh -- the PreToolUse hook on the Agent tool that puts the lens and
# rules blocks into a Sparkle dispatch in place of the session's fill lines
# (docs/quality-programme-design.md § The lenses are pasted, "The hook fills the blocks").
#
# The payloads are the JSON a PreToolUse event carries for an Agent call
# (https://code.claude.com/docs/en/hooks#pretooluse-input). The hook answers with
# hookSpecificOutput: `allow` and an updatedInput holding the whole input with the new prompt, or
# `deny` with the reason. The words of a fill line reach the loaders as separate arguments, never
# through a shell, so the refusals below are the safety half: each is the case next to one that
# fills.
#
# Twins in tests/scripts/commit-guard.test.sh run this hook and hooks/dispatch-record.sh together
# and show what commit-guard's lenses-delivered makes of the result.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
FHOOK="${FILL_HOOK:-$ROOT/hooks/dispatch-fill.sh}"
DHOOK="$ROOT/hooks/dispatch-record.sh"

# pre_call <cwd> <prompt file> [subagent_type] [tool_name] -- a PreToolUse payload for one Agent
# call, with the other fields a real call has. --rawfile: 40 KB of lens text is past Windows'
# command-line limit.
pre_call() {
  jq -cn --rawfile p "$2" --arg c "$1" --arg a "${3:-sparkle:build-standards-agent}" --arg t "${4:-Agent}" \
    '{hook_event_name:"PreToolUse", tool_name:$t, cwd:$c, session_id:"s-1",
      tool_input:{subagent_type:$a, description:"SL · Standards check", prompt:$p, run_in_background:true}}'
}

# fire <cwd> <prompt file> [subagent_type] [tool_name] -- run the hook. Sets STATUS and OUTPUT
# (its stdout).
fire() {
  OUTPUT=$(cd "$1" && pre_call "$1" "$2" "${3:-}" "${4:-}" | bash "$FHOOK" 2>/dev/null)
  STATUS=$?
}

# decision -- the permissionDecision of OUTPUT, or `none` when the hook printed nothing.
decision() { printf '%s' "$OUTPUT" | jq -r '.hookSpecificOutput.permissionDecision // "none"' 2>/dev/null || echo none; }
# sent_prompt <file> -- write the prompt the hook's updatedInput carries to <file>, CRs removed.
sent_prompt() { printf '%s' "$OUTPUT" | jq -j '.hookSpecificOutput.updatedInput.prompt' | tr -d '\r' > "$1"; }

# project -- a repo with hello.py, its task file and an empty, indexed agent-rules folder. Sets P.
project() {
  P=$(mk_repo)
  printf 'def greet():\n    return "hi"\n' > "$P/hello.py"
  mkdir -p "$P/.sparkle/tasks" "$P/.sparkle/agent-rules"
  printf -- '---\nslug: demo\n---\n# demo\n' > "$P/.sparkle/tasks/demo.md"
  bash "$ROOT/scripts/rules-index.sh" "$P/.sparkle" >/dev/null 2>&1 || echo "rules-index.sh failed in $P" >&2
}

# prompt_with <line> -- a standards prompt holding <line> between two lines of its own, written to
# $P/prompt.txt.
prompt_with() { printf 'slug: demo\n\n## Lenses\n%s\n\n## After\nkeep this line\n' "$1" > "$P/prompt.txt"; }

# --- hooks.json ----------------------------------------------------------------------------

t "hooks.json runs it on PreToolUse for Agent and Task, with a timeout, and does not block on its own failure"
  OUTPUT=$(jq -r '.hooks.PreToolUse[]? | select(.hooks[]?.command | test("dispatch-fill\\.sh")) | "\(.matcher)|\(.hooks[0].timeout // "-")|\(.hooks[0].onFailure // "-")"' \
    "$ROOT/hooks/hooks.json" | tr -d '\r'); STATUS=$?
  expect_out "Task|Agent|120|continue"

# --- what it leaves alone ------------------------------------------------------------------

t "a prompt with no fill line gets no output: the call goes out as it is"
  project
  printf 'slug: demo\n\nCheck it.\n' > "$P/prompt.txt"
  fire "$P" "$P/prompt.txt"
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "a fill line in a call to an agent that is not Sparkle's is left alone"
  project
  prompt_with "=== FILL LENSES dir=$P task=.sparkle/tasks/demo.md hello.py ==="
  fire "$P" "$P/prompt.txt" general-purpose
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "a tool other than Agent or Task is left alone"
  fire "$P" "$P/prompt.txt" sparkle:build-standards-agent Bash
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "a fill line quoted mid-sentence is not a fill line"
  project
  printf 'slug: demo\nThe session writes === FILL LENSES dir=x === in place of the block.\n' > "$P/prompt.txt"
  fire "$P" "$P/prompt.txt"
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

# --- filling -------------------------------------------------------------------------------

t "a FILL LENSES line becomes the loader's whole output, and the call is allowed"
  project
  prompt_with "=== FILL LENSES dir=$P task=.sparkle/tasks/demo.md hello.py ==="
  fire "$P" "$P/prompt.txt"
  expect_exit 0
  OUTPUT_KEEP="$OUTPUT"
  OUTPUT=$(decision); expect_out allow
  OUTPUT="$OUTPUT_KEEP"; sent_prompt "$P/sent.txt"
  (cd "$P" && bash "$ROOT/scripts/quality-lenses.sh" --inject --task .sparkle/tasks/demo.md hello.py 2>/dev/null) | tr -d '\r' > "$P/want.txt"
  printf 'slug: demo\n\n## Lenses\n' > "$P/whole.txt"; cat "$P/want.txt" >> "$P/whole.txt"
  printf '\n## After\nkeep this line\n' >> "$P/whole.txt"
  if grep -q '^=== LENS code-security ' "$P/want.txt" && cmp -s "$P/whole.txt" "$P/sent.txt"; then _ok
  else _no "the sent prompt is not the prompt with the loader's output in place of the line" "$(diff "$P/whole.txt" "$P/sent.txt" | head -20)"; fi

t "updatedInput keeps every other field of the call: it replaces the whole input"
  OUTPUT=$(printf '%s' "$OUTPUT_KEEP" | jq -r '.hookSpecificOutput.updatedInput | "\(.subagent_type)|\(.description)|\(.run_in_background)"' | tr -d '\r'); STATUS=$?
  expect_out "sparkle:build-standards-agent|SL · Standards check|true"

t "the record hooks/dispatch-record.sh makes of the filled prompt has every lens ok"
  git -C "$P" checkout -qb feat/demo
  jq -cn --rawfile p "$P/sent.txt" '{hook_event_name:"PostToolUse", tool_name:"Agent", tool_input:{subagent_type:"sparkle:build-standards-agent", prompt:$p}, tool_response:{}}' \
    | (cd "$P" && bash "$DHOOK")
  want=$(grep -c '^=== LENS ' "$P/want.txt")
  OUTPUT=$(awk -F'\t' -v want="$want" '{ n = 0; bad = 0; for (i = 5; i <= NF; i++) if (index($i, "lenses=") == 1) { n = split(substr($i, 8), a, ","); for (j = 1; j <= n; j++) if (a[j] !~ /:ok$/) bad++ } print (n == want ? "same" : n "/" want) "|" bad }' "$P/.git/sparkle-dispatches.log"); STATUS=$?
  expect_out "same|0"

t "quality= reaches the loader: a quality.md that turns a lens off leaves it out"
  project
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: operability\n    mode: off\n```\n' > "$P/q.md"
  if bash "$ROOT/scripts/quality-topology-check.sh" --effective "$P/q.md" 2>/dev/null | grep -q '^operability	off'; then
    prompt_with "=== FILL LENSES dir=$P quality=q.md task=.sparkle/tasks/demo.md hello.py ==="
    fire "$P" "$P/prompt.txt"
    sent_prompt "$P/sent.txt"
    OUTPUT=$(grep -E '^(skip|load)	context/lenses/operability.md' "$P/sent.txt"; printf 'blocks=%s' "$(grep -c '^=== LENS operability ' "$P/sent.txt")"); STATUS=0
    expect_out "skip	context/lenses/operability.md"
    expect_out "blocks=0"
  else
    _no "fixture: q.md does not turn operability off for quality-topology-check.sh" "$(bash "$ROOT/scripts/quality-topology-check.sh" --effective "$P/q.md" 2>&1 | head -5)"
  fi

t "a FILL RULES line becomes the selector's output: the empty block, recorded as rules=none"
  project
  git -C "$P" checkout -qb feat/demo
  prompt_with "=== FILL RULES dir=$P task=.sparkle/tasks/demo.md hello.py ==="
  fire "$P" "$P/prompt.txt"
  OUTPUT_KEEP="$OUTPUT"
  OUTPUT=$(decision); expect_out allow
  OUTPUT="$OUTPUT_KEEP"; sent_prompt "$P/sent.txt"
  OUTPUT=$(cat "$P/sent.txt"); STATUS=0
  expect_out "=== RULES 0 ===
=== END RULES ==="
  jq -cn --rawfile p "$P/sent.txt" '{hook_event_name:"PostToolUse", tool_name:"Agent", tool_input:{subagent_type:"sparkle:build-standards-agent", prompt:$p}, tool_response:{}}' \
    | (cd "$P" && bash "$DHOOK")
  OUTPUT=$(cat "$P/.git/sparkle-dispatches.log"); STATUS=0
  expect_out "rules=none"

t "a FILL RULES line carries a selected rule, recorded as ok"
  project
  git -C "$P" checkout -qb feat/demo
  printf -- '---\nname: style\npriority: high\nglobs: ["*.py"]\npaths: []\ntopics: []\n---\n\n# style\n\nUse four spaces.\n' > "$P/.sparkle/agent-rules/style.md"
  bash "$ROOT/scripts/rules-index.sh" "$P/.sparkle" >/dev/null 2>&1
  prompt_with "=== FILL RULES dir=$P task=.sparkle/tasks/demo.md hello.py ==="
  fire "$P" "$P/prompt.txt"
  sent_prompt "$P/sent.txt"
  jq -cn --rawfile p "$P/sent.txt" '{hook_event_name:"PostToolUse", tool_name:"Agent", tool_input:{subagent_type:"sparkle:build-standards-agent", prompt:$p}, tool_response:{}}' \
    | (cd "$P" && bash "$DHOOK")
  OUTPUT=$(cat "$P/.git/sparkle-dispatches.log"); STATUS=0
  expect_out "rules=style.md:$(. "$ROOT/scripts/lib/lens-block.sh"; lens_hash_file "$P/.sparkle/agent-rules/style.md"):ok"

t "both lines in one prompt are both filled"
  project
  printf 'slug: demo\n=== FILL LENSES dir=%s task=.sparkle/tasks/demo.md hello.py ===\n=== FILL RULES dir=%s task=.sparkle/tasks/demo.md hello.py ===\n' "$P" "$P" > "$P/prompt.txt"
  fire "$P" "$P/prompt.txt"
  sent_prompt "$P/sent.txt"
  OUTPUT=$(grep -c -E '^=== (LENS code-security |RULES 0 ===|FILL )' "$P/sent.txt"); STATUS=0
  expect_out "2"

t "a relative dir is read from the call's cwd, and a Windows-style backslash path is read as /"
  project
  mkdir -p "$P/sub"
  printf 'slug: demo\n=== FILL LENSES dir=. task=.sparkle\\tasks\\demo.md hello.py ===\n' > "$P/prompt.txt"
  fire "$P" "$P/prompt.txt"
  OUTPUT=$(decision); expect_out allow

t "a fill line ending in CR (a CRLF prompt) is filled, and a prompt with no last newline keeps none"
  project
  printf 'slug: demo\r\n=== FILL RULES dir=%s task=.sparkle/tasks/demo.md hello.py ===\r\nlast' "$P" > "$P/prompt.txt"
  fire "$P" "$P/prompt.txt"
  printf '%s' "$OUTPUT" | jq -j '.hookSpecificOutput.updatedInput.prompt' > "$P/raw.txt"
  OUTPUT=$(cat "$P/raw.txt"); STATUS=0
  expect_out "=== RULES 0 ==="
  expect_no_out "FILL"
  # The line that was not a fill line keeps its CR.
  OUTPUT=$(head -n 1 "$P/raw.txt" | tr -d -c '\r' | wc -c | tr -d ' '); expect_out 1
  OUTPUT=$(tail -c 5 "$P/raw.txt" | tr -d '\r'); expect_out $'\nlast'
  [ "$(tail -c 1 "$P/raw.txt")" = t ] && _ok || _no "the prompt gained a last newline"

# --- refusing ------------------------------------------------------------------------------
#
# Each refusal denies the call with the reason, so the session hears at once; nothing is sent, so
# nothing is recorded. A shell would have run what these lines hold; the hook has none.

# refused <line> <reason part> -- the hook denies a prompt holding <line>, with <reason part> in the
# reason, and the line's command never ran (no `pwned` file appears).
refused() {
  project
  prompt_with "$1"
  fire "$P" "$P/prompt.txt"
  local d r
  d=$(decision)
  r=$(printf '%s' "$OUTPUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // ""' 2>/dev/null)
  if [ "$d" = deny ] && case "$r" in *"$2"*) true ;; *) false ;; esac && [ ! -e "$P/pwned" ] && [ ! -e "$ROOT/pwned" ]; then _ok
  else _no "expected deny naming '$2', and no pwned file (decision $d)" "$r"; fi
}

t "refused: a command substitution, and it never runs"
  refused "=== FILL LENSES dir=. task=\$(touch pwned) hello.py ===" "a character a path here does not use"
t "refused: a backtick"
  refused "=== FILL LENSES dir=. \`touch pwned\` ===" "a character a path here does not use"
t "refused: a semicolon"
  refused "=== FILL LENSES dir=. hello.py;touch pwned ===" "a character a path here does not use"
t "refused: a quote, so a path with a space cannot be written"
  refused "=== FILL LENSES dir=. \"my file.py\" ===" "a character a path here does not use"
t "refused: a tab"
  refused "=== FILL LENSES dir=.	hello.py ===" "a character a path here does not use"
t "refused: a word that starts with -, which the loader would take as an option"
  refused "=== FILL LENSES dir=. --quality=/etc/passwd hello.py ===" "starts with -"
t "refused: a value that starts with -"
  refused "=== FILL LENSES dir=. task=-x hello.py ===" "starts with - or holds ="
t "refused: an unknown key"
  refused "=== FILL LENSES dir=. root=/ hello.py ===" "is not one of dir=, quality=, task="
t "refused: a key given twice"
  refused "=== FILL LENSES dir=. task=a task=b hello.py ===" "task= is given twice"
t "refused: an empty value"
  refused "=== FILL LENSES dir=. task= hello.py ===" "task= has no value"
t "refused: no dir"
  refused "=== FILL LENSES task=.sparkle/tasks/demo.md hello.py ===" "names no dir="
t "refused: a dir that does not exist"
  refused "=== FILL LENSES dir=/no/such/dir hello.py ===" "is not a directory"
t "refused: quality= on a FILL RULES line"
  refused "=== FILL RULES dir=. quality=q.md hello.py ===" "quality= belongs on the FILL LENSES line"
t "refused: the loader fails (a quality file that is not there), naming its exit"
  refused "=== FILL LENSES dir=. quality=missing.md task=.sparkle/tasks/demo.md hello.py ===" "scripts/quality-lenses.sh exited 2"
t "refused: the selector refuses a stale index, naming exit 1 so the session rebuilds it"
  project
  # A rule added after the index was built: the index no longer lists every rule.
  printf -- '---\nname: style\npriority: high\nglobs: ["*.py"]\npaths: []\ntopics: []\n---\n\n# style\n\nUse four spaces.\n' > "$P/.sparkle/agent-rules/style.md"
  prompt_with "=== FILL RULES dir=$P task=.sparkle/tasks/demo.md hello.py ==="
  fire "$P" "$P/prompt.txt"
  OUTPUT=$(printf '%s' "$OUTPUT" | jq -r '.hookSpecificOutput | "\(.permissionDecision)|\(.permissionDecisionReason)"'); STATUS=0
  expect_out "deny|"
  expect_out "scripts/agent-rules-select.sh exited 1"
t "refused: one bad line refuses the whole call, even when another line would fill"
  project
  printf 'slug: demo\n=== FILL LENSES dir=%s task=.sparkle/tasks/demo.md hello.py ===\n=== FILL RULES dir=nowhere hello.py ===\n' "$P" > "$P/prompt.txt"
  fire "$P" "$P/prompt.txt"
  OUTPUT=$(decision); expect_out deny
