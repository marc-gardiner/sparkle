#!/usr/bin/env bash
# Tests for the lens dimensions' evidence lines, which scripts/quality-evidence.sh reads from the
# standards report hooks/dispatch-record.sh kept (ROADMAP.md Phase 87 Wave 3a;
# docs/quality-programme-design.md § Lens values are read from the kept report). They used to be read from the Trust Ledger, where the
# build session copied them by hand from the agent's `Lens results:` line.
#
# The report is the one commit-guard's `report-agrees` check checks: the LAST build-standards-agent dispatch logged
# for the task's slug since HEAD, its `report=<id>` field, and
# <git common dir>/sparkle-reports/<slug>/<id>.md. It is read only once
# scripts/standards-report-check.sh passes it. Each case is a fresh repo R whose base commit is
# dated 1700000000; the task is R/.sparkle/tasks/r.md. `dispatch` logs a standards dispatch that
# carried the lenses the loader lists as `load` for it, at their files' hashes, as a session that
# pasted `quality-lenses.sh --inject` does, and keeps the report it is given.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QE="$REPO_ROOT/scripts/quality-evidence.sh"
# shellcheck source=../../scripts/lib/lens-block.sh
. "$REPO_ROOT/scripts/lib/lens-block.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }

# The ledger's standards line, with no lens field: what the standards check notes now.
LEDGER_STD='  standards: no Blockers {rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: no}'
# Every loaded lens's key, all clean: what the agent's `Lens results:` line gives.
CLEAN='code_security: pass, observability: n/a, resource_use: pass, fault_tolerance: pass, operability: pass, readability_complexity: 0, structure_drift: pass, code_smells: 0, naming_glossary: 0, process_integrity: 0'

# mk_rrepo -- a fresh R with a task that drops spec. Sets R and T.
#   STEPS=<line>  the task's standards line (default LEDGER_STD)
mk_rrepo() {
  R=$(mktemp -d "$TEST_TMP/r.XXXXXX")
  git -C "$R" init -q
  git -C "$R" config core.autocrlf false
  GIT_COMMITTER_DATE="@1700000000 +0000" gc "$R" commit -q --allow-empty -m base
  mkdir -p "$R/.sparkle/tasks"
  T="$R/.sparkle/tasks/r.md"
  printf -- '---\nslug: r\n---\n# Task: r\n\n## Trust Ledger\n\n```yaml\n- phase: -\n' > "$T"
  printf -- '  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '%s\n' "${STEPS:-$LEDGER_STD}" >> "$T"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$T"
  # A changed file with a request handler, so observability and operability apply (the service
  # surface). Under .sparkle/, no structure reading measures it.
  printf 'from flask import Flask\napp = Flask(__name__)\n\n@app.route("/")\ndef index():\n    return "ok"\n' > "$R/.sparkle/service-stub.py"
}

# carried [<id>...] -- the lenses= field for the lenses the loader loads for T, less <id>s.
carried() {
  local skip=" $* " kind path id out=""
  while IFS=$'\t' read -r kind path _; do
    [ "$kind" = load ] || continue
    id="${path##*/}"; id="${id%.md}"
    case "$skip" in *" $id "*) continue ;; esac
    out="${out:+$out,}$id:$(lens_hash_file "$REPO_ROOT/$path"):ok"
  done < <(cd "$R" && bash "$REPO_ROOT/scripts/quality-lenses.sh" --task "$T" "$R/.sparkle/service-stub.py" 2>/dev/null | tr -d '\r')
  printf 'lenses=%s' "$out"
}

# findings <severity> <tag> <n> -- <n> finding headings, in the shape docs/quality-programme-design.md § The standards report is kept fixes.
findings() {
  local i=1
  while [ "$i" -le "$3" ]; do printf '### %s · %s · src/a.py:%s — finding %s\n\nDetails.\n\n' "$1" "$2" "$i" "$i"; i=$((i + 1)); done
}

# dispatch <lens results> [<findings text>] -- log a standards dispatch for r that carried the
# loaded lenses, and keep its report.
#   LENSES=<field>  the dispatch's lenses= field (default: carried)
#   AT=<epoch>      when it was logged (default: now)
#   NOREPORT=1      log no report= field and keep nothing
dispatch() {
  local id="a$RANDOM$RANDOM" field="${LENSES-$(carried)}"
  mkdir -p "$R/.git/sparkle-reports/r"
  if [ "${NOREPORT:-0}" = 1 ]; then
    printf '%s\tbuild-standards-agent\tr\t\t%s\n' "${AT:-$(date +%s)}" "$field" >> "$R/.git/sparkle-dispatches.log"
    return 0
  fi
  { printf '## Standards Review\n\n%s\n' "${2:-}"
    printf -- '- Lens results: {%s}\n' "$1"; } > "$R/.git/sparkle-reports/r/$id.md"
  # ...and the list of files the agent opened, every file the repo holds (standards-report-check's `reads` check).
  git -C "$R" ls-files --cached --others --exclude-standard | sed "s#^#$(git -C "$R" rev-parse --show-toplevel)/#" \
    > "$R/.git/sparkle-reports/r/$id.reads"
  printf '%s\tbuild-standards-agent\tr\t\t%s\treport=%s\n' "${AT:-$(date +%s)}" "$field" "$id" >> "$R/.git/sparkle-dispatches.log"
  RID="$id"
}

