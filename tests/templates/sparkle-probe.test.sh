#!/usr/bin/env bash
# Tests for templates/sparkle-probe.sh's .sparkle/ directory detection.
#
# ROADMAP Phase 36 renamed the directory the probe checks for from
# memory-bank/ to .sparkle/, and its output keys from
# memory_bank_exists/porcelain_memory_bank to memory_exists/porcelain_memory;
# Phase 103 renamed those to sparkle_exists/porcelain_sparkle. Nothing else in
# the probe changed. Pins the
# new key names and the absence of the old ones, so a future edit that
# reintroduces memory-bank/ or the old keys goes red instead of silently
# breaking commands/ignite.md and commands/doctor.md, which parse this output
# by exact string.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

t "no .sparkle/ present: reports sparkle_exists: false"
  repo=$(mk_repo)
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1)
  case "$OUTPUT" in
    *"sparkle_exists: false"*) _ok ;;
    *) _no "expected sparkle_exists: false"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
  esac

t ".sparkle/ present: reports sparkle_exists: true"
  repo=$(mk_repo)
  mkdir -p "$repo/.sparkle"
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1)
  case "$OUTPUT" in
    *"sparkle_exists: true"*) _ok ;;
    *) _no "expected sparkle_exists: true"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
  esac

t "output uses the renamed keys, not the legacy memory_bank_* or memory_* forms"
  repo=$(mk_repo)
  mkdir -p "$repo/.sparkle"
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1)
  case "$OUTPUT" in
    *"porcelain_sparkle:"*) _ok ;;
    *) _no "expected porcelain_sparkle: key"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
  esac
  case "$OUTPUT" in
    *"memory_bank"*|*"memory_exists"*|*"porcelain_memory"*) _no "legacy memory_* key leaked into output"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
    *) _ok ;;
  esac

t "uncommitted change under .sparkle/ is reported under porcelain_sparkle"
  repo=$(mk_repo)
  mkdir -p "$repo/.sparkle"
  echo "x" > "$repo/.sparkle/product.md"
  git -C "$repo" add .sparkle/product.md
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1)
  case "$OUTPUT" in
    *"product.md"*) _ok ;;
    *) _no "expected staged .sparkle/product.md to appear under porcelain_sparkle"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
  esac

# ---------------------------------------------------------------------------
# === QUALITY ===: what the project already covers outside Sparkle (ROADMAP.md Phase 87,
# Wave 3c, the baseline; docs/quality-programme-design.md § 26). Each case is a throwaway repo
# holding one kind of config, and the probe must name the dimension it covers and the file.
# A config file is a fact that a tool is set up, never a reading: the probe only prints it.
# ---------------------------------------------------------------------------

# probe_in <repo> -- runs the probe there; sets OUTPUT to the QUALITY section only.
probe_in() {
  OUTPUT=$(cd "$1" && bash "$PROBE" 2>&1 | tr -d '\r' | awk '/^=== QUALITY ===$/ { on = 1; next } /^=== / { on = 0 } on')
}

t "quality: no config at all prints covered: (none)"
  repo=$(mk_repo)
  probe_in "$repo"
  expect_out "covered: (none)"
  expect_no_out "covered: diff-coverage"

t "quality: the section sits before END, so the probe's other sections are unchanged"
  repo=$(mk_repo)
  FULL=$(cd "$repo" && bash "$PROBE" 2>&1 | tr -d '\r')
  case "$FULL" in
    *"=== QUALITY ==="*"=== END ==="*) _ok ;;
    *) _no "expected === QUALITY === before === END ===" "$FULL" ;;
  esac

t "quality: a .coveragerc covers diff-coverage"
  repo=$(mk_repo)
  write_file "$repo" .coveragerc "[run]"
  probe_in "$repo"
  expect_out "covered: diff-coverage .coveragerc"
  expect_no_out "covered: (none)"

