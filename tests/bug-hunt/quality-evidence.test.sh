#!/usr/bin/env bash
# Bug-hunt repros, 2026-11-06 area B: scripts/quality-evidence.sh (the Trust Ledger's
# evidence lines, and --render for the trust package). Gated: see gate.sh. Each case asserts
# the CORRECT behaviour, so it fails until its bug is fixed; the remediation document is
# .untracked/bug-hunt-2026-11-06-b.md (gitignored).

# shellcheck source=gate.sh
. "$(dirname "${BASH_SOURCE[0]}")/gate.sh"

QE="$BUGHUNT_ROOT/scripts/quality-evidence.sh"

# The phase block exactly as context/build-steps/step10-memory.md § The Trust Ledger block
# draws it, comments included. $1 is the adversarial guard line's tail after `guard: `, $2 the
# standards line's llm_security value.
ledger_block() {
  printf '# demo\n\n## Trust Ledger\n\n```yaml\n'
  printf -- '- phase: 1\n'
  printf '  verifier: {tests: 4/4, build: pass, lint: pass, spec: n/a, preexisting_failures: 0}\n'
  printf '  standards: {rule_violations_fixed: 0, security: pass, deferred_upgrades: 0, llm_surface: no, observability: pass, naming: 0, api_security: n/a, llm_security: %s, functional_completeness: pass, resource_use: pass, fault_tolerance: pass, operability: pass, readability_complexity: 0, structure_drift: pass, code_smells: 0, documentation_accuracy: pass}   # a lens the loader skipped: its field left out\n' "$2"
  printf '  adversarial:\n'
  printf '    mutation: "3/3 killed on phase diff"   # or "n/a — <reason>"\n'
  printf '    guard: %s\n' "$1"
  printf '  deliberately_not_tested: []\n'
  printf '  phase_gate: {verdict: pending}   # filled by commands/build.md Step 12 once the human answers\n'
  printf '```\n'
}

# mk_task_repo <guard-tail> <llm_security> -- a repo whose baseline commit holds the task file.
mk_task_repo() {
  local d
  d=$(mk_repo qe)
  mkdir -p "$d/.sparkle/tasks"
  ledger_block "$1" "$2" > "$d/.sparkle/tasks/demo.md"
  { git -C "$d" add -A; git -C "$d" commit -qm "task file"; } >/dev/null 2>&1
  printf '%s' "$d"
}

# run_qe <repo> <args>... -- runs the script from the repo root, as build Step 10 does.
run_qe() {
  local d="$1"; shift
  OUTPUT=$(cd "$d" && bash "$QE" "$@" 2>&1)
  STATUS=$?
}

# --- BUG-150 ---------------------------------------------------------------------------
# step10-memory.md's block shows `guard: pass   # scripts/adversarial-guard.sh's result ...`.
# The awk kv() reads a value up to the next `,` or `}`, so the YAML comment becomes part of the
# value; test-effectiveness then refuses 'pass   # scripts/...' as "not a reading" and the whole
# script exits 1, writing nothing. The `- phase:` and quality_off_by_default readers already
# strip a trailing comment; kv() does not.

t "BUG-150: a guard line carrying the documented trailing comment is read as its value"
if ! bug_gate BUG-150; then
  repo=$(mk_task_repo "pass                   # scripts/adversarial-guard.sh's result at Step 8b (n/a — <reason> if 8b did not run)" "n/a")
  run_qe "$repo" .sparkle/tasks/demo.md 1
  expect_exit 0
  OUTPUT=$(cat "$repo/.sparkle/tasks/demo.md")
  expect_out "test-effectiveness | enforce | scripts/adversarial-guard.sh | yes | yes | pass"
fi

t "BUG-150 control: a guard line with no comment is read as its value"
  repo=$(mk_task_repo "pass" "n/a")
  run_qe "$repo" .sparkle/tasks/demo.md 1
  expect_exit 0
  OUTPUT=$(cat "$repo/.sparkle/tasks/demo.md")
  expect_out "test-effectiveness | enforce | scripts/adversarial-guard.sh | yes | yes | pass"

