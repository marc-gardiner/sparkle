#!/usr/bin/env bash
# Tests for latency's reading (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md
# § Latency, read from a declared command): scripts/latency-apdex.sh runs the command a project declares in .sparkle/profile.md
# and scores what it prints by the Apdex Technical Specification 1.1; the `apdex-target` check in
# scripts/quality-topology-check.sh refuses a standard with no readable T; and
# scripts/quality-evidence.sh turns the run's record into latency's evidence line.
#
# Each case is a fresh repo L with a committed baseline. Its profile.md declares
# `bash stub.sh`, a stub that prints whatever .sparkle/times.txt holds (never a real service). The task is
# a task that drops spec that flags `REST API: Yes`, so the phase is API work unless a case says not.
# quality.md sits outside the repo and turns latency on, with T=100ms unless a case says not.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LA="$REPO_ROOT/scripts/latency-apdex.sh"
QE="$REPO_ROOT/scripts/quality-evidence.sh"
TOPO="$REPO_ROOT/scripts/quality-topology-check.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }

# mk_q <entry lines> -- a quality.md outside the repo; sets Q.
mk_q() {
  Q=$(mktemp "$TEST_TMP/q.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$Q"
}
# latency's cadence is verify (Phase 111): the per-phase cases below pin per-phase, the cadence the
# Sparkle-files update read still serves, so they say the same before and after the registry moves it.
Q_ON='  - id: latency
    mode: enforce
    standard: "Apdex T=100ms"
    cadence: per-phase'

# mk_l [<times>] -- a fresh L whose stub prints <times> (one per line). Sets L, TK.
#   CMD=<line>    the command profile.md declares (default `bash stub.sh`; '' for the placeholder)
#   API=no        the task file does not flag a REST API
mk_l() {
  L=$(mktemp -d "$TEST_TMP/l.XXXXXX")
  git -C "$L" init -q
  git -C "$L" config core.autocrlf false
  mkdir -p "$L/.sparkle/tasks"
  printf 'cat .sparkle/times.txt\n' > "$L/stub.sh"
  printf '%s' "${1-}" > "$L/.sparkle/times.txt"
  {
    printf '# Project profile\n\n## Commands\n### Build\n```bash\n# Build all components\nmake\n```\n'
    printf '### Latency\n```bash\n# Prints one response time in ms per line\n%s\n```\n\n## Known Failures\n' "${CMD-bash stub.sh}"
  } > "$L/.sparkle/profile.md"
  gc "$L" add -A && gc "$L" commit -qm base
  TK="$L/.sparkle/tasks/lat.md"
  printf -- '---\nslug: lat\n---\n# Task: lat\n\n' > "$TK"
  [ "${API:-yes}" = no ] || printf -- '- **REST API**: Yes\n\n' >> "$TK"
  printf -- '## Trust Ledger\n\n```yaml\n- phase: -\n' >> "$TK"
  local vdef='  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}'
  printf -- '%s\n' "${VLINE:-$vdef}" >> "$TK"
  printf -- '  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: pass, llm_security: n/a}\n' >> "$TK"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$TK"
}

run_la() { run_cmd bash "$LA" --quality "$Q" --task "$TK" "$@" "$L"; }
run_read() { run_cmd bash "$LA" --read --quality "$Q" --task "$TK" "$L"; }
# run_qe -- write L's evidence lines; LAT is the latency line.
run_qe() {
  OUTPUT=$(cd "$L" && bash "$QE" --quality "$Q" "$TK" - 2>&1); STATUS=$?
  LAT=$(grep 'latency |' "$TK" | tr -d '\r')
}
expect_lat() {
  [ "$LAT" = "$1" ] && _ok || _no "latency line" "want: $1
got:  $LAT
$OUTPUT"
}

times() { printf '%s\n' "$@"; }

# ---------------------------------------------------------------------------
# The Apdex arithmetic (Apdex 1.1 §§ 2.5, 4.1, 5.1, 5.2)
# ---------------------------------------------------------------------------

t "zones: t=T is satisfied, T<t<=4T tolerating (4T included), t>4T frustrated; (s + t/2) / n"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"
  run_la
  expect_exit 0
  expect_out "latency: 0.60 [0.1]* Apdex, T=100ms, 5 sample(s): 2 satisfied, 2 tolerating, 1 frustrated"

t "zones: decimals are read as milliseconds, 100.0 satisfied and 100.5 tolerating"
  mk_q "$Q_ON"; mk_l "$(times 100.0 100.5)"
  run_la
  expect_out "latency: 0.75 [0.1]* Apdex, T=100ms, 2 sample(s): 1 satisfied, 1 tolerating, 0 frustrated"

t "score: rounded half up to two decimals, 3/16 = 0.1875 reads 0.19"
  mk_q "$Q_ON"; mk_l "$(times 1 200 999 999 999 999 999 999)"
  run_la
  expect_out "latency: 0.19 [0.1]* Apdex, T=100ms, 8 sample(s): 1 satisfied, 1 tolerating, 6 frustrated"

t "score: 0.995 rounds to 1.00, and 100 samples or more carry no small-group asterisk"
  mk_q "$Q_ON"; mk_l "$(for _ in $(seq 199); do echo 10; done; echo 900)"
  run_la
  expect_out "latency: 1.00 [0.1] Apdex, T=100ms, 200 sample(s): 199 satisfied, 0 tolerating, 1 frustrated"

t "score: all frustrated is 0.00"
  mk_q "$Q_ON"; mk_l "$(times 401 5000)"
  run_la
  expect_out "latency: 0.00 [0.1]* Apdex"

# ---------------------------------------------------------------------------
# What is never a score: not covered, exit 1
# ---------------------------------------------------------------------------

t "a line that is not a time is not covered, never a score"
  mk_q "$Q_ON"; mk_l "$(times 10 fast 20)"
  run_la
  expect_exit 1
  expect_out "latency: not covered — line 2 of the command's output is not a response time in milliseconds: 'fast'"

t "a blank line is not a time either"
  mk_q "$Q_ON"; mk_l "$(printf '10\n\n20')"
  run_la
  expect_exit 1
  expect_out "line 2 of the command's output is not a response time"

t "zero samples is not covered (Apdex 1.1 § 5.2: no samples, no value)"
  mk_q "$Q_ON"; mk_l ""
  run_la
  expect_exit 1
  expect_out "latency: not covered — the command printed no response times"

t "a command that exits non-zero is not covered, with its last error line, even when it printed times"
  CMD='bash stub.sh; echo "port 8080 in use" >&2; exit 3' mk_l "$(times 10 20)"
  mk_q "$Q_ON"
  run_la
  expect_exit 1
  expect_out "latency: not covered — the latency command exited 3: port 8080 in use"

t "a command that outruns the timeout is stopped and not covered"
  CMD='sleep 30; echo 10' mk_l ""
  mk_q "$Q_ON"
  start=$SECONDS
  run_la --timeout 1
  expect_exit 1
  expect_out "latency: not covered — the latency command did not finish within 1s and was stopped"
  t "the timeout returns promptly, not after the command's own 30s"
  if [ $((SECONDS - start)) -lt 20 ]; then _ok; else _no "took $((SECONDS - start))s"; fi

t "no command declared (the placeholder) is not covered"
  CMD='[Your command, e.g., ./scripts/latency.sh]' mk_l ""
  mk_q "$Q_ON"
  run_la
  expect_exit 1
  expect_out "latency: not covered — no latency command in .sparkle/profile.md § Commands § Latency"

t "two command lines are refused: the command is one line"
  CMD=$'bash stub.sh\nbash stub.sh' mk_l "10"
  mk_q "$Q_ON"
  run_la
  expect_exit 1
  expect_out "declares 2 command lines"

t "the stdout of the command is the samples; its stderr is not"
  CMD='bash stub.sh; echo "server listening" >&2' mk_l "$(times 10 20)"
  mk_q "$Q_ON"
  run_la
  expect_exit 0
  expect_out "latency: 1.00 [0.1]* Apdex, T=100ms, 2 sample(s)"

# ---------------------------------------------------------------------------
# Whether the phase is latency work
# ---------------------------------------------------------------------------

t "latency off (the default) is skipped, and the command is not run"
  mk_q '  - id: code-security
    mode: enforce'
  CMD='touch ran.flag; bash stub.sh' mk_l "10"
  run_la
  expect_exit 0
  expect_out "latency: skipped — latency is off in quality.md"
  [ ! -e "$L/ran.flag" ] && _ok || _no "the command ran"

t "a UI-only phase is pending: its Core Web Vitals are read from /sparkle:verify's run (docs/quality-programme-design.md § Core Web Vitals, read from the browser walk)"
  mk_q "$Q_ON"; API=no mk_l "10"
  printf 'export const A = 1\n' > "$L/page.tsx"
  run_la
  expect_exit 0
  expect_out "latency: pending — a UI file changed (page.tsx) and no API surface did: its Core Web Vitals are read from /sparkle:verify's browser run (scripts/web-vitals.sh)"

t "a phase with no API surface and no UI file is skipped"
  mk_q "$Q_ON"; API=no mk_l "10"
  printf 'x = 1\n' > "$L/lib.py"
  run_la
  expect_exit 0
  expect_out "latency: skipped — the phase touches no API surface and no UI file"

t "an API schema change is API work, without the task flag"
  mk_q "$Q_ON"; API=no mk_l "10"
  printf 'openapi: 3.1.0\n' > "$L/openapi.yaml"
  run_la
  expect_exit 0
  expect_out "latency: 1.00 [0.1]* Apdex"

# ---------------------------------------------------------------------------
# T, from the standard (scripts/lib/apdex.sh) and the `apdex-target` check
# ---------------------------------------------------------------------------

t "T comes from the standard: T=200ms makes 150 satisfied"
  mk_q '  - id: latency
    mode: advise
    standard: "Apdex T=200ms"'
  mk_l "$(times 150)"
  run_la
  expect_out "latency: 1.00 [0.2]* Apdex, T=200ms, 1 sample(s): 1 satisfied"

t "with no standard in quality.md, the registry's default gives T=300ms"
  mk_q '  - id: latency
    mode: enforce'
  mk_l "$(times 300 301)"
  run_la
  expect_out "latency: 0.75 [0.3]* Apdex, T=300ms"

t "enforce: latency now has a checker, so enforce passes"
  mk_q "$Q_ON"
  run_cmd bash "$TOPO" "$Q"
  expect_exit 0
  expect_no_out "enforce   "

t "apdex-target: a standard with no T fails"
  mk_q '  - id: latency
    mode: enforce
    standard: "Apdex Technical Specification 1.1"'
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "apdex-target  latency: the standard 'Apdex Technical Specification 1.1' names no Apdex target"

t "apdex-target: T in seconds is not read"
  mk_q '  - id: latency
    mode: advise
    standard: "Apdex T=0.3s"'
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "apdex-target  "

t "apdex-target: T named twice fails"
  mk_q '  - id: latency
    mode: enforce
    standard: "Apdex T=100ms, T=200ms"'
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "names T 2 times"

t "apdex-target: T=0ms fails"
  mk_q '  - id: latency
    mode: enforce
    standard: "Apdex T=0ms"'
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "sets T=0ms"

t "apdex-target: a T glued to a word is not read (XT=100ms)"
  mk_q '  - id: latency
    mode: enforce
    standard: "Apdex XT=100ms"'
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "names no Apdex target"

t "apdex-target: control, latency off with a standard that has no T passes"
  mk_q '  - id: latency
    mode: off
    standard: "Apdex Technical Specification 1.1"'
  run_cmd bash "$TOPO" "$Q"
  expect_exit 0

t "--standard prints the file's standard, else the registry's"
  mk_q "$Q_ON"
  run_cmd bash "$TOPO" --standard latency "$Q"
  expect_exit 0
  expect_out "Apdex T=100ms"
  run_cmd bash "$TOPO" --standard latency
  expect_out "Apdex Technical Specification 1.1 (service, T=300ms)"

t "propose: latency needs its command (API) or a browser run (UI alone, docs/quality-programme-design.md § Core Web Vitals, read from the browser walk) first; with that, it is proposed"
  run_cmd bash "$TOPO" --propose api
  expect_no_out "  - id: latency"
  expect_out "  #   latency — needs the latency command"
  run_cmd bash "$TOPO" --propose api --have latency
  expect_out "  - id: latency"
  run_cmd bash "$TOPO" --propose ui
  expect_out "  #   latency — needs a /sparkle:verify browser run"
  run_cmd bash "$TOPO" --propose ui --have latency
  expect_out "  - id: latency"
  run_cmd bash "$TOPO" --propose llm
  expect_no_out "latency"

# ---------------------------------------------------------------------------
# --read: the record the verifier's run kept
# ---------------------------------------------------------------------------

t "--read recomputes the score from the samples the run kept for HEAD"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"
  run_la
  printf '1\n' > "$L/.sparkle/times.txt"
  run_read
  expect_exit 0
  expect_out "latency: 0.60 [0.1]* Apdex, T=100ms, 5 sample(s)"

t "--read with no run on record is not covered"
  mk_q "$Q_ON"; mk_l "10"
  run_read
  expect_exit 1
  expect_out "latency: not covered — no latency run is recorded for this phase"

t "--read of a run kept for another commit is not covered"
  mk_q "$Q_ON"; mk_l "10"
  run_la
  gc "$L" commit -qm next --allow-empty
  run_read
  expect_exit 1
  expect_out "not HEAD"

t "--read of a run kept before code changed (HEAD has not moved) is not covered"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"
  run_la
  printf '# changed after the run\n' >> "$L/stub.sh"
  run_read
  expect_exit 1
  expect_out "latency: not covered — the code changed after the latency run the verifier kept"

t "--read of a run kept before a change under .sparkle/ still reads it"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"
  run_la
  printf 'note\n' > "$L/.sparkle/notes.md"
  run_read
  expect_exit 0
  expect_out "latency: 0.60 ["

t "--read copies a run that was not covered"
  CMD='exit 4' mk_l ""
  mk_q "$Q_ON"
  run_la
  run_read
  expect_exit 1
  expect_out "latency: not covered — the latency command exited 4"

# ---------------------------------------------------------------------------
# The evidence line (scripts/quality-evidence.sh)
# ---------------------------------------------------------------------------

t "evidence: a score under the threshold fails, named for the script"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"
  run_la
  run_qe
  expect_exit 0
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | 0.60 | 0.85 | fail"

t "evidence: a score at the threshold passes (higher is better)"
  mk_q "$Q_ON
    threshold: \"0.6\""
  mk_l "$(times 50 100 101 400 401)"
  run_la
  run_qe
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | 0.60 | 0.6 | pass"

t "evidence: 1.00 passes 0.85"
  mk_q "$Q_ON"; mk_l "$(times 10 20)"
  run_la
  run_qe
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | 1.00 | 0.85 | pass"

t "evidence: no verifier run is not covered, never a pass"
  mk_q "$Q_ON"; mk_l "$(times 10)"
  run_qe
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | not covered — no latency run is recorded for this phase: build-verifier-agent runs scripts/latency-apdex.sh in the verifier"

t "evidence: a UI-only phase reads pending, for /sparkle:verify's run to fill (docs/quality-programme-design.md § Core Web Vitals, read from the browser walk)"
  mk_q "$Q_ON"; API=no mk_l "10"
  printf '<p>hi</p>\n' > "$L/index.html"
  run_qe
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | pending"

t "evidence: a dropped verifier step reads skipped"
  VLINE='  verifier: skipped — docs only' mk_l "10"
  # The drop is approved where commit-guard's workers-dispatched check reads it: no graph has the task, so its dropped: line (BUG-270).
  sed -i 's/^slug: lat$/slug: lat\ndropped: [verifier: docs only]/' "$TK"
  mk_q "$Q_ON"
  run_qe
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | skipped — verifier dropped: docs only"

t "BUG-270: a verifier step the task file calls skipped, with no drop approved, is not covered"
  VLINE='  verifier: skipped — docs only' mk_l "10"
  mk_q "$Q_ON"
  run_qe
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | not covered — verifier was not run and Scout did not drop it"

t "evidence: advise reads the score the same way"
  mk_q '  - id: latency
    mode: advise
    standard: "Apdex T=100ms"
    cadence: per-phase'
  mk_l "$(times 50 100 101 400 401)"
  run_la
  run_qe
  expect_lat "    - latency | advise | scripts/latency-apdex.sh | 0.60 | 0.85 | fail"

# ---------------------------------------------------------------------------
# --verify: the run at /sparkle:verify, for the whole task (ROADMAP.md Phase 111)
# ---------------------------------------------------------------------------

FIX="$REPO_ROOT/tests/fixtures/web-vitals"

# mk_v -- L (from mk_l) becomes a task branch: origin/HEAD is the branch it came from, and the
# task file is committed on feat/lat, so the task's files are what the branch changed.
mk_v() {
  local base
  base=$(git -C "$L" symbolic-ref --short HEAD)
  set_origin_head "$L" "$base"
  git -C "$L" checkout -qb feat/lat
  gc "$L" add -A; gc "$L" commit -qm "task(lat)"
}
run_vrun() { run_cmd bash "$LA" --verify --quality "$Q" --task "$TK" "$L"; }
run_vread() { run_cmd bash "$LA" --verify --read --quality "$Q" --task "$TK" "$L"; }
# add_pending [<threshold>] -- the pending line build writes for a verify-cadence latency.
add_pending() {
  awk -v thr="${1:-0.85}" '/^  phase_gate:/ && !d { print "  quality:   # dimension | mode | checker | measured | threshold | result"
    print "    - latency | enforce | scripts/latency-apdex.sh | - | " thr " | pending"; d = 1 } { print }' "$TK" > "$TK.new" \
    && cat "$TK.new" > "$TK" && rm -f "$TK.new"
}
# report_v <mode> <run-id> -- the verify report the task's verify wrote.
report_v() {
  mkdir -p "$L/.sparkle/e2e"
  printf '# E2E Report: lat\n\n**Mode**: %s\n**Run ID**: %s\n**Result**: PASS\n' "$1" "$2" > "$L/.sparkle/e2e/e2e-lat.md"
}
# run_fv [<run-dir>] -- quality-evidence.sh --verify over L's task file, from L.
run_fv() {
  OUTPUT=$(cd "$L" && bash "$QE" --verify --quality "$Q" "$TK" "$@" 2>&1); STATUS=$?
  LAT=$(grep 'latency |' "$TK" | tr -d '\r')
}
first_line_is() { [ "$(printf '%s\n' "$OUTPUT" | head -n 1)" = "$1" ] && _ok || _no "the first line is '$1'" "$OUTPUT"; }

