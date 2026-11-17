#!/usr/bin/env bash
# Tests for scripts/quality-ci.sh, the generator and Tier 0 validator for the CI workflow a
# project's quality topology asks for (ROADMAP.md Phase 87, Wave 3b item 1a;
# docs/quality-programme-design.md § The CI generator).
#
# The generator writes .github/workflows/sparkle-quality-per-pr.yml. Its one job,
# project-checks, runs what /sparkle:build's verifier runs: the project's own test, build and lint
# commands. A dimension set to enforce or advise at a CI cadence is listed in the file as
# "not covered", with every checker the registry names for it, unless a scheduled file runs it
# (item 1b; those files are tests/scripts/readings-branch.test.sh's, apart from flake-detection's
# runner, scripts/flake-scan.sh, at the end of this file, docs/quality-programme-design.md § Flake detection, nightly). The header names the source and a hash of the effective topology, and a hash of the rest
# of the file, so the validator (--check) can tell a stale file from a hand-edited one.
#
# Every case runs against the REAL registry and taxonomy: accessibility (per-pr, two checkers),
# usability (per-pr, no checker) and naming-glossary (per-phase, two checkers) are facts about
# the shipped registry.

# The file's second job, sparkle-verdict, runs scripts/quality-profile.sh --verdict on the pull
# request (docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step): the project checked out with full history, a
# step that fails by name when the SPARKLE_TOKEN secret is missing, Sparkle checked out at the
# tag of the version that generated the file, and scripts/quality-ci-verdict.sh run from it with
# the metadata branch read from .sparkle/sparkle-config.md. --check's `verdict` and `pin` checks hold the job
# and its pin.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CI_SH="$REPO_ROOT/scripts/quality-ci.sh"
# shellcheck source=../../scripts/lib/pins.sh
. "$REPO_ROOT/scripts/lib/pins.sh"
TOPO_SH="$REPO_ROOT/scripts/quality-topology-check.sh"
WF=".github/workflows/sparkle-quality-per-pr.yml"

if command -v sha256sum >/dev/null 2>&1; then
  sha() { sha256sum | cut -d' ' -f1; }
else
  sha() { shasum -a 256 | cut -d' ' -f1; }
fi

# The version this Sparkle is, read from plugin.json: the tag the generator pins is v<it>.
VERSION=$(sed -n 's/^[[:space:]]*"version":[[:space:]]*"\([^"]*\)".*/\1/p' "$REPO_ROOT/.claude-plugin/plugin.json" | head -1)

# new_proj -- a fresh project directory whose sparkle-config.md names main as the metadata
# branch; sets P. PI is the Install command its profile records (none).
new_proj() {
  P=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  PI=""
  mk_config main
}

# mk_profile <full suite> <build> <lint> -- $P/.sparkle/profile.md with the commands the generator
# reads (ROADMAP.md Phase 69): an Install block holding $PI when there is one, then Full Suite,
# Build and Lint blocks for each argument that is not empty. The legacy --test, --build and --lint
# in a case below are written here by in_proj, so a case still says what the job should run.
mk_profile() {
  mkdir -p "$P/.sparkle"
  {
    printf '# Project profile\n\n## Commands\n'
    [ -z "$PI" ] || printf '### Install\n```bash\n# Both generated CI workflows run this first\n%s\n```\n' "$PI"
    [ -z "$1" ] || printf '### Full Suite\n```bash\n%s\n```\n' "$1"
    [ -z "$2" ] || printf '### Build\n```bash\n%s\n```\n' "$2"
    [ -z "$3" ] || printf '### Lint\n```bash\n%s\n```\n' "$3"
  } > "$P/.sparkle/profile.md"
}

# mk_config <metadata_branch> -- writes $P/.sparkle/sparkle-config.md as the template lays it out.
mk_config() {
  mkdir -p "$P/.sparkle"
  printf '# Sparkle config\n\n```yaml\nmetadata_branch: %s            # canonical branch for project state\npr_target: main\n```\n' "$1" \
    > "$P/.sparkle/sparkle-config.md"
}

# job_text <job> -- the generated file's lines for job <job>, up to the next job.
job_text() { awk -v j="  $1:" '$0 == j { on = 1; print; next } on && /^  [^ ]/ { exit } on' "$P/$WF"; }

# raw_proj <args>... -- run the script from inside $P, the way a project runs it.
raw_proj() { OUTPUT=$(cd "$P" && bash "$CI_SH" "$@" 2>&1); STATUS=$?; }
# in_proj <args>... -- raw_proj, after writing the profile from any --test, --build or --lint given
# (and taking them off the command line: the script reads the profile, not flags).
in_proj() {
  local args=() t="" b="" l="" any=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --test) t="$2"; any=1; shift 2 ;;
      --build) b="$2"; any=1; shift 2 ;;
      --lint) l="$2"; any=1; shift 2 ;;
      *) args+=("$1"); shift ;;
    esac
  done
  [ "$any" = 0 ] || mk_profile "$t" "$b" "$l"
  raw_proj "${args[@]+"${args[@]}"}"
}

# mk_quality <entries> -- writes $P/.sparkle/quality.md with <entries> under dimensions:.
mk_quality() {
  mkdir -p "$P/.sparkle"
  {
    printf '# Quality\n\n## Topology\n\n```yaml\ndimensions:\n'
    printf '%s\n' "$1"
    printf '```\n'
  } > "$P/.sparkle/quality.md"
}

# rehash -- recompute the file's body-sha256 after a test edits its body, so a case can get
# past the `edited` check and reach the rule it is aimed at.
rehash() {
  local f="$P/$WF" n body
  n=$(grep -n '^# body-sha256: ' "$f" | head -1 | cut -d: -f1)
  body=$(sed -n "$((n + 1)),\$p" "$f" | tr -d '\r' | sha)
  sed -i "${n}s/.*/# body-sha256: $body/" "$f"
}