t "quality: pyproject.toml covers diff-coverage only with a [tool.coverage] table"
  repo=$(mk_repo)
  write_file "$repo" pyproject.toml "[project]"
  probe_in "$repo"
  expect_no_out "covered: diff-coverage pyproject.toml"
  write_file "$repo" pyproject.toml "[tool.coverage.report]"
  probe_in "$repo"
  expect_out "covered: diff-coverage pyproject.toml"

t "quality: setup.cfg covers diff-coverage with a [coverage:report] section"
  repo=$(mk_repo)
  write_file "$repo" setup.cfg "[coverage:report]"
  probe_in "$repo"
  expect_out "covered: diff-coverage setup.cfg"

t "quality: a jest config covers diff-coverage only with a coverageThreshold"
  repo=$(mk_repo)
  write_file "$repo" jest.config.js "module.exports = { testEnvironment: 'node' };"
  probe_in "$repo"
  expect_no_out "covered: diff-coverage jest.config.js"
  write_file "$repo" jest.config.js "module.exports = { coverageThreshold: { global: { lines: 80 } } };"
  probe_in "$repo"
  expect_out "covered: diff-coverage jest.config.js"

t "quality: package.json covers diff-coverage with a jest coverageThreshold"
  repo=$(mk_repo)
  write_file "$repo" package.json '{ "jest": { "coverageThreshold": { "global": { "lines": 80 } } } }'
  probe_in "$repo"
  expect_out "covered: diff-coverage package.json"

t "quality: a vitest config covers diff-coverage with coverage thresholds"
  repo=$(mk_repo)
  write_file "$repo" vitest.config.ts "export default { test: { coverage: { thresholds: { lines: 80 } } } }"
  probe_in "$repo"
  expect_out "covered: diff-coverage vitest.config.ts"

t "quality: an .nycrc covers diff-coverage only with check-coverage"
  repo=$(mk_repo)
  write_file "$repo" .nycrc '{ "reporter": ["text"] }'
  probe_in "$repo"
  expect_no_out "covered: diff-coverage .nycrc"
  write_file "$repo" .nycrc '{ "check-coverage": true, "lines": 80 }'
  probe_in "$repo"
  expect_out "covered: diff-coverage .nycrc"

t "quality: a .c8rc.json covers diff-coverage with check-coverage"
  repo=$(mk_repo)
  write_file "$repo" .c8rc.json '{ "check-coverage": true }'
  probe_in "$repo"
  expect_out "covered: diff-coverage .c8rc.json"

t "quality: a codecov.yml in .github/ covers diff-coverage"
  repo=$(mk_repo)
  write_file "$repo" .github/codecov.yml "coverage:"
  probe_in "$repo"
  expect_out "covered: diff-coverage .github/codecov.yml"

t "quality: .github/dependabot.yml covers supply-chain"
  repo=$(mk_repo)
  write_file "$repo" .github/dependabot.yml "version: 2"
  probe_in "$repo"
  expect_out "covered: supply-chain .github/dependabot.yml"

t "quality: a dependabot.yml outside .github/ is not Dependabot's file"
  repo=$(mk_repo)
  write_file "$repo" dependabot.yml "version: 2"
  probe_in "$repo"
  expect_no_out "covered: supply-chain"

t "quality: renovate.json and .github/renovate.json5 each cover supply-chain"
  repo=$(mk_repo)
  write_file "$repo" renovate.json "{}"
  write_file "$repo" .github/renovate.json5 "{}"
  probe_in "$repo"
  expect_out "covered: supply-chain renovate.json"
  expect_out "covered: supply-chain .github/renovate.json5"

t "quality: an .renovaterc covers supply-chain"
  repo=$(mk_repo)
  write_file "$repo" .renovaterc "{}"
  probe_in "$repo"
  expect_out "covered: supply-chain .renovaterc"