t "--verify names the surface on its first line, runs the command and keeps the record"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"; mk_v
  run_vrun
  expect_exit 0
  first_line_is "surface: api"
  expect_out "latency: 0.60 [0.1]* Apdex, T=100ms, 5 sample(s)"

t "--verify --read accepts a record kept before a commit that touched only .sparkle/ files"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"; mk_v
  run_vrun
  printf 'report\n' > "$L/.sparkle/e2e-report.md"; gc "$L" add -A; gc "$L" commit -qm "verify report"
  run_vread
  expect_exit 0
  expect_out "latency: 0.60 [0.1]* Apdex, T=100ms, 5 sample(s)"

t "--verify --read refuses a record kept before a code commit"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"; mk_v
  run_vrun
  printf 'x = 1\n' > "$L/app.py"; gc "$L" add -A; gc "$L" commit -qm "code"
  run_vread
  expect_exit 1
  expect_out "not HEAD"

t "the per-phase --read stays strict: a .sparkle/-only commit after the run still stales it"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"; mk_v
  run_vrun
  printf 'report\n' > "$L/.sparkle/e2e-report.md"; gc "$L" add -A; gc "$L" commit -qm "verify report"
  run_read
  expect_exit 1
  expect_out "not HEAD"

t "--verify, a UI file only: surface ui, and the line waits for the run"
  mk_q "$Q_ON"; API=no mk_l "10"; mk_v
  printf 'export const A = 1\n' > "$L/page.tsx"; gc "$L" add -A; gc "$L" commit -qm ui
  run_vrun
  expect_exit 0
  first_line_is "surface: ui"
  expect_out "latency: pending — a UI file changed (page.tsx) and no API surface did"

