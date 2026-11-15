#!/usr/bin/env bash
# Tests for scripts/quality-evidence.sh, the evidence lines a phase records per quality
# dimension (ROADMAP.md Phase 87, Wave 2 item 4; docs/quality-programme-design.md § 14).
#
# The script writes one line per dimension into a phase's Trust Ledger block (or, for a task that
# drops spec, the one block whose phase is `-`): dimension | mode | checker | measured | threshold | result.
# Every measured value is read through a fixed table, from a field the block already holds or,
# for a lens, from the standards report the hook kept (§ 41; every dispatch these cases log
# keeps one, and tests/scripts/quality-evidence-report.test.sh tests that reading on its own);
# the model writes none of them. --guard-exit fills process-integrity at Step 12, and
# --render prints the trust package's Quality bullet and its Not covered lines.
#
# Every case runs against the REAL registry and taxonomy, through the real
# scripts/quality-topology-check.sh, so the eighteen default dimensions, their checkers and
# thresholds here are facts about the shipped registry (53 ids, 14 enforced and 4 advised by
# default).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QE="$REPO_ROOT/scripts/quality-evidence.sh"
TEMPLATE="$REPO_ROOT/templates/task-template.md"

run_qe() { OUTPUT=$(cd "$TEST_TMP" && bash "$QE" "$@" 2>&1); STATUS=$?; }

# The block fields. Each case changes the one it is about. The ledger's standards line carries
# no lens value (§ 41); LR is the `Lens results:` line of the report each dispatch keeps.
# LR_ALL gives a key for every lens file, as `deliver` carries every lens by default; an
# enforce lens the loader skips still gives pass, since the check wants a value for each lens
# the dispatch carried (SR5) and an enforce lens never gives n/a (SR6).
LR_ALL='{code_security: pass, observability: n/a, api_security: pass, llm_security: pass, functional_completeness: pass, resource_use: pass, fault_tolerance: pass, operability: pass, readability_complexity: 0, structure_drift: pass, code_smells: 0, documentation_accuracy: pass, naming_glossary: 0, process_integrity: 0}'
VER='{tests: 12/12, build: pass, lint: pass, spec: n/a, preexisting_failures: 0}'
LSTD='{rule_violations_fixed: 1, deferred_upgrades: 0, llm_surface: no}'
LR="$LR_ALL"
GUARD='guard: pass'
reset_fields() {
  VER='{tests: 12/12, build: pass, lint: pass, spec: n/a, preexisting_failures: 0}'
  LSTD='{rule_violations_fixed: 1, deferred_upgrades: 0, llm_surface: no}'
  LR="$LR_ALL"
  GUARD='guard: pass'
}

# lr <key>=<value>... -- LR_ALL with each <key> set to <value>, or left out when <value> is -.
lr() {
  local a k v body="${LR_ALL#\{}"; body="${body%\}}"
  for a in "$@"; do
    k="${a%%=*}" v="${a#*=}"
    body=$(printf '%s' "$body" | tr ',' '\n' | sed 's/^ *//' | awk -v k="$k" -v v="$v" -F': ' '
      $1 == k { found = 1; if (v != "-") print k ": " v; next } { print }
      END { if (!found && v != "-") print k ": " v }' | awk '{ printf "%s%s", (NR > 1 ? ", " : ""), $0 }')
  done
  LR="{$body}"
}

# blk <phase> -- one Trust Ledger block, built from VER, LSTD and GUARD.
blk() {
  printf -- '- phase: %s\n' "$1"
  printf '  verifier: %s\n' "$VER"
  printf '  standards: %s\n' "$LSTD"
  printf '  adversarial:\n'
  printf '    mutation: "4/5 killed on phase diff"\n'
  printf '    survivors: [src/a.py:3 — nothing asserts the log line]\n'
  printf '    adversarial_tests_kept: 2\n'
  printf '    adversarial_tests_discarded: 0\n'
  printf '    defects_found: 0\n'
  [ -n "$GUARD" ] && printf '    %s\n' "$GUARD"
  printf '  deliberately_not_tested: []\n'
  printf '  phase_gate: {verdict: pending}\n'
}

# mk_task <blocks> -- a spec task file whose Trust Ledger holds <blocks>. Sets T.
#   FLAGS=<lines>  put <lines> in the task file above its Trust Ledger (a `REST API: Yes` flag,
#                  say), where scripts/api-surface.sh and llm-surface.sh read it
#   JOURNEY=1      write the task to .sparkle/tasks/ with a journey design beside it in
#                  .sparkle/design/, so the functional-completeness lens applies (§ 21)
mk_task() {
  local dir="$TEST_TMP"
  if [ "${JOURNEY:-0}" = 1 ]; then dir="$TEST_TMP/.sparkle/tasks"; mkdir -p "$dir" "$TEST_TMP/.sparkle/design"; fi
  T="$dir/task-$RANDOM$RANDOM.md"
  {
    printf '# Task: t\n\n%s\n\n## Implementation Roadmap\n\n### Phases\n- [x] Phase 1: one\n- [x] Phase 2: two\n\n' "${FLAGS:-}"
    printf '## Trust Ledger\n\n```yaml\n%s\n```\n\n## Guard & Recovery Log\n' "$1"
  } > "$T"
  if [ "${JOURNEY:-0}" = 1 ]; then printf '# Journey\n' > "$TEST_TMP/.sparkle/design/$(basename "$T" .md)-export-user-journey.md"; fi
  [ "${NODELIVER:-0}" = 1 ] || deliver "$T" "$(lens_field_except)"
}

# norm <stdin> -- a written task file with the parts that change from run to run made fixed:
# the surface scripts' file counts (TEST_TMP collects files as the cases run) and the task's
# random slug in the journey-design reason.
norm() {
  sed -E 's/[0-9]+ changed file\(s\)/N changed file(s)/g
          s/[0-9]+ files checked, [0-9]+ skipped as docs, [0-9]+ not found/N files checked, N skipped as docs, N not found/g
          s#design/(task|nospec)-[0-9]+-[*]#design/<slug>-*#g
          s#design/(task|nospec)-[0-9]+-export#design/<slug>-export#g'
}

# mk_nospec <lines> -- the task file of a task that drops spec: no Implementation Roadmap, and one
# Trust Ledger block, `- phase: -`, holding <lines> (each `- <step>: ...`, written as a field) and the
# gate it ends with. Sets T.
mk_nospec() {
  T="$TEST_TMP/nospec-$RANDOM$RANDOM.md"
  { printf -- '---\nslug: t\n---\n# Task: t\n\n## Trust Ledger\n\n```yaml\n- phase: -\n'
    printf '%s\n' "$1" | sed 's/^- /  /'
    printf '  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Guard & Recovery Log\n\nafter\n'; } > "$T"
  [ "${NODELIVER:-0}" = 1 ] || deliver "$T" "$(lens_field_except)"
}

# The phase's base commit and the hook's log (docs/quality-programme-design.md § 20). TEST_TMP
# is a repo whose HEAD was made at 1700000000, and mk_task and mk_nospec log a standards
# dispatch for their task that carried every lens unedited, as a normal run's hook does.
# NODELIVER=1 leaves that record out.
git -C "$TEST_TMP" init -q
GIT_COMMITTER_DATE="@1700000000 +0000" git -C "$TEST_TMP" -c user.name=t -c user.email=t@example.com \
  commit -q --allow-empty -m base
# shellcheck source=../../scripts/lib/lens-block.sh
. "$REPO_ROOT/scripts/lib/lens-block.sh"
# lens_field_except <id>... -- the lenses= field for every lens file pasted unedited, but those.
lens_field_except() {
  local f id out="" skip=" $* "
  for f in "$REPO_ROOT"/context/lenses/*.md; do
    id="${f##*/}"; id="${id%.md}"
    case "$skip" in *" $id "*) continue ;; esac
    out="${out:+$out,}$id:$(lens_hash_file "$f"):ok"
  done
  printf 'lenses=%s' "$out"
}
# deliver <task-file> <fifth field> [epoch] -- a standards dispatch line for the task's slug,
# with the report the hook kept for it (report=<id>, § 28): LR's entries for the lenses the
# fifth field carried, and one finding heading per Blocker (blocking-<N>) or counted finding
# (a whole number) its values claim, tagged with that lens, so the report agrees with itself
# and scripts/standards-report-check.sh passes it unless a case means it not to.
deliver() {
  local slug id; slug=$(basename "$1" .md); id="r$RANDOM$RANDOM"
  mkdir -p "$TEST_TMP/.git/sparkle-reports/$slug"
  mk_report "$2" > "$TEST_TMP/.git/sparkle-reports/$slug/$id.md"
  # ...and the list of files the agent opened, every file the repo holds (standards-report-check SR10).
  git -C "$TEST_TMP" ls-files --cached --others --exclude-standard | sed "s#^#$(git -C "$TEST_TMP" rev-parse --show-toplevel)/#" \
    > "$TEST_TMP/.git/sparkle-reports/$slug/$id.reads"
  printf '%s\tbuild-standards-agent\t%s\t\t%s\treport=%s\n' "${3:-$(date +%s)}" "$slug" "$2" "$id" \
    >> "$TEST_TMP/.git/sparkle-dispatches.log"
}
# mk_report <fifth field> -- the report, from LR, for the lenses the field carried.
mk_report() {
  local carried
  carried=$(printf '%s' "${1#lenses=}" | tr ',' '\n' | awk -F: 'NF { printf "%s ", $1 }')
  printf '%s' "$LR" | sed 's/^{//; s/}$//' | tr ',' '\n' | sed 's/^ *//' | awk -v carried=" $carried" -F': ' '
    NF < 2 { next }
    { id = $1; gsub(/_/, "-", id); if (index(carried, " " id " ") == 0) next
      keep[++n] = $1 ": " $2
      c = 0; sev = "Minor"
      if ($2 ~ /^blocking-[0-9]+$/) { c = substr($2, 10) + 0; sev = "Blocker" }
      else if ($2 ~ /^[0-9]+$/) c = $2 + 0
      for (i = 1; i <= c; i++) printf "### %s · %s · src/a.py:%d — finding %d\n\nDetails.\n\n", sev, id, i, i }
    END { printf "- Lens results: {"; for (i = 1; i <= n; i++) printf "%s%s", (i > 1 ? ", " : ""), keep[i]; print "}" }'
}