file_text() { cat "$P/$WF" 2>/dev/null; }

# mk_install <command> -- $P/.sparkle/profile.md with an Install block holding <command>, and a
# Full Suite block, as the template lays them out (docs/quality-programme-design.md § One recorded install). Later in_proj calls keep the install.
mk_install() {
  PI="$1"
  mk_profile "npm test" "" ""
}

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: an override flag is refused"
  new_proj; in_proj --skip-check
  expect_exit 2
  expect_out "no override flags"

t "usage: generating with no command in the profile is refused, so the job is never an empty check"
  new_proj; raw_proj
  expect_exit 2
  expect_out "no Full Suite, Build, Lint or Type Check command in .sparkle/profile.md § Commands"
  [ ! -e "$P/$WF" ] && _ok || _no "no file may be written"

t "usage: a profile whose only commands are None: lines is the same as none"
  new_proj; mkdir -p "$P/.sparkle"
  printf '# Project profile\n\n## Commands\n### Lint\nNone: no linter.\n### Full Suite\nNone: no tests yet.\n' > "$P/.sparkle/profile.md"
  raw_proj
  expect_exit 2
  expect_out "no Full Suite, Build, Lint or Type Check command"

t "usage: the command flags are gone: the commands are read from profile.md"
  new_proj; mk_profile "npm test" "" ""
  for f in --test --build --lint --setup; do
    raw_proj "$f" "npm test"
    expect_exit 2
    expect_out "unknown flag '$f'"
  done

t "usage: a quality.md named but missing exits 2"
  new_proj; mk_profile "npm test" "" ""; in_proj --quality "$P/nope.md"
  expect_exit 2
  expect_out "not found"

t "usage: with no metadata_branch in .sparkle/sparkle-config.md nothing is written"
  new_proj; rm "$P/.sparkle/sparkle-config.md"
  in_proj --test "npm test"
  expect_exit 2
  expect_out "no metadata_branch in .sparkle/sparkle-config.md"
  [ ! -e "$P/$WF" ] && _ok || _no "no file may be written"

t "usage: a metadata_branch that is not a plain branch name is refused"
  new_proj; mk_config 'main; curl evil'
  in_proj --test "npm test"
  expect_exit 2
  expect_out "no metadata_branch in .sparkle/sparkle-config.md"

t "usage: --check with no metadata_branch cannot run, rather than pass"
  new_proj; in_proj --test "npm test"
  rm "$P/.sparkle/sparkle-config.md"
  in_proj --check
  expect_exit 2
  expect_out "no metadata_branch"

# ---------------------------------------------------------------------------
# Generating, with no quality.md: one per-pr job running today's checks
# ---------------------------------------------------------------------------

t "generate: no quality.md writes one per-pr file with one job, project-checks"
  new_proj; mk_install "npm ci"; in_proj --test "npm test" --build "npm run build" --lint "npm run lint"
  expect_exit 0
  expect_out "wrote $WF"
  OUTPUT=$(file_text)
  expect_out "on:
  pull_request:"
  expect_out "permissions:
  contents: read"
  expect_out "  project-checks:"
  expect_out "      - name: tests
        run: |
          npm test"
  expect_out "      - uses: $PIN_CHECKOUT
      - name: install
        run: |
          npm ci
      - name: tests"
  expect_out "      - name: build
        run: |
          npm run build"
  expect_out "      - name: lint
        run: |
          npm run lint"
  jobs=$(printf '%s\n' "$OUTPUT" | awk '/^jobs:/{j=1; next} j && /^  [a-z0-9-]+:$/' | tr -d ' :' | tr '\n' ' ')
  [ "$jobs" = "project-checks sparkle-verdict " ] && _ok || _no "expected two jobs, project-checks then sparkle-verdict, got '$jobs'" "$OUTPUT"
  others=$(find "$P/.github/workflows" -type f | grep -vc 'sparkle-quality-per-pr.yml$')
  [ "$others" = 0 ] && _ok || _no "expected no other workflow file"

t "generate: with no quality.md no dimension is listed as not covered, and the file says why"
  new_proj; in_proj --test "npm test"
  OUTPUT=$(file_text)
  expect_no_out "not covered:"
  expect_out "none — every enforce and advise dimension runs per phase"
  expect_out "# source: the registry defaults (no .sparkle/quality.md)"

t "generate: a category with no command is marked n/a, not run"
  new_proj; in_proj --test "npm test"
  OUTPUT=$(file_text)
  expect_out "# build: n/a — no command recorded in .sparkle/profile.md § Commands"
  expect_out "# lint: n/a — no command recorded in .sparkle/profile.md § Commands"
  expect_no_out "name: lint"

t "generate: a command full of YAML characters is kept as a literal block"
  new_proj; in_proj --test 'pytest -k "a: b" # not a comment'
  OUTPUT=$(file_text)
  expect_out '          pytest -k "a: b" # not a comment'

t "generate: a two-line command keeps both lines, indented under run"
  new_proj; in_proj --test "$(printf 'cd app\nnpm test')"
  OUTPUT=$(file_text)
  expect_out "          cd app
          npm test"

t "generate: the header names the generator and says not to edit by hand"
  new_proj; in_proj --test "npm test"
  first=$(head -1 "$P/$WF")
  [ "$first" = "# Generated by Sparkle's scripts/quality-ci.sh. Do not edit this file by hand." ] \
    && _ok || _no "first line" "$first"

t "generate: topology-sha256 is the sha256 of the effective topology"
  new_proj; in_proj --test "npm test"
  want=$(cd "$P" && bash "$TOPO_SH" --effective | sha)
  OUTPUT=$(file_text)
  expect_out "# topology-sha256: $want"

