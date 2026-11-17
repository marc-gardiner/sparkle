#!/usr/bin/env bash
# Tests for the verify cadence (ROADMAP.md Phase 111; docs/quality-programme-design.md § Latency, read from a declared command,
# § Scheduled readings get a home and § Core Web Vitals, read from the browser walk): a dimension read at /sparkle:verify, on the running app. latency is the one dimension
# the registry puts there. Its reading lives in the task file like a per-phase one, so it has no
# workflow file, no stale_after row and no sparkle-readings file.
#
#   taxonomy and registry    CADENCE VALUES holds verify; latency's cadence is verify; the
#                            stale_after block still takes only nightly, weekly and release (the registry's stale check)
#   scripts/quality-topology-check.sh   the `cadence` check accepts verify; the `scheduled` check does not treat it as scheduled;
#                            --propose offers latency on a UI or an API; --effective prints it
#   scripts/quality-profile.sh   a verify reading is judged as a per-phase one, with no --as-of
#   scripts/quality-ci.sh    no workflow for verify; the nightly file runs scripts/eval-nightly.sh
#                            for the two eval dimensions (per-phase: the profile reads their
#                            task-file line, never the nightly one) and --check holds that job (the `files` check, the `scheduled` check)
#
# Every case runs against the REAL registry and taxonomy. Each rule has a control beside it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CHECK_SH="$REPO_ROOT/scripts/quality-registry-check.sh"
TOPO="$REPO_ROOT/scripts/quality-topology-check.sh"
QP="$REPO_ROOT/scripts/quality-profile.sh"
CI_SH="$REPO_ROOT/scripts/quality-ci.sh"
REGISTRY="$REPO_ROOT/context/quality-registry.yaml"
TAXONOMY="$REPO_ROOT/context/canonical-taxonomy.md"
TAB=$'\t'

if command -v sha256sum >/dev/null 2>&1; then sha() { sha256sum | cut -d' ' -f1; }
else sha() { shasum -a 256 | cut -d' ' -f1; }; fi

# ---------------------------------------------------------------------------
# The taxonomy and the registry
# ---------------------------------------------------------------------------

# mk_root -- a throwaway plugin root: the real taxonomy and registry, and an empty file at every
# checker path the registry names, so a case breaks exactly one thing.
mk_root() {
  local d p
  d=$(mktemp -d "$TEST_TMP/root.XXXXXX")
  mkdir -p "$d/context"
  cp "$TAXONOMY" "$d/context/"
  tr -d '\r' < "$REGISTRY" > "$d/context/quality-registry.yaml"
  while IFS= read -r p; do
    mkdir -p "$d/$(dirname "$p")"; touch "$d/$p"
  done < <(grep -oE '(scripts|agents|context|hooks)/[A-Za-z0-9_./-]+\.(sh|md)' "$REGISTRY" | sort -u)
  printf '%s' "$d"
}

t "taxonomy: CADENCE VALUES names verify, with its meaning"
  OUTPUT=$(awk '/^CADENCE VALUES/,/^```/' "$TAXONOMY")
  expect_out "verify      at /sparkle:verify, on the running app"

t "taxonomy: the loader reads verify into QUALITY_CADENCES"
  run_cmd bash -c '. "$1/scripts/lib/taxonomy-sets.sh"; taxonomy_load_quality "$1/context/canonical-taxonomy.md" t || exit 2; taxonomy_in_list verify QUALITY_CADENCES && echo has-verify; taxonomy_in_list hourly QUALITY_CADENCES || echo no-hourly' _ "$REPO_ROOT"
  expect_out "has-verify"
  expect_out "no-hourly"

t "registry: latency's cadence is verify, and the registry passes its own check"
  OUTPUT=$(awk '$1 == "-" && $2 == "id:" { id = $3 } id == "latency" && $1 == "cadence:" { print "latency cadence " $2 }' "$REGISTRY")
  expect_out "latency cadence verify"
  run_cmd bash "$CHECK_SH"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "registry: the two eval dimensions stay per-phase"
  OUTPUT=$(awk '$1 == "-" && $2 == "id:" { id = $3 } (id == "output-accuracy-evals" || id == "grounding") && $1 == "cadence:" { print id " cadence " $2 }' "$REGISTRY")
  expect_out "output-accuracy-evals cadence per-phase"
  expect_out "grounding cadence per-phase"