# mk_topology <entries> -- a quality.md. Sets Q.
mk_topology() {
  Q="$TEST_TMP/quality-$RANDOM$RANDOM.md"
  printf '# Quality\n\n## Topology\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$Q"
}

L_FC='    - functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass'
L_FCO='    - functional-completeness | enforce | context/lenses/functional-completeness.md | - | 0 | skipped — journey: no journey design: no .sparkle/design/<slug>-*-user-journey.md'
L_RS='    - regression-safety | enforce | agents/build-verifier-agent.md | 0 | 0 | pass'
L_RU='    - resource-use | enforce | context/lenses/resource-use.md | 0 | 0 | pass'
L_FT='    - fault-tolerance | enforce | context/lenses/fault-tolerance.md | 0 | 0 | pass'
L_OB='    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code'
L_OP='    - operability | enforce | context/lenses/operability.md | 0 | 0 | pass'
L_CS='    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass'
L_AS='    - api-security | enforce | context/lenses/api-security.md | - | 0 | skipped — api: api-surface: no — N changed file(s) checked; none is an interface schema; the task file flags no REST or GraphQL API'
L_LS='    - llm-security | enforce | context/lenses/llm-security.md | - | 0 | skipped — llm: llm-surface: no — N files checked, N skipped as docs, N not found; no LLM or agent SDK import, LLM endpoint or tool-calling loop; the task file does not declare LLM Integration: Yes'
# readability-complexity is scripts/structure-scan.sh's own run (§ 33; tests/scripts/quality-evidence-structure.test.sh).
# TEST_TMP holds no source file, only task files and quality.md files, so there is nothing to measure.
L_RC='    - readability-complexity | advise | scripts/structure-scan.sh | - | 0 | skipped — no changed source file to measure (tests, docs and .sparkle/ files are not measured)'
L_SD='    - structure-drift | enforce | context/lenses/structure-drift.md | 0 | 0 | pass'
L_SM='    - code-smells | advise | context/lenses/code-smells.md | 0 | 0 | pass'
L_TB='    - testability | advise | scripts/testability-scan.sh | - | 0 | skipped — no changed source file to measure (tests, docs and .sparkle/ files are not measured)'
# documentation-accuracy is scripts/doc-accuracy.sh's own count (§ 44; its cases are at the end of this file).
# TEST_TMP holds no README, CONTRIBUTING or docs/ Markdown, so there is no doc to check.
L_DA='    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | - | 0 | skipped — no README, CONTRIBUTING or docs/ Markdown in the repo'
# naming-glossary is scripts/glossary-lint.sh's own run (§ 27; tests/scripts/quality-evidence-naming.test.sh).
# TEST_TMP has no origin/HEAD, so the metadata branch cannot be named and no glossary is read (§ 29 D2).
L_NG='    - naming-glossary | advise | scripts/glossary-lint.sh | - | 0 | not covered — no glossary was read: origin/HEAD is not set, so the metadata branch cannot be named -- run: git remote set-head origin --auto'
L_TE='    - test-effectiveness | enforce | scripts/adversarial-guard.sh | yes | yes | pass'
L_PI='    - process-integrity | enforce | scripts/commit-guard.sh | - | yes | pending'

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: no arguments exits 2"
  run_qe
  expect_exit 2
  expect_out "usage"

t "usage: an override flag is refused"
  mk_task "$(blk 1)"
  run_qe --force "$T" 1
  expect_exit 2
  expect_out "no override"

t "usage: a phase that is not a number exits 2"
  mk_task "$(blk 1)"
  run_qe "$T" one
  expect_exit 2
  expect_out "phase number or -"

t "usage: a missing task file exits 2"
  run_qe "$TEST_TMP/no-such-task.md" 1
  expect_exit 2
  expect_out "not found"

t "usage: --guard-exit takes 0 or 1 only"
  mk_task "$(blk 1)"
  run_qe --guard-exit 2 "$T" 1
  expect_exit 2
  expect_out "--guard-exit takes 0 or 1"

t "usage: --render takes the task file only"
  mk_task "$(blk 1)"
  run_qe --render "$T" 1
  expect_exit 2

# ---------------------------------------------------------------------------
# Writing a phase's lines: the default topology
# ---------------------------------------------------------------------------

t "write: no quality.md gives the eighteen default dimensions, in registry order, before phase_gate"
  reset_fields; mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "  quality:   # dimension | mode | checker | measured | threshold | result
$L_FC
$L_FCO
$L_RS
$L_RU
$L_FT
$L_OB
$L_OP
$L_CS
$L_AS
$L_LS
$L_RC
$L_SD
$L_SM
$L_TB
$L_DA
$L_NG
$L_TE
$L_PI
  quality_off_by_default: 35
  phase_gate: {verdict: pending}"

t "write: process-integrity starts pending — its guard runs at Step 11, after the block"
  expect_out "$L_PI"

t "write: every line's checker is one the registry names for that dimension"
  # observability and code-security once named the old checklist and the agent file; both are
  # read from the agent's result on the lens it was handed. naming-glossary names
  # glossary-lint.sh, which this script now runs itself (§ 27).
  bad=""
  while IFS= read -r l; do
    id=$(printf '%s' "$l" | sed 's/^ *- //; s/ |.*//'); chk=$(printf '%s' "$l" | awk -F' [|] ' '{ print $3 }')
    awk -v id="$id" '/^  - id: / { cur = $3 } cur == id && /^    checker:/' "$REPO_ROOT/context/quality-registry.yaml" | grep -qF "$chk" \
      || bad="$bad $id($chk)"
  done < <(printf '%s\n' "$OUTPUT" | grep '^    - [a-z-]* | ')
  [ -z "$bad" ] && _ok || _no "checkers the registry does not name:$bad" "$OUTPUT"

t "write: a failing test that is not pre-existing is a regression, and functional-correctness is no"
  reset_fields; VER='{tests: 147/148, build: pass, lint: pass, spec: n/a, preexisting_failures: 0}'
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "    - regression-safety | enforce | agents/build-verifier-agent.md | 1 | 0 | fail"
  expect_out "    - functional-correctness | enforce | agents/build-tdd-agent.md | no | yes | fail"

t "write: pre-existing failures are not counted as regressions"
  reset_fields; VER='{tests: 146/148, build: pass, lint: pass, spec: n/a, preexisting_failures: 2}'
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "$L_RS"
  expect_out "$L_FC"

t "write: observability blocking-2 is measured 2, and fails"
  reset_fields; lr observability=blocking-2
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "    - observability | enforce | context/lenses/observability.md | 2 | 0 | fail"

t "write: observability pass is measured 0"
  reset_fields; lr observability=pass
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "    - observability | enforce | context/lenses/observability.md | 0 | 0 | pass"

t "write: a bare observability n/a is skipped with the standard reason"
  reset_fields
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code"

t "write: code_security blocking-1 is measured 1, and fails"
  reset_fields; lr code_security=blocking-1
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "    - code-security | enforce | context/lenses/code-security.md | 1 | 0 | fail"

t "write: a naming count in the ledger is not read -- the line is the script's (§ 27)"
  reset_fields; LSTD='{rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: no, naming: 2}'
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_exit 0
  expect_out "$L_NG"

t "write: a lens value copied into the ledger is not read -- the report's is (§ 41)"
  reset_fields; LSTD='{rule_violations_fixed: 0, security: blocking-4, deferred_upgrades: 0, llm_surface: no, fault_tolerance: blocking-2}'
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_exit 0
  expect_out "$L_CS"
  expect_out "$L_FT"

t "write: guard fail is measured no"
  reset_fields; GUARD='guard: fail'
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "    - test-effectiveness | enforce | scripts/adversarial-guard.sh | no | yes | fail"

t "write: a field the block does not record reads not covered, naming the field"
  reset_fields; GUARD=''
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "    - test-effectiveness | enforce | scripts/adversarial-guard.sh | - | yes | not covered — no adversarial.guard recorded for this phase"

# A report the check fails is not read (§ 41): every lens that applies reads not covered, naming
# the rule, a lens the loader skips still reads skipped, and nothing is refused.
NC_CHECK='| - | 0 | not covered — the standards report fails scripts/standards-report-check.sh'

t "write: a report value that is not a reading fails the check: not covered, and nothing refused"
  reset_fields; lr observability=lots
  mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - observability | enforce | context/lenses/observability.md $NC_CHECK (SR2 parse)"
  expect_out "    - resource-use | enforce | context/lenses/resource-use.md $NC_CHECK (SR2 parse)"
  expect_out "$L_AS"

t "write: api_security and llm_security pass, block and skip like observability"
  reset_fields; LSTD='{rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: yes}'; lr api_security=blocking-2
  FLAGS='**REST API**: Yes
**LLM Integration**: Yes' mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - api-security | enforce | context/lenses/api-security.md | 2 | 0 | fail"
  expect_out "    - llm-security | enforce | context/lenses/llm-security.md | 0 | 0 | pass"

