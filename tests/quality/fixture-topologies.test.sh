#!/usr/bin/env bash
# The Hello World fixture under two quality topologies (ROADMAP.md Phase 87, Wave 2 item 7,
# its first part; docs/quality-programme-design.md § The standards agent's lenses).
#
# benchmark/topologies/ holds two .sparkle/quality.md files for the fixture: a small CLI and a
# UI plus an API. benchmark/harness.py stages one into the fixture when a run's config sets
# `quality_topology`; the default run stages none. For each topology this file proves, against
# the real registry, taxonomy and scripts:
#
#   - it passes scripts/quality-topology-check.sh as shipped, and Scout's gate accepts the
#     fixture's one-task graph with it in place;
#   - the same topology with one dimension set to `enforce` that nothing checks is refused at
#     plan time: by scripts/scout-graph-check.sh's `quality` check for the fixture's task, which drops spec,
#     and by scripts/taxonomy-lint.sh's `verification-method` rule for a task that keeps it;
#   - a dimension it sets to `off` shows as "not covered" in the evidence lines and in the
#     trust package's Not covered list (scripts/quality-evidence.sh --render).
#
# The fixture with no topology is the control: its off dimensions are only counted.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
FIXTURE="$REPO_ROOT/benchmark/fixtures/hello-world"
TOPOS="$REPO_ROOT/benchmark/topologies"
TOPO_CHECK="$REPO_ROOT/scripts/quality-topology-check.sh"
GRAPH_CHECK="$REPO_ROOT/scripts/scout-graph-check.sh"
MEASURE="$REPO_ROOT/scripts/scout-measure.sh"
LINT="$REPO_ROOT/scripts/taxonomy-lint.sh"
QE="$REPO_ROOT/scripts/quality-evidence.sh"

# flip <topology> <id> <mode> -- the topology with <id>'s mode line set to <mode>, into a temp
# file. Sets Q. CR is stripped: a Windows checkout may give the file CRLF endings.
flip() {
  Q="$TEST_TMP/flipped-$RANDOM$RANDOM.md"
  tr -d '\r' < "$1" | awk -v id="$2" -v m="$3" '
    $0 == "  - id: " id { print; hit = 1; next }
    hit && /^    mode:/  { print "    mode: " m; hit = 0; done = 1; next }
    { print }
    END { if (!done) exit 1 }' > "$Q"
}

# mk_sut [topology] -- the fixture staged the way benchmark/harness.py stages it: copied, the
# topology (if any) written as .sparkle/quality.md, and committed. Prints the repo path.
mk_sut() {
  local d
  d=$(mktemp -d "$TEST_TMP/sut.XXXXXX")
  cp -R "$FIXTURE/." "$d/"
  [ -z "${1:-}" ] || cp "$1" "$d/.sparkle/quality.md"
  mkdir -p "$d/.sparkle/roadmap"
  git -C "$d" init -q
  git -C "$d" config user.email "test@example.invalid"
  git -C "$d" config user.name "Sparkle Test"
  git -C "$d" config commit.gpgsign false
  git -C "$d" config core.autocrlf false
  git -C "$d" add -A
  git -C "$d" commit -qm "pinned hello-world baseline"
  printf '%s' "$d"
}

# mk_graph <repo> -- the fixture's request as Scout plans it: one task, spec
# dropped, every quality step kept, measured for real. Prints the feature file's path.
mk_graph() {
  local r="$1" f t d c
  f="$r/.sparkle/roadmap/hello-world-greeting.md"
  read -r t d c < <(bash "$MEASURE" --root "$r" hello.py test_hello.py | awk -F '\t' '$1 == "total" { print $2, $3, $4 }')
  {
    printf -- '---\nversion: next\nstatus: planned\ntasks:\n'
    printf '  - slug: hello-world-greeting-arg\n    type: feat\n    goal: add an optional --shout flag\n    covers: []\n    blocked_by: []\n'
    printf '    steps: [build, tests-first, verifier, standards, adversarial, verify, close]\n'
    printf '    dropped: [spec: two files]\n'
    printf '    model: sonnet\n    effort: medium\n    est_context_tokens: 50000\n    files: [hello.py, test_hello.py]\n'
    printf '    measured_tokens: %s\n    dependents: %s\n    covering_tests: %s\n    design_questions: 0\n' "$t" "$d" "$c"
    printf -- 'created: 2026-11-04\n---\n\n# Hello World greeting\n'
  } > "$f"
  printf '%s' "$f"
}

