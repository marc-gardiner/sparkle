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
# Wave 3c, the baseline; docs/quality-programme-design.md § The baseline). Each case is a throwaway repo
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

t "quality: an OpenAPI document is the api surface, and covers no dimension: Sparkle's API checkers read it (docs/quality-programme-design.md § API design conformance)"
  repo=$(mk_repo)
  write_file "$repo" docs/api/openapi.yaml "openapi: 3.1.0"
  probe_in "$repo"
  expect_out "surface: api docs/api/openapi.yaml"
  expect_no_out "covered: api-compatibility"

t "quality: an OpenAPI document is found by its root field, whatever its name"
  repo=$(mk_repo)
  write_file "$repo" spec/petstore.json '{
  "openapi": "3.0.3",
  "info": { "title": "x" }
}'
  write_file "$repo" legacy.yml 'swagger: "2.0"'
  probe_in "$repo"
  expect_out "surface: api spec/petstore.json"
  expect_out "surface: api legacy.yml"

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
  expect_no_out "surface: api"

t "quality: the probe writes nothing into the repo"
  repo=$(mk_repo)
  write_file "$repo" .coveragerc "[run]"
  git -C "$repo" add -A
  git -C "$repo" commit -qm cfg
  (cd "$repo" && bash "$PROBE" > /dev/null 2>&1)
  OUTPUT=$(git -C "$repo" status --porcelain)
  if [ -z "$OUTPUT" ]; then _ok; else _no "the probe left changes behind" "$OUTPUT"; fi

# === Bug-hunt regression cases (bug hunt 2026-11-06, area D) ==============
# Each case asserted the correct behaviour of a defect that was still there,
# so it was red until its fix landed; each keeps its BUG id and a control.

# probe_run <repo> -- runs the whole probe there; sets OUTPUT to all of it and STATUS to its exit code.
probe_run() { OUTPUT=$(cd "$1" && bash "$PROBE" 2>&1); STATUS=$?; }

# ---------------------------------------------------------------------------
# BUG-255  templates/sparkle-probe.sh lines 156-160 find "an OpenAPI document" by the regex
# `^(openapi|swagger):|^[[:space:]]*\{?[[:space:]]*"(openapi|swagger)"[[:space:]]*:` over
# the first 4 KB of every JSON/YAML file. The JSON half matches the key on ANY line,
# at any depth, so a package.json that depends on the npm package `swagger` (or
# `openapi`) is reported as `surface: api package.json` and
# `covered: api-compatibility package.json`. The YAML half matches a root `swagger:`
# key whatever its value, so a values.yaml with a `swagger:` settings block is one too.
# ignite then adds the api surface to the proposal and leaves api-compatibility out as
# "covered outside Sparkle by package.json" (context/ignite/quality-topology.md § What there is to propose, part d,
# and § Build the proposal). docs/quality-programme-design.md § The baseline says "the ROOT `openapi` (or Swagger 2.0
# `swagger`) field". Correct: a top-level key only (the first key of the root object for
# JSON) whose value is a version string -- `openapi: 3.x`, `swagger: "2.0"`.

t "BUG-255: a package.json depending on the swagger package is not an OpenAPI document"
  repo=$(mk_repo)
  write_file "$repo" package.json '{
  "name": "shop",
  "version": "1.0.0",
  "dependencies": {
    "swagger": "^0.7.5",
    "express": "^4.18.2"
  }
}'
  probe_run "$repo"
  expect_no_out "surface: api package.json"
  expect_no_out "covered: api-compatibility package.json"

t "BUG-255: a root swagger: settings block in a YAML file is not an OpenAPI document"
  repo=$(mk_repo)
  write_file "$repo" deploy/values.yaml 'swagger:
  enabled: true
  path: /docs
replicaCount: 2'
  probe_run "$repo"
  expect_no_out "surface: api deploy/values.yaml"
  expect_no_out "covered: api-compatibility deploy/values.yaml"

t "BUG-255 control: a real OpenAPI JSON and a Swagger 2.0 YAML are still found"
  repo=$(mk_repo)
  write_file "$repo" spec/petstore.json '{
  "openapi": "3.0.3",
  "info": { "title": "Petstore", "version": "1" }
}'
  write_file "$repo" legacy.yml 'swagger: "2.0"
info:
  title: Legacy'
  probe_run "$repo"
  expect_out "surface: api spec/petstore.json"
  expect_out "surface: api legacy.yml"

t "BUG-255: an openapi field nested below the root is not an OpenAPI document"
  repo=$(mk_repo)
  write_file "$repo" fixtures/specs.json '{
  "fixtures": [
    {
      "name": "petstore",
      "doc": {
        "openapi": "3.0.0"
      }
    }
  ]
}'
  write_file "$repo" deploy/chart.yaml 'docs:
  openapi: 3.0.0
  swagger: "2.0"'
  probe_run "$repo"
  expect_no_out "surface: api fixtures/specs.json"
  expect_no_out "surface: api deploy/chart.yaml"