t "--verify, an API and a UI file: surface api, ui, and the API is run"
  mk_q "$Q_ON"; mk_l "$(times 10 20)"; mk_v
  printf 'export const A = 1\n' > "$L/page.tsx"; gc "$L" add -A; gc "$L" commit -qm ui
  run_vrun
  first_line_is "surface: api, ui"
  expect_out "latency: 1.00 [0.1]* Apdex"

t "--verify, neither: surface none, skipped, and the command is not run"
  mk_q "$Q_ON"; CMD='touch ran.flag; bash stub.sh' API=no mk_l "10"; mk_v
  printf 'x = 1\n' > "$L/lib.py"; gc "$L" add -A; gc "$L" commit -qm lib
  run_vrun
  expect_exit 0
  first_line_is "surface: none"
  expect_out "latency: skipped — the task touches no API surface and no UI file"
  [ ! -e "$L/ran.flag" ] && _ok || _no "the command ran"

t "--verify reads the whole task: a UI file committed before the last commit still counts"
  mk_q "$Q_ON"; API=no mk_l "10"; mk_v
  printf 'export const A = 1\n' > "$L/page.tsx"; gc "$L" add -A; gc "$L" commit -qm ui
  printf 'x = 1\n' > "$L/lib.py"; gc "$L" add -A; gc "$L" commit -qm lib
  run_vrun
  expect_out "surface: ui"