t "write: an api_security n/a fails the check, and a lens the loader skips still reads its reason"
  reset_fields; lr api_security=n/a
  mk_task "$(blk 1)"
  run_qe "$T" 1
  OUTPUT=$(norm < "$T")
  expect_out "$L_AS"
  expect_out "    - resource-use | enforce | context/lenses/resource-use.md $NC_CHECK (SR6 enforce)"

t "write: a lens that applies and that the dispatch did not carry is not delivered, never a pass"
  reset_fields; lr api_security=- llm_security=-
  NODELIVER=1 FLAGS='**REST API**: Yes
**LLM Integration**: Yes' mk_task "$(blk 1)"
  deliver "$T" "$(lens_field_except api-security llm-security)"
  run_qe "$T" 1
  OUTPUT=$(norm < "$T")
  expect_out "    - api-security | enforce | context/lenses/api-security.md | - | 0 | not covered — lens not delivered to the agent"
  expect_out "    - llm-security | enforce | context/lenses/llm-security.md | - | 0 | not covered — lens not delivered to the agent"
  expect_out "$L_RU"

t "write: an llm_security n/a where the lens applies fails the check"
  reset_fields; lr llm_security=n/a
  FLAGS='**LLM Integration**: Yes' mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - llm-security | enforce | context/lenses/llm-security.md $NC_CHECK (SR6 enforce)"

t "write: the code-quality lenses' results pass, block and count; readability's count is not read (§ 33)"
  reset_fields
  lr functional_completeness=blocking-1 fault_tolerance=blocking-3 readability_complexity=2 structure_drift=blocking-2
  JOURNEY=1 FLAGS='**REST API**: Yes' mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - functional-completeness | enforce | context/lenses/functional-completeness.md | 1 | 0 | fail"
  expect_out "    - resource-use | enforce | context/lenses/resource-use.md | 0 | 0 | pass"
  expect_out "    - fault-tolerance | enforce | context/lenses/fault-tolerance.md | 3 | 0 | fail"
  expect_out "    - operability | enforce | context/lenses/operability.md | 0 | 0 | pass"
  expect_out "$L_RC"
  expect_out "    - structure-drift | enforce | context/lenses/structure-drift.md | 2 | 0 | fail"
  expect_out "    - code-smells | advise | context/lenses/code-smells.md | 0 | 0 | pass"
  expect_out "$L_DA"

# An advise lens reports a count (docs/quality-programme-design.md § 28). Under advise a lens
# raises no Blocker, so `pass` said nothing about what it found: on the Item 7b small-cli run
# the agent filed a Major under advise documentation-accuracy and wrote `pass`. The check reads
# the modes from the worktree's .sparkle/quality.md (§ 32), so these cases put the topology
# there and pass the same file as --quality, as a project's own run does.
ADV_TOPO='  - id: fault-tolerance
    mode: advise
  - id: code-security
    mode: advise
  - id: observability
    mode: advise'
# mk_wt_topology <entries> -- mk_topology, at TEST_TMP/.sparkle/quality.md. Sets Q; rm_wt_topology
# takes it away again, so the cases after it see the defaults.
mk_wt_topology() {
  mkdir -p "$TEST_TMP/.sparkle"; Q="$TEST_TMP/.sparkle/quality.md"
  printf '# Quality\n\n## Topology\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$Q"
}
rm_wt_topology() { rm -f "$TEST_TMP/.sparkle/quality.md"; }

t "advise: a pass-or-blocking lens set to advise reads its count of findings against the threshold"
  reset_fields; lr code_security=0 observability=1 fault_tolerance=2
  mk_wt_topology "$ADV_TOPO"
  mk_task "$(blk 1)"
  run_qe --quality "$Q" "$T" 1
  rm_wt_topology
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - fault-tolerance | advise | context/lenses/fault-tolerance.md | 2 | 0 | fail"
  expect_out "    - code-security | advise | context/lenses/code-security.md | 0 | 0 | pass"
  expect_out "    - observability | advise | context/lenses/observability.md | 1 | 0 | fail"

t "advise: an advise lens's n/a still reads as before (observability with no service code)"
  reset_fields; lr code_security=0 observability=n/a fault_tolerance=0
  mk_wt_topology "$ADV_TOPO"
  mk_task "$(blk 1)"
  run_qe --quality "$Q" "$T" 1
  rm_wt_topology
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - observability | advise | context/lenses/observability.md | - | 0 | skipped — the change touches no service code"

t "advise: pass under an advise lens fails the check, since it would hide what the lens found"
  reset_fields; lr code_security=0 observability=0
  mk_wt_topology "$ADV_TOPO"
  mk_task "$(blk 1)"
  run_qe --quality "$Q" "$T" 1
  rm_wt_topology
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - fault-tolerance | advise | context/lenses/fault-tolerance.md $NC_CHECK (SR7 advise)"

t "advise: blocking-<N> under an advise lens fails it too"
  reset_fields; lr code_security=blocking-1 observability=0 fault_tolerance=0
  mk_wt_topology "$ADV_TOPO"
  mk_task "$(blk 1)"
  run_qe --quality "$Q" "$T" 1
  rm_wt_topology
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - code-security | advise | context/lenses/code-security.md $NC_CHECK (SR7 advise)"

t "advise: a pass the check judged under enforce is not covered here, where it is advise"
  # TEST_TMP has no .sparkle/quality.md, so the check read the defaults; --quality says advise.
  reset_fields
  mk_topology "$ADV_TOPO"
  mk_task "$(blk 1)"
  run_qe --quality "$Q" "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - fault-tolerance | advise | context/lenses/fault-tolerance.md | - | 0 | not covered — the standards report gives fault_tolerance: pass, but fault-tolerance is advise here, where its lens reports the number of findings it raised"

t "enforce: a bare count under an enforce lens fails the check"
  reset_fields; lr fault_tolerance=2
  mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - fault-tolerance | enforce | context/lenses/fault-tolerance.md $NC_CHECK (SR6 enforce)"

# Whether functional-completeness and documentation-accuracy apply is scripts/quality-lenses.sh's
# answer (docs/quality-programme-design.md § 21). The Item 7b branch-default run recorded `pass`
# for both, on a task with no journey design and no API.

t "applies: documentation_accuracy and functional_completeness n/a fail the check; the loader's skip reason stands"
  reset_fields; lr functional_completeness=n/a documentation_accuracy=n/a
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "$L_FCO"
  expect_out "$L_DA"

t "applies: a pass for a lens the loader skips is skipped, not a pass"
  reset_fields
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_exit 0
  expect_out "$L_FCO"
  expect_out "$L_DA"

t "applies: a lens the loader skips and the report leaves out is skipped, not 'not covered'"
  reset_fields; lr functional_completeness=- documentation_accuracy=-
  NODELIVER=1 mk_task "$(blk 1)"
  deliver "$T" "$(lens_field_except functional-completeness documentation-accuracy)"
  run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "$L_FCO"
  expect_out "$L_DA"

t "applies: a skipped lens is never 'not delivered' -- the agent was not owed it"
  reset_fields
  NODELIVER=1 mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "$L_FCO"
  expect_out "    - resource-use | enforce | context/lenses/resource-use.md | - | 0 | not covered — no standards report: no build-standards-agent dispatch is logged for this phase since HEAD"

t "applies: a finding under a lens the loader skips still fails"
  reset_fields; lr functional_completeness=blocking-1
  mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_out "    - functional-completeness | enforce | context/lenses/functional-completeness.md | 1 | 0 | fail"

# One lens per case: with both n/a, either one alone still fails the report, so a check that let
# the other through would go unseen.
t "applies: an n/a for functional-completeness when the loader loads it fails the check: not covered"
  reset_fields; lr functional_completeness=n/a
  JOURNEY=1 FLAGS='**REST API**: Yes' mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_exit 0
  expect_out "    - functional-completeness | enforce | context/lenses/functional-completeness.md $NC_CHECK (SR6 enforce)"

t "applies: an n/a for documentation-accuracy when the loader loads it fails the check; its own line is the script's"
  reset_fields; lr documentation_accuracy=n/a
  JOURNEY=1 FLAGS='**REST API**: Yes' mk_task "$(blk 1)"; run_qe "$T" 1; OUTPUT=$(norm < "$T")
  expect_exit 0
  expect_out "    - resource-use | enforce | context/lenses/resource-use.md $NC_CHECK (SR6 enforce)"
  expect_out "$L_DA"

t "applies: the files changed since HEAD reach the loader -- an untracked OpenAPI file makes the API lenses apply"
  reset_fields; lr api_security=- documentation_accuracy=-
  printf 'openapi: 3.0.0\n' > "$TEST_TMP/openapi.yaml"
  NODELIVER=1 mk_task "$(blk 1)"
  deliver "$T" "$(lens_field_except api-security documentation-accuracy)"
  run_qe "$T" 1; OUTPUT=$(norm < "$T")
  rm -f "$TEST_TMP/openapi.yaml"
  expect_out "    - api-security | enforce | context/lenses/api-security.md | - | 0 | not covered — lens not delivered to the agent"
  expect_out "$L_DA"

t "write: n/a on a lens that applies to every change fails the check, and nothing is refused"
  reset_fields; lr fault_tolerance=n/a
  mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - fault-tolerance | enforce | context/lenses/fault-tolerance.md $NC_CHECK (SR6 enforce)"

t "write: a word where a lens's result belongs fails the check"
  reset_fields; lr resource_use=fine
  mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - resource-use | enforce | context/lenses/resource-use.md $NC_CHECK (SR2 parse)"

