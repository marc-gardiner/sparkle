#!/usr/bin/env bash
# Bug-hunt repros, 2026-11-06 sweep, area D: templates/sparkle-probe.sh,
# templates/claude_hook_session_end.sh and tools/context-status-line/.
# Gated by tests/bug-hunt/gate.sh (SPARKLE_BUGHUNT=1 runs the repros); the
# remediation document is .untracked/bug-hunt-2026-11-06-d.md.
#
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt/templates-d   # gate on: red
#   bash tests/run.sh bug-hunt/templates-d                     # gate off: green

# shellcheck source=gate.sh
. "$(dirname "${BASH_SOURCE[0]}")/gate.sh"

probe_in() { OUTPUT=$(cd "$1" && bash "$PROBE" 2>&1); STATUS=$?; }

# --- BUG-255 ---------------------------------------------------------------------------
# templates/sparkle-probe.sh lines 156-160 find "an OpenAPI document" by the regex
# `^(openapi|swagger):|^[[:space:]]*\{?[[:space:]]*"(openapi|swagger)"[[:space:]]*:` over
# the first 4 KB of every JSON/YAML file. The JSON half matches the key on ANY line,
# at any depth, so a package.json that depends on the npm package `swagger` (or
# `openapi`) is reported as `surface: api package.json` and
# `covered: api-compatibility package.json`. The YAML half matches a root `swagger:`
# key whatever its value, so a values.yaml with a `swagger:` settings block is one too.
# ignite then adds the api surface to the proposal and leaves api-compatibility out as
# "covered outside Sparkle by package.json" (context/ignite/quality-topology.md § 1 d,
# § 2). docs/quality-programme-design.md § 26 says "the ROOT `openapi` (or Swagger 2.0
# `swagger`) field". Correct: a top-level key only (the first key of the root object for
# JSON) whose value is a version string -- `openapi: 3.x`, `swagger: "2.0"`.

t "BUG-255: a package.json depending on the swagger package is not an OpenAPI document"
if ! bug_gate BUG-255; then
  repo=$(mk_repo)
  write_file "$repo" package.json '{
  "name": "shop",
  "version": "1.0.0",
  "dependencies": {
    "swagger": "^0.7.5",
    "express": "^4.18.2"
  }
}'
  probe_in "$repo"
  expect_no_out "surface: api package.json"
  expect_no_out "covered: api-compatibility package.json"
fi

t "BUG-255: a root swagger: settings block in a YAML file is not an OpenAPI document"
if ! bug_gate BUG-255; then
  repo=$(mk_repo)
  write_file "$repo" deploy/values.yaml 'swagger:
  enabled: true
  path: /docs
replicaCount: 2'
  probe_in "$repo"
  expect_no_out "surface: api deploy/values.yaml"
  expect_no_out "covered: api-compatibility deploy/values.yaml"
fi

t "BUG-255 control: a real OpenAPI JSON and a Swagger 2.0 YAML are still found"
  repo=$(mk_repo)
  write_file "$repo" spec/petstore.json '{
  "openapi": "3.0.3",
  "info": { "title": "Petstore", "version": "1" }
}'
  write_file "$repo" legacy.yml 'swagger: "2.0"
info:
  title: Legacy'
  probe_in "$repo"
  expect_out "surface: api spec/petstore.json"
  expect_out "covered: api-compatibility legacy.yml"

# --- BUG-256 ---------------------------------------------------------------------------
# templates/claude_hook_session_end.sh lines 24-31 pick `python3` whenever
# `command -v python3` finds one; only the `python` branch checks the interpreter is
# Python 3. On Windows `python3` is often the Microsoft Store alias (tests/README.md,
# "Platforms"): with no Store Python it prints "Python was not found" and exits 9009.
# Both consumers then fail behind `|| true`, so with SPARKLE_SESSION_LOGS=1 no session
# log and no telemetry is ever written, silently, although a working `python` is on
# PATH. The same mechanism as area C's BUG-204 (scripts/closeout-usage.sh). Correct:
# choose the first of python3/python that actually runs as Python 3.

# real_python -- the path of an interpreter that runs as Python 3, before any stub.
real_python() {
  local c
  for c in python3 python; do
    if "$c" -c 'import sys; assert sys.version_info[0] == 3' >/dev/null 2>&1; then
      command -v "$c"; return 0
    fi
  done
  return 1
}

