#!/usr/bin/env bash
# Tests for scripts/quality-topology-check.sh, the Tier 0 check on a project's own quality
# topology, .sparkle/quality.md (ROADMAP.md Phase 87, Wave 2 item 3).
#
# quality.md says, per dimension, whether the project enforces it, only reports it, turns it
# off, or says it does not apply. A dimension it leaves out keeps the registry's default, so a
# project with no quality.md must get exactly what it got before the file existed: the fourteen
# dimensions the build already enforces and the three it only reports on (docs/quality-programme-design.md § The standards agent's lenses; naming-glossary
# since docs/quality-programme-design.md § One setting for naming, whose RENAME only ever blocked under an opt-in setting). The last block
# pins that against the real registry.
#
# Every case writes a small quality.md and runs the check against the REAL registry and
# taxonomy, so the dimensions used here (availability-slo has no checker, accessibility has one,
# solves-real-problem has no unit) are facts about the shipped registry.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CHECK_SH="$REPO_ROOT/scripts/quality-topology-check.sh"
TEMPLATE="$REPO_ROOT/templates/quality-template.md"

# The default topology, docs/quality-programme-design.md § The dimension list, in registry order. A literal on
# purpose: it is what a project with no quality.md must still get.
DEFAULT_ENFORCE="functional-correctness functional-completeness regression-safety resource-use fault-tolerance observability operability code-security api-security llm-security structure-drift documentation-accuracy test-effectiveness process-integrity"
DEFAULT_ADVISE="readability-complexity code-smells testability naming-glossary"

run_check() { run_cmd bash "$CHECK_SH" "$@"; }

# mk_topology <entries> -- writes a quality.md whose dimensions: list holds <entries> (already
# indented), wrapped in markdown the way the template wraps it. Sets Q.
mk_topology() {
  Q="$TEST_TMP/quality-$RANDOM$RANDOM.md"
  {
    printf '# Quality\n\nSome prose.\n\n## Topology\n\n```yaml\ndimensions:\n'
    printf '%s\n' "$1"
    printf '```\n\n## Notes\n\nFree text: not read.\n'
  } > "$Q"
}

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: an override flag is refused"
  run_check --skip
  expect_exit 2
  expect_out "no override flags"

t "usage: two files are refused"
  run_check a.md b.md
  expect_exit 2
  expect_out "one file only"

t "usage: a file named but missing exits 2, so a typo cannot pass for no file"
  run_check "$TEST_TMP/no-such-quality.md"
  expect_exit 2
  expect_out "not found"

t "usage: --propose with no surface exits 2"
  run_check --propose
  expect_exit 2
  expect_out "--propose takes"

t "usage: --propose with an unknown surface exits 2"
  run_check --propose ui,desktop
  expect_exit 2
  expect_out "unknown surface 'desktop'"

t "usage: --propose always is refused: always is not a surface (the always dimensions are recommended anyway)"
  run_check --propose always
  expect_exit 2
  expect_out "unknown surface 'always'"

# ---------------------------------------------------------------------------
# No quality.md, and the shipped template: the registry's defaults
# ---------------------------------------------------------------------------