t "quality: an eslint flat config covers readability-complexity and code-smells"
  repo=$(mk_repo)
  write_file "$repo" eslint.config.mjs "export default [];"
  probe_in "$repo"
  expect_out "covered: readability-complexity eslint.config.mjs"
  expect_out "covered: code-smells eslint.config.mjs"

t "quality: a legacy .eslintrc.json covers both lint dimensions"
  repo=$(mk_repo)
  write_file "$repo" .eslintrc.json "{}"
  probe_in "$repo"
  expect_out "covered: readability-complexity .eslintrc.json"
  expect_out "covered: code-smells .eslintrc.json"

t "quality: ruff in pyproject.toml covers both lint dimensions; a bare pyproject.toml does not"
  repo=$(mk_repo)
  write_file "$repo" pyproject.toml "[project]"
  probe_in "$repo"
  expect_no_out "covered: code-smells pyproject.toml"
  write_file "$repo" pyproject.toml "[tool.ruff]"
  probe_in "$repo"
  expect_out "covered: readability-complexity pyproject.toml"
  expect_out "covered: code-smells pyproject.toml"

t "quality: a .flake8 file, and tox.ini's [flake8] section, cover the lint dimensions"
  repo=$(mk_repo)
  write_file "$repo" .flake8 "[flake8]"
  write_file "$repo" tox.ini "[flake8]"
  probe_in "$repo"
  expect_out "covered: code-smells .flake8"
  expect_out "covered: code-smells tox.ini"

t "quality: a .pylintrc covers the lint dimensions"
  repo=$(mk_repo)
  write_file "$repo" .pylintrc "[MAIN]"
  probe_in "$repo"
  expect_out "covered: readability-complexity .pylintrc"

t "quality: .golangci.yml and .rubocop.yml cover the lint dimensions"
  repo=$(mk_repo)
  write_file "$repo" .golangci.yml "linters:"
  write_file "$repo" .rubocop.yml "AllCops:"
  probe_in "$repo"
  expect_out "covered: code-smells .golangci.yml"
  expect_out "covered: code-smells .rubocop.yml"

t "quality: an OpenAPI document is the api surface and covers api-compatibility"
  repo=$(mk_repo)
  write_file "$repo" docs/api/openapi.yaml "openapi: 3.1.0"
  probe_in "$repo"
  expect_out "surface: api docs/api/openapi.yaml"
  expect_out "covered: api-compatibility docs/api/openapi.yaml"

t "quality: an OpenAPI document is found by its root field, whatever its name"
  repo=$(mk_repo)
  write_file "$repo" spec/petstore.json '{
  "openapi": "3.0.3",
  "info": { "title": "x" }
}'
  write_file "$repo" legacy.yml 'swagger: "2.0"'
  probe_in "$repo"
  expect_out "covered: api-compatibility spec/petstore.json"
  expect_out "covered: api-compatibility legacy.yml"

t "quality: a YAML or JSON file with no openapi root field is not an OpenAPI document"
  repo=$(mk_repo)
  write_file "$repo" config.yaml "openapi_url: /docs"
  write_file "$repo" data.json '{ "notes": "see openapi docs" }'
  probe_in "$repo"
  expect_no_out "api-compatibility"
  expect_no_out "surface: api"

t "quality: node_modules is never searched for an OpenAPI document"
  repo=$(mk_repo)
  write_file "$repo" node_modules/pkg/openapi.json '{ "openapi": "3.0.0" }'
  probe_in "$repo"
  expect_no_out "api-compatibility"

t "quality: the probe writes nothing into the repo"
  repo=$(mk_repo)
  write_file "$repo" .coveragerc "[run]"
  git -C "$repo" add -A
  git -C "$repo" commit -qm cfg
  (cd "$repo" && bash "$PROBE" > /dev/null 2>&1)
  OUTPUT=$(git -C "$repo" status --porcelain)
  if [ -z "$OUTPUT" ]; then _ok; else _no "the probe left changes behind" "$OUTPUT"; fi