# A .NET or Vue repo is a codebase too. The count used to list .py/.ts/.js/.go/.rs/.java/.rb/.php
# only, so a C#-only repo read source_file_count: 0 and ignite classed it greenfield. Build
# output (bin/, obj/) is not source.
t "MATURITY counts C# and Vue files, not bin/ or obj/ output"
  repo=$(mk_repo)
  mkdir -p "$repo/src/Api/bin/Debug" "$repo/src/Api/obj" "$repo/web/src"
  printf 'class A {}\n' > "$repo/src/Api/Program.cs"
  printf 'class B {}\n' > "$repo/src/Api/Service.cs"
  printf '<template/>\n' > "$repo/web/src/App.vue"
  printf 'class G {}\n' > "$repo/src/Api/obj/Generated.cs"
  printf 'class H {}\n' > "$repo/src/Api/bin/Debug/Copied.cs"
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1)
  case "$OUTPUT" in
    *"source_file_count: 3"*) _ok ;;
    *) _no "expected source_file_count: 3 (two .cs, one .vue; bin/ and obj/ skipped)"
       printf '%s\n' "$OUTPUT" | grep 'source_file_count' | sed 's/^/        /' ;;
  esac

# A signal that globs the tree must not fire on a gitignored file. A scratch report in the
# project's gitignored `.untracked/` folder made web_surface read "likely" for a project with no UI.
t "web_surface: a gitignored .html file is not a web surface"
  repo=$(mk_repo)
  printf '.untracked/\n' > "$repo/.gitignore"
  mkdir -p "$repo/.untracked"
  printf '<html></html>\n' > "$repo/.untracked/report.html"
  probe_run "$repo"
  expect_out "web_surface: unlikely"

# Since an .html needs a web signal beside it, the case above passes on that rule alone. These two
# keep the gitignore rule tested: the web signal is there, and the only .html is ignored.
t "web_surface: a gitignored .html beside a web framework dependency is not a web surface"
  repo=$(mk_repo)
  printf '.untracked/\n' > "$repo/.gitignore"
  mkdir -p "$repo/.untracked"
  printf '<html></html>\n' > "$repo/.untracked/report.html"
  printf '[project]\nname = "x"\ndependencies = ["flask>=3"]\n' > "$repo/pyproject.toml"
  probe_run "$repo"
  expect_out "web_surface: unlikely"

t "web_surface: a gitignored index.html at the repo root (build output) is not a web surface"
  repo=$(mk_repo)
  printf 'index.html\n' > "$repo/.gitignore"
  printf '<html></html>\n' > "$repo/index.html"
  mkdir -p "$repo/tools"
  printf '<html></html>\n' > "$repo/tools/view_template.html"
  probe_run "$repo"
  expect_out "web_surface: unlikely"

t "web_surface: control, an .html file git does not ignore is a web surface"
  repo=$(mk_repo)
  printf '.untracked/\n' > "$repo/.gitignore"
  mkdir -p "$repo/.untracked" "$repo/public"
  printf '<html></html>\n' > "$repo/.untracked/report.html"
  printf '<html></html>\n' > "$repo/public/index.html"
  probe_run "$repo"
  expect_out "web_surface: likely"

# Story Complete (a Python CLI/library) tracks two HTML templates a visualizer fills in. Any tracked
# .html used to make web_surface "likely"; now an .html needs an index.html at a site root or a web
# framework dependency beside it.
t "web_surface: HTML templates under tools/ in a Python project with no web framework are not a web surface"
  repo=$(mk_repo)
  mkdir -p "$repo/tools"
  printf '[project]
name = "sc"
dependencies = ["click", "pyyaml"]
' > "$repo/pyproject.toml"
  printf '<html></html>
' > "$repo/tools/visualize_template.html"
  printf '<html></html>
' > "$repo/tools/visualize_radial_template.html"
  probe_run "$repo"
  expect_out "web_surface: unlikely"

t "web_surface: control, an index.html at the repo root is a web surface"
  repo=$(mk_repo)
  printf '<html></html>
' > "$repo/index.html"
  probe_run "$repo"
  expect_out "web_surface: likely"

t "web_surface: control, an index.html under src/ is a web surface"
  repo=$(mk_repo)
  mkdir -p "$repo/src"
  printf '<html></html>
' > "$repo/src/index.html"
  probe_run "$repo"
  expect_out "web_surface: likely"