t "no file: with no .sparkle/quality.md the project gets the registry's fourteen, and its four advised"
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  OUTPUT=$(cd "$d" && bash "$CHECK_SH" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "no .sparkle/quality.md"
  expect_out "enforce  $DEFAULT_ENFORCE"
  expect_out "advise   $DEFAULT_ADVISE"
  expect_out "VERDICT: PASS"

t "no file: an empty dimensions list is the same fourteen"
  mk_topology "  # nothing yet"
  run_check "$Q"
  expect_exit 0
  expect_out "0 entries"
  expect_out "enforce  $DEFAULT_ENFORCE"

t "template: the shipped template passes, and gives the fourteen"
  run_check "$TEMPLATE"
  expect_exit 0
  expect_out "enforce  $DEFAULT_ENFORCE"
  expect_out "VERDICT: PASS"

t "control: a quality.md using every field passes"
  mk_topology '  - id: accessibility
    mode: enforce
    standard: "WCAG 2.2 AA (W3C Recommendation, 12 December 2024)"
    cadence: per-pr
  - id: availability-slo
    mode: advise
    threshold: "0.999"
  - id: llm-security
    mode: "n/a — the product makes no model calls"
  - id: latency
    mode: off
    standard: "none — no service yet"'
  run_check "$Q"
  expect_exit 0
  expect_out "4 entries"
  expect_out "VERDICT: PASS"

# ---------------------------------------------------------------------------
# The effective topology it prints
# ---------------------------------------------------------------------------

t "effective: an entry changes only its own dimension"
  mk_topology '  - id: accessibility
    mode: enforce
  - id: naming-glossary
    mode: off
  - id: availability-slo
    mode: advise
  - id: llm-security
    mode: "n/a — no model calls"'
  run_check "$Q"
  expect_exit 0
  expect_out "enforce  functional-correctness functional-completeness regression-safety resource-use fault-tolerance observability operability code-security api-security accessibility structure-drift documentation-accuracy test-effectiveness process-integrity"
  expect_out "advise   availability-slo readability-complexity code-smells"
  expect_out "n/a      llm-security — no model calls"

# --effective is what scripts/quality-evidence.sh (Wave 2 item 4) and scripts/taxonomy-lint.sh
# its `verification-method` rule (item 5) read: one tab-separated row per registry dimension — id, effective mode,
# named|default, effective threshold, checkers, the registry's default mode, and the effective
# cadence, which scripts/quality-ci.sh (Wave 3b) reads.
TAB=$(printf '\t')

t "effective: with no file, one row per registry dimension, the fourteen enforce by default"
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  OUTPUT=$(cd "$d" && bash "$CHECK_SH" --effective 2>&1); STATUS=$?
  expect_exit 0
  [ "$(printf '%s\n' "$OUTPUT" | grep -c .)" = 53 ] && _ok || _no "expected 53 rows" "$OUTPUT"
  expect_out "regression-safety${TAB}enforce${TAB}default${TAB}0${TAB}agents/build-verifier-agent.md,context/affected-test-selection.md"
  expect_out "latency${TAB}off${TAB}default${TAB}0.85${TAB}scripts/latency-apdex.sh"
  expect_out "solves-real-problem${TAB}off${TAB}default${TAB}-${TAB}-"
  expect_out "structure-drift${TAB}enforce${TAB}default${TAB}0${TAB}context/lenses/structure-drift.md"
  expect_out "code-smells${TAB}advise${TAB}default${TAB}0${TAB}context/lenses/code-smells.md"
  expect_out "naming-glossary${TAB}advise${TAB}default${TAB}0${TAB}context/lenses/naming-glossary.md,scripts/glossary-lint.sh${TAB}advise"
  expect_no_out "VERDICT"

t "effective: a file's entries are named, with the override threshold and the full n/a reason"
  mk_topology '  - id: naming-glossary
    mode: advise
    threshold: "3"
  - id: llm-security
    mode: "n/a — no model calls"'
  run_check --effective "$Q"
  expect_exit 0
  expect_out "naming-glossary${TAB}advise${TAB}named${TAB}3${TAB}context/lenses/naming-glossary.md,scripts/glossary-lint.sh"
  expect_out "llm-security${TAB}n/a — no model calls${TAB}named${TAB}0${TAB}"
  expect_out "code-security${TAB}enforce${TAB}default${TAB}"

t "effective: the last field is the registry's default mode, so a raised dimension can be told apart"
  # scripts/taxonomy-lint.sh's `verification-method` rule (Wave 2 item 5) wants a criterion for every dimension the
  # file raises to enforce above its default, and none for one enforced by default.
  mk_topology '  - id: accessibility
    mode: enforce
  - id: code-security
    mode: enforce'
  run_check --effective "$Q"
  expect_exit 0
  expect_out "accessibility${TAB}enforce${TAB}named${TAB}0${TAB}agents/e2e-runner-agent.md,context/wcag-criteria.md${TAB}off"
  expect_out "code-security${TAB}enforce${TAB}named${TAB}0${TAB}agents/build-standards-agent.md,context/lenses/code-security.md,hooks/secrets-scan-guard.sh${TAB}enforce"
  expect_out "latency${TAB}off${TAB}default${TAB}0.85${TAB}scripts/latency-apdex.sh,scripts/web-vitals.sh${TAB}off"
  bad=$(printf '%s\n' "$OUTPUT" | awk -F'\t' 'NF != 7' | head -1)
  [ -z "$bad" ] && _ok || _no "every row has seven fields" "$bad"

t "effective: the last field is the cadence, the file's when it sets one, else the registry's"
  mk_topology '  - id: naming-glossary
    mode: enforce
    cadence: nightly'
  run_check --effective "$Q"
  expect_exit 0
  expect_out "naming-glossary${TAB}enforce${TAB}named${TAB}0${TAB}context/lenses/naming-glossary.md,scripts/glossary-lint.sh${TAB}advise${TAB}nightly"
  expect_out "accessibility${TAB}off${TAB}default${TAB}0${TAB}agents/e2e-runner-agent.md,context/wcag-criteria.md${TAB}off${TAB}per-pr"
  expect_out "code-security${TAB}enforce${TAB}default${TAB}0${TAB}agents/build-standards-agent.md,context/lenses/code-security.md,hooks/secrets-scan-guard.sh${TAB}enforce${TAB}per-phase"

t "effective: a failing file still fails, with no rows"
  mk_topology '  - id: speed
    mode: enforce'
  run_check --effective "$Q"
  expect_exit 1
  expect_out "id        "
  expect_no_out "${TAB}default${TAB}"

t "usage: --effective with --propose is refused"
  run_check --effective --propose ui
  expect_exit 2

# ---------------------------------------------------------------------------
# shape
# ---------------------------------------------------------------------------

t "shape: a line inside the list it cannot read fails, with its line number"
  mk_topology '  - id: accessibility
   mode: enforce'
  run_check "$Q"
  expect_exit 1
  expect_out "shape     "
  expect_out "line 10"

t "shape: a file with no dimensions: list fails"
  printf '# Quality\n\nNothing here.\n' > "$TEST_TMP/nolist.md"
  run_check "$TEST_TMP/nolist.md"
  expect_exit 1
  expect_out "shape     "
  expect_out "no 'dimensions:' list"

# ---------------------------------------------------------------------------
# fields
# ---------------------------------------------------------------------------

t "fields: an entry with no mode fails"
  mk_topology '  - id: accessibility
    standard: "WCAG 2.2 AA"'
  run_check "$Q"
  expect_exit 1
  expect_out "fields    "
  expect_out "accessibility: no mode"

t "fields: an entry with no id fails"
  mk_topology '  - mode: enforce'
  run_check "$Q"
  expect_exit 1
  expect_out "fields    "
  expect_out "entry 1: no id"

t "fields: a field outside the topology fields fails, naming it"
  mk_topology '  - id: accessibility
    mode: enforce
    checker: [scripts/mine.sh]'
  run_check "$Q"
  expect_exit 1
  expect_out "fields    "
  expect_out "unknown field 'checker'"

t "fields: a field given twice fails"
  mk_topology '  - id: accessibility
    mode: enforce
    mode: off'
  run_check "$Q"
  expect_exit 1
  expect_out "fields    "
  expect_out "'mode' appears twice"

# ---------------------------------------------------------------------------
# id
# ---------------------------------------------------------------------------

t "id: an id outside the closed set fails"
  mk_topology '  - id: speed
    mode: enforce'
  run_check "$Q"
  expect_exit 1
  expect_out "id        "
  expect_out "unknown id 'speed'"

t "id: an id listed twice fails"
  mk_topology '  - id: accessibility
    mode: enforce
  - id: accessibility
    mode: off'
  run_check "$Q"
  expect_exit 1
  expect_out "id        "
  expect_out "accessibility appears twice"

# ---------------------------------------------------------------------------
# mode
# ---------------------------------------------------------------------------

t "mode: a mode outside the closed set fails"
  mk_topology '  - id: accessibility
    mode: strict'
  run_check "$Q"
  expect_exit 1
  expect_out "mode      "
  expect_out "unknown mode 'strict'"

t "mode: n/a with no reason fails"
  mk_topology '  - id: accessibility
    mode: n/a'
  run_check "$Q"
  expect_exit 1
  expect_out "mode      "
  expect_out "write it as 'n/a — <reason>'"

t "mode: n/a with a dash and nothing after it fails"
  mk_topology '  - id: accessibility
    mode: "n/a — "'
  run_check "$Q"
  expect_exit 1
  expect_out "mode      "

t "mode: only n/a takes a reason"
  mk_topology '  - id: accessibility
    mode: "off — not yet"'
  run_check "$Q"
  expect_exit 1
  expect_out "mode      "
  expect_out "only n/a takes a reason"

# ---------------------------------------------------------------------------
# standard
# ---------------------------------------------------------------------------

t "standard: an empty standard fails"
  mk_topology '  - id: accessibility
    mode: enforce
    standard: ""'
  run_check "$Q"
  expect_exit 1
  expect_out "standard  "
  expect_out "standard is empty"

t "standard: a bare none fails"
  mk_topology '  - id: accessibility
    mode: enforce
    standard: none'
  run_check "$Q"
  expect_exit 1
  expect_out "standard  "
  expect_out "write it as 'none — <reason>'"

# ---------------------------------------------------------------------------
# threshold
# ---------------------------------------------------------------------------

t "threshold: a threshold on a dimension the registry gives no unit fails"
  mk_topology '  - id: solves-real-problem
    mode: off
    threshold: "5"'
  run_check "$Q"
  expect_exit 1
  expect_out "threshold "
  expect_out "no unit"

t "threshold: a threshold that is not a number fails, for a counted dimension"
  mk_topology '  - id: code-security
    mode: enforce
    threshold: "few"'
  run_check "$Q"
  expect_exit 1
  expect_out "threshold "
  expect_out "'few' is not a count"

t "threshold: a ratio above 1 fails"
  mk_topology '  - id: availability-slo
    mode: advise
    threshold: "99.9"'
  run_check "$Q"
  expect_exit 1
  expect_out "threshold "
  expect_out "'99.9' is not a ratio"

t "threshold: a yes/no dimension takes yes or no only"
  mk_topology '  - id: functional-correctness
    mode: enforce
    threshold: "1"'
  run_check "$Q"
  expect_exit 1
  expect_out "threshold "
  expect_out "'1' is not yes or no"

t "threshold: control, a ratio of 1 and a count of 0 pass"
  mk_topology '  - id: availability-slo
    mode: advise
    threshold: "1"
  - id: code-security
    mode: enforce
    threshold: "0"'
  run_check "$Q"
  expect_exit 0

# ---------------------------------------------------------------------------
# cadence
# ---------------------------------------------------------------------------

t "cadence: a cadence outside the closed set fails"
  mk_topology '  - id: accessibility
    mode: enforce
    cadence: hourly'
  run_check "$Q"
  expect_exit 1
  expect_out "cadence   "
  expect_out "unknown cadence 'hourly'"

# ---------------------------------------------------------------------------
# enforce
# ---------------------------------------------------------------------------

t "enforce: enforcing a dimension nothing checks fails"
  mk_topology '  - id: availability-slo
    mode: enforce'
  run_check "$Q"
  expect_exit 1
  expect_out "enforce   "
  expect_out "availability-slo"
  expect_out "nothing checks it yet"

t "enforce: control, advise on the same dimension passes (advise never blocks)"
  mk_topology '  - id: availability-slo
    mode: advise'
  run_check "$Q"
  expect_exit 0

t "every problem is reported in one run, not the first only"
  mk_topology '  - id: speed
    mode: enforce
  - id: availability-slo
    mode: enforce
  - id: accessibility
    mode: n/a'
  run_check "$Q"
  expect_exit 1
  expect_out "id        "
  expect_out "enforce   "
  expect_out "mode      "
  expect_out "3 problem(s)"

# ---------------------------------------------------------------------------
# --propose: what /sparkle:ignite offers for the surfaces it detected
# ---------------------------------------------------------------------------

t "propose: a package manifest does not propose licence-compliance until it has an allow-list: it is listed as needing one"
  run_check --propose dependencies
  expect_exit 0
  expect_no_out "  - id: licence-compliance"
  expect_out "#   licence-compliance — needs an allow-list of the licences the project accepts first"

t "propose: with an allow-list, licence-compliance is proposed as advise, carrying that list, and passes the check"
  run_check --propose dependencies --allow-list "MIT, Apache-2.0"
  expect_exit 0
  expect_out "  - id: licence-compliance"
  expect_out "    mode: advise"
  expect_out 'standard: "allow-list: MIT, Apache-2.0"'
  expect_no_out "needs an allow-list"
  mk_topology "$OUTPUT"
  run_check "$Q"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "propose: --mode enforce writes enforce, and that passes the check too"
  run_check --propose dependencies,api --mode enforce --allow-list MIT
  expect_exit 0
  expect_out "    mode: enforce"
  expect_no_out "    mode: advise"
  mk_topology "$OUTPUT"
  run_check "$Q"
  expect_exit 0

t "propose: the default mode is advise, so nothing proposed blocks a pull request"
  run_check --propose ui,api,llm,data-store,dependencies
  expect_out "    mode: advise"
  expect_no_out "    mode: enforce"

t "propose: a dimension that needs a command, a ruleset or an eval run is listed as needing it first, not proposed"
  run_check --propose ui,api,llm
  expect_no_out "  - id: diff-coverage"
  expect_no_out "  - id: latency"
  expect_no_out "  - id: interoperability"
  expect_no_out "  - id: output-accuracy-evals"
  expect_no_out "  - id: grounding"
  expect_out "#   diff-coverage — needs a coverage command"
  expect_out "#   latency — needs the latency command in profile.md"
  expect_out "#   interoperability — needs a Spectral ruleset (.spectral.yaml) first"
  expect_out "#   output-accuracy-evals — needs the eval command"
  expect_out "#   grounding — needs the eval command"

t "propose: a UI alone needs a browser run for latency, not a command"
  run_check --propose ui
  expect_out "#   latency — needs a /sparkle:verify browser run"

t "propose: --have turns a needs-first dimension into an entry"
  run_check --propose api,llm --have diff-coverage,latency,grounding
  expect_out "  - id: diff-coverage"
  expect_out "  - id: latency"
  expect_out "  - id: grounding"
  expect_no_out "#   diff-coverage — needs"
  expect_out "#   output-accuracy-evals — needs the eval command"
  mk_topology "$OUTPUT"
  run_check "$Q"
  expect_exit 0

t "usage: --mode takes enforce or advise, and --mode, --have, --allow-list belong to --propose"
  run_check --propose ui --mode loud
  expect_exit 2
  run_check --effective --mode enforce
  expect_exit 2
  run_check --propose dependencies --allow-list "not a licence!"
  expect_exit 2

t "propose: a UI lists accessibility as needing a browser run, not as an entry and not as hidden"
  run_check --propose ui
  expect_exit 0
  expect_no_out "  - id: accessibility"
  expect_out "#   accessibility — needs a /sparkle:verify browser run"

t "propose: a dimension on the surface with no checker is only counted, never listed and never proposed"
  run_check --propose ui
  expect_no_out "#   ux-consistency"
  expect_no_out "  - id: ux-consistency"
  expect_out "# Sparkle cannot check "
  expect_out " more that fit this project yet; they stay off."

t "propose: an API and a model call propose neither security dimension, both already enforced"
  run_check --propose api,llm
  expect_exit 0
  expect_no_out "  - id: api-security"
  expect_no_out "  - id: llm-security"
  expect_no_out "  - id: accessibility"
  expect_no_out "#   availability-slo"

t "propose: what it proposes is itself a passing quality.md"
  run_check --propose ui,api,llm,data-store
  mk_topology "$OUTPUT"
  run_check "$Q"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "propose: it never proposes a dimension every project already enforces"
  run_check --propose ui,api,llm,data-store
  expect_no_out "  - id: code-security"
  expect_no_out "  - id: observability"
  expect_no_out "  - id: api-security"
  expect_no_out "  - id: llm-security"

# The three buckets (ready, needs setup, cannot check yet).

t "propose: a scheduled dimension with a checker is listed as needing the scheduled workflow, not hidden"
  run_check --propose dependencies
  expect_exit 0
  expect_no_out "  - id: supply-chain"
  expect_no_out "  - id: tech-debt-freshness"
  expect_no_out "  - id: flake-detection"
  expect_out "#   supply-chain — needs the nightly CI workflow that runs it and records its reading (generated at ignite's CI step) first"
  expect_out "#   tech-debt-freshness — needs the nightly CI workflow"
  expect_out "#   flake-detection — needs the nightly CI workflow"

t "propose: every needs-setup line says what the dimension would catch, from the registry"
  run_check --propose ""
  expect_out "#   supply-chain — needs the nightly CI workflow that runs it and records its reading (generated at ignite's CI step) first — would catch: Are its dependencies free of known vulnerabilities?"
  expect_out "#   diff-coverage — needs a coverage command and its Report: path in profile.md § Commands § Coverage first — would catch: Are the lines this change wrote covered by a test?"

t "propose: --have turns a scheduled dimension into an entry, and the entry passes the check"
  run_check --propose dependencies --have supply-chain
  expect_out "  - id: supply-chain"
  expect_no_out "#   supply-chain — needs"
  expect_out "#   tech-debt-freshness — needs the nightly CI workflow"
  mk_topology "$OUTPUT"
  run_check "$Q"
  expect_exit 0

t "propose: what cannot be checked yet is one counted line, not a list of ids"
  run_check --propose ui,api,llm,data-store,dependencies
  expect_exit 0
  expect_out "# Sparkle cannot check "
  expect_no_out "#   solves-real-problem"
  expect_no_out "#   data-integrity"
  expect_no_out "#   technique-breadth"
  n=$(printf '%s\n' "$OUTPUT" | sed -n 's/^  # Sparkle cannot check \([0-9][0-9]*\) more.*/\1/p')
  [ -n "$n" ] && [ "$n" -gt 0 ] && _ok || _no "no count on the cannot-check line" "$OUTPUT"

t "propose: a scheduled dimension the human adds is advise even with --mode enforce, and passes the check"
  run_check --propose api,dependencies --have supply-chain,tech-debt-freshness --mode enforce
  expect_exit 0
  out=$(printf '%s\n' "$OUTPUT" | awk '/^  - id: supply-chain$/{getline; print}')
  [ "$out" = "    mode: advise" ] && _ok || _no "supply-chain is not advise under --mode enforce" "$OUTPUT"
  expect_out "  - id: api-compatibility
    mode: enforce"
  mk_topology "$OUTPUT"
  run_check "$Q"
  expect_exit 0

t "propose: a dimension with no checker or no target is never an entry, however it is cadenced"
  run_check --propose ui,api,llm,data-store,dependencies
  expect_no_out "  - id: technique-breadth"
  expect_no_out "  - id: data-integrity"
  expect_no_out "  - id: usability"

# A copy of the plugin's scripts and context, so one dimension's registry entry can be changed
# and --propose run against it. The copy sits in TEST_TMP, outside the real tree.
mk_registry_copy() { # <cadence> -- api-compatibility gets this cadence in the copy; sets TREE
  TREE=$(mktemp -d "$TEST_TMP/tree.XXXXXX")
  cp -R "$REPO_ROOT/scripts" "$REPO_ROOT/context" "$TREE/"
  awk -v cad="$1" '
    /^  - id: / { in_t = ($0 == "  - id: api-compatibility") }
    in_t && /^    cadence: / { print "    cadence: " cad; next }
    { print }
  ' "$REPO_ROOT/context/quality-registry.yaml" > "$TREE/context/quality-registry.yaml"
}

t "propose: a dimension whose cadence has no reading here (per-pr, no setup named) is counted, never an entry"
  mk_registry_copy per-pr
  OUTPUT=$(bash "$TREE/scripts/quality-topology-check.sh" --propose api 2>&1); STATUS=$?
  expect_exit 0
  expect_no_out "  - id: api-compatibility"
  expect_no_out "#   api-compatibility"
  expect_out "# Sparkle cannot check "

t "propose: control, the same dimension at per-phase is an entry"
  mk_registry_copy per-phase
  OUTPUT=$(bash "$TREE/scripts/quality-topology-check.sh" --propose api 2>&1); STATUS=$?
  expect_out "  - id: api-compatibility"

t "propose: a verify-cadence dimension with a checker and a target and no setup named is an entry"
  mk_registry_copy verify
  OUTPUT=$(bash "$TREE/scripts/quality-topology-check.sh" --propose api 2>&1); STATUS=$?
  expect_out "  - id: api-compatibility"

t "propose: testability is advised by default, so it is never proposed as an entry"
  run_check --propose ""
  expect_exit 0
  expect_no_out "  - id: testability"
  expect_no_out "#   testability"

# ---------------------------------------------------------------------------
# --covered: what the probe found the project already covers (Wave 3c, the baseline;
# docs/quality-programme-design.md § The baseline). A covered dimension is never proposed, and the
# proposal says who covers it instead of "not yet checkable". A config file is not a
# reading: it adds no entry and changes no mode, so the output is still only comments for it.
# ---------------------------------------------------------------------------

# mk_probe_out <lines> -- a file holding probe output around <lines>. Sets P_OUT.
mk_probe_out() {
  P_OUT="$TEST_TMP/probe-$RANDOM$RANDOM.txt"
  printf 'Sparkle-PROBE v1\n=== ECOSYSTEM ===\nmanifest: package.json\n=== QUALITY ===\n%s\n=== END ===\n' "$1" > "$P_OUT"
}

t "covered: a covered dimension stays proposed, with the config file named beside it as a hint"
  run_check --propose api
  expect_out "  - id: api-compatibility"
  run_check --propose api --covered api-compatibility=openapi.yaml
  expect_exit 0
  expect_out "  - id: api-compatibility"
  expect_out "# api-compatibility: recommended, because the api surface was detected (found outside Sparkle: openapi.yaml; a config file is not a reading)"
  expect_out "#   api-compatibility — covered outside Sparkle by openapi.yaml"

t "covered: a covered dimension that needs setup stays in that list, with its config file as a hint"
  run_check --propose api --covered diff-coverage=.coveragerc,supply-chain=.github/dependabot.yml
  expect_exit 0
  expect_out "#   diff-coverage — needs a coverage command and its Report: path in profile.md § Commands § Coverage first — would catch: Are the lines this change wrote covered by a test? (found outside Sparkle: .coveragerc; a config file is not a reading)"
  expect_out "#   supply-chain — needs the nightly CI workflow"
  expect_out "(found outside Sparkle: .github/dependabot.yml; a config file is not a reading)"
  expect_out "#   diff-coverage — covered outside Sparkle by .coveragerc"
  expect_out "#   supply-chain — covered outside Sparkle by .github/dependabot.yml"

t "covered: the dimensions proposed or needing setup are the same with and without a covered file"
  run_check --propose ui,api,llm,data-store,dependencies
  without=$(printf '%s\n' "$OUTPUT" | grep -o '^  \(- id: [a-z-]*\|#   [a-z-]* — needs\)' | sort)
  run_check --propose ui,api,llm,data-store,dependencies --covered diff-coverage=.coveragerc,supply-chain=.github/dependabot.yml,api-compatibility=openapi.yaml,accessibility=.pa11yci
  with=$(printf '%s\n' "$OUTPUT" | grep -o '^  \(- id: [a-z-]*\|#   [a-z-]* — needs\)' | sort)
  [ -n "$without" ] && [ "$without" = "$with" ] && _ok || _no "a covered file changed what is proposed or needs setup" "without: $without / with: $with"

t "covered: a config file is not a reading — no entry and no mode for a dimension already on by default"
  run_check --propose ui,api --covered readability-complexity=.eslintrc.json,code-smells=.eslintrc.json
  expect_no_out "  - id: readability-complexity"
  expect_no_out "  - id: code-smells"
  expect_out "#   readability-complexity — covered outside Sparkle by .eslintrc.json"
  expect_out "A config file is not a reading: it meets no target and changes no mode"

t "covered: a covered dimension with a checker is sorted like any other"
  run_check --propose ui --covered accessibility=.pa11yci
  expect_exit 0
  expect_no_out "  - id: accessibility"
  expect_out "#   accessibility — needs a /sparkle:verify browser run"
  expect_out "#   accessibility — covered outside Sparkle by .pa11yci"

t "covered: reads the covered: lines from a probe output file, and nothing else in it"
  mk_probe_out "covered: diff-coverage pyproject.toml
surface: api openapi.yaml
covered: api-compatibility openapi.yaml"
  run_check --propose api --covered "$P_OUT"
  expect_exit 0
  expect_out "#   diff-coverage — covered outside Sparkle by pyproject.toml"
  expect_out "#   api-compatibility — covered outside Sparkle by openapi.yaml"
  expect_no_out "package.json"

t "covered: two files for one dimension are both named"
  mk_probe_out "covered: readability-complexity .eslintrc.json
covered: readability-complexity ruff.toml"
  run_check --covered "$P_OUT"
  expect_exit 0
  expect_out "#   readability-complexity — covered outside Sparkle by .eslintrc.json, ruff.toml"

t "covered: the probe's covered: (none) lists nothing"
  mk_probe_out "covered: (none)"
  run_check --propose ui --covered "$P_OUT"
  expect_exit 0
  expect_no_out "Covered outside Sparkle"

t "covered: with no surface, only the covered list is printed"
  run_check --covered supply-chain=renovate.json
  expect_exit 0
  expect_out "#   supply-chain — covered outside Sparkle by renovate.json"
  expect_no_out "Proposed for the detected surfaces"
  expect_no_out "  - id:"

t "covered: what it proposes with a covered list is still a passing quality.md"
  run_check --propose ui,api,llm,data-store --covered diff-coverage=.coveragerc,api-compatibility=openapi.yaml
  mk_topology "$OUTPUT"
  run_check "$Q"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "usage: --covered with an unknown dimension exits 2"
  run_check --propose api --covered lint-ness=.eslintrc.json
  expect_exit 2
  expect_out "unknown dimension 'lint-ness'"

t "usage: a probe file naming an unknown dimension exits 2"
  mk_probe_out "covered: lint-ness .eslintrc.json"
  run_check --covered "$P_OUT"
  expect_exit 2
  expect_out "unknown dimension 'lint-ness'"

t "usage: --covered that is neither a file nor <id>=<path> pairs exits 2"
  run_check --covered no-such-file.txt
  expect_exit 2
  expect_out "--covered takes"

t "usage: --covered with no value exits 2"
  run_check --propose api --covered
  expect_exit 2
  expect_out "--covered takes"

t "usage: --covered with --effective is refused"
  run_check --effective --covered diff-coverage=.coveragerc
  expect_exit 2

t "usage: --covered with a quality.md is refused"
  mk_topology "  - id: latency
    mode: off"
  run_check "$Q" --covered diff-coverage=.coveragerc
  expect_exit 2

# === Bug-hunt regression cases ============================================
# Bug hunt 2026-11-06, area B. Each BUG-id was a defect, fixed and recorded in CHANGELOG.md;
# each case keeps the control beside it.

# --- BUG-156 ---------------------------------------------------------------------------
# the `shape` check promises "the file has a `dimensions:` list (it may be empty)", but the shared parser
# (scripts/lib/quality-registry-parse.awk) only opened the list on a line that was exactly
# `dimensions:` plus spaces. `dimensions: []` (YAML's own empty list) and `dimensions:   # none
# yet` read as no list at all, so the `shape` check failed, and with it every reader that runs the check.

t "BUG-156: 'dimensions: []' is an empty topology and passes"
  q="$TEST_TMP/q156a.md"; printf 'dimensions: []\n' > "$q"
  run_check "$q"
  expect_exit 0

t "BUG-156: 'dimensions:' followed by a comment is an empty topology and passes"
  q="$TEST_TMP/q156b.md"; printf 'dimensions:   # none yet\n' > "$q"
  run_check "$q"
  expect_exit 0

t "BUG-156: entries under a commented 'dimensions:' are still read and checked"
  q="$TEST_TMP/q156d.md"; printf 'dimensions:   # chosen 2026-11\n  - id: nope\n    mode: enforce\n' > "$q"
  run_check "$q"
  expect_exit 1
  expect_out "id        "

t "BUG-156 control: a bare 'dimensions:' passes"
  q="$TEST_TMP/q156c.md"; printf 'dimensions:\n' > "$q"
  run_check "$q"
  expect_exit 0

t "BUG-156 control: a file with no dimensions: key still fails the shape check"
  q="$TEST_TMP/q156e.md"; printf '# nothing here\n' > "$q"
  run_check "$q"
  expect_exit 1
  expect_out "shape     "

# --- BUG-340 (bug hunt 2026-11-13) -------------------------------------------------------
# YAML allows a list at its key's own indent. The parser took a column-0 `- id: x` for the next
# top-level key, so the list ended at its first item: every entry was dropped without a word,
# the check printed `ok    0 entries` and PASS, and every reader used the registry defaults.
# Ruling: refuse that shape with a clear the `shape` check message, rather than read a second shape.

t "BUG-340: a column-0 list item fails the shape check and says to indent two spaces"
  q="$TEST_TMP/q340a.md"; printf '# Quality\n\n```yaml\ndimensions:\n- id: totally-bogus\n  mode: enforce\n```\n' > "$q"
  run_check "$q"
  expect_exit 1
  expect_out "shape     line 5: '- id: totally-bogus' is a list item in column 0"
  expect_out "indented two spaces"
  expect_no_out "0 entries"

t "BUG-340: --effective refuses a column-0 list rather than give the registry default"
  q="$TEST_TMP/q340b.md"; printf 'dimensions:\n- id: observability\n  mode: advise\n' > "$q"
  run_check --effective "$q"
  expect_exit 1
  expect_no_out "observability	enforce	default"

t "BUG-340: list shapes are each read or refused, never silently empty"
  for shape in two-space column-0 four-space; do
    q="$TEST_TMP/q340-$shape.md"
    case "$shape" in
      two-space)  printf 'dimensions:\n  - id: observability\n    mode: advise\n' > "$q" ;;
      column-0)   printf 'dimensions:\n- id: observability\n  mode: advise\n' > "$q" ;;
      four-space) printf 'dimensions:\n    - id: observability\n      mode: advise\n' > "$q" ;;
    esac
    OUTPUT=$(bash "$CHECK_SH" --effective "$q" 2>&1); STATUS=$?
    case "$STATUS:$OUTPUT" in
      0:*"observability	advise"*) printf '%s read\n' "$shape" ;;
      1:*"shape"*) printf '%s refused\n' "$shape" ;;
      *) printf '%s SILENT rc=%s\n' "$shape" "$STATUS" ;;
    esac
  done > "$TEST_TMP/q340-shapes.txt"
  OUTPUT=$(cat "$TEST_TMP/q340-shapes.txt"); STATUS=0
  expect_out "two-space read"
  expect_out "column-0 refused"
  expect_out "four-space refused"
  expect_no_out "SILENT"