# A spec task, for taxonomy-lint's `verification-method` rule at /sparkle:spec.
mk_spec() {
  S="$TEST_TMP/spec-$RANDOM$RANDOM.md"
  printf -- '---\nslug: hello-world-greeting-arg\n---\n## Specification\n\n**Work Item Type**: NFR Infrastructure\n' > "$S"
}

# The task file of a task that drops spec: its one Trust Ledger block (`phase: -`), the fixture's path through /sparkle:build.
mk_nospec() {
  T="$TEST_TMP/nospec-$RANDOM$RANDOM.md"
  printf -- '---\nslug: hello-world-greeting-arg\n---\n# Task: hello-world-greeting-arg\n\n## Trust Ledger\n\n```yaml\n- phase: -\n' > "$T"
  printf -- '  tests-first: ran\n' >> "$T"
  printf -- '  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}\n' >> "$T"
  printf -- '  adversarial: CLEAN (mutation 4/4 killed) {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$T"
}

# evidence <topology|""> -- write the evidence lines with the topology, fill
# process-integrity, and render the trust package. OUTPUT is the task file then the render.
evidence() {
  mk_nospec
  local q=()
  [ -z "$1" ] || q=(--quality "$1")
  bash "$QE" "${q[@]}" "$T" - > /dev/null 2>&1 || { OUTPUT="evidence write failed"; STATUS=9; return; }
  bash "$QE" --guard-exit 0 "$T" - > /dev/null 2>&1 || { OUTPUT="guard-exit failed"; STATUS=9; return; }
  run_cmd bash "$QE" --render "$T"
  OUTPUT="$(cat "$T")
$OUTPUT"
}

# ---------------------------------------------------------------------------
# The default fixture: no topology of its own
# ---------------------------------------------------------------------------

t "default: the fixture ships no quality.md, so a default run gets the registry's defaults"
  if [ -e "$FIXTURE/.sparkle/quality.md" ]; then STATUS=1; else STATUS=0; fi
  expect_exit 0

t "default: Scout's gate passes the fixture's graph, and stays silent"
  r=$(mk_sut)
  f=$(mk_graph "$r")
  run_cmd bash "$GRAPH_CHECK" --root "$r" "$f"
  expect_exit 0
  expect_out "approval  silent"
  expect_no_out "FAIL  quality "

t "default: an off dimension is only counted, never listed as off in quality.md"
  evidence ""
  expect_exit 0
  expect_out "other dimensions — off by default, not named in quality.md."
  expect_no_out "off in quality.md."

# ---------------------------------------------------------------------------
# Each topology, as shipped
# ---------------------------------------------------------------------------

for name in small-cli ui-api; do
  topo="$TOPOS/$name.quality.md"

  t "$name: the topology passes its own check"
    run_cmd bash "$TOPO_CHECK" "$topo"
    expect_exit 0
    expect_out "VERDICT: PASS"

  t "$name: Scout's gate passes the fixture's graph with it staged"
    r=$(mk_sut "$topo")
    f=$(mk_graph "$r")
    run_cmd bash "$GRAPH_CHECK" --root "$r" "$f"
    expect_exit 0
    expect_out "VERDICT: PASS"

  t "$name: a spec task's verification-method rule reads the topology without calling it broken"
    mk_spec
    run_cmd bash "$LINT" --quality "$topo" "$S"
    expect_no_out "fails scripts/quality-topology-check.sh"