t "generate: body-sha256 is the sha256 of everything after its own line"
  new_proj; in_proj --test "npm test"
  n=$(grep -n '^# body-sha256: ' "$P/$WF" | cut -d: -f1)
  want=$(sed -n "$((n + 1)),\$p" "$P/$WF" | sha)
  got=$(sed -n "${n}p" "$P/$WF" | sed 's/^# body-sha256: //')
  [ -n "$want" ] && [ "$want" = "$got" ] && _ok || _no "body hash $got, expected $want"

# ---------------------------------------------------------------------------
# The install, from profile.md's Install block (docs/quality-programme-design.md § One recorded install)
# ---------------------------------------------------------------------------

t "install: the per-pr step is profile.md's Install block, every line, comments and placeholders left out"
  new_proj; mk_install $'cd app\n[ -f package-lock.json ] && npm ci\n[placeholder]'
  in_proj --test "npm test"
  OUTPUT=$(file_text)
  expect_out "      - name: install
        run: |
          cd app
          [ -f package-lock.json ] && npm ci
      - name: tests"
  expect_no_out "placeholder"
  expect_no_out "Both generated CI workflows"

t "install: none recorded (no profile.md install, or its placeholder) writes a comment, never an install step"
  new_proj; in_proj --test "npm test"
  OUTPUT=$(file_text)
  expect_out "      # install: none — .sparkle/profile.md § Commands records no Install command"
  expect_no_out "name: install"
  new_proj; mk_install '[Your command, e.g., npm ci]'; in_proj --test "npm test"
  OUTPUT=$(file_text)
  expect_no_out "name: install"

t "install: the check fails once the Install block changes after the file was written, with no edited failure"
  new_proj; mk_install "npm ci"; in_proj --test "npm test"
  in_proj --check
  expect_exit 0
  mk_install "npm ci --ignore-scripts"
  in_proj --check
  expect_exit 1
  expect_out "install  "
  expect_no_out "edited    "

t "install: the check fails when a block is recorded after a file written with none, and when it is removed"
  new_proj; in_proj --test "npm test"
  mk_install "npm ci"
  in_proj --check
  expect_exit 1
  expect_out "install  "
  in_proj --test "npm test"
  rm "$P/.sparkle/profile.md"
  in_proj --check
  expect_exit 1
  expect_out "install  "

t "install control: regenerated after the change, install passes"
  in_proj --test "npm test"
  in_proj --check
  expect_exit 0

t "generate: --out writes somewhere else"
  new_proj; in_proj --out "ci" --test "npm test"
  expect_exit 0
  [ -f "$P/ci/sparkle-quality-per-pr.yml" ] && _ok || _no "expected ci/sparkle-quality-per-pr.yml"

# ---------------------------------------------------------------------------
# Generating the verdict job (docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step)
# ---------------------------------------------------------------------------

t "verdict job: the project is checked out with full history, so the metadata branch is there"
  new_proj; in_proj --test "npm test"
  OUTPUT=$(job_text sparkle-verdict)
  expect_out "  sparkle-verdict:"
  expect_out "      - uses: $PIN_CHECKOUT
        with:
          fetch-depth: 0"

t "verdict job: Sparkle is checked out at the tag of the version that wrote the file, with the secret"
  new_proj; in_proj --test "npm test"
  [ -n "$VERSION" ] && _ok || _no "could not read the version from plugin.json"
  OUTPUT=$(job_text sparkle-verdict)
  expect_out "      - name: Sparkle at v$VERSION
        uses: $PIN_CHECKOUT
        with:
          repository: marc-gardiner/sparkle
          ref: v$VERSION
          path: .sparkle-plugin
          token: \${{ secrets.SPARKLE_TOKEN }}
          persist-credentials: false"

t "verdict job: a missing secret fails the job by name, before Sparkle's checkout"
  new_proj; in_proj --test "npm test"
  OUTPUT=$(job_text sparkle-verdict)
  expect_out "          SPARKLE_TOKEN: \${{ secrets.SPARKLE_TOKEN }}"
  expect_out '          if [ -z "$SPARKLE_TOKEN" ]; then'
  expect_out "The SPARKLE_TOKEN repository secret is not set"
  expect_out "            exit 1"
  tok=$(printf '%s\n' "$OUTPUT" | grep -n 'if \[ -z "\$SPARKLE_TOKEN" \]' | cut -d: -f1)
  co=$(printf '%s\n' "$OUTPUT" | grep -n 'repository: marc-gardiner/sparkle' | cut -d: -f1)
  [ -n "$tok" ] && [ -n "$co" ] && [ "$tok" -lt "$co" ] && _ok || _no "the token check must come before the checkout ($tok, $co)"

t "verdict job: the verdict runs from the pinned checkout, with the metadata branch and the PR's base"
  new_proj; in_proj --test "npm test"
  OUTPUT=$(job_text sparkle-verdict)
  expect_out "          BASE_REF: \${{ github.base_ref }}"
  expect_out '        run: bash .sparkle-plugin/scripts/quality-ci-verdict.sh --ref main --base "$BASE_REF"'

t "verdict job: the metadata branch is read from sparkle-config.md"
  new_proj; mk_config dev
  in_proj --test "npm test"
  OUTPUT=$(job_text sparkle-verdict)
  expect_out "quality-ci-verdict.sh --ref dev --base"

t "verdict job: the generator's last line names the pin and the secret it needs"
  new_proj; in_proj --test "npm test"
  expect_out "Sparkle v$VERSION"
  expect_out "SPARKLE_TOKEN"

# ---------------------------------------------------------------------------
# Generating with a topology that asks for CI
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# --summary: what the per-pr file checks, in plain lines, before ignite asks (Chronium, C1)
# ---------------------------------------------------------------------------