t "BUG-340 control: a two-space list is read as before"
  q="$TEST_TMP/q340c.md"; printf 'dimensions:\n  - id: observability\n    mode: advise\n' > "$q"
  run_check "$q"
  expect_exit 0

# --- BUG-160 ---------------------------------------------------------------------------
# `--propose <surfaces>` with no `--covered` (the call context/ignite/quality-topology.md makes
# whenever the probe printed `covered: (none)`) read `${#COV_BY[@]}` on an associative array
# declared but never assigned. Under `set -u` that is an unbound variable: bash abandoned the
# --propose block before its `exit 0` and ran the file check, so the paste-ready proposal was
# followed by a VERDICT line, and the exit code was the cwd's quality.md's.

t "BUG-160: --propose with no --covered prints only the proposal and ignores the cwd's quality.md"
  d=$(mktemp -d "$TEST_TMP/prop.XXXXXX")
  mkdir -p "$d/.sparkle"
  printf 'dimensions:\n  - id: nope\n    mode: enforce\n' > "$d/.sparkle/quality.md"
  OUTPUT=$(cd "$d" && bash "$CHECK_SH" --propose dependencies --allow-list MIT 2>&1); STATUS=$?
  expect_exit 0
  expect_out "  - id: licence-compliance"
  expect_no_out "VERDICT"
  expect_no_out "unbound variable"

