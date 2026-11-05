#!/usr/bin/env bash
# Tests for scripts/quality-ci.sh, the generator and Tier 0 validator for the CI workflow a
# project's quality topology asks for (ROADMAP.md Phase 87, Wave 3b item 1a;
# docs/quality-programme-design.md § 8).
#
# The generator writes .github/workflows/sparkle-quality-per-pr.yml. Its one job,
# project-checks, runs what /sparkle:build Step 7 runs: the project's own test, build and lint
# commands. A dimension set to enforce or advise at a CI cadence is listed in the file as
# "not covered", with every checker the registry names for it, until item 1b runs checkers in
# CI. The header names the source and a hash of the effective topology, and a hash of the rest
# of the file, so the validator (--check) can tell a stale file from a hand-edited one.
#
# Every case runs against the REAL registry and taxonomy: accessibility (per-pr, two checkers),
# usability (per-pr, no checker) and naming-glossary (per-phase, two checkers) are facts about
# the shipped registry.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CI_SH="$REPO_ROOT/scripts/quality-ci.sh"
TOPO_SH="$REPO_ROOT/scripts/quality-topology-check.sh"
WF=".github/workflows/sparkle-quality-per-pr.yml"

if command -v sha256sum >/dev/null 2>&1; then
  sha() { sha256sum | cut -d' ' -f1; }
else
  sha() { shasum -a 256 | cut -d' ' -f1; }
fi

# new_proj -- a fresh project directory; sets P.
new_proj() { P=$(mktemp -d "$TEST_TMP/proj.XXXXXX"); }

# in_proj <args>... -- run the script from inside $P, the way a project runs it.
in_proj() { OUTPUT=$(cd "$P" && bash "$CI_SH" "$@" 2>&1); STATUS=$?; }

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
# past QC3 and reach the rule it is aimed at.
rehash() {
  local f="$P/$WF" n body
  n=$(grep -n '^# body-sha256: ' "$f" | head -1 | cut -d: -f1)
  body=$(sed -n "$((n + 1)),\$p" "$f" | tr -d '\r' | sha)
  sed -i "${n}s/.*/# body-sha256: $body/" "$f"
}

file_text() { cat "$P/$WF" 2>/dev/null; }

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: an override flag is refused"
  new_proj; in_proj --skip-check
  expect_exit 2
  expect_out "no override flags"

t "usage: generating with no command is refused, so the job is never an empty check"
  new_proj; in_proj
  expect_exit 2
  expect_out "at least one of --test, --build, --lint"
  [ ! -e "$P/$WF" ] && _ok || _no "no file may be written"

t "usage: a command flag given twice is refused"
  new_proj; in_proj --test "a" --test "b"
  expect_exit 2
  expect_out "--test given twice"

t "usage: an empty command is refused"
  new_proj; in_proj --test ""
  expect_exit 2
  expect_out "--test takes a command"

t "usage: --check takes no commands"
  new_proj; in_proj --check --test "npm test"
  expect_exit 2
  expect_out "--check reads the files"

t "usage: a quality.md named but missing exits 2"
  new_proj; in_proj --quality "$P/nope.md" --test "npm test"
  expect_exit 2
  expect_out "not found"

# ---------------------------------------------------------------------------
# Generating, with no quality.md: one per-pr job running today's checks
# ---------------------------------------------------------------------------

t "generate: no quality.md writes one per-pr file with one job, project-checks"
  new_proj; in_proj --setup "npm ci" --test "npm test" --build "npm run build" --lint "npm run lint"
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
  expect_out "      - name: setup
        run: |
          npm ci"
  expect_out "      - name: build
        run: |
          npm run build"
  expect_out "      - name: lint
        run: |
          npm run lint"
  jobs=$(printf '%s\n' "$OUTPUT" | awk '/^jobs:/{j=1; next} j && /^  [a-z0-9-]+:$/' | grep -c .)
  [ "$jobs" = 1 ] && _ok || _no "expected exactly one job, got $jobs" "$OUTPUT"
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
  expect_out "# build: n/a — no command given"
  expect_out "# lint: n/a — no command given"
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