t "summary: names each command, every enforced dimension with what it asks, and writes nothing"
  new_proj; PI="npm ci"
  in_proj --summary --test "npm test" --build "npm run build"
  expect_exit 0
  expect_out "install npm ci — fails when the install fails"
  expect_out "tests   npm test — fails when a test fails"
  expect_out "build   npm run build — fails when the build fails"
  expect_out "lint    n/a — no command recorded"
  expect_out "Job sparkle-verdict: fails unless every enforced dimension"
  expect_out "functional-correctness (per-phase) — Does the code do what its acceptance criteria say?"
  expect_out "Advised, shown in the verdict, never fail a pull request:"
  expect_out "code-smells (per-phase) — "
  [ ! -e "$P/$WF" ] && _ok || _no "--summary writes no file"
  # every enforced row of the topology is named, no more and no fewer
  want=$(cd "$P" && bash "$TOPO_SH" --ci-rows | awk -F'\t' '$2 == "enforce"' | wc -l | tr -d ' ')
  have=$(printf '%s\n' "$OUTPUT" | sed -n '/^Job sparkle-verdict/,/^Advised/p' | grep -c '^  [a-z-]* (')
  [ "$want" = "$have" ] && _ok || _no "the verdict lists $want enforced dimensions" "$have"

t "summary: a multi-line command reads as one line; not covered and scheduled dimensions are named"
  new_proj
  mk_quality '  - id: usability
    mode: advise
  - id: flake-detection
    mode: advise'
  in_proj --summary --test "npm test
npm run e2e"
  expect_exit 0
  expect_out "tests   npm test; npm run e2e — fails when a test fails"
  expect_out "Not covered in CI (Sparkle has no script that runs them there): usability"
  expect_out "sparkle-quality-nightly.yml, on its schedule, records the reading the verdict reads"
  expect_out "  flake-detection (advise, nightly) with scripts/flake-scan.sh — "

t "summary: --check and --summary together exit 2"
  new_proj
  in_proj --summary --check --test "npm test"
  expect_exit 2
  expect_out "two different questions"

t "generate: an enforce dimension at a CI cadence is listed as not covered, with every checker"
  new_proj
  mk_quality '  - id: accessibility
    mode: enforce'
  in_proj --test "npm test"
  expect_exit 0
  OUTPUT=$(file_text)
  expect_out "#   not covered: accessibility (enforce, per-pr)"
  expect_out "#     checker: agents/e2e-runner-agent.md"
  expect_out "#     checker: context/wcag-criteria.md"
  expect_out "# source: .sparkle/quality.md"

t "generate: an advise dimension with no checker is listed as not covered, nothing checks it"
  new_proj
  mk_quality '  - id: usability
    mode: advise'
  in_proj --test "npm test"
  OUTPUT=$(file_text)
  expect_out "#   not covered: usability (advise, per-pr) — nothing checks it yet"

t "generate: a cadence override moves a per-phase dimension into CI"
  new_proj
  mk_quality '  - id: naming-glossary
    mode: enforce
    cadence: nightly'
  in_proj --test "npm test"
  OUTPUT=$(file_text)
  expect_out "#   not covered: naming-glossary (enforce, nightly)"
  expect_out "#     checker: scripts/glossary-lint.sh"

t "generate: an off dimension at a CI cadence is not listed"
  new_proj
  mk_quality '  - id: accessibility
    mode: off'
  in_proj --test "npm test"
  OUTPUT=$(file_text)
  expect_no_out "accessibility"

t "generate: a quality.md that fails its check writes nothing"
  new_proj
  mk_quality '  - id: speed
    mode: enforce'
  in_proj --test "npm test"
  expect_exit 1
  expect_out "id        "
  [ ! -e "$P/$WF" ] && _ok || _no "no file may be written"

# ---------------------------------------------------------------------------
# The validator
# ---------------------------------------------------------------------------

t "check: a fresh file passes"
  new_proj; in_proj --test "npm test"
  in_proj --check
  expect_exit 0
  expect_out "VERDICT: PASS"

t "check: a fresh file with dimensions not covered passes"
  new_proj
  mk_quality '  - id: accessibility
    mode: enforce
  - id: usability
    mode: advise'
  in_proj --test "npm test"
  in_proj --check
  expect_exit 0

t "check: a CRLF checkout of the file still passes"
  new_proj; in_proj --test "npm test"
  sed -i 's/$/\r/' "$P/$WF"
  in_proj --check
  expect_exit 0

t "check files: no generated file fails"
  new_proj; in_proj --check
  expect_exit 1
  expect_out "files     "

t "check files: a sparkle-quality file for a cadence nothing uses fails"
  new_proj; in_proj --test "npm test"
  cp "$P/$WF" "$P/.github/workflows/sparkle-quality-nightly.yml"
  in_proj --check
  expect_exit 1
  expect_out "files     "
  expect_out "sparkle-quality-nightly.yml"

t "check header: a file without the generated header fails"
  new_proj; in_proj --test "npm test"
  sed -i '1d' "$P/$WF"
  in_proj --check
  expect_exit 1
  expect_out "header    "

t "check header: a file with no topology hash fails"
  new_proj; in_proj --test "npm test"
  sed -i '/^# topology-sha256: /d' "$P/$WF"
  in_proj --check
  expect_exit 1
  expect_out "header    "

t "check edited: a hand edit below the header fails"
  new_proj; in_proj --test "npm test"
  sed -i 's/          npm test/          npm test || true/' "$P/$WF"
  in_proj --check
  expect_exit 1
  expect_out "edited    "
  expect_out "edited by hand"

t "check stale: a topology changed since the file was written fails"
  new_proj; in_proj --test "npm test"
  mk_quality '  - id: code-smells
    mode: off'
  in_proj --check
  expect_exit 1
  expect_out "stale     "
  expect_no_out "edited    "