t "write: a count lens's result must be a number"
  reset_fields; lr code_smells=pass
  mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - code-smells | advise | context/lenses/code-smells.md $NC_CHECK (SR8 count)"
  expect_out "$L_RC"

t "write: code_security n/a fails the check"
  reset_fields; lr code_security=n/a
  mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - code-security | enforce | context/lenses/code-security.md $NC_CHECK (SR6 enforce)"

t "write: a report from before 6c, with none of the code-quality keys, fails the check, never a pass"
  reset_fields; lr functional_completeness=- resource_use=- fault_tolerance=- operability=- readability_complexity=- structure_drift=- code_smells=- documentation_accuracy=-
  mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - structure-drift | enforce | context/lenses/structure-drift.md $NC_CHECK (SR5 keys)"
  expect_out "    - code-smells | advise | context/lenses/code-smells.md $NC_CHECK (SR5 keys)"
  expect_out "$L_FCO"

t "write: an unreadable verifier tests value fails"
  reset_fields; VER='{tests: twelve, build: pass, lint: pass, spec: n/a, preexisting_failures: 0}'
  mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 1
  expect_out "verifier.tests"

t "write: more tests passing than ran fails (INFO-B3)"
  reset_fields; VER='{tests: 13/12, build: pass, lint: pass, spec: n/a, preexisting_failures: 0}'
  mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 1
  expect_out "verifier.tests is '13/12' — more tests passing than ran"

t "write: control — every test passing (12/12) is read, not refused"
  reset_fields; VER='{tests: 12/12, build: pass, lint: pass, spec: n/a, preexisting_failures: 0}'
  mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0

# ---------------------------------------------------------------------------
# Writing: a project's own quality.md
# ---------------------------------------------------------------------------

t "write: quality.md's advise, n/a, off and threshold override all appear, and the off count drops"
  reset_fields
  mk_topology '  - id: accessibility
    mode: advise
  - id: llm-security
    mode: "n/a — the product makes no model calls"
  - id: latency
    mode: off
  - id: naming-glossary
    mode: enforce
    threshold: "3"'
  mk_task "$(blk 1)"
  run_qe --quality "$Q" "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - latency | off | scripts/latency-apdex.sh | - | 0.85 | not covered — off in quality.md"
  expect_out "    - llm-security | n/a | context/lenses/llm-security.md | - | - | skipped — the product makes no model calls"
  expect_out "    - accessibility | advise | agents/e2e-runner-agent.md | - | 0 | not covered — no per-phase reading is recorded for it yet"
  expect_out "    - naming-glossary | enforce | scripts/glossary-lint.sh | - | 3 | not covered — no glossary was read: origin/HEAD is not set, so the metadata branch cannot be named -- run: git remote set-head origin --auto"
  expect_out "  quality_off_by_default: 33"

t "write: a default dimension set off is listed, not dropped"
  reset_fields
  mk_topology '  - id: code-security
    mode: off'
  mk_task "$(blk 1)"
  run_qe --quality "$Q" "$T" 1
  OUTPUT=$(norm < "$T")
  expect_out "    - code-security | off | agents/build-standards-agent.md | - | 0 | not covered — off in quality.md"
  expect_out "  quality_off_by_default: 35"

# --effective prints seven fields; the loop names five and drops the rest. A dimension with one
# checker, or none, shows whether the rest leaked into the checker field: each has no comma to
# cut it at.
t "write: one checker, or none, is the whole checker field"
  reset_fields
  mk_topology '  - id: supply-chain
    mode: off
  - id: privacy
    mode: off'
  mk_task "$(blk 1)"
  run_qe --quality "$Q" "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - supply-chain | off | scripts/dependency-audit.sh | - | 0 | not covered — off in quality.md"
  expect_out "    - privacy | off | none | - | - | not covered — off in quality.md"

t "write: a quality.md the topology check fails stops it, and nothing is written"
  reset_fields
  mk_topology '  - id: no-such-dimension
    mode: enforce'
  mk_task "$(blk 1)"; before=$(norm < "$T")
  run_qe --quality "$Q" "$T" 1
  expect_exit 1
  expect_out "QT3"
  OUTPUT=$(norm < "$T")
  [ "$OUTPUT" = "$before" ] && _ok || _no "the task file changed"

# ---------------------------------------------------------------------------
# Writing: which block
# ---------------------------------------------------------------------------

t "block: only the named phase's block gets lines"
  reset_fields; mk_task "$(blk 1)
$(blk 2)"
  run_qe "$T" 2
  expect_exit 0
  OUTPUT=$(awk '/^- phase: 1/,/^- phase: 2/' "$T")
  expect_no_out "quality:"
  OUTPUT=$(awk '/^- phase: 2/,0' "$T")
  expect_out "$L_PI"

t "block: a phase with no block fails"
  reset_fields; mk_task "$(blk 1)"
  run_qe "$T" 3
  expect_exit 1
  expect_out "no Trust Ledger block for phase 3"

t "block: a block with no phase_gate line fails"
  reset_fields; mk_task "$(blk 1 | grep -v phase_gate)"
  run_qe "$T" 1
  expect_exit 1
  expect_out "no phase_gate line"

t "block: a block that already has lines is refused, and left alone"
  reset_fields; mk_task "$(blk 1)"
  run_qe "$T" 1
  before=$(norm < "$T")
  run_qe "$T" 1
  expect_exit 1
  expect_out "already has evidence lines"
  OUTPUT=$(norm < "$T")
  [ "$OUTPUT" = "$before" ] && _ok || _no "the task file changed"

t "block: the template's example block (phase: [N]) is not a phase"
  cp "$TEMPLATE" "$TEST_TMP/tmpl.md"
  run_qe "$TEST_TMP/tmpl.md" 1
  expect_exit 1
  expect_out "no Trust Ledger block for phase 1"

# ---------------------------------------------------------------------------
# A task that drops spec: its one Trust Ledger block, `phase: -`
# ---------------------------------------------------------------------------

t "spec dropped: the same lines go in the 'phase: -' block, above its phase_gate"
  mk_nospec '- tests-first: ran
- verifier: PASS {tests: 12/12, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}
- standards: no Blockers {rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: no}
- adversarial: CLEAN (mutation 4/5 killed; 1 survivor logged) {guard: pass}'
  run_qe "$T" -
  expect_exit 0
  expect_out "the task's Trust Ledger block (phase: -)"
  OUTPUT=$(norm < "$T")
  expect_out "{guard: pass}
  quality:   # dimension | mode | checker | measured | threshold | result
    - functional-correctness | enforce | agents/build-tdd-agent.md | yes | yes | pass"
  expect_out "    - process-integrity | enforce | scripts/commit-guard.sh | - | yes | pending
  quality_off_by_default: 35
  phase_gate: {verdict: n/a — spec dropped}"

t "spec dropped: a step Scout dropped skips the dimensions it would have measured"
  mk_nospec '- tests-first: ran
- verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}
- standards: no Blockers {rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: no}
- adversarial: skipped — a rename, nothing to mutate'
  # The drop is approved where C6 reads it: no graph has the task, so its dropped: line (BUG-270).
  sed -i 's/^slug: t$/slug: t\ndropped: [adversarial: a rename, nothing to mutate]/' "$T"
  run_qe "$T" -
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "  - test-effectiveness | enforce | scripts/adversarial-guard.sh | - | yes | skipped — adversarial dropped: a rename, nothing to mutate"

t "spec dropped: a task file with no 'phase: -' block fails"
  T="$TEST_TMP/bare-$RANDOM.md"; printf '# Task\n\n## Notes\n' > "$T"
  run_qe "$T" -
  expect_exit 1
  expect_out "no Trust Ledger block with phase: -"

t "spec dropped: a ## Quality Steps section is not a place for the lines any more"
  T="$TEST_TMP/oldsec-$RANDOM.md"
  printf -- '---\nslug: t\n---\n# Task: t\n\n## Quality Steps\n\n- verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n\n## Notes\n' > "$T"
  run_qe "$T" -
  expect_exit 1
  expect_out "no Trust Ledger block with phase: -"
  before=$(cat "$T")
  [ "$(cat "$T")" = "$before" ] && _ok || _no "the file changed"

t "spec dropped: a phase's block does not stand in for the task's"
  reset_fields; mk_task "$(blk 1)"
  run_qe "$T" -
  expect_exit 1
  expect_out "no Trust Ledger block with phase: -"

t "usage: --no-spec is gone: a call with it is a usage error and writes nothing"
  mk_nospec '- verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}'
  before=$(cat "$T")
  run_qe "$T" --no-spec
  expect_exit 2
  expect_out "unknown flag '--no-spec'"
  [ "$(cat "$T")" = "$before" ] && _ok || _no "the file changed"

t "usage: - with a --guard-exit and no task file first is refused"
  run_qe --guard-exit 0 -
  expect_exit 2

t "usage: --verify takes no phase, '-' included"
  mk_nospec '- verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}'
  run_qe --verify "$T" -
  expect_exit 2

# ---------------------------------------------------------------------------
# --guard-exit: process-integrity, filled at Step 12
# ---------------------------------------------------------------------------

t "guard: exit 0 fills process-integrity yes / pass, and changes nothing else"
  reset_fields; mk_task "$(blk 1)"; run_qe "$T" 1
  before=$(grep -v process-integrity "$T")
  run_qe --guard-exit 0 "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - process-integrity | enforce | scripts/commit-guard.sh | yes | yes | pass"
  OUTPUT=$(grep -v process-integrity "$T")
  [ "$OUTPUT" = "$before" ] && _ok || _no "a line other than process-integrity changed"