# --- BUG-153 ---------------------------------------------------------------------------
# loader_skips lists the phase's files with `git diff --name-only HEAD` and `git ls-files
# --others`, with git's default core.quotePath=true. A non-ASCII name comes back quoted and
# octal-escaped ("src/caf\303\251.py"), so scripts/llm-surface.sh is handed a path that does
# not exist, counts it "not found", and says no. The llm-security line then reads `skipped`
# although the change imports an LLM SDK, and the "agent answered n/a for a lens that applies"
# safeguard never fires. commit-guard C7 reads the commit's names with -z, so it disagrees.
# scripts/adversarial-techniques.sh already passes -c core.quotePath=false for this reason.

t "BUG-153: an untracked non-ASCII file importing an LLM SDK makes llm-security apply"
if ! bug_gate BUG-153; then
  repo=$(mk_task_repo "pass" "n/a")
  mkdir -p "$repo/src"
  printf 'import anthropic\n' > "$repo/src/caf"$'\xc3\xa9'".py"
  run_qe "$repo" .sparkle/tasks/demo.md 1
  expect_exit 0
  OUTPUT=$(grep 'llm-security |' "$repo/.sparkle/tasks/demo.md")
  expect_out "llm-security | enforce | context/lenses/llm-security.md | - | 0 | not covered — the agent answered n/a for a lens that applies"
fi

t "BUG-153 control: the same file under an ASCII name makes llm-security apply"
  repo=$(mk_task_repo "pass" "n/a")
  mkdir -p "$repo/src"
  printf 'import anthropic\n' > "$repo/src/plain.py"
  run_qe "$repo" .sparkle/tasks/demo.md 1
  expect_exit 0
  OUTPUT=$(grep 'llm-security |' "$repo/.sparkle/tasks/demo.md")
  expect_out "llm-security | enforce | context/lenses/llm-security.md | - | 0 | not covered — the agent answered n/a for a lens that applies"

# --- BUG-159 ---------------------------------------------------------------------------
# --render folds a dimension's per-phase strings and, when they are all alike, prints the
# first one followed by ", every phase". It counts the phases the DIMENSION appears in, not the
# task's phases. A dimension recorded in phases 1 and 2 but absent from phase 3 (the topology
# changed between phases: quality-evidence.sh reads quality.md from the metadata branch at
# every Step 10) is printed "pass, every phase" under "3 phase(s)", and NOT COVERED says
# nothing about phase 3. The trust package then claims a check that phase 3 never had.

render_fixture() {
  local p
  printf '# t\n\n## Trust Ledger\n\n'
  for p in 1 2 3; do
    printf -- '- phase: %s\n  quality:   # dimension | mode | checker | measured | threshold | result\n' "$p"
    printf '    - regression-safety | enforce | agents/build-verifier-agent.md | 0 | 0 | pass\n'
    [ "$p" -lt 3 ] && printf '    - accessibility | enforce | agents/e2e-walker-agent.md | 0 | 0 | pass\n'
    printf '  quality_off_by_default: 36\n  phase_gate: {verdict: approved}\n'
  done
}

t "BUG-159: a dimension missing from one phase is not reported as passing every phase"
if ! bug_gate BUG-159; then
  f="$TEST_TMP/render-159.md"
  render_fixture > "$f"
  run_cmd bash "$QE" --render "$f"
  expect_exit 0
  expect_no_out "agents/e2e-walker-agent.md — 0 vs 0: pass, every phase"
fi

t "BUG-159 control: a dimension in every phase is still grouped as every phase"
  f="$TEST_TMP/render-159c.md"
  render_fixture > "$f"
  run_cmd bash "$QE" --render "$f"
  expect_exit 0
  expect_out "agents/build-verifier-agent.md — 0 vs 0: pass, every phase"