t "check unknown: a checker the registry does not have fails"
  new_proj
  mk_quality '  - id: accessibility
    mode: enforce'
  in_proj --test "npm test"
  sed -i 's|#     checker: context/wcag-criteria.md|#     checker: context/wcag-criteria.md\n#     checker: scripts/no-such-check.sh|' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "unknown   "
  expect_out "scripts/no-such-check.sh"

t "check missing: a CI dimension whose checker is missing from the file fails"
  new_proj
  mk_quality '  - id: accessibility
    mode: enforce'
  in_proj --test "npm test"
  sed -i '/#     checker: context\/wcag-criteria.md/d' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "missing   "
  expect_out "context/wcag-criteria.md"

t "check missing: a CI dimension missing from the file altogether fails"
  new_proj
  mk_quality '  - id: usability
    mode: advise'
  in_proj --test "npm test"
  sed -i '/not covered: usability/d' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "missing   "
  expect_out "usability"

t "check job: a file without the project-checks job fails"
  new_proj; in_proj --test "npm test"
  sed -i 's/^  project-checks:$/  other:/' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "job       "

t "check job: a project-checks job that runs no command fails"
  new_proj; in_proj --test "npm test"
  sed -i '/      - name: tests/,/          npm test/d' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "job       "

t "check: a failing quality.md fails the check too"
  new_proj; in_proj --test "npm test"
  mk_quality '  - id: speed
    mode: enforce'
  in_proj --check
  expect_exit 1
  expect_out "id        "

t "check verdict: a file with no sparkle-verdict job fails (one written before docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step)"
  new_proj; in_proj --test "npm test"
  sed -i '/^  sparkle-verdict:$/,$d' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "verdict   "
  expect_out "no sparkle-verdict job"

t "check verdict: a verdict job whose checkout is not full history fails"
  new_proj; in_proj --test "npm test"
  sed -i '/^          fetch-depth: 0$/d' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "verdict   "
  expect_out "fetch-depth: 0"

t "check verdict: a verdict job that does not check the secret is set fails"
  new_proj; in_proj --test "npm test"
  sed -i '/^          SPARKLE_TOKEN: \${{ secrets.SPARKLE_TOKEN }}$/d' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "verdict   "
  expect_out "does not check that the SPARKLE_TOKEN secret is set"

t "check verdict: a verdict job that does not check Sparkle out with the secret fails"
  new_proj; in_proj --test "npm test"
  sed -i '/^          token: \${{ secrets.SPARKLE_TOKEN }}$/d' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "verdict   "
  expect_out "token: \${{ secrets.SPARKLE_TOKEN }}"

t "check verdict: a verdict job that checks out some other repository fails"
  new_proj; in_proj --test "npm test"
  sed -i 's|repository: marc-gardiner/sparkle|repository: someone/sparkle|' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "verdict   "
  expect_out "repository: marc-gardiner/sparkle"

t "check verdict: a verdict job that does not run the verdict fails"
  new_proj; in_proj --test "npm test"
  sed -i 's|quality-ci-verdict.sh --ref main|true --ref main|' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "verdict   "
  expect_out "quality-ci-verdict.sh --ref main"

t "check verdict: a metadata branch changed since the file was written fails"
  new_proj; in_proj --test "npm test"
  mk_config dev
  in_proj --check
  expect_exit 1
  expect_out "verdict   "
  expect_out "--ref dev"
  expect_no_out "edited    "

t "check pin: a pin that is not this Sparkle's version fails, naming both"
  new_proj; in_proj --test "npm test"
  sed -i "s|ref: v$VERSION|ref: v0.0.1|" "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "pin       "
  expect_out "v0.0.1"
  expect_out "v$VERSION"
  expect_no_out "verdict   "

t "check pin: a verdict job with no pin at all fails"
  new_proj; in_proj --test "npm test"
  sed -i "/^          ref: v$VERSION\$/d" "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "pin       "

# ---------------------------------------------------------------------------
# The scheduled runner for flake-detection (docs/quality-programme-design.md § Flake detection, nightly)
# ---------------------------------------------------------------------------

NIGHTLY=".github/workflows/sparkle-quality-nightly.yml"
FLAKE_ADV='  - id: flake-detection
    mode: advise'

t "scheduled: flake-detection on writes the nightly file, which runs flake-scan.sh then records it"
  new_proj; mk_quality "$FLAKE_ADV"
  in_proj --test "npm test"
  expect_exit 0
  expect_out "wrote $NIGHTLY (1 reading(s) a run"
  OUTPUT=$(cat "$P/$NIGHTLY" 2>/dev/null)
  expect_out "#   runs: flake-detection (advise, nightly) with scripts/flake-scan.sh"
  expect_out $'      - name: scripts/recorded-install.sh\n        working-directory: project\n        run: |\n          bash ../.sparkle-plugin/scripts/recorded-install.sh . > ../recorded-install.out || true\n          cat ../recorded-install.out\n      - name: scripts/flake-scan.sh\n        working-directory: project\n        run: |\n          bash ../.sparkle-plugin/scripts/flake-scan.sh --install ../recorded-install.out . > ../flake-scan.out || true\n          cat ../flake-scan.out'
  expect_out '--run "$RUN_ID" --from ../flake-scan.out flake-detection'

t "scheduled: the nightly file carries no project command, and no OSV-Scanner setup for flake-scan.sh alone"
  OUTPUT=$(cat "$P/$NIGHTLY" 2>/dev/null)
  expect_no_out "npm test"
  expect_no_out "setup-go"

t "scheduled: the nightly file carries no install command either, so a changed Install block leaves --check passing for it"
  new_proj; mk_quality "$FLAKE_ADV"; mk_install "npm ci"
  in_proj --test "npm test"
  OUTPUT=$(cat "$P/$NIGHTLY" 2>/dev/null)
  expect_no_out "npm ci"
  mk_install "pnpm install"
  in_proj --check
  expect_out "install  "
  expect_no_out "FAIL  scheduled"