t "guard: exit 1 fills it no / fail"
  reset_fields; mk_task "$(blk 1)"; run_qe "$T" 1
  run_qe --guard-exit 1 "$T" 1
  OUTPUT=$(norm < "$T")
  expect_out "    - process-integrity | enforce | scripts/commit-guard.sh | no | yes | fail"

t "guard: a line already filled is refused"
  run_qe --guard-exit 0 "$T" 1
  expect_exit 1
  expect_out "not pending"

t "guard: only the named phase's line is filled"
  reset_fields; mk_task "$(blk 1)
$(blk 2)"
  run_qe "$T" 1; run_qe "$T" 2
  run_qe --guard-exit 0 "$T" 2
  OUTPUT=$(awk '/^- phase: 1/,/^- phase: 2/' "$T")
  expect_out "$L_PI"

t "guard: a phase whose lines were never written fails"
  reset_fields; mk_task "$(blk 1)"
  run_qe --guard-exit 0 "$T" 1
  expect_exit 1
  expect_out "no evidence lines"

t "guard: process-integrity off — nothing to fill, exit 0"
  reset_fields
  mk_topology '  - id: process-integrity
    mode: off'
  mk_task "$(blk 1)"; run_qe --quality "$Q" "$T" 1
  run_qe --guard-exit 0 "$T" 1
  expect_exit 0
  expect_out "nothing to fill"

t "guard: the 'phase: -' block is filled the same way"
  mk_nospec '- verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}
- standards: no Blockers {rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: no}
- adversarial: CLEAN {guard: pass}'
  run_qe "$T" -
  run_qe --guard-exit 0 "$T" -
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - process-integrity | enforce | scripts/commit-guard.sh | yes | yes | pass"

# ---------------------------------------------------------------------------
# --render: the trust package's Quality bullet and Not covered lines
# ---------------------------------------------------------------------------

t "render: every phase alike is said once"
  reset_fields; mk_task "$(blk 1)
$(blk 2)"
  run_qe "$T" 1; run_qe "$T" 2; run_qe --guard-exit 0 "$T" 1; run_qe --guard-exit 0 "$T" 2
  run_qe --render "$T"
  expect_exit 0
  expect_out "QUALITY BULLET"
  expect_out "- **Quality** — 18 dimension(s), 2 phase(s)"
  expect_out '  - `regression-safety` (enforce) — agents/build-verifier-agent.md — 0 vs 0: pass, every phase'
  # observability did not apply to the change, in either phase: it folds into one line that names it.
  expect_no_out '  - `observability` (enforce)'
  expect_out 'did not apply to this change: '
  expect_out '`observability`'
  expect_out "NOT COVERED"
  expect_out "- 35 other dimensions — off by default, not named in quality.md."

t "render: phases that differ are listed phase by phase"
  # Each phase reads the report of the last dispatch logged when it is written.
  reset_fields
  mk_task "$(blk 1)
$(blk 2)"
  run_qe "$T" 1
  lr observability=blocking-2; deliver "$T" "$(lens_field_except)"
  run_qe "$T" 2
  run_qe --render "$T"
  expect_out '  - `observability` (enforce) — context/lenses/observability.md — phase 1: skipped — the change touches no service code; phase 2: 2 vs 0: fail'

t "render: a pending line is not covered, naming the phase"
  expect_out '- `process-integrity` — still pending: never filled from the commit guard (phase 1, phase 2).'

# --- D3: the Quality bullet lists only what applied --------------------------------------------
# A dimension that did not apply to the change folds into one line that still names it. The unsafe
# neighbour is a skip with another cause: a step Scout dropped, a dimension read on a schedule, the
# adversarial step not running. Each keeps its own line, with its reason.

t "fold: dimensions that did not apply become one line naming each of them"
  mk_lines '    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
    - llm-security | n/a | context/lenses/llm-security.md | - | - | skipped — the product makes no model calls
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - 2 did not apply to this change: `observability`, `llm-security`'
  expect_no_out '  - `observability` (enforce)'
  expect_no_out '  - `llm-security` (n/a)'
  expect_out '  - `code-security` (enforce) — context/lenses/code-security.md — 0 vs 0: pass'
  expect_out '- **Quality** — 3 dimension(s), 1 phase(s)'

t "fold: one dimension that did not apply is still one line, not a list item per dimension"
  mk_lines '    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass'
  run_qe --render "$T"
  expect_out '  - 1 did not apply to this change: `observability`'

t "fold twin: a skip caused by a dropped step is never folded"
  mk_lines '    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
    - code-security | enforce | context/lenses/code-security.md | - | 0 | skipped — standards dropped: docs only
    - functional-correctness | enforce | agents/build-verifier-agent.md | - | yes | skipped — verifier dropped: a rename
    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | skipped — verify dropped: no runnable surface'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `code-security` (enforce) — context/lenses/code-security.md — skipped — standards dropped: docs only'
  expect_out '  - `functional-correctness` (enforce) — agents/build-verifier-agent.md — skipped — verifier dropped: a rename'
  expect_out '  - `latency` (enforce) — scripts/latency-apdex.sh — skipped — verify dropped: no runnable surface'
  expect_out '  - 1 did not apply to this change: `observability`'
  expect_no_out 'did not apply to this change: `observability`, '
  expect_no_out '`code-security`, '

t "fold twin: a dimension read on a schedule is never folded"
  mk_lines '    - code-smells | advise | context/lenses/code-smells.md | - | 0 | skipped — runs nightly, not per phase
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code'
  run_qe --render "$T"
  expect_out '  - `code-smells` (advise, does not block) — context/lenses/code-smells.md — skipped — runs nightly, not per phase'
  expect_out '  - 1 did not apply to this change: `observability`'

t "fold twin: test-effectiveness's skip, the adversarial step not running, is never folded"
  mk_lines '    - test-effectiveness | enforce | scripts/adversarial-guard.sh | - | yes | skipped — the adversarial step did not run
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code'
  run_qe --render "$T"
  expect_out '  - `test-effectiveness` (enforce) — scripts/adversarial-guard.sh — skipped — the adversarial step did not run'
  expect_out '  - 1 did not apply to this change: `observability`'

t "fold twin: a dimension that applied in one phase and not another keeps its line"
  mk_task '- phase: 1
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}
- phase: 2
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | 3 | 0 | fail
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `observability` (enforce) — context/lenses/observability.md — phase 1: skipped — the change touches no service code; phase 2: 3 vs 0: fail'
  expect_no_out 'did not apply to this change'

t "fold twin: measured in the first phase and skipped as not applying in the second keeps its line"
  mk_task '- phase: 1
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | 3 | 0 | fail
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}
- phase: 2
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `observability` (enforce) — context/lenses/observability.md — phase 1: 3 vs 0: fail; phase 2: skipped — the change touches no service code'
  expect_no_out 'did not apply to this change'

t "fold twin: a skip that did not apply in one phase and came from a dropped step in the other keeps its line"
  mk_task '- phase: 1
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}
- phase: 2
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — standards dropped: docs only
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `observability` (enforce) — context/lenses/observability.md — phase 1: skipped — the change touches no service code; phase 2: skipped — standards dropped: docs only'
  expect_no_out 'did not apply to this change'

t "fold twin: a dimension with no line in a phase is not folded, and is still reported missing"
  mk_task '- phase: 1
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}
- phase: 2
  quality:   # dimension | mode | checker | measured | threshold | result
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `observability` (enforce) — context/lenses/observability.md — phase 1: skipped — the change touches no service code'
  expect_out '- `observability` — no evidence line in phase 2.'
  expect_no_out 'did not apply to this change'

t "fold: the off-by-default line is kept beside the folded line"
  mk_lines '    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
  quality_off_by_default: 12'
  run_qe --render "$T"
  expect_out '  - 1 did not apply to this change: `observability`'
  expect_out '- 12 other dimensions — off by default, not named in quality.md.'

t "render: an advise lens that found something says it does not block"
  reset_fields; lr code_smells=3
  mk_task "$(blk 1)"; run_qe "$T" 1
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `code-smells` (advise, does not block) — context/lenses/code-smells.md — 3 vs 0: fail'
  expect_out '  - `structure-drift` (enforce) — context/lenses/structure-drift.md — 0 vs 0: pass'

t "render: advise says it does not block; off and n/a show their reasons"
  reset_fields
  mk_topology '  - id: accessibility
    mode: advise
  - id: llm-security
    mode: "n/a — the product makes no model calls"
  - id: latency
    mode: off'
  mk_task "$(blk 1)"; run_qe --quality "$Q" "$T" 1
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `accessibility` (advise, does not block) — agents/e2e-runner-agent.md — not covered — no per-phase reading is recorded for it yet'
  expect_no_out '  - `llm-security` (n/a)'
  expect_out '`llm-security`'
  expect_out 'did not apply to this change: '
  expect_out '- `latency` — off in quality.md (phase 1).'
  expect_out '- `accessibility` — no per-phase reading is recorded for it yet (phase 1).'
  expect_out "- 33 other dimensions"

t "render: a task with no evidence lines gets a not-covered block, not an empty section"
  reset_fields; mk_task "$(blk 1)"
  run_qe --render "$T"
  expect_exit 0
  expect_out "- **Quality** — no evidence lines in this task file."
  expect_out "- No quality dimension was checked for this task: the task file has no evidence lines"

