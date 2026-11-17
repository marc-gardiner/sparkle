#!/usr/bin/env bash
# Tests for what scripts/quality-evidence.sh writes at build for each cadence (ROADMAP.md Phase
# 111): it obeys each dimension's EFFECTIVE cadence, the seventh column of
# scripts/quality-topology-check.sh --effective.
#
#   per-phase, per-pr, per-push   measured, as ever (nothing stores a per-pr or per-push reading
#                                 elsewhere, and a skip would read to the profile as "did not apply")
#   verify                        `pending`, for /sparkle:verify's capture to fill
#   nightly, weekly, release      `skipped — runs <cadence>, not per phase` (their readings live on
#                                 the sparkle-readings branch)
#
# And what comes after it: a line still `pending` when the task closes is not covered, never met
# (--render), and --verify fills only what has a reading to take at verify.
#
# Two kinds of case. The ones with a stub topology (STUB) feed quality-evidence.sh chosen rows, so
# they say the same before and after the registry moves latency to `verify` and `verify` joins
# CADENCE VALUES. The ones that go through the real topology and a real quality.md pin the same
# thing end to end; the `verify` one needs the `cadence` check to accept the value, and says so when it does not.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QE="$REPO_ROOT/scripts/quality-evidence.sh"
TOPO="$REPO_ROOT/scripts/quality-topology-check.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }

# mk_s -- a repo S with a task file T that drops spec: one Trust Ledger block, `phase: -`.
mk_s() {
  S=$(mktemp -d "$TEST_TMP/s.XXXXXX")
  git -C "$S" init -q
  git -C "$S" config core.autocrlf false
  : > "$S/.base"
  gc "$S" add -A && gc "$S" commit -qm base
  mkdir -p "$S/.sparkle/tasks"
  T="$S/.sparkle/tasks/s.md"
  printf -- '---\nslug: s\n---\n# Task: s\n\n## Trust Ledger\n\n```yaml\n- phase: -\n' > "$T"
  printf -- '  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}\n' >> "$T"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$T"
}

# mk_stub <rows> -- SD: quality-evidence.sh, its lib/, and a topology check that prints <rows> (one
# per line, `|` for a tab) as --effective, and nothing else. Every script the case does not name
# is missing from SD, so a checker that runs anyway shows as a line that could not run.
mk_stub() {
  SD=$(mktemp -d "$TEST_TMP/sd.XXXXXX")
  cp "$QE" "$SD/quality-evidence.sh"
  cp -r "$REPO_ROOT/scripts/lib" "$SD/lib"
  printf '%s\n' "$1" | tr '|' '\t' > "$SD/rows.tsv"
  printf '#!/usr/bin/env bash\nif [ "$1" = --effective ]; then cat "$(dirname "$0")/rows.tsv"; exit 0; fi\nexit 2\n' > "$SD/quality-topology-check.sh"
}
run_stub() { OUTPUT=$(cd "$S" && bash "$SD/quality-evidence.sh" "$T" - 2>&1); STATUS=$?; }
# line <dimension> -- its evidence line in T.
line() { grep "^    - $1 |" "$T" | tr -d '\r'; }
expect_line() { # <dimension> <want>
  [ "$(line "$1")" = "$2" ] && _ok || _no "the $1 line" "want: $2
got:  $(line "$1")
$OUTPUT"
}

STUB_ROWS='functional-correctness|enforce|default|yes|agents/build-tdd-agent.md|enforce|per-phase
regression-safety|enforce|default|0|agents/build-verifier-agent.md|enforce|verify
latency|enforce|named|0.85|scripts/latency-apdex.sh,scripts/web-vitals.sh|off|verify
test-effectiveness|enforce|default|yes|scripts/adversarial-guard.sh|enforce|nightly
resource-use|advise|default|0|context/lenses/resource-use.md|advise|weekly
observability|enforce|default|0|context/lenses/observability.md|enforce|release'

# ---------------------------------------------------------------------------
# The line written at build, by cadence (a stub topology)
# ---------------------------------------------------------------------------

t "build: a per-phase dimension is measured, as ever"
  mk_s; mk_stub "$STUB_ROWS"; run_stub
  expect_exit 0
  expect_line functional-correctness "    - functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass"

t "build: a verify-cadence dimension is written pending, whatever it is"
  expect_line regression-safety "    - regression-safety | enforce | agents/build-verifier-agent.md | - | 0 | pending"
  expect_line latency "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | pending"

t "build: a verify-cadence dimension's checker is not run (its script is not even in the stub)"
  expect_no_out "could not run"
  [ ! -e "$SD/latency-apdex.sh" ] && _ok || _no "the stub has no latency script"

t "build: a nightly dimension is skipped with its cadence named, not measured"
  expect_line test-effectiveness "    - test-effectiveness | enforce | scripts/adversarial-guard.sh | - | yes | skipped — runs nightly, not per phase"