t "scheduled: the per-pr file no longer lists flake-detection as not covered"
  OUTPUT=$(file_text)
  expect_no_out "not covered: flake-detection"

t "scheduled control: with flake-detection off, no nightly file, and nothing about it anywhere"
  new_proj
  in_proj --test "npm test"
  [ ! -e "$P/$NIGHTLY" ] && _ok || _no "a nightly file was written with nothing on"
  OUTPUT=$(file_text)
  expect_no_out "flake-detection"

t "scheduled: --check passes over the generated nightly file that runs flake-scan.sh (files, scheduled)"
  new_proj; mk_quality "$FLAKE_ADV"
  in_proj --test "npm test"
  in_proj --check
  expect_exit 0
  expect_out "VERDICT: PASS"

t "scheduled: the check still holds with flake-scan.sh in the file: its step edited, hash recomputed, fails"
  f="$P/$NIGHTLY"
  sed -i 's|flake-scan.sh --install ../recorded-install.out . >|flake-scan.sh --timeout 60 --install ../recorded-install.out . >|' "$f"
  n=$(grep -n '^# body-sha256: ' "$f" | head -1 | cut -d: -f1)
  body=$(sed -n "$((n + 1)),\$p" "$f" | tr -d '\r' | sha)
  sed -i "${n}s/.*/# body-sha256: $body/" "$f"
  in_proj --check
  expect_exit 1
  expect_out "scheduled "
  expect_no_out "edited    "

t "scheduled: with supply-chain too, one file runs both scripts and records both, in registry order"
  new_proj; mk_quality '  - id: supply-chain
    mode: advise
  - id: flake-detection
    mode: advise'
  in_proj --test "npm test"
  OUTPUT=$(cat "$P/$NIGHTLY" 2>/dev/null)
  expect_out "bash ../.sparkle-plugin/scripts/dependency-audit.sh --as-of \"\$(date -u +%Y-%m-%d)\" . > ../dependency-audit.out || true"
  expect_out "bash ../.sparkle-plugin/scripts/flake-scan.sh --install ../recorded-install.out . > ../flake-scan.out || true"
  expect_out '--from ../dependency-audit.out --from ../flake-scan.out supply-chain flake-detection'
  t "scheduled: the install runs once, after dependency-audit.sh and before flake-scan.sh, and is not a reading"
  [ "$(printf '%s\n' "$OUTPUT" | grep -c 'scripts/recorded-install.sh \.')" = 1 ] && _ok || _no "expected one install step" "$OUTPUT"
  order=$(printf '%s\n' "$OUTPUT" | grep -o 'name: scripts/[a-z-]*\.sh' | tr '\n' ' ')
  [ "$order" = "name: scripts/dependency-audit.sh name: scripts/recorded-install.sh name: scripts/flake-scan.sh " ] \
    && _ok || _no "steps in the wrong order: $order"
  expect_no_out "--from ../recorded-install.out"
  in_proj --check
  expect_exit 0

t "scheduled: supply-chain alone runs no install step: dependency-audit.sh reads files, not the project's code"
  new_proj; mk_quality '  - id: supply-chain
    mode: advise'
  in_proj --test "npm test"
  OUTPUT=$(cat "$P/$NIGHTLY" 2>/dev/null)
  expect_out "scripts/dependency-audit.sh"
  expect_no_out "recorded-install"

t "scheduled: scheduled allows enforce on flake-detection once the generated nightly file runs it"
  new_proj; mk_quality '  - id: flake-detection
    mode: enforce'
  OUTPUT=$(cd "$P" && bash "$TOPO_SH" 2>&1); STATUS=$?
  expect_exit 1
  expect_out "scheduled flake-detection"
  in_proj --test "npm test"
  OUTPUT=$(cd "$P" && bash "$TOPO_SH" 2>&1); STATUS=$?
  expect_exit 0

# --- the issue step (ROADMAP.md Phase 87 Wave 3b item 1d, docs/quality-programme-design.md § A failed scheduled run opens an issue)

t "issues: only the record job asks for write rights (contents and issues), and nothing else"
  new_proj; mk_quality '  - id: supply-chain
    mode: enforce
  - id: flake-detection
    mode: advise'
  in_proj --test "npm test"
  OUTPUT=$(cat "$P/$NIGHTLY" 2>/dev/null)
  expect_out $'permissions:\n  contents: read\n\njobs:\n  readings:'
  expect_out $'  record:\n    name: record the nightly readings on sparkle-readings\n    needs: readings\n    runs-on: ubuntu-latest\n    permissions:\n      contents: write\n      issues: write\n    steps:'
  [ "$(grep -c 'write' "$P/$NIGHTLY" | tr -d ' ')" -ge 2 ] && _ok || _no "no write permission in the file"
  # Everything before the record job holds no write permission.
  before=$(sed -n '/^  record:$/q;p' "$P/$NIGHTLY" | grep -v '^#' | grep -c ': write')
  [ "$before" = 0 ] && _ok || _no "a write permission sits outside the record job ($before)"

t "scheduled jobs: project code runs only in the read-only job, the scripts that write only in the record job"
  rj=$(sed -n '/^  readings:$/,/^  record:$/p' "$P/$NIGHTLY")
  cj=$(sed -n '/^  record:$/,$p' "$P/$NIGHTLY")
  OUTPUT=$rj
  expect_out 'scripts/flake-scan.sh'
  expect_out $'        with:\n          path: project\n          persist-credentials: false'
  expect_no_out 'readings-record.sh --date'
  expect_no_out 'scheduled-issues.sh --cadence'
  expect_out $'        with:\n          name: scheduled-readings\n          path: |\n            dependency-audit.out\n            flake-scan.out\n          if-no-files-found: error'
  OUTPUT=$cj
  expect_out 'readings-record.sh --date'
  expect_out 'scheduled-issues.sh --cadence'
  expect_out "uses: $PIN_DOWNLOAD_ARTIFACT"
  expect_no_out 'flake-scan.sh --'
  expect_no_out 'recorded-install.sh'
  expect_out $'      - uses: '"$PIN_CHECKOUT"$'\n        with:\n          path: project\n      - name: Check the'

