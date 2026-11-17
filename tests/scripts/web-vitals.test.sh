#!/usr/bin/env bash
# Tests for latency's UI half, Core Web Vitals (ROADMAP.md Phase 87 Wave 4;
# docs/quality-programme-design.md § Core Web Vitals, read from the browser walk): scripts/web-vitals.sh reads the sealed lines the E2E
# runner copied from context/verify/web-vitals.js into its runner-<section>.json, and
# scripts/quality-evidence.sh --verify turns that reading into latency's pending evidence lines.
#
# Recorded runner telemetry only: no browser, no network, no live app. The fixtures in
# tests/fixtures/web-vitals/ hold lines the real snippet returned under a mocked browser, so
# their seals were computed by the snippet's own JavaScript; a case that needs a line no fixture
# has seals it here, with seal_line, a second FNV-1a written for the tests.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
WV="$REPO_ROOT/scripts/web-vitals.sh"
QE="$REPO_ROOT/scripts/quality-evidence.sh"
LA="$REPO_ROOT/scripts/latency-apdex.sh"
FIX="$REPO_ROOT/tests/fixtures/web-vitals"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }

run_wv() { run_cmd bash "$WV" "$@"; }

# fixture_line <name> -- a sealed line from lines.txt.
fixture_line() { awk -v n="$1" '$1 == n { sub(/^[^ ]+ /, ""); print; exit }' "$FIX/lines.txt"; }