t "BUG-160 control: with --covered the same call prints only the proposal"
  d=$(mktemp -d "$TEST_TMP/prop.XXXXXX")
  mkdir -p "$d/.sparkle"
  printf 'dimensions:\n  - id: nope\n    mode: enforce\n' > "$d/.sparkle/quality.md"
  OUTPUT=$(cd "$d" && bash "$CHECK_SH" --propose dependencies --allow-list MIT --covered diff-coverage=.coveragerc 2>&1); STATUS=$?
  expect_exit 0
  expect_out "  - id: licence-compliance"
  expect_no_out "VERDICT"

# CR-522: the template tells a project which dimensions are advised by default. It had gone
# stale (three, without testability) while the registry said four.
t "template: names every dimension the registry advises by default, and the right count"
  adv=$(sed -n '/^and `documentation-accuracy`/,/Every other dimension is `off`/p' "$TEMPLATE" | tr '\n' ' ')
  ok=1
  for d in $DEFAULT_ADVISE; do
    case "$adv" in *"\`$d\`"*) ;; *) ok=0; _no "the template's advised list lacks $d" ;; esac
  done
  case "$adv" in *"Four are advised"*) ;; *) ok=0; _no "the template does not say four are advised" ;; esac
  [ "$ok" = 1 ] && _ok