t "web_surface: control, an .html template with a web framework dependency is a web surface"
  repo=$(mk_repo)
  mkdir -p "$repo/templates"
  printf '[project]
name = "app"
dependencies = ["flask>=3"]
' > "$repo/pyproject.toml"
  printf '<html></html>
' > "$repo/templates/page.html"
  probe_run "$repo"
  expect_out "web_surface: likely"

t "web_surface: a framework-named package is not a framework (flask-cors alone is not flask)"
  repo=$(mk_repo)
  mkdir -p "$repo/tools"
  printf 'flask-cors
' > "$repo/requirements.txt"
  printf '<html></html>
' > "$repo/tools/t.html"
  probe_run "$repo"
  expect_out "web_surface: unlikely"

t "web_surface: control, a package.json is a web surface"
  repo=$(mk_repo)
  printf '{}
' > "$repo/package.json"
  probe_run "$repo"
  expect_out "web_surface: likely"

t "web_surface: outside a git repository nothing is ignored, so an .html file counts"
  d=$(mktemp -d "$TEST_TMP/nogit.XXXXXX")
  printf '<html></html>\n' > "$d/index.html"
  probe_run "$d"
  expect_out "web_surface: likely"

t "MATURITY: gitignored source files are not counted"
  repo=$(mk_repo)
  printf 'generated/\n' > "$repo/.gitignore"
  mkdir -p "$repo/generated" "$repo/src"
  printf 'x = 1\n' > "$repo/src/a.py"
  printf 'x = 1\n' > "$repo/generated/b.py"
  printf 'x = 1\n' > "$repo/generated/c.py"
  probe_run "$repo"
  expect_out "source_file_count: 1"

t "surface: api is not reported from a gitignored OpenAPI document"
  repo=$(mk_repo)
  printf 'scratch/\n' > "$repo/.gitignore"
  mkdir -p "$repo/scratch"
  printf 'openapi: 3.0.0\n' > "$repo/scratch/api.yaml"
  printf 'openapi: 3.0.0\n' > "$repo/api.yaml"
  probe_run "$repo"
  expect_out "surface: api api.yaml"
  expect_no_out "surface: api scratch/api.yaml"

# ---------------------------------------------------------------------------
# === DOCS ===: the project's own docs, for ignite's digests (ROADMAP.md Phase 69). The list is
# scripts/lib/profile.sh's profile_docs (tests/scripts/profile-lib.test.sh covers the globs); these
# cases cover the section: its line format, that it is read from git and not from the disk, and
# that it sits last.
# ---------------------------------------------------------------------------

# docs_in <repo> -- runs the probe there; sets OUTPUT to the DOCS section only.
docs_in() {
  OUTPUT=$(cd "$1" && bash "$PROBE" 2>&1 | tr -d '\r' | awk '/^=== DOCS ===$/ { on = 1; next } /^=== / { on = 0 } on')
}

t "docs: a repo with no doc prints doc: (none)"
  repo=$(mk_repo)
  docs_in "$repo"
  expect_out "doc: (none)"

t "docs: one line each: path, line count, blob id at HEAD, first H1"
  repo=$(mk_repo)
  printf '# Story Complete\n\nline two\nline three\n' > "$repo/README.md"
  mkdir -p "$repo/docs"; printf 'no heading here\n' > "$repo/docs/notes.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm docs
  b1=$(git -C "$repo" rev-parse HEAD:README.md | cut -c1-12)
  b2=$(git -C "$repo" rev-parse HEAD:docs/notes.md | cut -c1-12)
  docs_in "$repo"
  expect_out "doc: README.md | 4 | blob $b1 | Story Complete"
  expect_out "doc: docs/notes.md | 1 | blob $b2 | -"
  expect_no_out "doc: (none)"

t "docs: a CI workflow is listed with no H1"
  repo=$(mk_repo)
  mkdir -p "$repo/.github/workflows"; printf '# a comment\nname: ci\n' > "$repo/.github/workflows/ci.yml"
  git -C "$repo" add -A; git -C "$repo" commit -qm ci
  docs_in "$repo"
  expect_out "doc: .github/workflows/ci.yml | 2 | blob "
  expect_out "| -"

t "docs: a gitignored or untracked doc is never listed"
  repo=$(mk_repo)
  printf '# Real\n' > "$repo/README.md"; printf '.untracked/\n' > "$repo/.gitignore"
  git -C "$repo" add -A; git -C "$repo" commit -qm base
  mkdir -p "$repo/.untracked" "$repo/docs"
  printf '# Ignored\n' > "$repo/.untracked/README.md"
  printf '# Generated\n' > "$repo/.untracked/report.md"
  printf '# Untracked\n' > "$repo/docs/new.md"
  docs_in "$repo"
  expect_out "doc: README.md"
  expect_no_out ".untracked"
  expect_no_out "docs/new.md"