t "render: a task whose every dimension is off or n/a gets the not-covered block"
  reset_fields
  mk_topology '  - id: functional-correctness
    mode: off
  - id: regression-safety
    mode: off
  - id: observability
    mode: "n/a — no services"
  - id: code-security
    mode: off
  - id: api-security
    mode: off
  - id: llm-security
    mode: off
  - id: naming-glossary
    mode: off
  - id: test-effectiveness
    mode: off
  - id: process-integrity
    mode: off
  - id: functional-completeness
    mode: off
  - id: resource-use
    mode: off
  - id: fault-tolerance
    mode: off
  - id: operability
    mode: off
  - id: readability-complexity
    mode: off
  - id: structure-drift
    mode: off
  - id: code-smells
    mode: off
  - id: testability
    mode: off
  - id: documentation-accuracy
    mode: off'
  mk_task "$(blk 1)"; run_qe --quality "$Q" "$T" 1
  run_qe --render "$T"
  expect_exit 0
  expect_out "- No quality dimension was checked for this task: every dimension listed is off or n/a in quality.md."

t "render: the 'phase: -' block renders with no phase numbers"
  mk_nospec '- verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}
- standards: no Blockers {rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: no}
- adversarial: CLEAN {guard: pass}'
  run_qe "$T" -; run_qe --guard-exit 0 "$T" -
  run_qe --render "$T"
  expect_exit 0
  expect_out "- **Quality** — 18 dimension(s), a task that drops spec"
  expect_out '  - `code-security` (enforce) — context/lenses/code-security.md — 0 vs 0: pass'
  expect_no_out "every phase"

t "render: a ## Quality Steps section is not read: its lines are no evidence"
  T="$TEST_TMP/oldrender-$RANDOM.md"
  printf -- '# Task\n\n## Quality Steps\n\n- quality:   # dimension | mode | checker | measured | threshold | result\n  - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass\n- quality_off_by_default: 36\n' > "$T"
  run_qe --render "$T"
  expect_exit 0
  expect_out "no evidence lines in this task file"

t "render: the template's example lines are not read"
  run_qe --render "$TEMPLATE"
  expect_exit 0
  expect_out "no evidence lines in this task file"

# mk_lines <item lines> -- a phase-1 block whose quality list is given as is.
mk_lines() {
  mk_task "- phase: 1
  quality:   # dimension | mode | checker | measured | threshold | result
$1
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}"
}

t "QE1 shape: a line without six fields fails"
  mk_lines '    - code-security | enforce | context/lenses/code-security.md | 0 | pass'
  run_qe --render "$T"
  expect_exit 1
  expect_out "QE1 shape"

t "QE2 id: an unknown dimension fails"
  mk_lines '    - speed | enforce | x | 0 | 0 | pass'
  run_qe --render "$T"
  expect_exit 1
  expect_out "QE2 id"

t "QE3 mode: an unknown mode fails"
  mk_lines '    - code-security | maybe | x | 0 | 0 | pass'
  run_qe --render "$T"
  expect_exit 1
  expect_out "QE3 mode"

t "QE4 result: an unknown result, or skipped with no reason, fails"
  mk_lines '    - code-security | enforce | x | 0 | 0 | fine
    - observability | enforce | x | - | 0 | skipped'
  run_qe --render "$T"
  expect_exit 1
  expect_out "QE4 result    phase 1: code-security"
  expect_out "QE4 result    phase 1: observability"

t "QE5 once: a dimension twice in one phase fails"
  mk_lines '    - code-security | enforce | x | 0 | 0 | pass
    - code-security | enforce | x | 0 | 0 | pass'
  run_qe --render "$T"
  expect_exit 1
  expect_out "QE5 once"

t "control: a hand-checked set of lines renders"
  mk_lines '    - code-security | enforce | x | 0 | 0 | pass
    - latency | off | none | - | 0.85 | not covered — off in quality.md'
  run_qe --render "$T"
  expect_exit 0

# ---------------------------------------------------------------------------
# The other readers of the Trust Ledger are not disturbed
# ---------------------------------------------------------------------------

t "readers: capture-facts prints the same numbers with the lines in"
  reset_fields; mk_task "$(blk 1)"
  sed -i 's/phase_gate: {verdict: pending}/phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}/' "$T"
  sed -i 's/- \[x\] Phase 2: two/- [ ] Phase 2: two/' "$T"
  before=$(bash "$REPO_ROOT/scripts/capture-facts.sh" --root "$TEST_TMP" t "$T" 2>&1)
  run_qe "$T" 1; run_qe --guard-exit 0 "$T" 1
  OUTPUT=$(bash "$REPO_ROOT/scripts/capture-facts.sh" --root "$TEST_TMP" t "$T" 2>&1)
  [ "$OUTPUT" = "$before" ] && _ok || _no "capture-facts output changed" "$before
---
$OUTPUT"

t "readers: phase-approval-check still passes"
  run_cmd bash "$PHASE_APPROVAL_CHECK" "$T"
  expect_exit 0
  expect_out "PASS"

# ---------------------------------------------------------------------------
# A lens not delivered to the agent (docs/quality-programme-design.md § 20)
# ---------------------------------------------------------------------------
# A lens's `pass` is the standards agent's verdict on a lens it was GIVEN. When the hook's
# record of the last standards dispatch since the phase's base commit does not carry the lens
# at its file's hash, the agent's `pass` is not evidence, and the line says not covered. With no
# dispatch at all there is no report either, and the line says that (§ 41).

t "delivery: with no dispatch, a lens reads not covered, never pass"
  reset_fields
  NODELIVER=1 mk_task "$(blk 1)"
  run_qe "$T" 1
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "    - operability | enforce | context/lenses/operability.md | - | 0 | not covered — no standards report: no build-standards-agent dispatch is logged for this phase since HEAD"
  expect_out "    - code-smells | advise | context/lenses/code-smells.md | - | 0 | not covered — no standards report: no build-standards-agent dispatch is logged for this phase since HEAD"
  expect_no_out "context/lenses/operability.md | 0 | 0 | pass"
  # functional-correctness has no lens: the verifier's reading still passes
  expect_out "$L_FC"

t "delivery: a lens pasted with other text is not delivered"
  reset_fields
  NODELIVER=1 mk_task "$(blk 1)"
  deliver "$T" "$(lens_field_except operability),operability:$(printf 'edited\n' | lens_canon | _lens_sha256):altered"
  run_qe "$T" 1
  OUTPUT=$(norm < "$T")
  expect_out "    - operability | enforce | context/lenses/operability.md | - | 0 | not covered — lens not delivered to the agent"
  expect_out "$L_RU"

t "delivery: only the LAST standards dispatch counts"
  reset_fields
  mk_task "$(blk 1)"
  lr resource_use=-; deliver "$T" "$(lens_field_except resource-use)"
  run_qe "$T" 1
  OUTPUT=$(norm < "$T")
  expect_out "    - resource-use | enforce | context/lenses/resource-use.md | - | 0 | not covered — lens not delivered to the agent"

t "delivery: a dispatch logged before the phase's base commit does not count"
  reset_fields
  NODELIVER=1 mk_task "$(blk 1)"
  deliver "$T" "$(lens_field_except)" 1600000000
  run_qe "$T" 1
  OUTPUT=$(norm < "$T")
  expect_out "    - structure-drift | enforce | context/lenses/structure-drift.md | - | 0 | not covered — no standards report: no build-standards-agent dispatch is logged for this phase since HEAD"

t "delivery: a lens's fail stands even when it was not delivered -- only pass needs the proof"
  reset_fields; lr resource_use=blocking-2
  NODELIVER=1 mk_task "$(blk 1)"
  deliver "$T" "$(lens_field_except resource-use),resource-use:$(printf 'edited\n' | lens_canon | _lens_sha256):altered"
  run_qe "$T" 1
  OUTPUT=$(norm < "$T")
  expect_out "    - resource-use | enforce | context/lenses/resource-use.md | 2 | 0 | fail"

t "delivery: a task that drops spec judges its lenses the same way, and --render accepts the line"
  reset_fields
  NODELIVER=1 mk_nospec "- standards: no Blockers $LSTD"
  deliver "$T" "$(lens_field_except operability),operability:$(printf 'edited\n' | lens_canon | _lens_sha256):altered"
  run_qe "$T" -
  expect_exit 0
  OUTPUT=$(norm < "$T")
  expect_out "  - operability | enforce | context/lenses/operability.md | - | 0 | not covered — lens not delivered to the agent"
  run_qe --render "$T"
  expect_exit 0
  expect_out "lens not delivered to the agent"

# === Bug-hunt regression cases ============================================
# Bug hunt 2026-11-06, area B. Each BUG-id was a defect, fixed and recorded in CHANGELOG.md;
# each case keeps the control beside it.