t "registry values: with verify taken out of CADENCE VALUES, latency's cadence is refused"
  R=$(mk_root)
  sed -i '/^  verify      at \/sparkle:verify, on the running app$/d' "$R/context/canonical-taxonomy.md"
  run_cmd bash "$CHECK_SH" "$R"
  expect_exit 1
  expect_out "FAIL  values "
  expect_out "latency"
  expect_out "verify"

t "registry values control: the copied root passes unbroken"
  R=$(mk_root)
  run_cmd bash "$CHECK_SH" "$R"
  expect_exit 0

t "registry stale: a verify row in stale_after is refused, since a verify reading is not scheduled"
  R=$(mk_root)
  sed -i 's/^  weekly: 14 days$/  weekly: 14 days\n  verify: 2 days/' "$R/context/quality-registry.yaml"
  run_cmd bash "$CHECK_SH" "$R"
  expect_exit 1
  expect_out "FAIL  stale "
  expect_out "only nightly, weekly and release readings are kept on a schedule"

# ---------------------------------------------------------------------------
# scripts/quality-topology-check.sh
# ---------------------------------------------------------------------------

# mk_q <entries> -- a quality.md outside any project; sets Q.
mk_q() {
  Q=$(mktemp "$TEST_TMP/q.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$Q"
}

# in_dir <dir> <script> <args>... -- run a script from inside <dir>.
in_dir() { local d="$1"; shift; run_cmd bash -c 'cd "$1" && shift && bash "$@"' _ "$d" "$@"; }

t "effective: latency's cadence, the last field, is verify"
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  in_dir "$d" "$TOPO" --effective
  expect_exit 0
  expect_out "latency${TAB}off${TAB}default${TAB}0.85${TAB}scripts/latency-apdex.sh,scripts/web-vitals.sh${TAB}off${TAB}verify"
  expect_out "code-security${TAB}enforce${TAB}default${TAB}0${TAB}agents/build-standards-agent.md,context/lenses/code-security.md,hooks/secrets-scan-guard.sh${TAB}enforce${TAB}per-phase"

t "cadence: a quality.md may set a cadence of verify, and --effective prints it"
  mk_q '  - id: naming-glossary
    mode: advise
    cadence: verify'
  run_cmd bash "$TOPO" "$Q"
  expect_exit 0
  run_cmd bash "$TOPO" --effective "$Q"
  expect_out "naming-glossary${TAB}advise${TAB}named${TAB}0${TAB}context/lenses/naming-glossary.md,scripts/glossary-lint.sh${TAB}advise${TAB}verify"

t "cadence control: a cadence outside the closed set still fails"
  mk_q '  - id: naming-glossary
    mode: advise
    cadence: verification'
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "cadence   "
  expect_out "verify"

t "scheduled: latency enforced at its verify cadence needs no scheduled workflow"
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  mk_q '  - id: latency
    mode: enforce'
  in_dir "$d" "$TOPO" "$Q"
  expect_exit 0
  expect_no_out "scheduled "
  expect_out "VERDICT: PASS"

t "scheduled control: supply-chain enforced at nightly, with no workflow, is still refused"
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  mk_q '  - id: supply-chain
    mode: enforce'
  in_dir "$d" "$TOPO" "$Q"
  expect_exit 1
  expect_out "scheduled supply-chain"

t "scheduled: a nightly dimension moved to verify is refused, as a per-phase override is"
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  mk_q '  - id: supply-chain
    mode: enforce
    cadence: verify'
  in_dir "$d" "$TOPO" "$Q"
  expect_exit 1
  expect_out "scheduled supply-chain"
  expect_out "only at nightly and weekly"

t "propose: a UI proposes latency, which is read at verify, once it has a browser run"
  run_cmd bash "$TOPO" --propose ui --have latency
  expect_exit 0
  expect_out "  - id: latency"
  expect_out "    mode: advise"

t "propose: an API proposes latency too, once it has the command"
  run_cmd bash "$TOPO" --propose api --have latency
  expect_out "  - id: latency"

t "propose control: a per-pr dimension (accessibility) is still not proposed"
  run_cmd bash "$TOPO" --propose ui
  expect_no_out "  - id: accessibility"

# ---------------------------------------------------------------------------
# scripts/quality-profile.sh: a verify reading is judged like a per-phase one
# ---------------------------------------------------------------------------

L() { printf '    - %s\n' "$1"; }

# mk_profile <quality entries> <latency line> -- a repo with quality.md on main and one task file
# on dev holding a Trust Ledger block with that one latency line; sets PR.
mk_profile() {
  PR=$(mk_repo profile)
  mkdir -p "$PR/.sparkle/tasks"
  printf '# Quality\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$PR/.sparkle/quality.md"
  git -C "$PR" add -A && git -C "$PR" commit -qm "quality.md"
  git -C "$PR" checkout -q -b dev
  {
    printf '# Task\n\n## Specification\n\nx\n\n## Trust Ledger\n\n```yaml\n- phase: 1\n'
    printf '  quality:   # dimension | mode | checker | measured | threshold | result\n'
    L "$2"
    printf '  phase_gate: {verdict: approved}\n```\n'
  } > "$PR/.sparkle/tasks/task-v.md"
  git -C "$PR" add -A && git -C "$PR" commit -qm "task-v"
}
qp() { in_dir "$PR" "$QP" --ref dev "$@"; }
expect_row() {
  local line
  while IFS= read -r line; do case "$line" in "$1"*) _ok; return ;; esac; done <<< "$OUTPUT"
  _no "expected a row starting with: $(printf '%s' "$1" | tr '\t' '>')" "$OUTPUT"
}
LAT='  - id: latency
    mode: advise'