t "docs: the section is the last one, after QUALITY, and END follows it"
  repo=$(mk_repo)
  FULL=$(cd "$repo" && bash "$PROBE" 2>&1 | tr -d '\r')
  case "$FULL" in
    *"=== QUALITY ==="*"=== DOCS ==="*"=== END ==="*) _ok ;;
    *) _no "expected QUALITY, then DOCS, then END" "$FULL" ;;
  esac

# In-flight work: a task's branch is <type>/<slug>, the types read through
# scripts/lib/task-branch.sh. The old single prefix, feature/, is not a type.
t "INFLIGHT: task branches of every type and the admin branch are listed; a non-type prefix is not"
  repo=$(mk_repo)
  for b in fix/login feat/greeting sparkle/admin feature/old wip/x; do git -C "$repo" branch -q "$b"; done
  probe_run "$repo"
  INFL=$(printf '%s\n' "$OUTPUT" | tr -d '\r' | sed -n '/^=== INFLIGHT ===$/,/^=== WORKTREES ===$/p')
  OUTPUT="$INFL"
  expect_out "  fix/login"
  expect_out "  feat/greeting"
  expect_out "  sparkle/admin"
  expect_no_out "feature/old"
  expect_no_out "wip/x"
  expect_no_out "task_types: unknown"

# ---------------------------------------------------------------------------
# The default branch is read after the fetch, and falls back to the repo's own branch (BUG-500)
# ---------------------------------------------------------------------------

# branch_repo <branch> -- a repo whose only branch is <branch>, with one commit.
branch_repo() {
  repo=$(mktemp -d "$TEST_TMP/branch.XXXXXX")
  git -C "$repo" init -q -b "$1"
  git -C "$repo" config user.email "test@example.invalid"
  git -C "$repo" config user.name "Sparkle Test"
  git -C "$repo" config commit.gpgsign false
  git -C "$repo" commit -q --allow-empty -m base
}

t "default branch: a repo on main with no remote says main"
  branch_repo main
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1 | tr -d '\r')
  expect_out "default_branch: main"
  expect_out "assumed_metadata_branch: main"

t "default branch: a repo on master with no remote says master, not main (BUG-500)"
  branch_repo master
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1 | tr -d '\r')
  expect_out "default_branch: master"
  expect_out "assumed_metadata_branch: master"
  expect_no_out "default_branch: main"

t "default branch: a pushed master repo with no origin/HEAD says master on the first run (BUG-500)"
  branch_repo master
  origin=$(mktemp -d "$TEST_TMP/origin.XXXXXX")
  git init -q --bare -b master "$origin"
  git -C "$repo" remote add origin "$origin"
  git -C "$repo" config remote.origin.followRemoteHEAD never
  git -C "$repo" push -q origin master 2>/dev/null
  git -C "$repo" update-ref -d refs/remotes/origin/HEAD 2>/dev/null
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1 | tr -d '\r')
  expect_out "default_branch: master"
  expect_out "fetched: true"

t "default branch: the remote's HEAD wins over the checked-out branch (BUG-500)"
  branch_repo master
  origin=$(mktemp -d "$TEST_TMP/origin.XXXXXX")
  git init -q --bare -b master "$origin"
  git -C "$repo" remote add origin "$origin"
  git -C "$repo" config remote.origin.followRemoteHEAD never
  git -C "$repo" push -q origin master 2>/dev/null
  git -C "$repo" checkout -q -b feat/x
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1 | tr -d '\r')
  expect_out "current_branch: feat/x"
  expect_out "default_branch: master"

# ---------------------------------------------------------------------------
# Gitignored files under a non-ASCII folder are not read (BUG-501); a CRLF doc's H1 loses its \r (CR-7)
# ---------------------------------------------------------------------------

t "unignored: an OpenAPI document in a gitignored non-ASCII folder is not a surface (BUG-501)"
  branch_repo main
  mkdir -p "$repo/scrätch"
  printf 'scrätch/\n' > "$repo/.gitignore"
  printf 'openapi: 3.0.0\ninfo:\n  title: t\n' > "$repo/scrätch/openapi.yaml"
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1 | tr -d '\r')
  expect_no_out "surface: api"

t "docs: a CRLF doc's first H1 carries no carriage return (CR-7)"
  repo=$(mk_repo)
  printf '# Story Complete\r\n\r\nline\r\n' > "$repo/README.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm docs
  OUTPUT=$(cd "$repo" && bash "$PROBE" 2>&1 | awk '/^doc: README.md/')
  case "$OUTPUT" in *$'\r'*) _no "the doc line still holds a carriage return" ;; *) _ok ;; esac
  expect_out "| Story Complete"