t "generate: --out writes somewhere else"
  new_proj; in_proj --out "ci" --test "npm test"
  expect_exit 0
  [ -f "$P/ci/sparkle-quality-per-pr.yml" ] && _ok || _no "expected ci/sparkle-quality-per-pr.yml"

# ---------------------------------------------------------------------------
# Generating with a topology that asks for CI
# ---------------------------------------------------------------------------

t "generate: an enforce dimension at a CI cadence is listed as not covered, with every checker"
  new_proj
  mk_quality '  - id: accessibility
    mode: enforce'
  in_proj --test "npm test"
  expect_exit 0
  OUTPUT=$(file_text)
  expect_out "#   not covered: accessibility (enforce, per-pr)"
  expect_out "#     checker: agents/e2e-walker-agent.md"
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
  expect_out "QT3"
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

t "check QC1: no generated file fails"
  new_proj; in_proj --check
  expect_exit 1
  expect_out "QC1"

t "check QC1: a sparkle-quality file for a cadence nothing uses fails"
  new_proj; in_proj --test "npm test"
  cp "$P/$WF" "$P/.github/workflows/sparkle-quality-nightly.yml"
  in_proj --check
  expect_exit 1
  expect_out "QC1"
  expect_out "sparkle-quality-nightly.yml"

t "check QC2: a file without the generated header fails"
  new_proj; in_proj --test "npm test"
  sed -i '1d' "$P/$WF"
  in_proj --check
  expect_exit 1
  expect_out "QC2"

t "check QC2: a file with no topology hash fails"
  new_proj; in_proj --test "npm test"
  sed -i '/^# topology-sha256: /d' "$P/$WF"
  in_proj --check
  expect_exit 1
  expect_out "QC2"

t "check QC3: a hand edit below the header fails"
  new_proj; in_proj --test "npm test"
  sed -i 's/          npm test/          npm test || true/' "$P/$WF"
  in_proj --check
  expect_exit 1
  expect_out "QC3"
  expect_out "edited by hand"

t "check QC4: a topology changed since the file was written fails"
  new_proj; in_proj --test "npm test"
  mk_quality '  - id: code-smells
    mode: off'
  in_proj --check
  expect_exit 1
  expect_out "QC4"
  expect_no_out "QC3"

t "check QC5: a checker the registry does not have fails"
  new_proj
  mk_quality '  - id: accessibility
    mode: enforce'
  in_proj --test "npm test"
  sed -i 's|#     checker: context/wcag-criteria.md|#     checker: context/wcag-criteria.md\n#     checker: scripts/no-such-check.sh|' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "QC5"
  expect_out "scripts/no-such-check.sh"

t "check QC6: a CI dimension whose checker is missing from the file fails"
  new_proj
  mk_quality '  - id: accessibility
    mode: enforce'
  in_proj --test "npm test"
  sed -i '/#     checker: context\/wcag-criteria.md/d' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "QC6"
  expect_out "context/wcag-criteria.md"

t "check QC6: a CI dimension missing from the file altogether fails"
  new_proj
  mk_quality '  - id: usability
    mode: advise'
  in_proj --test "npm test"
  sed -i '/not covered: usability/d' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "QC6"
  expect_out "usability"

t "check QC7: a file without the project-checks job fails"
  new_proj; in_proj --test "npm test"
  sed -i 's/^  project-checks:$/  other:/' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "QC7"

t "check QC7: a project-checks job that runs no command fails"
  new_proj; in_proj --test "npm test"
  sed -i '/      - name: tests/,/          npm test/d' "$P/$WF"
  rehash
  in_proj --check
  expect_exit 1
  expect_out "QC7"

t "check: a failing quality.md fails the check too"
  new_proj; in_proj --test "npm test"
  mk_quality '  - id: speed
    mode: enforce'
  in_proj --check
  expect_exit 1
  expect_out "QT3"