t "profile: a verify reading below target is judged below, with no --as-of and no readings branch"
  mk_profile "$LAT" 'latency | advise | scripts/latency-apdex.sh | 0.80 | 0.85 | fail'
  qp --rows
  expect_exit 0
  expect_row "dimension${TAB}performs-and-scales${TAB}latency${TAB}advise${TAB}below${TAB}0.94${TAB}0.80${TAB}0.85"

t "profile: a verify reading at target is met"
  mk_profile "$LAT" 'latency | advise | scripts/latency-apdex.sh | 0.90 | 0.85 | pass'
  qp --rows
  expect_row "dimension${TAB}performs-and-scales${TAB}latency${TAB}advise${TAB}met${TAB}1.00"

t "profile: a verify line still pending is no reading: hollow, as a per-phase pending line is"
  mk_profile "$LAT" 'latency | advise | scripts/latency-apdex.sh | - | 0.85 | pending'
  qp --rows
  expect_exit 0
  expect_row "dimension${TAB}performs-and-scales${TAB}latency${TAB}advise${TAB}hollow"
  expect_out "no reading"
  expect_no_out "sparkle-readings"

t "profile: a verify reading is never judged by its age on the readings branch (no stale note)"
  mk_profile "$LAT" 'latency | advise | scripts/latency-apdex.sh | 0.90 | 0.85 | pass'
  qp --rows --as-of 2030-01-01
  expect_exit 0
  expect_row "dimension${TAB}performs-and-scales${TAB}latency${TAB}advise${TAB}met"
  expect_no_out "stale"

t "profile control: a nightly dimension needs --as-of, a verify one does not"
  mk_profile '  - id: supply-chain
    mode: advise' 'supply-chain | advise | scripts/dependency-audit.sh | 0 | 0 | pass'
  qp --rows
  expect_exit 2
  expect_out "--as-of"

t "profile: the verdict for an enforced verify dimension below target fails by name"
  mk_profile '  - id: latency
    mode: enforce' 'latency | enforce | scripts/latency-apdex.sh | 0.80 | 0.85 | fail'
  qp --verdict
  expect_exit 1
  expect_out "FAIL${TAB}performs-and-scales${TAB}latency${TAB}below"

t "profile control: the same enforced dimension at target is not among the verdict's failures (no --as-of needed)"
  mk_profile '  - id: latency
    mode: enforce' 'latency | enforce | scripts/latency-apdex.sh | 0.90 | 0.85 | pass'
  qp --verdict
  expect_no_out "FAIL${TAB}performs-and-scales${TAB}latency"
  expect_no_out "--as-of"