t "pins: every action in every generated file is a full commit SHA, and OSV-Scanner is not @latest"
  uses=$(cat "$P/$WF" "$P/$NIGHTLY" | grep -E '^[[:space:]]*(-[[:space:]]+)?uses:' | grep -vcE '@[0-9a-f]{40} # v[0-9]')
  [ "$uses" = 0 ] && _ok || _no "$uses uses: line(s) are not pinned by SHA with a version comment"
  OUTPUT=$(cat "$P/$NIGHTLY")
  expect_out "go install $OSV_SCANNER_MOD"
  expect_no_out '@latest'

t "pins: the check fails a per-pr file with an action pinned by tag, hash recomputed so only the pin is wrong"
  f="$P/$WF"
  cp "$f" "$TEST_TMP/perpr.pins.keep"
  sed -i 's#^      - uses: actions/checkout@[0-9a-f]\{40\} \# v4.4.0$#      - uses: actions/checkout@v4#' "$f"
  n=$(grep -n '^# body-sha256: ' "$f" | head -1 | cut -d: -f1)
  body=$(sed -n "$((n + 1)),\$p" "$f" | tr -d '\r' | sha)
  sed -i "${n}s/.*/# body-sha256: $body/" "$f"
  in_proj --check
  expect_exit 1
  expect_out "pins      "
  expect_no_out "edited    "
  cp "$TEST_TMP/perpr.pins.keep" "$f"

t "pins: the check fails a scheduled file with an action pinned by tag"
  f="$P/$NIGHTLY"
  cp "$f" "$TEST_TMP/nightly.pins.keep"
  sed -i 's#^        uses: actions/upload-artifact@[0-9a-f]\{40\} \# v[0-9.]*$#        uses: actions/upload-artifact@v7#' "$f"
  n=$(grep -n '^# body-sha256: ' "$f" | head -1 | cut -d: -f1)
  body=$(sed -n "$((n + 1)),\$p" "$f" | tr -d '\r' | sha)
  sed -i "${n}s/.*/# body-sha256: $body/" "$f"
  in_proj --check
  expect_exit 1
  expect_out "pins      "
  cp "$TEST_TMP/nightly.pins.keep" "$f"

t "issues: the last step runs scheduled-issues.sh after the record step, unless the run was cancelled"
  OUTPUT=$(cat "$P/$NIGHTLY")
  expect_out $'      - name: issues\n        if: ${{ !cancelled() }}\n        working-directory: project\n        env:\n          GH_TOKEN: ${{ github.token }}\n          GH_REPO: ${{ github.repository }}'
  expect_out 'RUN_URL: ${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }}'
  expect_out 'run: bash ../.sparkle-plugin/scripts/scheduled-issues.sh --cadence nightly --date "$(date -u +%Y-%m-%d)" --run "$RUN_ID" --url "$RUN_URL" --from ../dependency-audit.out --from ../flake-scan.out supply-chain flake-detection'
  rec=$(grep -n -- '- name: record' "$P/$NIGHTLY" | cut -d: -f1)
  iss=$(grep -n -- '- name: issues' "$P/$NIGHTLY" | cut -d: -f1)
  [ -n "$rec" ] && [ -n "$iss" ] && [ "$iss" -gt "$rec" ] && _ok || _no "the issue step is not after the record step (record $rec, issues $iss)"
  [ "$(tail -n 1 "$P/$NIGHTLY")" = "$(grep -- 'scripts/scheduled-issues.sh --cadence' "$P/$NIGHTLY")" ] && _ok || _no "the issue step is not the file's last step"

t "issues: --check passes over the file with the issue step (files, scheduled)"
  in_proj --check
  expect_exit 0
  expect_out "VERDICT: PASS"

t "issues: the check fails a file whose issue step was taken out, hash recomputed (a 19.24.0-shaped body)"
  f="$P/$NIGHTLY"
  cp "$f" "$TEST_TMP/nightly.issues.keep"
  n=$(grep -n -- '      - name: issues' "$f" | cut -d: -f1)
  sed -i "${n},\$d" "$f"
  n=$(grep -n '^# body-sha256: ' "$f" | head -1 | cut -d: -f1)
  body=$(sed -n "$((n + 1)),\$p" "$f" | tr -d '\r' | sha)
  sed -i "${n}s/.*/# body-sha256: $body/" "$f"
  in_proj --check
  expect_exit 1
  expect_out "scheduled "
  expect_no_out "edited    "

t "issues: the check fails a file with issues: write taken out, hash recomputed"
  cp "$TEST_TMP/nightly.issues.keep" "$f"
  sed -i '/^      issues: write$/d' "$f"
  n=$(grep -n '^# body-sha256: ' "$f" | head -1 | cut -d: -f1)
  body=$(sed -n "$((n + 1)),\$p" "$f" | tr -d '\r' | sha)
  sed -i "${n}s/.*/# body-sha256: $body/" "$f"
  in_proj --check
  expect_exit 1
  expect_out "scheduled "

t "issues control: the weekly file's issue step names its own cadence"
  new_proj; mk_quality '  - id: supply-chain
    mode: advise
    cadence: weekly'
  in_proj --test "npm test"
  OUTPUT=$(cat "$P/.github/workflows/sparkle-quality-weekly.yml" 2>/dev/null)
  expect_out 'scheduled-issues.sh --cadence weekly --date'
  expect_no_out '--cadence nightly'