t "--verify with no base to diff against (origin/HEAD not set) is not covered, never skipped"
  mk_q "$Q_ON"; API=no mk_l "10"
  run_vrun
  expect_exit 1
  expect_out "latency: not covered — no base to diff the task against"

t "--verify with latency off is skipped, like any run"
  mk_q '  - id: code-security
    mode: enforce'
  mk_l "10"; mk_v
  run_vrun
  expect_exit 0
  expect_out "latency: skipped — latency is off in quality.md"

# --- quality-evidence.sh --verify: the fill from this record --------------------------------

t "fill: an API task's pending line takes the Apdex score of the run verify made"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"; mk_v; add_pending
  run_vrun
  run_fv
  expect_exit 0
  expect_out "quality-evidence: 1 pending latency line(s) filled: fail (scripts/latency-apdex.sh)"
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | 0.60 | 0.85 | fail"

t "fill: a score at or over the line's threshold passes"
  mk_q "$Q_ON"; mk_l "$(times 10 20)"; mk_v; add_pending 1.0
  run_vrun
  run_fv
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | 1.00 | 1.0 | pass"

t "fill: a second --verify does not refill a filled line"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"; mk_v; add_pending
  run_vrun
  run_fv
  before=$(cat "$TK")
  printf '1\n' > "$L/.sparkle/times.txt"; run_vrun
  run_fv
  expect_exit 0
  expect_out "no pending line of a dimension read at verify"
  [ "$(cat "$TK")" = "$before" ] && _ok || _no "the task file did not change" "$(cat "$TK")"