# ---------------------------------------------------------------------------
# scripts/quality-ci.sh: no workflow for verify; the nightly eval run
# ---------------------------------------------------------------------------

WF=".github/workflows/sparkle-quality-per-pr.yml"
NIGHTLY=".github/workflows/sparkle-quality-nightly.yml"
WEEKLY=".github/workflows/sparkle-quality-weekly.yml"

# new_proj -- a project directory whose sparkle-config.md names main; sets P.
new_proj() {
  P=$(mktemp -d "$TEST_TMP/ci.XXXXXX")
  mkdir -p "$P/.sparkle"
  printf '# Sparkle config\n\n```yaml\nmetadata_branch: main\npr_target: main\n```\n' > "$P/.sparkle/sparkle-config.md"
}
mk_quality() {
  printf '# Quality\n\n## Topology\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$P/.sparkle/quality.md"
}
ci() { [ -f "$P/.sparkle/profile.md" ] || write_commands_profile "$P" "npm test"; in_dir "$P" "$CI_SH" "$@"; }
rehash() {
  local f="$P/$1" n body
  n=$(grep -n '^# body-sha256: ' "$f" | head -1 | cut -d: -f1)
  body=$(sed -n "$((n + 1)),\$p" "$f" | tr -d '\r' | sha)
  sed -i "${n}s/.*/# body-sha256: $body/" "$f"
}
EVAL_ADV='  - id: output-accuracy-evals
    mode: advise'
EVAL_BOTH='  - id: output-accuracy-evals
    mode: enforce
  - id: grounding
    mode: advise'

t "ci: latency enforced at verify writes the per-pr file only, and the file does not list it"
  new_proj; mk_quality '  - id: latency
    mode: enforce'
  ci
  expect_exit 0
  [ -f "$P/$WF" ] && [ ! -f "$P/$NIGHTLY" ] && [ ! -f "$P/$WEEKLY" ] && _ok || _no "workflow files" "$(ls "$P/.github/workflows")"
  OUTPUT=$(cat "$P/$WF")
  expect_no_out "latency"
  expect_out "none — every enforce and advise dimension runs per phase, in the build session"
  ci --check
  expect_exit 0

t "ci control: a per-pr dimension (accessibility) is still listed as not covered"
  new_proj; mk_quality '  - id: accessibility
    mode: advise'
  ci
  OUTPUT=$(cat "$P/$WF")
  expect_out "not covered: accessibility (advise, per-pr)"

t "ci: a dimension moved to verify by quality.md is not listed in CI either"
  new_proj; mk_quality '  - id: accessibility
    mode: advise
    cadence: verify'
  ci
  OUTPUT=$(cat "$P/$WF")
  expect_no_out "accessibility"
  ci --check
  expect_exit 0

t "ci: a verify dimension does not stop --check passing a per-pr file written before it was added"
  new_proj; mk_quality '  - id: latency
    mode: advise'
  ci
  ci --check
  expect_exit 0
  expect_out "VERDICT: PASS"

t "nightly evals: output-accuracy-evals on writes the nightly file, which runs eval-nightly.sh then records it"
  new_proj; mk_quality "$EVAL_ADV"
  ci
  expect_exit 0
  expect_out "wrote $NIGHTLY (1 reading(s) a run"
  OUTPUT=$(cat "$P/$NIGHTLY" 2>/dev/null)
  expect_out "#   runs: output-accuracy-evals (advise, per-phase; the full set run nightly) with scripts/eval-nightly.sh"
  expect_out "cron: '17 3 * * *'"
  expect_out $'      - name: scripts/recorded-install.sh\n        working-directory: project\n        run: |\n          bash ../.sparkle-plugin/scripts/recorded-install.sh . > ../recorded-install.out || true\n          cat ../recorded-install.out\n      - name: scripts/eval-nightly.sh\n        working-directory: project\n        run: |\n          bash ../.sparkle-plugin/scripts/eval-nightly.sh --install ../recorded-install.out . > ../eval-nightly.out || true\n          cat ../eval-nightly.out'
  expect_out 'readings-record.sh --date "$(date -u +%Y-%m-%d)" --run "$RUN_ID" --from ../eval-nightly.out output-accuracy-evals'
  expect_out 'scheduled-issues.sh --cadence nightly --date "$(date -u +%Y-%m-%d)" --run "$RUN_ID" --url "$RUN_URL" --from ../eval-nightly.out output-accuracy-evals'