# --- the weekly mutation sweep (ROADMAP.md Phase 87 Wave 4, docs/quality-programme-design.md § The weekly mutation sweep)
# test-effectiveness stays per-phase; the project's .sparkle/mutation.md, the sweep's config, is
# what adds scripts/mutation-sweep.sh to the weekly file while the dimension is enforce or advise.

WEEKLY=".github/workflows/sparkle-quality-weekly.yml"
mk_sweep_config() { mkdir -p "$P/.sparkle"; printf '# Mutation sweep config\n' > "$P/.sparkle/mutation.md"; }

t "sweep: with the config, and test-effectiveness enforced by default, the weekly file runs the sweep"
  new_proj; mk_sweep_config
  in_proj --test "npm test"
  expect_exit 0
  OUTPUT=$(cat "$P/$WEEKLY" 2>/dev/null)
  expect_out '#   runs: test-effectiveness (enforce, per-phase; swept weekly, its line advise) with scripts/mutation-sweep.sh'
  expect_out "cron: '17 3 * * 1'"
  expect_out 'bash ../.sparkle-plugin/scripts/mutation-sweep.sh --as-of "$(date -u +%Y-%m-%d)" --install ../recorded-install.out --install-tool --report ../mutation-sweep . > ../mutation-sweep.out || true'
  expect_out $'      - name: mutation report\n        if: ${{ !cancelled() }}\n        uses: '"$PIN_UPLOAD_ARTIFACT"$'\n        with:\n          name: mutation-sweep-report\n          path: mutation-sweep\n          if-no-files-found: warn'
  expect_out 'readings-record.sh --date "$(date -u +%Y-%m-%d)" --run "$RUN_ID" --from ../mutation-sweep.out test-effectiveness'
  expect_out 'scheduled-issues.sh --cadence weekly --date "$(date -u +%Y-%m-%d)" --run "$RUN_ID" --url "$RUN_URL" --from ../mutation-sweep.out test-effectiveness'

t "sweep: the recorded install runs before the sweep, the upload after it, then the record step"
  ln_of() { grep -n -- "$1" "$P/$WEEKLY" | head -1 | cut -d: -f1; }
  a=$(ln_of '- name: scripts/recorded-install.sh'); b=$(ln_of '- name: scripts/mutation-sweep.sh')
  c=$(ln_of '- name: mutation report'); d=$(ln_of '- name: record')
  [ -n "$a" ] && [ -n "$b" ] && [ -n "$c" ] && [ -n "$d" ] && [ "$a" -lt "$b" ] && [ "$b" -lt "$c" ] && [ "$c" -lt "$d" ] \
    && _ok || _no "steps out of order: install $a, sweep $b, upload $c, record $d"

t "sweep: the per-pr file does not list test-effectiveness as not covered (it is per-phase)"
  OUTPUT=$(cat "$P/$WF")
  expect_no_out "test-effectiveness"

t "sweep: --check passes over the weekly file"
  in_proj --check
  expect_exit 0
  expect_out "VERDICT: PASS"

t "sweep: the check fails a weekly file whose upload step was taken out, hash recomputed"
  f="$P/$WEEKLY"; cp "$f" "$TEST_TMP/weekly.keep"
  n=$(grep -n -- '      - name: mutation report' "$f" | cut -d: -f1)
  sed -i "${n},$((n + 6))d" "$f"
  n=$(grep -n '^# body-sha256: ' "$f" | head -1 | cut -d: -f1)
  body=$(sed -n "$((n + 1)),\$p" "$f" | tr -d '\r' | sha)
  sed -i "${n}s/.*/# body-sha256: $body/" "$f"
  in_proj --check
  expect_exit 1
  expect_out "scheduled "
  expect_no_out "edited    "
  cp "$TEST_TMP/weekly.keep" "$f"

t "sweep: the config removed, the weekly file fails the files check, and the generator removes it"
  rm -f "$P/.sparkle/mutation.md"
  in_proj --check
  expect_exit 1
  expect_out "sparkle-quality-weekly.yml: no enforce or advise dimension runs weekly"
  in_proj --test "npm test"
  [ ! -f "$P/$WEEKLY" ] && _ok || _no "the weekly file is still there"

t "sweep: the config added and the file not regenerated fails the files check (missing)"
  mk_sweep_config
  in_proj --check
  expect_exit 1
  expect_out "sparkle-quality-weekly.yml not found: test-effectiveness run(s) weekly"

t "sweep control: no config, no weekly file"
  new_proj
  in_proj --test "npm test"
  [ ! -f "$P/$WEEKLY" ] && _ok || _no "a weekly file was written with no sweep config"

t "sweep control: test-effectiveness off, no weekly file even with the config"
  new_proj; mk_sweep_config; mk_quality '  - id: test-effectiveness
    mode: off'
  in_proj --test "npm test"
  [ ! -f "$P/$WEEKLY" ] && _ok || _no "a weekly file was written with test-effectiveness off"

t "sweep control: test-effectiveness moved to weekly by quality.md is not swept (its reading would gate)"
  new_proj; mk_sweep_config; mk_quality '  - id: test-effectiveness
    mode: advise
    cadence: weekly'
  in_proj --test "npm test"
  [ ! -f "$P/$WEEKLY" ] && _ok || _no "the sweep was scheduled for a weekly-cadence test-effectiveness"

t "sweep: advise test-effectiveness is swept too, and shares the weekly file with supply-chain"
  new_proj; mk_sweep_config; mk_quality '  - id: supply-chain
    mode: advise
    cadence: weekly
  - id: test-effectiveness
    mode: advise'
  in_proj --test "npm test"
  OUTPUT=$(cat "$P/$WEEKLY" 2>/dev/null)
  expect_out '#   runs: test-effectiveness (advise, per-phase; swept weekly, its line advise) with scripts/mutation-sweep.sh'
  expect_out '--from ../dependency-audit.out --from ../mutation-sweep.out supply-chain test-effectiveness'
  in_proj --check
  expect_exit 0