# run_r [--quality <file>] -- write R's evidence lines.
run_r() { OUTPUT=$(cd "$R" && bash "$QE" "$@" "$T" - 2>&1); STATUS=$?; }
# line <id> -- the task's evidence line for <id>.
line() { grep "^    - $1 |" "$T" | tr -d '\r'; }
# expect_line <id> <rest> -- the line for <id> is exactly `  - <id> | <rest>`.
expect_line() {
  local got; got=$(line "$1")
  [ "$got" = "    - $1 | $2" ] && _ok || _no "$1's evidence line" "want:     - $1 | $2
got:  $got
$OUTPUT"
}

AS_SKIP='enforce | context/lenses/api-security.md | - | 0 | skipped — api: api-surface: no — 2 changed file(s) checked; none is an interface schema; the task file flags no REST or GraphQL API'

# ---------------------------------------------------------------------------
# The value comes from the report
# ---------------------------------------------------------------------------

t "a lens's value is read from the kept report, and a copy left in the ledger is not read"
  STEPS='  standards: no Blockers {security: pass, observability: n/a, llm_surface: no, fault_tolerance: pass}' mk_rrepo
  dispatch "${CLEAN/fault_tolerance: pass/fault_tolerance: blocking-2}" "$(findings Blocker fault-tolerance 2)"
  run_r
  expect_exit 0
  expect_line fault-tolerance 'enforce | context/lenses/fault-tolerance.md | 2 | 0 | fail'

t "code-security is read under its own key, code_security"
  mk_rrepo
  dispatch "${CLEAN/code_security: pass/code_security: blocking-1}" "$(findings Blocker code-security 1)"
  run_r
  expect_exit 0
  expect_line code-security 'enforce | context/lenses/code-security.md | 1 | 0 | fail'

t "a ledger with no lens field reads every lens from the report"
  mk_rrepo
  dispatch "$CLEAN"
  run_r
  expect_exit 0
  expect_line resource-use 'enforce | context/lenses/resource-use.md | 0 | 0 | pass'
  expect_line structure-drift 'enforce | context/lenses/structure-drift.md | 0 | 0 | pass'
  expect_line code-smells 'advise | context/lenses/code-smells.md | 0 | 0 | pass'
  expect_line observability 'enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code'

t "control: the readings scripts make are not the report's"
  # readability-complexity and naming-glossary keep their script readings (docs/quality-programme-design.md § Naming-glossary is read from the script and § Structure readings per phase).
  expect_line readability-complexity 'advise | scripts/structure-scan.sh | - | 0 | skipped — no changed source file to measure (tests, docs and .sparkle/ files are not measured)'
  OUTPUT=$(line naming-glossary)
  expect_out "naming-glossary | advise | scripts/glossary-lint.sh | - | 0 | not covered — no glossary was read"

t "an advise lens's count is read from the report"
  mk_rrepo
  printf '# Quality\n\n## Topology\n\n```yaml\ndimensions:\n  - id: fault-tolerance\n    mode: advise\n```\n' > "$R/.sparkle/quality.md"
  dispatch "${CLEAN/fault_tolerance: pass/fault_tolerance: 2}" "$(findings Minor fault-tolerance 2)"
  run_r --quality "$R/.sparkle/quality.md"
  expect_exit 0
  expect_line fault-tolerance 'advise | context/lenses/fault-tolerance.md | 2 | 0 | fail'

# ---------------------------------------------------------------------------
# Which report: the one commit-guard's `report-agrees` check reads
# ---------------------------------------------------------------------------

t "only the LAST standards dispatch's report is read"
  mk_rrepo
  dispatch "${CLEAN/resource_use: pass/resource_use: blocking-1}" "$(findings Blocker resource-use 1)"
  dispatch "$CLEAN"
  run_r
  expect_line resource-use 'enforce | context/lenses/resource-use.md | 0 | 0 | pass'

t "a dispatch logged before the phase's base commit is not read"
  mk_rrepo
  AT=1600000000 dispatch "$CLEAN"
  run_r
  expect_exit 0
  expect_line resource-use 'enforce | context/lenses/resource-use.md | - | 0 | not covered — no standards report: no build-standards-agent dispatch is logged for this task since HEAD'

# ---------------------------------------------------------------------------
# The missing cases: not covered, never a refusal
# ---------------------------------------------------------------------------

t "no standards dispatch: a lens that applies is not covered, and one the loader skips is skipped"
  STEPS='  standards: no Blockers {security: pass, observability: n/a, llm_surface: no, resource_use: pass}' mk_rrepo
  run_r
  expect_exit 0
  expect_line resource-use 'enforce | context/lenses/resource-use.md | - | 0 | not covered — no standards report: no build-standards-agent dispatch is logged for this task since HEAD'
  expect_line api-security "$AS_SKIP"