# The phase block exactly as context/build-steps/step10-memory.md § The Trust Ledger block
# draws it, comments included. $1 is the adversarial guard line's tail after `guard: `, $2 the
# standards line's llm_security value.
bh_ledger_block() {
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

# bh_task_repo <guard-tail> <llm_security> -- a repo whose baseline commit holds the task file.
bh_task_repo() {
  local d
  d=$(mk_repo qe-bh)
  mkdir -p "$d/.sparkle/tasks"
  bh_ledger_block "$1" "$2" > "$d/.sparkle/tasks/demo.md"
  { git -C "$d" add -A; git -C "$d" commit -qm "task file"; } >/dev/null 2>&1
  printf '%s' "$d"
}

# bh_run_qe <repo> <args>... -- runs the script from the repo root, as build Step 10 does.
bh_run_qe() {
  local d="$1"; shift
  OUTPUT=$(cd "$d" && bash "$QE" "$@" 2>&1)
  STATUS=$?
}

# --- BUG-150 ---------------------------------------------------------------------------
# step10-memory.md's block shows `guard: pass   # scripts/adversarial-guard.sh's result ...`.
# The awk kv() read a value up to the next `,` or `}`, so the YAML comment became part of the
# value; test-effectiveness then refused 'pass   # scripts/...' as "not a reading" and the
# whole script exited 1, writing nothing. kv() now drops a trailing comment.

t "BUG-150: a guard line carrying the documented trailing comment is read as its value"
  repo=$(bh_task_repo "pass                   # scripts/adversarial-guard.sh's result at Step 8b (n/a — <reason> if 8b did not run)" "n/a")
  bh_run_qe "$repo" .sparkle/tasks/demo.md 1
  expect_exit 0
  OUTPUT=$(cat "$repo/.sparkle/tasks/demo.md")
  expect_out "test-effectiveness | enforce | scripts/adversarial-guard.sh | yes | yes | pass"

t "BUG-150 control: a guard line with no comment is read as its value"
  repo=$(bh_task_repo "pass" "n/a")
  bh_run_qe "$repo" .sparkle/tasks/demo.md 1
  expect_exit 0
  OUTPUT=$(cat "$repo/.sparkle/tasks/demo.md")
  expect_out "test-effectiveness | enforce | scripts/adversarial-guard.sh | yes | yes | pass"

# --- BUG-153 ---------------------------------------------------------------------------
# phase_files listed the phase's files with `git diff --name-only HEAD` and `git ls-files
# --others`, under git's default core.quotePath=true. A non-ASCII name came back quoted and
# octal-escaped ("src/caf\303\251.py"), so scripts/llm-surface.sh was handed a path that does
# not exist and said no: the llm-security line read `skipped` although the change imports an
# LLM SDK. Both listings are now NUL-separated (-z), as commit-guard C7 reads them.

t "BUG-153: an untracked non-ASCII file importing an LLM SDK makes llm-security apply"
  repo=$(bh_task_repo "pass" "n/a")
  mkdir -p "$repo/src"
  printf 'import anthropic\n' > "$repo/src/caf"$'\xc3\xa9'".py"
  bh_run_qe "$repo" .sparkle/tasks/demo.md 1
  expect_exit 0
  OUTPUT=$(grep 'llm-security |' "$repo/.sparkle/tasks/demo.md")
  expect_out "llm-security | enforce | context/lenses/llm-security.md | - | 0 | not covered — no standards report: no build-standards-agent dispatch is logged for this phase since HEAD"

t "BUG-153: a tracked non-ASCII file changed to import an LLM SDK makes llm-security apply"
  repo=$(bh_task_repo "pass" "n/a")
  mkdir -p "$repo/src"
  printf 'x = 1\n' > "$repo/src/caf"$'\xc3\xa9'".py"
  { git -C "$repo" add -A; git -C "$repo" commit -qm "plain module"; } >/dev/null 2>&1
  printf 'import anthropic\n' > "$repo/src/caf"$'\xc3\xa9'".py"
  bh_run_qe "$repo" .sparkle/tasks/demo.md 1
  expect_exit 0
  OUTPUT=$(grep 'llm-security |' "$repo/.sparkle/tasks/demo.md")
  expect_out "llm-security | enforce | context/lenses/llm-security.md | - | 0 | not covered — no standards report: no build-standards-agent dispatch is logged for this phase since HEAD"

t "BUG-153 control: the same file under an ASCII name makes llm-security apply"
  repo=$(bh_task_repo "pass" "n/a")
  mkdir -p "$repo/src"
  printf 'import anthropic\n' > "$repo/src/plain.py"
  bh_run_qe "$repo" .sparkle/tasks/demo.md 1
  expect_exit 0
  OUTPUT=$(grep 'llm-security |' "$repo/.sparkle/tasks/demo.md")
  expect_out "llm-security | enforce | context/lenses/llm-security.md | - | 0 | not covered — no standards report: no build-standards-agent dispatch is logged for this phase since HEAD"

# --- BUG-159 ---------------------------------------------------------------------------
# --render printed a dimension's string once with ", every phase" when all its strings were
# alike, counting the phases the DIMENSION appears in rather than the task's phases. A
# dimension recorded in phases 1 and 2 but absent from phase 3 (the topology changed between
# phases) was printed "pass, every phase" under "3 phase(s)", and NOT COVERED said nothing
# about phase 3. It is now listed phase by phase, with a Not covered line for phase 3.

bh_render_fixture() {
  local p
  printf '# t\n\n## Trust Ledger\n\n'
  for p in 1 2 3; do
    printf -- '- phase: %s\n  quality:   # dimension | mode | checker | measured | threshold | result\n' "$p"
    printf '    - regression-safety | enforce | agents/build-verifier-agent.md | 0 | 0 | pass\n'
    [ "$p" -lt 3 ] && printf '    - accessibility | enforce | agents/e2e-runner-agent.md | 0 | 0 | pass\n'
    printf '  quality_off_by_default: 36\n  phase_gate: {verdict: approved}\n'
  done
}

t "BUG-159: a dimension missing from one phase is not reported as passing every phase"
  f="$TEST_TMP/render-159.md"
  bh_render_fixture > "$f"
  run_cmd bash "$QE" --render "$f"
  expect_exit 0
  expect_no_out "agents/e2e-runner-agent.md — 0 vs 0: pass, every phase"
  expect_out '  - `accessibility` (enforce) — agents/e2e-runner-agent.md — phase 1: 0 vs 0: pass; phase 2: 0 vs 0: pass'
  expect_out '- `accessibility` — no evidence line in phase 3.'

t "BUG-159 control: a dimension in every phase is still grouped as every phase"
  f="$TEST_TMP/render-159c.md"
  bh_render_fixture > "$f"
  run_cmd bash "$QE" --render "$f"
  expect_exit 0
  expect_out "agents/build-verifier-agent.md — 0 vs 0: pass, every phase"
  expect_no_out '- `regression-safety` — no evidence line'

# --- bug hunt 2026-11-07 ----------------------------------------------------------
#
# BUG-270  scripts/quality-evidence.sh (the DROP lines LOCATE_AWK reads) and measure()
#
# quality-evidence.sh read "which step was dropped" from a line the build session (a
# model) writes into the task file: `- standards: skipped — <any words>`. It never
# asked Scout's approved graph, which is the only place a drop is approved (commit-guard
# C6 reads the graph for exactly this reason, BUG-104). So a task whose graph keeps the
# standards step, or a task with no graph and no `dropped:` line at all, could write that
# one line and every standards dimension -- code-security and the rest, all enforced --
# read `skipped — standards dropped`, which scripts/quality-profile.sh passes over. The
# drop now counts only where ag_excused (C6's own lookup) finds it; otherwise the
# dimension reads `not covered`, and the model's reason is not copied.
# Red against the script as it stood (a gated repro in tests/bug-hunt/).
# ---------------------------------------------------------------------------

BH_STEPS_V='- verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}'

# mk_qe_task <standards line> [<frontmatter line>] [<verifier line>] -- a git repo holding the
# task file of a task that drops spec (its `phase: -` block) at .sparkle/tasks/demo.md. Sets QT.
mk_qe_task() {
  local r
  r=$(mk_repo qe)
  mkdir -p "$r/.sparkle/tasks"
  QT="$r/.sparkle/tasks/demo.md"
  { printf -- '---\nslug: demo\n'
    [ -z "${2:-}" ] || printf '%s\n' "$2"
    printf -- '---\n# Task: demo\n\n## Trust Ledger\n\n```yaml\n- phase: -\n  tests-first: ran\n%s\n%s\n  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nx\n' \
      "$(printf '%s' "${3:-$BH_STEPS_V}" | sed 's/^- /  /')" "$(printf '%s' "$1" | sed 's/^- /  /')"
  } > "$QT"
}

# run_qe_task -- runs the script on QT from its repo; OUTPUT is the code-security line, or the
# script's own output when it did not write.
run_qe_task() {
  run_cmd bash -c "cd '$(dirname "$QT")' && bash '$QE' '$QT' -"
  if [ "$STATUS" -eq 0 ]; then OUTPUT=$(grep -E '(code-security|functional-correctness) \|' "$QT"); fi
}

# mk_qe_graph <dropped> -- QT's repo gets a metadata branch (origin/HEAD's, named in its own
# sparkle-config.md) holding Scout's graph for feature feat-x, whose entry for demo has
# `dropped: <dropped>`; QT names the feature. The task file is left uncommitted on feat/demo.
mk_qe_graph() {
  local r base
  r=$(cd "$(dirname "$QT")/../.." && pwd)
  base=$(git -C "$r" symbolic-ref --short HEAD)
  mv "$QT" "$TEST_TMP/qt-hold.md"
  printf 'metadata_branch: %s\n' "$base" > "$r/.sparkle/sparkle-config.md"
  mkdir -p "$r/.sparkle/roadmap"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: demo\n    dropped: %s\n---\n\n# Feature\n' "$1" > "$r/.sparkle/roadmap/feat-x.md"
  git -C "$r" add -A && git -C "$r" commit -qm "config and graph"
  set_origin_head "$r" "$base"
  git -C "$r" checkout -qb feat/demo
  sed 's/^slug: demo$/slug: demo\nfeature: feat-x/' "$TEST_TMP/qt-hold.md" > "$QT"
}

t "BUG-270 control: a standards line that is not 'skipped' does not skip code-security"
  mk_qe_task '- standards: no Blockers {security: blocking-1}'
  run_qe_task
  expect_exit 0
  expect_no_out "skipped — standards dropped"

t "BUG-270: a 'standards: skipped' line no graph approved does not skip the enforced standards dimensions"
  mk_qe_task '- standards: skipped — I would rather not'
  run_qe_task
  expect_exit 0
  expect_out "code-security | enforce | context/lenses/code-security.md | - | 0 | not covered — standards was not run and Scout did not drop it"
  expect_no_out "skipped — standards dropped"
  expect_no_out "I would rather not"

t "BUG-270: a 'verifier: skipped' line no graph approved does not skip the verifier's readings"
  mk_qe_task '- standards: no Blockers {security: pass}' '' '- verifier: skipped — trust me'
  run_qe_task
  expect_exit 0
  expect_out "functional-correctness | enforce | agents/build-tdd-agent.md | - | yes | not covered — verifier was not run and Scout did not drop it"

t "BUG-270 control: with no graph entry, the task file's dropped: line approves the drop, as C6 reads it"
  mk_qe_task '- standards: skipped — docs only' 'dropped: [standards: docs only]'
  run_qe_task
  expect_exit 0
  expect_out "code-security | enforce | context/lenses/code-security.md | - | 0 | skipped — standards dropped: docs only"

t "BUG-270 control: a dropped build drops the standards step with it"
  mk_qe_task '- standards: skipped — docs only' 'dropped: [build: docs only]'
  run_qe_task
  expect_exit 0
  expect_out "skipped — standards dropped: docs only"

t "BUG-270 control: Scout's approved graph dropping standards skips it"
  mk_qe_task '- standards: skipped — docs only'
  mk_qe_graph '[standards: docs only]'
  run_qe_task
  expect_exit 0
  expect_out "skipped — standards dropped: docs only"

t "BUG-270: a graph that keeps standards wins over the task file's own dropped: line"
  mk_qe_task '- standards: skipped — docs only' 'dropped: [standards: docs only]'
  mk_qe_graph '[verify: not this one]'
  run_qe_task
  expect_exit 0
  expect_out "not covered — standards was not run and Scout did not drop it"

# ---------------------------------------------------------------------------
# documentation-accuracy is scripts/doc-accuracy.sh's own count (§ 44)
# ---------------------------------------------------------------------------
# The lens's value on the standards report is not the reading. Each case is a fresh repo E,
# outside TEST_TMP's own repo, whose base commit holds src/a.py and a README that links to it;
# the task is a task that drops spec, in E/.sparkle/tasks/, and E has no dispatch log at all: the reading
# needs no lens delivery and no report. tests/scripts/doc-accuracy.test.sh tests the script.

gce() { git -C "$E" -c user.name=t -c user.email=t@example.com "$@"; }
# mk_erepo -- a fresh E. Sets E and T.
#   NODOCS=1      E has no README
#   STEPS=<text>  the task's standards line (default a clean one)
#   FM=<line>     one more frontmatter line for the task (a `dropped:` list, say)
mk_erepo() {
  E=$(mktemp -d "$TEST_TMP/e.XXXXXX")
  git -C "$E" init -q; git -C "$E" config core.autocrlf false
  mkdir -p "$E/src" "$E/.sparkle/tasks"
  printf 'x\n' > "$E/src/a.py"
  [ "${NODOCS:-0}" = 1 ] || printf '# R\n\n[a](src/a.py)\n' > "$E/README.md"
  gce add -A && gce commit -qm base
  T="$E/.sparkle/tasks/e.md"
  { printf -- '---\nslug: e\n'; [ -z "${FM:-}" ] || printf '%s\n' "$FM"
    printf -- '---\n# Task: e\n\n## Trust Ledger\n\n```yaml\n- phase: -\n'; } > "$T"
  printf -- '  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '%s\n' "${STEPS:-- standards: no Blockers {rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: no}}" | sed 's/^- /  /' >> "$T"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$T"
}
# run_e [<quality-evidence.sh>] -- write E's evidence lines; DAL is the documentation-accuracy line.
run_e() {
  OUTPUT=$(cd "$E" && bash "${1:-$QE}" "$T" - 2>&1); STATUS=$?
  DAL=$(grep 'documentation-accuracy |' "$T" | tr -d '\r')
}
expect_da() {
  [ "$DAL" = "$1" ] && _ok || _no "documentation-accuracy line" "want: $1
got:  $DAL
$OUTPUT"
}
DA_PASS='    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | 0 | 0 | pass'

t "docs: a changed README whose links resolve passes, named for doc-accuracy.sh, with no lens delivery on record"
  mk_erepo
  printf '# R\n\n[a](src/a.py) and `src/a.py`\n' > "$E/README.md"
  run_e
  expect_exit 0
  expect_da "$DA_PASS"

t "docs: a broken link in a changed README fails, counted"
  mk_erepo
  printf '# R\n\n[a](src/a.py) [b](src/b.py) [c](docs/c.md)\n' > "$E/README.md"
  run_e
  expect_exit 0
  expect_da '    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | 2 | 0 | fail'

t "docs: a file the change renamed, which the untouched README names, fails"
  mk_erepo
  gce mv src/a.py src/b.py
  run_e
  expect_da '    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | 1 | 0 | fail'

t "docs: Scout dropping the standards step does not skip it -- nothing in it is the agent's"
  # The drop is approved (the task file's dropped: line, with no graph, as C6 reads it), so the
  # standards dimensions do skip; documentation-accuracy must not (BUG-270 made an unapproved
  # drop count for nothing, so a case without the approval proves nothing here).
  STEPS='- standards: skipped — a one-line typo fix' FM='dropped: [standards: a one-line typo fix]' mk_erepo
  gce mv src/a.py src/b.py
  run_e
  expect_da '    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | 1 | 0 | fail'

t "docs: no doc in scope is skipped, with the script's reason"
  NODOCS=1 mk_erepo
  printf 'y\n' > "$E/src/b.py"
  run_e
  expect_da '    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | - | 0 | skipped — no README, CONTRIBUTING or docs/ Markdown in the repo'

t "docs: the line is one --render accepts, under the script's name"
  mk_erepo
  gce mv src/a.py src/b.py
  run_e
  OUTPUT=$(bash "$QE" --render "$T" 2>&1); STATUS=$?
  expect_exit 0
  expect_out '  - `documentation-accuracy` (enforce) — scripts/doc-accuracy.sh — 1 vs 0: fail'

# A copy of scripts/ and context/ whose doc-accuracy.sh is a stub, in TEST_TMP, outside every E.
DSTUB="$TEST_TMP/dastub"
mkdir -p "$DSTUB"
cp -R "$REPO_ROOT/scripts" "$REPO_ROOT/context" "$DSTUB/"
stub_da() { printf '#!/usr/bin/env bash\n%s\n' "$1" > "$DSTUB/scripts/doc-accuracy.sh"; }

t "docs: a script that dies without its line is not covered, with its last line"
  stub_da 'echo "doc-accuracy: needs bash 4 or later" >&2; exit 2'
  mk_erepo; run_e "$DSTUB/scripts/quality-evidence.sh"
  expect_exit 0
  expect_da '    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | - | 0 | not covered — scripts/doc-accuracy.sh could not run (exit 2): doc-accuracy: needs bash 4 or later'

t "docs: an exit code that disagrees with the count is not covered"
  stub_da 'echo "docs: 0 unresolved reference(s) in 1 doc(s)"; exit 1'
  mk_erepo; run_e "$DSTUB/scripts/quality-evidence.sh"
  expect_da '    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | - | 0 | not covered — scripts/doc-accuracy.sh could not run (exit 1): docs: 0 unresolved reference(s) in 1 doc(s)'

t "docs: its not-covered line is copied as it is"
  stub_da 'echo "docs: not covered — could not read README.md"; exit 2'
  mk_erepo; run_e "$DSTUB/scripts/quality-evidence.sh"
  expect_da '    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | - | 0 | not covered — could not read README.md'

t "docs: a skipped line with a failing exit code is not a skip"
  stub_da 'echo "docs: skipped — nothing"; exit 1'
  mk_erepo; run_e "$DSTUB/scripts/quality-evidence.sh"
  expect_da '    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | - | 0 | not covered — scripts/doc-accuracy.sh could not run (exit 1): docs: skipped — nothing'

t "docs control: the stub tree reads a real-shaped clean count as a pass"
  stub_da 'echo "docs: 0 unresolved reference(s) in 1 doc(s)"; exit 0'
  mk_erepo; run_e "$DSTUB/scripts/quality-evidence.sh"
  expect_da "$DA_PASS"

t "docs: a count with exit 2 is not covered -- exit 2 is the script's can-not-run code"
  stub_da 'echo "docs: 0 unresolved reference(s) in 1 doc(s)"; exit 2'
  mk_erepo; run_e "$DSTUB/scripts/quality-evidence.sh"
  expect_da '    - documentation-accuracy | enforce | scripts/doc-accuracy.sh | - | 0 | not covered — scripts/doc-accuracy.sh could not run (exit 2): docs: 0 unresolved reference(s) in 1 doc(s)'

# CR-460 (bug hunt 2026-11-13): --reads prints THE TABLE's dimensions, which quality-profile.sh
# reads to tell a gap a re-run can close from one only new work can. It must be exactly the ids
# measure()'s case arms name, or the profile and the evidence lines disagree.
t "CR-460: --reads lists exactly the dimensions measure() has a row for"
  arms=$(awk '/^measure\(\)/ { f = 1 } f && /^  esac/ { exit } f' "$QE" | grep -oE '^    [a-z|-]+\)' | tr -d ' )' | tr '|' '\n' | sort)
  reads=$(bash "$QE" --reads | tr -d '\r' | sort)
  OUTPUT="$reads"; STATUS=0
  expect_out "code-security"
  expect_no_out "accessibility"
  if [ -n "$arms" ] && [ "$arms" = "$reads" ]; then _ok; else _no "--reads and the table differ" "$(diff <(printf '%s\n' "$arms") <(printf '%s\n' "$reads"))"; fi

t "CR-460: --reads takes nothing else"
  run_cmd bash "$QE" --reads extra
  expect_exit 2