done

# ---------------------------------------------------------------------------
# An enforce dimension with no checker fails at plan time
# ---------------------------------------------------------------------------

# plan_refuses <name> <topology> <id> -- <id> flipped to enforce is refused by the topology
# check (the `enforce` check), by Scout's gate on the fixture (its `quality` check), and by taxonomy-lint's `verification-method` rule on a spec task.
plan_refuses() {
  local name="$1" topo="$2" id="$3"

  t "$name: $id set to enforce, with no checker, fails the topology check (enforce)"
    flip "$topo" "$id" enforce || { STATUS=9; OUTPUT="no '$id' entry to flip in $topo"; }
    run_cmd bash "$TOPO_CHECK" "$Q"
    expect_exit 1
    expect_out "enforce   $id: mode is enforce, and nothing checks it yet"

  t "$name: the same topology staged in the fixture fails Scout's gate (its quality check), before any code"
    r=$(mk_sut "$Q")
    f=$(mk_graph "$r")
    run_cmd bash "$GRAPH_CHECK" --root "$r" "$f"
    expect_exit 1
    expect_out "FAIL  quality         $r/.sparkle/quality.md: enforce   $id"
    expect_no_out "approval"

  t "$name: with an origin, the metadata branch's topology is checked, even when the branch has none"
    r=$(mk_sut "$Q")
    # The fixture's config names main as the metadata branch: the quality check reads that branch's copy.
    git -C "$r" branch -qM main
    set_origin_head "$r" main
    git -C "$r" checkout -qb feat/hello
    git -C "$r" rm -q .sparkle/quality.md && git -C "$r" commit -qm "no topology on my branch"
    f=$(mk_graph "$r")
    run_cmd bash "$GRAPH_CHECK" --root "$r" "$f"
    expect_exit 1
    expect_out "FAIL  quality         the metadata branch main ("
    expect_out "'s .sparkle/quality.md: enforce   $id"

  t "$name: a spec task against it fails verification-method at /sparkle:spec"
    mk_spec
    run_cmd bash "$LINT" --quality "$Q" "$S"
    expect_exit 1
    expect_out "| verification-method"
    expect_out "fails scripts/quality-topology-check.sh"
}

plan_refuses small-cli "$TOPOS/small-cli.quality.md" platform-support
plan_refuses ui-api "$TOPOS/ui-api.quality.md" ux-consistency

t "quality: --quality is gone (exit 2), so a caller cannot name a topology of its own"
  r=$(mk_sut)
  f=$(mk_graph "$r")
  run_cmd bash "$GRAPH_CHECK" --root "$r" --quality "$TEST_TMP/nope.md" "$f"
  expect_exit 2
  expect_out "unknown flag '--quality'"

# ---------------------------------------------------------------------------
# An off dimension shows as "not covered"
# ---------------------------------------------------------------------------

t "small-cli: platform-support, off in quality.md, is not covered in the evidence and the trust package"
  evidence "$TOPOS/small-cli.quality.md"
  expect_exit 0
  expect_out "  - platform-support | off | none | - | - | not covered — off in quality.md"
  expect_out "NOT COVERED"
  expect_out "- \`platform-support\` — off in quality.md."
  expect_out "  - api-security | n/a | context/lenses/api-security.md | - | - | skipped — a command-line tool with no HTTP or GraphQL surface"

t "ui-api: api-compatibility and ux-consistency, off in quality.md, are not covered"
  evidence "$TOPOS/ui-api.quality.md"
  expect_exit 0
  # api-compatibility has a checker since Phase 91 (scripts/api-breaking.sh), so its off line names it.
  expect_out "  - api-compatibility | off | scripts/api-breaking.sh | - | 0 | not covered — off in quality.md"
  expect_out "- \`api-compatibility\` — off in quality.md."
  expect_out "- \`ux-consistency\` — off in quality.md."
  expect_out "  - accessibility | enforce |"