t "fill: an API task whose run never happened is not covered"
  mk_q "$Q_ON"; mk_l "10"; mk_v; add_pending
  run_fv
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | not covered — no latency run is recorded for this task: /sparkle:verify runs scripts/latency-apdex.sh --verify against the running app"

t "fill: a run kept before a code commit is not covered"
  mk_q "$Q_ON"; mk_l "10"; mk_v; add_pending
  run_vrun
  printf 'x = 1\n' > "$L/app.py"; gc "$L" add -A; gc "$L" commit -qm code
  run_fv
  case "$LAT" in
    "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | not covered — the latency run on record is for commit "*) _ok ;;
    *) _no "not covered, a stale record" "$LAT" ;;
  esac

t "fill: a task with no API and no UI file is skipped, not left pending"
  mk_q "$Q_ON"; API=no mk_l "10"; mk_v; add_pending
  printf 'x = 1\n' > "$L/lib.py"; gc "$L" add -A; gc "$L" commit -qm lib
  run_fv
  case "$LAT" in
    "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | skipped — the task touches no API surface and no UI file ("*) _ok ;;
    *) _no "skipped, nothing owed" "$LAT" ;;
  esac

t "fill: a task that did both is read by the lower half (Apdex 0.60, Core Web Vitals 1.00)"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"; mk_v; add_pending
  printf 'export const A = 1\n' > "$L/page.tsx"; gc "$L" add -A; gc "$L" commit -qm ui
  run_vrun
  report_v browser run-good
  run_fv "$FIX/run-good"
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh, scripts/web-vitals.sh | 0.60 | 0.85 | fail"