t "build: weekly and release read the same way"
  expect_line resource-use "    - resource-use | advise | context/lenses/resource-use.md | - | 0 | skipped — runs weekly, not per phase"
  expect_line observability "    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — runs release, not per phase"

t "build: per-pr and per-push are read at build, never skipped (nothing else stores their reading)"
  mk_s; mk_stub 'functional-correctness|enforce|default|yes|agents/build-tdd-agent.md|enforce|per-pr
regression-safety|enforce|default|0|agents/build-verifier-agent.md|enforce|per-push'; run_stub
  expect_exit 0
  expect_line functional-correctness "    - functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass"
  expect_line regression-safety "    - regression-safety | enforce | agents/build-verifier-agent.md | 0 | 0 | pass"

t "build: a topology row with no cadence column is per-phase (measured), never silently moved"
  mk_s; mk_stub "functional-correctness|enforce|default|yes|agents/build-tdd-agent.md|enforce"; run_stub
  expect_exit 0
  expect_line functional-correctness "    - functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass"

t "build: an off dimension is off whatever its cadence"
  mk_s; mk_stub "regression-safety|off|named|0|agents/build-verifier-agent.md|enforce|verify"; run_stub
  expect_line regression-safety "    - regression-safety | off | agents/build-verifier-agent.md | - | 0 | not covered — off in quality.md"

# ---------------------------------------------------------------------------
# The same, through the real topology and a real quality.md
# ---------------------------------------------------------------------------

# mk_q <cadence> -- a quality.md outside the repo that sets functional-correctness's cadence. Sets Q.
mk_q() {
  Q=$(mktemp "$TEST_TMP/q.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: functional-correctness\n    mode: enforce\n    cadence: %s\n```\n' "$1" > "$Q"
}
run_real() { OUTPUT=$(cd "$S" && bash "$QE" --quality "$Q" "$T" - 2>&1); STATUS=$?; }

t "real topology: cadence per-phase in quality.md measures it"
  mk_s; mk_q per-phase; run_real
  expect_exit 0
  expect_line functional-correctness "    - functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass"

for cad in per-pr per-push; do
  t "real topology: cadence $cad in quality.md is measured, as per-phase is"
    mk_s; mk_q "$cad"; run_real
    expect_exit 0
    expect_line functional-correctness "    - functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass"
done

for cad in nightly weekly release; do
  t "real topology: cadence $cad in quality.md is skipped, and says where it runs"
    mk_s; mk_q "$cad"; run_real
    expect_exit 0
    expect_line functional-correctness "    - functional-correctness | enforce | agents/build-tdd-agent.md | - | yes | skipped — runs $cad, not per phase"
done

t "real topology: cadence verify in quality.md is pending (needs the cadence check to accept verify)"
  mk_s; mk_q verify
  if bash "$TOPO" "$Q" > /dev/null 2>&1; then
    run_real
    expect_exit 0
    expect_line functional-correctness "    - functional-correctness | enforce | agents/build-tdd-agent.md | - | yes | pending"
  else
    echo "  note: scripts/quality-topology-check.sh does not accept cadence: verify yet (its cadence check); the stub case above covers the line" >&2
    _ok
  fi

# ---------------------------------------------------------------------------
# After build: --verify and --render
# ---------------------------------------------------------------------------

# pend <task> -- a task file with a pending line for latency and one for process-integrity.
mk_pend() {
  mk_s
  awk '/^  phase_gate:/ && !d { print "  quality:   # dimension | mode | checker | measured | threshold | result"
    print "    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | pending"
    print "    - process-integrity | enforce | scripts/commit-guard.sh | - | yes | pending"
    print "  quality_off_by_default: 0"; d = 1 } { print }' "$T" > "$T.new" && cat "$T.new" > "$T" && rm -f "$T.new"
}

t "render: a latency line still pending is not covered, with the verify wording"
  mk_pend
  run_cmd bash "$QE" --render "$T"
  expect_exit 0
  expect_out '- `latency` — still pending: never filled at /sparkle:verify.'

t "render: process-integrity keeps its own wording, the commit guard"
  expect_out '- `process-integrity` — still pending: never filled from the commit guard.'

t "render: a pending line is not a pass anywhere in the bullet"
  expect_out '`latency` (enforce) — scripts/latency-apdex.sh — pending'

t "verify: leaves process-integrity pending, and a line it has no reading for pending"
  mk_pend
  awk '{ if ($0 ~ /^    - latency \|/) next; print }' "$T" > "$T.new" && cat "$T.new" > "$T" && rm -f "$T.new"
  before=$(cat "$T")
  OUTPUT=$(cd "$S" && bash "$QE" --verify "$T" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "no pending line of a dimension read at verify"
  [ "$(cat "$T")" = "$before" ] && _ok || _no "the task file did not change" "$(cat "$T")"

t "verify: --web-vitals is not a flag any more"
  mk_pend
  run_cmd bash "$QE" --web-vitals "$T"
  expect_exit 2
  expect_out "unknown flag '--web-vitals'"