# seal_line <body> -- <body> with its seal: FNV-1a 32-bit over its bytes, as hex.
seal_line() {
  local s="$1" h=2166136261 i c
  for (( i = 0; i < ${#s}; i++ )); do
    printf -v c '%d' "'${s:i:1}"
    h=$(( ((h ^ c) * 16777619) & 0xFFFFFFFF ))
  done
  printf '%s seal=%08x' "$s" "$h"
}
# vline <doc> <lcp> <cls> <inp> <interactions> -- a sealed line.
vline() { seal_line "sparkle-web-vitals/1 doc=$1 lcp=$2 cls=$3 inp=$4 interactions=$5"; }

# mk_run <section> <line>... -- a fresh run directory D with one runner file holding <line>s.
mk_run() { D=$(mktemp -d "$TEST_TMP/run.XXXXXX"); add_runner "$@"; }
add_runner() {
  local sec="$1" first=1 l; shift
  { printf '{"run_id":"r1","section":"%s","step_results":[],"web_vitals":[' "$sec"
    for l in "$@"; do [ "$first" = 1 ] || printf ','; first=0; printf '"%s"' "$l"; done
    printf '],"findings":[],"gif_path":null}\n'; } > "$D/runner-$sec.json"
}

GA=$(fixture_line good-a) GB=$(fixture_line good-b)

# ---------------------------------------------------------------------------
# The reading
# ---------------------------------------------------------------------------

t "recorded run: each metric at p75 against its good threshold, and the share that is good"
  run_wv "$FIX/run-mixed"
  expect_exit 0
  expect_out "web-vitals: LCP p75 2600 ms (good <= 2500 ms): needs improvement, 4 page load(s)"
  expect_out "web-vitals: INP p75 176 ms (good <= 200 ms): good, 4 page load(s)"
  expect_out "web-vitals: CLS p75 0.0900 (good <= 0.1): good, 5 page load(s)"
  expect_out "web-vitals: 0.66 — 2 of 3 Core Web Vitals good at p75, 5 page load(s) from 2 runner file(s)"
  expect_no_out "under 4 page loads"

t "recorded run: under four page loads p75 is the worst, marked; 200 ms is still good"
  run_wv "$FIX/run-good"
  expect_exit 0
  expect_out "web-vitals: LCP p75 1200 ms (good <= 2500 ms): good, 2 page load(s)*"
  expect_out "web-vitals: INP p75 200 ms (good <= 200 ms): good, 2 page load(s)*"
  expect_out "web-vitals: 1.00 — 3 of 3 Core Web Vitals good at p75, 2 page load(s) from 1 runner file(s); * under 4 page loads, p75 is the worst"

t "a document measured twice keeps its last line (the arrival reading is not a page load)"
  # One document (one doc=): the arrival line has lcp=800 and no interaction; the later one 1840.
  mk_run happy "$(fixture_line arrival)" "$(fixture_line leave)"
  run_wv "$D"
  expect_out "LCP p75 1840 ms"
  expect_out "1 page load(s) from 1 runner file(s)"

t "p75 is the nearest rank: the 6th of 8, unmarked from four page loads up"
  mk_run happy "$(vline 1.000 100 0.0100 10 1)" "$(vline 2.000 200 0.0200 20 1)" "$(vline 3.000 300 0.0300 30 1)" \
    "$(vline 4.000 400 0.0400 40 1)" "$(vline 5.000 500 0.0500 50 1)" "$(vline 6.000 600 0.0600 60 1)" \
    "$(vline 7.000 700 0.0700 70 1)" "$(vline 8.000 800 0.0800 80 1)"
  run_wv "$D"
  expect_exit 0
  expect_out "LCP p75 600 ms (good <= 2500 ms): good, 8 page load(s)"
  expect_out "INP p75 60 ms"
  expect_out "CLS p75 0.0600"
  expect_no_out "page load(s)*"

t "the good thresholds are inclusive, and one more is needs improvement"
  mk_run happy "$(vline 1.000 2500 0.1000 200 1)"
  run_wv "$D"
  expect_out "web-vitals: 1.00 — 3 of 3"
  mk_run happy "$(vline 1.000 2501 0.1001 201 1)"
  run_wv "$D"
  expect_out "LCP p75 2501 ms (good <= 2500 ms): needs improvement"
  expect_out "INP p75 201 ms (good <= 200 ms): needs improvement"
  expect_out "CLS p75 0.1001 (good <= 0.1): needs improvement"
  expect_out "web-vitals: 0.00 — 0 of 3"

t "past the poor thresholds is poor; at them it is still needs improvement"
  mk_run happy "$(vline 1.000 4000 0.2500 500 1)"
  run_wv "$D"
  expect_out "LCP p75 4000 ms (good <= 2500 ms): needs improvement"
  mk_run happy "$(vline 1.000 4001 0.2501 501 1)"
  run_wv "$D"
  expect_out "LCP p75 4001 ms (good <= 2500 ms): poor"
  expect_out "INP p75 501 ms (good <= 200 ms): poor"
  expect_out "CLS p75 0.2501 (good <= 0.1): poor"

t "one good metric is 0.33, cut not rounded"
  mk_run happy "$(vline 1.000 5000 0.0000 900 1)"
  run_wv "$D"
  expect_out "web-vitals: 0.33 — 1 of 3"

t "a hidden page and a page with no interaction give no sample for that metric only"
  mk_run happy "$GA" "$(fixture_line hidden)" "$(vline 9.000 3000 0.0000 none 0)"
  run_wv "$D"
  expect_exit 0
  expect_out "LCP p75 3000 ms (good <= 2500 ms): needs improvement, 2 page load(s)*"
  expect_out "INP p75 96 ms (good <= 200 ms): good, 2 page load(s)*"
  expect_out "CLS p75 0.0040 (good <= 0.1): good, 3 page load(s)*"

t "the orchestrator's stripped copy and a partial file are not read"
  D=$(mktemp -d "$TEST_TMP/run.XXXXXX")
  add_runner happy "$GA"
  printf '{"web_vitals":["sparkle-web-vitals/1 doc=1.000 lcp=9999 cls=0.0000 inp=1 interactions=1 seal=00000000"]}\n' > "$D/runner-happy.stripped.json"
  cp "$D/runner-happy.stripped.json" "$D/runner-happy.partial.json"
  run_wv "$D"
  expect_exit 0
  expect_out "1 page load(s) from 1 runner file(s)"

# ---------------------------------------------------------------------------
# Never a pass: not covered, exit 1
# ---------------------------------------------------------------------------

t "no run directory is not covered"
  run_wv "$TEST_TMP/no-such-run"
  expect_exit 1
  expect_out "web-vitals: not covered — no run directory at $TEST_TMP/no-such-run"

t "a directory with no runner file is not covered (a stripped copy alone does not count)"
  D=$(mktemp -d "$TEST_TMP/run.XXXXXX")
  printf '{"web_vitals":["%s"]}\n' "$GA" > "$D/runner-happy.stripped.json"
  run_wv "$D"
  expect_exit 1
  expect_out "web-vitals: not covered — no runner telemetry (runner-<section>.json) in"

t "a changed number breaks the seal: not covered"
  D=$(mktemp -d "$TEST_TMP/run.XXXXXX")
  sed 's/lcp=2600 cls=0.0000/lcp=2400 cls=0.0000/' "$FIX/run-mixed/runner-happy.json" > "$D/runner-happy.json"
  run_wv "$D"
  expect_exit 1
  expect_out "web-vitals: not covered — runner-happy.json line 4: its seal does not match the line"

t "an unsupported metric is not covered, never left out"
  mk_run happy "$GA" "$(fixture_line lcp-unsupported)"
  run_wv "$D"
  expect_exit 1
  expect_out "web-vitals: not covered — runner-happy.json line 2: the browser does not support lcp (lcp=unsupported)"
  mk_run happy "$(fixture_line all-unsupported)"
  run_wv "$D"
  expect_exit 1
  expect_out "the browser does not support lcp"

t "every runner file must carry lines: one with none is not covered"
  mk_run happy "$GA"
  printf '{"run_id":"r1","section":"mobile","step_results":[],"findings":[]}\n' > "$D/runner-mobile.json"
  run_wv "$D"
  expect_exit 1
  expect_out "web-vitals: not covered — runner-mobile.json has no web_vitals array"

t "an empty array is not covered"
  mk_run happy
  run_wv "$D"
  expect_exit 1
  expect_out "runner-happy.json's web_vitals array is empty"

t "two arrays, or one holding a number, are not covered"
  D=$(mktemp -d "$TEST_TMP/run.XXXXXX")
  printf '{"web_vitals":["%s"],"x":{"web_vitals":["%s"]}}\n' "$GA" "$GB" > "$D/runner-happy.json"
  run_wv "$D"
  expect_exit 1
  expect_out "runner-happy.json has 2 web_vitals arrays"
  printf '{"web_vitals":["%s", 42]}\n' "$GA" > "$D/runner-happy.json"
  run_wv "$D"
  expect_exit 1
  expect_out "runner-happy.json's web_vitals array holds something that is not a string"

t "a line in another shape is not covered, even sealed"
  mk_run happy "$(seal_line "sparkle-web-vitals/1 doc=1.000 lcp=1.5 cls=0.0000 inp=10 interactions=1")"
  run_wv "$D"
  expect_exit 1
  expect_out "runner-happy.json line 1 is not a sparkle-web-vitals/1 line"
  mk_run happy "$(seal_line "sparkle-web-vitals/2 doc=1.000 lcp=10 cls=0.0000 inp=10 interactions=1")"
  run_wv "$D"
  expect_exit 1
  expect_out "is not a sparkle-web-vitals/1 line"

t "inp=none with interactions above 0 (or the reverse) is not covered"
  mk_run happy "$(vline 1.000 100 0.0000 none 2)"
  run_wv "$D"
  expect_exit 1
  expect_out "inp=none disagrees with interactions=2"
  mk_run happy "$(vline 1.000 100 0.0000 40 0)"
  run_wv "$D"
  expect_exit 1
  expect_out "inp=40 disagrees with interactions=0"

t "no LCP sample at all (hidden, none) is not covered"
  mk_run happy "$(fixture_line hidden)" "$(fixture_line no-lcp-no-inp)"
  run_wv "$D"
  expect_exit 1
  expect_out "web-vitals: not covered — no page load gave an LCP"

t "no INP sample at all (no interaction) is not covered"
  mk_run happy "$(vline 1.000 100 0.0000 none 0)"
  run_wv "$D"
  expect_exit 1
  expect_out "web-vitals: not covered — no page load gave an INP"

t "a runner file that cannot be read is not covered"
  D=$(mktemp -d "$TEST_TMP/run.XXXXXX")
  add_runner happy "$GA"
  mkdir "$D/runner-mobile.json"
  run_wv "$D"
  expect_exit 1
  expect_out "web-vitals: not covered — cannot read runner-mobile.json"

t "usage: no argument, two, or a flag exits 2"
  run_wv
  expect_exit 2
  run_wv "$FIX/run-good" "$FIX/run-mixed"
  expect_exit 2
  run_wv --pass
  expect_exit 2
  expect_out "there are no flags"

# ---------------------------------------------------------------------------
# The evidence lines: quality-evidence.sh --verify fills latency's pending lines
# ---------------------------------------------------------------------------

# mk_task [<threshold>] -- a repo on feat/vt (origin/HEAD and the metadata branch are its base)
# whose branch changes a UI file (page.tsx) and whose task file has three phases: two with latency
# pending, and one with an Apdex reading. Q is a quality.md that turns latency on. Sets R, TK, Q.
mk_task() {
  local base thr="${1:-0.85}"
  R=$(mk_repo)
  base=$(git -C "$R" symbolic-ref --short HEAD)
  mkdir -p "$R/.sparkle/tasks"
  printf 'metadata_branch: %s\n' "$base" > "$R/.sparkle/sparkle-config.md"
  gc "$R" add -A; gc "$R" commit -qm config
  set_origin_head "$R" "$base"
  git -C "$R" checkout -qb feat/vt
  printf 'export const A = 1\n' > "$R/page.tsx"
  TK="$R/.sparkle/tasks/vt.md"
  { printf -- '---\nslug: vt\nfeature: feat-x\n---\n# Task: vt\n\n## Trust Ledger\n\n'
    printf -- '- phase: 1\n  quality:   # dimension | mode | checker | measured | threshold | result\n'
    printf -- '    - latency | enforce | scripts/latency-apdex.sh | - | %s | pending\n' "$thr"
    printf -- '  quality_off_by_default: 0\n  phase_gate: approved\n'
    printf -- '- phase: 2\n  quality:   # dimension | mode | checker | measured | threshold | result\n'
    printf -- '    - latency | enforce | scripts/latency-apdex.sh | 0.92 | %s | pass\n' "$thr"
    printf -- '  quality_off_by_default: 0\n  phase_gate: approved\n'
    printf -- '- phase: 3\n  quality:   # dimension | mode | checker | measured | threshold | result\n'
    printf -- '    - latency | enforce | scripts/latency-apdex.sh | - | %s | pending\n' "$thr"
    printf -- '  quality_off_by_default: 0\n  phase_gate: approved\n\n## Notes\n\n- latency | x | y | z | w | pending\n'
  } > "$TK"
  gc "$R" add -A; gc "$R" commit -qm "task(vt)"
  Q=$(mktemp "$TEST_TMP/q.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: latency\n    mode: enforce\n```\n' > "$Q"
}
run_fill() { run_cmd bash "$QE" --verify --quality "$Q" "$TK" "$@"; }
# lat <n> -- the n-th latency evidence line in TK.
lat() { grep '^    - latency |' "$TK" | sed -n "${1}p" | tr -d '\r'; }
expect_lat() { # <n> <want>
  [ "$(lat "$1")" = "$2" ] && _ok || _no "latency line $1" "want: $2
got:  $(lat "$1")
$OUTPUT"
}
# report <mode> [<run-id>] -- the verify report the task's verify wrote: its Mode and the Run ID
# the capture ties a run's directory to.
report() {
  mkdir -p "$R/.sparkle/e2e"
  printf '# E2E Report: x\n\n**Mode**: %s\n**Run ID**: %s\n**Result**: PASS\n' "$1" "${2:-none}" > "$R/.sparkle/e2e/e2e-${SLUG:-vt}.md"
}

t "evidence: the run's reading fills every pending latency line, and only those"
  mk_task; report browser run-mixed
  run_fill "$FIX/run-mixed"
  expect_exit 0
  expect_out "quality-evidence: 2 pending latency line(s) filled: fail (scripts/web-vitals.sh)"
  expect_lat 1 "    - latency | enforce | scripts/web-vitals.sh | 0.66 | 0.85 | fail"
  expect_lat 2 "    - latency | enforce | scripts/latency-apdex.sh | 0.92 | 0.85 | pass"
  expect_lat 3 "    - latency | enforce | scripts/web-vitals.sh | 0.66 | 0.85 | fail"
  grep -q '^- latency | x | y | z | w | pending$' "$TK" && _ok || _no "a line outside the ledger was left alone" "$(cat "$TK")"

t "evidence: all three good passes at the default threshold"
  mk_task; report browser run-good
  run_fill "$FIX/run-good"
  expect_lat 1 "    - latency | enforce | scripts/web-vitals.sh | 1.00 | 0.85 | pass"

t "evidence: the line's own threshold is the one compared (0.6 passes two of three)"
  mk_task 0.6; report browser run-mixed
  run_fill "$FIX/run-mixed"
  expect_lat 1 "    - latency | enforce | scripts/web-vitals.sh | 0.66 | 0.6 | pass"

t "evidence: a run that recorded nothing is not covered, never a pass"
  mk_task
  D=$(mktemp -d "$TEST_TMP/run.XXXXXX"); report browser "$(basename "$D")"
  run_fill "$D"
  expect_exit 0
  expect_lat 1 "    - latency | enforce | scripts/web-vitals.sh | - | 0.85 | not covered — no runner telemetry (runner-<section>.json) in $D"

t "evidence: a filled line is filled once; a second run changes nothing"
  mk_task; report browser run-good
  run_fill "$FIX/run-good"
  before=$(cat "$TK")
  report browser run-mixed
  run_fill "$FIX/run-mixed"
  expect_exit 0
  expect_out "no pending line of a dimension read at verify"
  [ "$(cat "$TK")" = "$before" ] && _ok || _no "the task file did not change" "$(cat "$TK")"

t "evidence: --web-vitals is gone: an unknown flag, and nothing is written"
  mk_task; report browser run-good
  before=$(cat "$TK")
  run_cmd bash "$QE" --web-vitals "$TK" "$FIX/run-good"
  expect_exit 2
  expect_out "unknown flag '--web-vitals'"
  [ "$(cat "$TK")" = "$before" ] && _ok || _no "the task file did not change" "$(cat "$TK")"

t "evidence: a run of another task's run is refused, and nothing is written"
  # The verify report names this task's run (run-good); a directory of another run is not it.
  mk_task; report browser run-good
  before=$(cat "$TK")
  run_fill "$FIX/run-mixed"
  expect_exit 1
  expect_out "is not the run this task's verify report records (Run ID run-good)"
  [ "$(cat "$TK")" = "$before" ] && _ok || _no "the task file did not change" "$(cat "$TK")"

t "evidence: a run directory with no verify report to tie it to is refused"
  mk_task
  before=$(cat "$TK")
  run_fill "$FIX/run-good"
  expect_exit 1
  expect_out "records no Run ID"
  [ "$(cat "$TK")" = "$before" ] && _ok || _no "the task file did not change" "$(cat "$TK")"

t "evidence: an entry-point run, by its report's Mode, reads skipped"
  mk_task; report entry-point
  run_fill
  expect_lat 1 "    - latency | enforce | scripts/web-vitals.sh | - | 0.85 | skipped — /sparkle:verify ran the entry point, not a browser run: no page to read Core Web Vitals from"

t "evidence: a browser run's report with no run directory is not covered"
  mk_task; report browser run-good
  run_fill
  expect_lat 1 "    - latency | enforce | scripts/web-vitals.sh | - | 0.85 | not covered — the verify report (.sparkle/e2e/e2e-vt.md) is a browser run, but no run directory was given"

t "evidence: no report and no run directory is not covered"
  mk_task
  run_fill
  expect_lat 3 "    - latency | enforce | scripts/web-vitals.sh | - | 0.85 | not covered — no verify report (.sparkle/e2e/e2e-vt.md) says which mode ran, and no run directory was given"

t "evidence: verify dropped in Scout's approved graph reads skipped, with its reason"
  mk_task
  base=$(git -C "$R" symbolic-ref --short refs/remotes/origin/HEAD | sed 's|^refs/heads/||')
  git -C "$R" checkout -q "$base"
  mkdir -p "$R/.sparkle/roadmap"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: vt\n    dropped: [verify: a config-only change]\n---\n\n# Feature\n' > "$R/.sparkle/roadmap/feat-x.md"
  gc "$R" add -A; gc "$R" commit -qm graph
  git -C "$R" checkout -q feat/vt
  run_fill
  expect_lat 1 "    - latency | enforce | scripts/web-vitals.sh | - | 0.85 | skipped — verify dropped: a config-only change"

t "evidence: a dropped verify written only in the task file is not a drop"
  mk_task; report browser run-good
  sed -i 's/^feature: feat-x$/feature: feat-x\ndropped: [verify: I would rather not]/' "$TK"
  run_fill
  expect_lat 1 "    - latency | enforce | scripts/web-vitals.sh | - | 0.85 | not covered — the verify report (.sparkle/e2e/e2e-vt.md) is a browser run, but no run directory was given"

t "evidence: a task that changed no UI file and no API owes no run: skipped, and the run's failure is nobody's debt"
  mk_task; report browser run-good
  git -C "$R" rm -q page.tsx; printf 'x = 1\n' > "$R/lib.py"; gc "$R" add -A; gc "$R" commit -qm "no ui"
  D=$(mktemp -d "$TEST_TMP/run.XXXXXX"); report browser "$(basename "$D")"
  run_fill "$D"
  expect_exit 0
  case "$(lat 1)" in
    "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | skipped — the task touches no API surface and no UI file ("*) _ok ;;
    *) _no "skipped, in latency-apdex.sh's own words" "$(lat 1)" ;;
  esac

t "evidence: latency off in the quality.md it reads is not covered, never a skip"
  mk_task; report browser run-good
  printf '# Quality

```yaml
dimensions:
  - id: code-security
    mode: enforce
```
' > "$Q"
  run_fill "$FIX/run-good"
  expect_exit 0
  expect_lat 1 "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | not covered — build wrote this line pending, but latency is off in quality.md here: run this from the task's checkout, or pass --quality"

t "evidence: a run directory that does not exist is refused, and nothing is written"
  mk_task
  before=$(cat "$TK")
  run_fill "$TEST_TMP/nope"
  expect_exit 2
  [ "$(cat "$TK")" = "$before" ] && _ok || _no "the task file did not change" "$(cat "$TK")"

t "evidence: --render passes the filled lines, and names a pending one as owed by verify"
  mk_task; report browser run-mixed
  run_cmd bash "$QE" --render "$TK"
  expect_exit 0
  expect_out "\`latency\` — still pending: never filled at /sparkle:verify (phase 1, phase 3)."
  run_fill "$FIX/run-mixed"
  run_cmd bash "$QE" --render "$TK"
  expect_exit 0
  expect_out "phase 1: 0.66 vs 0.85: fail"

t "evidence, end to end: a UI task writes pending when Sparkle's files are updated, and the run fills it"
  L=$(mktemp -d "$TEST_TMP/l.XXXXXX")
  git -C "$L" init -q; git -C "$L" config core.autocrlf false
  mkdir -p "$L/.sparkle/tasks"; : > "$L/.base"
  gc "$L" add -A && gc "$L" commit -qm base
  base=$(git -C "$L" symbolic-ref --short HEAD); set_origin_head "$L" "$base"
  git -C "$L" checkout -qb feat/ui
  Q=$(mktemp "$TEST_TMP/q.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: latency\n    mode: enforce\n    cadence: per-phase\n```\n' > "$Q"
  TK="$L/.sparkle/tasks/ui.md"
  { printf -- '---\nslug: ui\n---\n# Task: ui\n\n## Trust Ledger\n\n```yaml\n- phase: -\n'
    printf -- '  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n'
    printf -- '  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}\n'
    printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n'; } > "$TK"
  printf '<p>hi</p>\n' > "$L/index.html"
  run_cmd bash "$LA" --quality "$Q" --task "$TK" "$L"
  expect_out "latency: pending — a UI file changed (index.html)"
  OUTPUT=$(cd "$L" && bash "$QE" --quality "$Q" "$TK" - 2>&1); STATUS=$?
  got=$(grep 'latency |' "$TK" | tr -d '\r')
  [ "$got" = "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | pending" ] && _ok || _no "the Sparkle-files update writes pending" "$got
$OUTPUT"
  gc "$L" add -A; gc "$L" commit -qm ui
  R="$L" SLUG=ui; report browser run-good
  run_cmd bash "$QE" --verify --quality "$Q" "$TK" "$FIX/run-good"
  got=$(grep 'latency |' "$TK" | tr -d '\r')
  [ "$got" = "    - latency | enforce | scripts/web-vitals.sh | 1.00 | 0.85 | pass" ] && _ok || _no "the run fills it" "$got
$OUTPUT"

t "registry: latency lists both checkers, and the check passes"
  run_cmd bash "$REPO_ROOT/scripts/quality-registry-check.sh"
  expect_exit 0
  grep -q '^    checker: \[scripts/latency-apdex.sh, scripts/web-vitals.sh\]$' "$REPO_ROOT/context/quality-registry.yaml" \
    && _ok || _no "latency's checker list" "$(grep -n 'web-vitals' "$REPO_ROOT/context/quality-registry.yaml")"