t "nightly evals: no --tag is passed, so the run is the full set"
  OUTPUT=$(cat "$P/$NIGHTLY" 2>/dev/null)
  expect_no_out "--tag"

t "nightly evals: the per-pr file does not list the dimension as not covered (it is per-phase)"
  OUTPUT=$(cat "$P/$WF")
  expect_no_out "output-accuracy-evals"

t "nightly evals: --check passes over the nightly file"
  ci --check
  expect_exit 0
  expect_out "VERDICT: PASS"

t "nightly evals: both dimensions share one run and are recorded together, in registry order"
  new_proj; mk_quality "$EVAL_BOTH"
  ci
  expect_out "wrote $NIGHTLY (2 reading(s) a run"
  OUTPUT=$(cat "$P/$NIGHTLY" 2>/dev/null)
  expect_out "#   runs: output-accuracy-evals (enforce, per-phase; the full set run nightly) with scripts/eval-nightly.sh"
  expect_out "#   runs: grounding (advise, per-phase; the full set run nightly) with scripts/eval-nightly.sh"
  expect_out '--from ../eval-nightly.out output-accuracy-evals grounding'
  [ "$(grep -c 'name: scripts/eval-nightly.sh' "$P/$NIGHTLY")" = 1 ] && _ok || _no "the script runs once, not once per dimension"
  ci --check
  expect_exit 0

t "nightly evals: shares the nightly file with flake-detection, one recorded install first"
  new_proj; mk_quality "$EVAL_ADV
  - id: flake-detection
    mode: advise"
  ci
  OUTPUT=$(cat "$P/$NIGHTLY" 2>/dev/null)
  expect_out "--from ../flake-scan.out --from ../eval-nightly.out flake-detection output-accuracy-evals"
  [ "$(grep -c 'name: scripts/recorded-install.sh' "$P/$NIGHTLY")" = 1 ] && _ok || _no "the install runs once"
  ci --check
  expect_exit 0

t "nightly evals: scheduled fails a nightly file whose eval step was taken out, hash recomputed"
  new_proj; mk_quality "$EVAL_ADV"
  ci
  f="$P/$NIGHTLY"
  n=$(grep -n -- '      - name: scripts/eval-nightly.sh' "$f" | cut -d: -f1)
  sed -i "${n},$((n + 4))d" "$f"
  rehash "$NIGHTLY"
  ci --check
  expect_exit 1
  expect_out "scheduled "
  expect_no_out "edited    "

t "nightly evals: the nightly file deleted fails the files check (missing)"
  new_proj; mk_quality "$EVAL_ADV"
  ci
  rm -f "$P/$NIGHTLY"
  ci --check
  expect_exit 1
  expect_out "sparkle-quality-nightly.yml not found: output-accuracy-evals run(s) nightly"

t "nightly evals: the dimension turned off, the file left in place, fails the files check, and the generator removes it"
  new_proj; mk_quality "$EVAL_ADV"
  ci
  mk_quality '  - id: output-accuracy-evals
    mode: off'
  ci --check
  expect_exit 1
  expect_out "no enforce or advise dimension runs nightly"
  ci
  [ ! -f "$P/$NIGHTLY" ] && _ok || _no "the nightly file is still there"

t "nightly evals control: with the dimensions off (the default), no nightly file"
  new_proj
  ci
  [ ! -f "$P/$NIGHTLY" ] && _ok || _no "a nightly file was written with the eval dimensions off"

t "nightly evals control: n/a writes no nightly file either"
  new_proj; mk_quality '  - id: output-accuracy-evals
    mode: "n/a — no model calls"'
  ci
  [ ! -f "$P/$NIGHTLY" ] && _ok || _no "a nightly file was written for an n/a dimension"

t "nightly evals control: a cadence override means none is taken (its reading would gate)"
  new_proj; mk_quality '  - id: output-accuracy-evals
    mode: advise
    cadence: nightly'
  ci
  [ ! -f "$P/$NIGHTLY" ] && _ok || _no "the eval run was scheduled for a nightly-cadence output-accuracy-evals"