t "fill: both halves, the run the lower (Apdex 1.00, Core Web Vitals 0.66)"
  mk_q "$Q_ON"; mk_l "$(times 10 20)"; mk_v; add_pending
  printf 'export const A = 1\n' > "$L/page.tsx"; gc "$L" add -A; gc "$L" commit -qm ui
  run_vrun
  report_v browser run-mixed
  run_fv "$FIX/run-mixed"
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh, scripts/web-vitals.sh | 0.66 | 0.85 | fail"

t "fill: both halves owed and the Apdex run missing is not covered, whatever the run read"
  mk_q "$Q_ON"; mk_l "10"; mk_v; add_pending
  printf 'export const A = 1\n' > "$L/page.tsx"; gc "$L" add -A; gc "$L" commit -qm ui
  report_v browser run-good
  run_fv "$FIX/run-good"
  case "$LAT" in
    "    - latency | enforce | scripts/latency-apdex.sh, scripts/web-vitals.sh | - | 0.85 | not covered — no latency run is recorded for this task"*) _ok ;;
    *) _no "not covered, one half owed and missing" "$LAT" ;;
  esac

t "fill: an API-only task that was browser-tested anyway is read by the Apdex score; the run is not owed"
  mk_q "$Q_ON"; mk_l "$(times 50 100 101 400 401)"; mk_v; add_pending
  run_vrun
  D=$(mktemp -d "$TEST_TMP/run.XXXXXX"); report_v browser "$(basename "$D")"
  run_fv "$D"
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | 0.60 | 0.85 | fail"