# stub_bin <dir> <name> <body> -- an executable shell script <dir>/<name>.
stub_bin() {
  mkdir -p "$1"
  printf '#!/usr/bin/env bash\n%s\n' "$3" > "$1/$2"
  chmod +x "$1/$2"
}

run_session_end() {  # <repo> <session-id> [PATH prefix]
  local transcript="$1/fake-transcript.jsonl"
  printf '%s\n' '{"type":"user","message":{"role":"user","content":"hello"}}' > "$transcript"
  OUTPUT=$(cd "$1" && printf '%s' "{\"session_id\":\"$2\",\"transcript_path\":\"$transcript\"}" \
    | PATH="${3:+$3:}$PATH" SPARKLE_SESSION_LOGS=1 bash "$SESSION_END_HOOK" 2>&1)
  STATUS=$?
}

t "BUG-256: a python3 that is the Store alias still writes the session log"
if ! bug_gate BUG-256; then
  repo=$(mk_repo)
  real=$(real_python)
  sb="$TEST_TMP/storealias-d"
  stub_bin "$sb" python3 'echo "Python was not found; run without arguments to install from the Microsoft Store" >&2; exit 9009'
  stub_bin "$sb" python "exec \"$real\" \"\$@\""
  run_session_end "$repo" s256 "$sb"
  expect_exit 0
  found=$(find "$repo/.untracked/agent-logs/claude" -name '*s256*.md' 2>/dev/null | head -1)
  if [ -n "$found" ]; then _ok; else _no "no session log: the hook ran the Store-alias python3 and gave up ($OUTPUT)"; fi
fi

t "BUG-256 control: with a working interpreter the session log is written"
  repo=$(mk_repo)
  run_session_end "$repo" s256c
  expect_exit 0
  found=$(find "$repo/.untracked/agent-logs/claude" -name '*s256c*.md' 2>/dev/null | head -1)
  if [ -n "$found" ]; then _ok; else _no "expected a session log ($OUTPUT)"; fi

# --- BUG-266 ---------------------------------------------------------------------------
# tools/context-status-line/context-poller.sh lines 136-140 delete every
# `claude-session-*` file in $TMPDIR older than 120 minutes. That file is
# status-helper.sh's fallback start time (lines 101-103): written once when the session
# is first seen, never touched again. So two hours into any session whose polls are not
# landing, the poller deletes the live session's start file, the helper writes a new one
# with "now", and the estimate drops back to ~0%. The helper's >60-minute branch
# (`20 + (MINS - 60) / 10`, capped at 85) can never show more than 26%. Correct: the
# estimate keeps counting from the session's real start (do not GC a live session's
# start file, or touch it on each read and GC on a longer horizon).

csl_estimate() {  # prints N from "Context: ~N% | ..." for the given TMPDIR
  local out
  out=$(TMPDIR="$1" HOME="$TEST_TMP/csl-home" bash "$CSL_STATUS_HELPER" 2>/dev/null)
  printf '%s' "$out" | sed -nE 's/.*~([0-9]+)%.*/\1/p'
}

started_ago() {  # <tmpdir> <minutes> -- a fallback start file from <minutes> ago
  mkdir -p "$1" "$TEST_TMP/csl-home"
  printf '%s\n' "$(( $(date +%s) - $2 * 60 ))" > "$1/claude-session-default"
  touch -d "@$(( $(date +%s) - $2 * 60 ))" "$1/claude-session-default"
}

t "BUG-266: three hours in, the fallback estimate does not reset after the poller's GC"
if ! bug_gate BUG-266; then
  d="$TEST_TMP/csl-180"
  started_ago "$d" 180
  TMPDIR="$d" HOME="$TEST_TMP/csl-home" bash "$BUGHUNT_ROOT/tools/context-status-line/context-poller.sh" "" >/dev/null 2>&1
  est=$(csl_estimate "$d")
  STATUS=0 OUTPUT="estimate ~${est}%"
  if [ -n "$est" ] && [ "$est" -ge 20 ]; then _ok; else _no "a 3-hour session reads ~${est:-?}% (the 3-hour value is ~32%)"; fi
fi

t "BUG-266 control: thirty minutes in, the estimate counts from the start file"
  d="$TEST_TMP/csl-30"
  started_ago "$d" 30
  TMPDIR="$d" HOME="$TEST_TMP/csl-home" bash "$BUGHUNT_ROOT/tools/context-status-line/context-poller.sh" "" >/dev/null 2>&1
  est=$(csl_estimate "$d")
  STATUS=0 OUTPUT="estimate ~${est}%"
  expect_out "estimate ~10%"