t "a dispatch that kept no report is not covered"
  mk_rrepo
  NOREPORT=1 dispatch "$CLEAN"
  run_r
  expect_exit 0
  expect_line operability 'enforce | context/lenses/operability.md | - | 0 | not covered — no standards report: the last standards dispatch kept none (hooks/dispatch-record.sh files it when the agent finishes)'

t "a kept report that is missing from disk is not covered"
  mk_rrepo
  dispatch "$CLEAN"
  : > "$R/.git/sparkle-reports/r/$RID.md"
  run_r
  expect_exit 0
  expect_line operability 'enforce | context/lenses/operability.md | - | 0 | not covered — no standards report: the one kept for the last standards dispatch is missing or empty'

t "a report the check fails is not read: every lens that applies is not covered, naming the rule"
  mk_rrepo
  dispatch "$CLEAN" "$(findings Blocker fault-tolerance 1)"
  run_r
  expect_exit 0
  expect_line fault-tolerance 'enforce | context/lenses/fault-tolerance.md | - | 0 | not covered — the standards report fails scripts/standards-report-check.sh (enforce)'
  expect_line resource-use 'enforce | context/lenses/resource-use.md | - | 0 | not covered — the standards report fails scripts/standards-report-check.sh (enforce)'
  expect_line api-security "$AS_SKIP"

t "control: the same report with its Blocker counted passes the check and is read"
  mk_rrepo
  dispatch "${CLEAN/fault_tolerance: pass/fault_tolerance: blocking-1}" "$(findings Blocker fault-tolerance 1)"
  run_r
  expect_line fault-tolerance 'enforce | context/lenses/fault-tolerance.md | 1 | 0 | fail'

t "a lens the dispatch did not carry has no key, and reads not delivered"
  mk_rrepo
  LENSES=$(carried operability) dispatch "${CLEAN/operability: pass, /}"
  run_r
  expect_exit 0
  expect_line operability 'enforce | context/lenses/operability.md | - | 0 | not covered — lens not delivered to the agent'
  expect_line resource-use 'enforce | context/lenses/resource-use.md | 0 | 0 | pass'

t "a value the check judged by another quality.md is not covered, not refused"
  # R has no .sparkle/quality.md, so the check judged fault-tolerance as enforce; --quality
  # says advise, where pass is not a reading (docs/quality-programme-design.md § The standards report is kept).
  mk_rrepo
  Q="$TEST_TMP/q-$RANDOM.md"
  printf '# Quality\n\n## Topology\n\n```yaml\ndimensions:\n  - id: fault-tolerance\n    mode: advise\n```\n' > "$Q"
  dispatch "$CLEAN"
  run_r --quality "$Q"
  expect_exit 0
  expect_line fault-tolerance 'advise | context/lenses/fault-tolerance.md | - | 0 | not covered — the standards report gives fault_tolerance: pass, but fault-tolerance is advise here, where its lens reports the number of findings it raised'

t "Scout dropped the standards step: skipped, as before, with no report"
  STEPS='  standards: skipped — docs only' mk_rrepo
  # The drop is approved where commit-guard's workers-dispatched check reads it: no graph has the task, so its dropped: line (BUG-270).
  sed -i 's/^slug: r$/slug: r\ndropped: [standards: docs only]/' "$T"
  run_r
  expect_exit 0
  expect_line resource-use 'enforce | context/lenses/resource-use.md | - | 0 | skipped — standards dropped: docs only'

t "BUG-270: a standards step the task file calls skipped, with no drop approved, is not covered"
  STEPS='  standards: skipped — docs only' mk_rrepo
  run_r
  expect_exit 0
  expect_line resource-use 'enforce | context/lenses/resource-use.md | - | 0 | not covered — standards was not run and Scout did not drop it'

# ---------------------------------------------------------------------------
# A spec task's Trust Ledger block reads the same report
# ---------------------------------------------------------------------------

t "a spec phase's lens lines come from the report too"
  mk_rrepo
  {
    printf '# Task: r\n\n## Implementation Roadmap\n\n### Phases\n- [x] Phase 1: one\n\n## Trust Ledger\n\n```yaml\n'
    printf -- '- phase: 1\n'
    printf '  verifier: {tests: 3/3, build: pass, lint: pass, spec: n/a, preexisting_failures: 0}\n'
    printf '  standards: {rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: no}\n'
    printf '  adversarial:\n    guard: pass\n'
    printf '  phase_gate: {verdict: pending}\n```\n'
  } > "$T"
  dispatch "${CLEAN/structure_drift: pass/structure_drift: blocking-3}" "$(findings Blocker structure-drift 3)"
  OUTPUT=$(cd "$R" && bash "$QE" "$T" 1 2>&1); STATUS=$?
  expect_exit 0
  OUTPUT=$(grep 'structure-drift |' "$T" | tr -d '\r')
  expect_out "    - structure-drift | enforce | context/lenses/structure-drift.md | 3 | 0 | fail"