t "fill: the same line from another task's run directory is refused"
  mk_q "$Q_ON"; mk_l "$(times 10 20)"; mk_v; add_pending
  printf 'export const A = 1\n' > "$L/page.tsx"; gc "$L" add -A; gc "$L" commit -qm ui
  run_vrun
  report_v browser run-good
  before=$(cat "$TK")
  run_fv "$FIX/run-mixed"
  expect_exit 1
  expect_out "is not the run this task's verify report records (Run ID run-good)"
  [ "$(cat "$TK")" = "$before" ] && _ok || _no "the task file did not change" "$(cat "$TK")"

t "fill: an API task with no run on record, whose verify Scout's approved graph dropped, reads skipped with the reason"
  mk_q "$Q_ON"; mk_l "10"
  base=$(git -C "$L" symbolic-ref --short HEAD)
  printf 'metadata_branch: %s\n' "$base" > "$L/.sparkle/sparkle-config.md"
  mkdir -p "$L/.sparkle/roadmap"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: lat\n    dropped: [verify: a config-only change]\n---\n\n# Feature\n' > "$L/.sparkle/roadmap/feat-x.md"
  gc "$L" add .sparkle/sparkle-config.md .sparkle/roadmap; gc "$L" commit -qm graph
  # step-dropped.sh reads the task's feature from the committed task file, so it goes in first.
  sed -i 's/^slug: lat$/slug: lat\nfeature: feat-x/' "$TK"
  mk_v
  add_pending
  run_fv
  expect_lat "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | skipped — verify dropped: a config-only change"
