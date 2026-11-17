#!/usr/bin/env bash
# Tests for ROADMAP.md Phase 91 (docs/quality-programme-design.md § API design conformance): the API's OpenAPI
# documents, checked per phase and in the generated CI.
#
#   scripts/api-spec-lint.sh   interoperability: Spectral's error count, project's .spectral.yaml
#   scripts/api-breaking.sh    api-compatibility: oasdiff's ERR count against HEAD's documents
#   scripts/quality-evidence.sh  the two evidence lines, from those scripts run again
#   scripts/quality-ci.sh      the api-spec-lint and api-breaking steps, and the `api` check
#
# Nothing here needs Spectral, oasdiff or the network. `spectral` and `oasdiff` are stubs at the
# front of PATH: the spectral stub prints the file SPECTRAL_OUT names and exits SPECTRAL_RC; the
# oasdiff stub prints OASDIFF_OUT and exits OASDIFF_RC. Each logs its arguments to $LOG. The
# stub output follows Spectral's text formatter (`<file>:<line>:<col> <severity> <rule> "<msg>"`,
# packages/formatters/src/text.ts) and oasdiff's singleline title
# (`<n> changes: <e> error, <w> warning, <i> info`, formatters/format_singleline_test.go). The
# "tool missing" cases run with every PATH directory that holds the real tool removed.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
# shellcheck source=../../scripts/lib/pins.sh
. "$REPO_ROOT/scripts/lib/pins.sh"
LINT="$REPO_ROOT/scripts/api-spec-lint.sh"
BREAK="$REPO_ROOT/scripts/api-breaking.sh"
QE="$REPO_ROOT/scripts/quality-evidence.sh"
CI="$REPO_ROOT/scripts/quality-ci.sh"
TOPO="$REPO_ROOT/scripts/quality-topology-check.sh"
PROBE="$REPO_ROOT/templates/sparkle-probe.sh"
LIB="$REPO_ROOT/scripts/lib/api-spec.sh"
TEMPLATE="$REPO_ROOT/templates/spectral-template.yaml"

STUB=$(mktemp -d "$TEST_TMP/stub.XXXXXX")
LOG="$TEST_TMP/calls.log"
cat > "$STUB/spectral" <<'EOF'
#!/usr/bin/env bash
printf 'spectral %s\n' "$*" >> "$LOG"
[ -z "${SPECTRAL_ERR:-}" ] || printf '%s\n' "$SPECTRAL_ERR" >&2
[ -z "${SPECTRAL_OUT:-}" ] || cat "$SPECTRAL_OUT"
exit "${SPECTRAL_RC:-0}"
EOF
cat > "$STUB/oasdiff" <<'EOF'
#!/usr/bin/env bash
printf 'oasdiff %s\n' "$*" >> "$LOG"
printf '%s\n' "${OASDIFF_OUT:-No breaking changes to report, but the specs are different. Run 'oasdiff diff' to see structural differences.}"
exit "${OASDIFF_RC:-0}"
EOF
chmod +x "$STUB/spectral" "$STUB/oasdiff"
export LOG

# A PATH with no real spectral or oasdiff on it, for the "tool missing" cases.
NOTOOL=$(printf '%s' "$PATH" | tr ':' '\n' | while IFS= read -r d; do
  [ -n "$d" ] && [ ! -e "$d/spectral" ] && [ ! -e "$d/oasdiff" ] && printf '%s:' "$d"; done)
NOTOOL="${NOTOOL%:}"

OAS='openapi: 3.0.3
info:
  title: Shop
  version: "1"
paths:
  /v1/orders:
    get:
      responses:
        "200":
          description: ok'

# mk_q <interoperability mode> <api-compatibility mode> -- Q, a quality.md.
mk_q() {
  Q=$(mktemp "$TEST_TMP/quality.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: interoperability\n    mode: %s\n  - id: api-compatibility\n    mode: %s\n```\n' \
    "$1" "$2" > "$Q"
}
# mk_api [flag] -- R, a repo with openapi.yaml, .spectral.yaml and a task file T, committed.
# With `flag`, T says `REST API: Yes`; without it, only a changed document is the API surface.
mk_api() {
  R=$(mk_repo)
  printf '%s\n' "$OAS" > "$R/openapi.yaml"
  cp "$TEMPLATE" "$R/.spectral.yaml"
  mkdir -p "$R/.sparkle/tasks"
  T="$R/.sparkle/tasks/a.md"
  printf -- '---\nslug: a\n---\n# Task: a\n\n' > "$T"
  [ "${1:-}" != flag ] || printf 'REST API: Yes\n\n' >> "$T"
  printf -- '## Trust Ledger\n\n```yaml\n- phase: -\n' >> "$T"
  printf -- '  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}\n' >> "$T"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$T"
  git -C "$R" add -A && git -C "$R" commit -qm api
  rm -f "$LOG"
}
# results <line>... -- SPECTRAL_OUT, a file holding those result lines.
results() {
  SPECTRAL_OUT=$(mktemp "$TEST_TMP/spectral.XXXXXX")
  [ $# -eq 0 ] || printf '%s\n' "$@" > "$SPECTRAL_OUT"
  export SPECTRAL_OUT
}
E1='openapi.yaml:6:3 error sparkle-path-kebab-case "Path /Orders is not lower-case kebab-case."'
E2='openapi.yaml:9:9 error sparkle-error-response "#/paths/~1orders/get/responses declares no 4xx or default response."'
W1='openapi.yaml:9:9 warning sparkle-rate-limit-response "#/paths/~1orders/post/responses declares no 429 response."'

run_lint() { OUTPUT=$(PATH="$STUB:$PATH" bash "$LINT" "$@" 2>&1); STATUS=$?; }
run_break() { OUTPUT=$(PATH="$STUB:$PATH" bash "$BREAK" "$@" 2>&1); STATUS=$?; }
last_is() {
  local got; got=$(printf '%s\n' "$OUTPUT" | grep . | tail -n 1)
  [ "$got" = "$1" ] && _ok || _no "last line" "want: $1
got:  $got
$OUTPUT"
}
no_call() { if [ -f "$LOG" ]; then _no "no tool call" "$(cat "$LOG")"; else _ok; fi; }

# ---------------------------------------------------------------------------
# api-spec-lint.sh: when it runs
# ---------------------------------------------------------------------------

t "lint: interoperability off (the default) is skipped, and Spectral is never run"
  mk_api flag; mk_q off off; results "$E1"; SPECTRAL_RC=1; export SPECTRAL_RC
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 0
  last_is "api-lint: skipped — interoperability is off in quality.md"
  no_call
  unset SPECTRAL_RC

t "lint: interoperability n/a is skipped too"
  mk_api flag; mk_q "n/a — an internal tool with one caller" off
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 0
  expect_out "api-lint: skipped — interoperability is n/a"

t "lint: a phase with no API surface is skipped, with api-surface.sh's reason"
  mk_api; mk_q enforce off
  write_file "$R" src/util.py "x = 1"
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 0
  expect_out "api-lint: skipped — the phase touches no API surface"
  no_call

t "lint: control — the same phase with the task flagged REST API: Yes runs Spectral"
  mk_api flag; mk_q enforce off; results
  write_file "$R" src/util.py "x = 1"
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 0
  last_is "api-lint: 0 error(s), 0 warning(s) in 1 OpenAPI document(s), ruleset .spectral.yaml"

t "lint: a changed OpenAPI document is the API surface with no flag"
  mk_api; mk_q enforce off; results
  printf '%s\n# changed\n' "$OAS" > "$R/openapi.yaml"
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 0
  expect_out "api-lint: 0 error(s)"

t "lint: a changed OpenAPI document with another name (MyApi.json) is the API surface with no flag"
  mk_api; mk_q enforce off; results
  printf '{\n  "openapi": "3.0.1",\n  "info": {"title": "x", "version": "1"},\n  "paths": {}\n}\n' > "$R/MyApi.json"
  git -C "$R" add -A && git -C "$R" commit -qm myapi
  printf '{\n  "openapi": "3.0.1",\n  "info": {"title": "x", "version": "2"},\n  "paths": {}\n}\n' > "$R/MyApi.json"
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 0
  expect_out "api-lint: 0 error(s), 0 warning(s) in 2 OpenAPI document(s)"

# ---------------------------------------------------------------------------
# api-spec-lint.sh: the reading
# ---------------------------------------------------------------------------

t "lint: the reading is the error count; warnings are counted apart and never fail; exit 1"
  mk_api flag; mk_q enforce off; results "$E1" "$E2" "$W1"; SPECTRAL_RC=1; export SPECTRAL_RC
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 1
  last_is "api-lint: 2 error(s), 1 warning(s) in 1 OpenAPI document(s), ruleset .spectral.yaml"
  expect_out "$E1"
  unset SPECTRAL_RC

t "lint: Spectral is run with the project's ruleset, the text format, --quiet and --fail-severity error"
  mk_api flag; mk_q enforce off; results
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 0
  OUTPUT=$(cat "$LOG")
  expect_out "spectral lint --ruleset .spectral.yaml --format text --quiet --fail-severity error ./openapi.yaml"

t "lint: a document is found by its root field, whatever its name; node_modules is not read"
  mk_api flag; mk_q enforce off; results
  printf '{\n  "openapi": "3.0.1",\n  "info": {"title": "x", "version": "1"}\n}\n' > "$R/MyApi.json"
  mkdir -p "$R/node_modules/pkg"; printf 'openapi: 3.0.0\n' > "$R/node_modules/pkg/openapi.yaml"
  printf '{ "name": "app", "dependencies": { "swagger": "^0.7.5" } }\n' > "$R/package.json"
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 0
  expect_out "in 2 OpenAPI document(s)"
  OUTPUT=$(cat "$LOG")
  expect_out "./MyApi.json ./openapi.yaml"
  expect_no_out "node_modules"
  expect_no_out "package.json"

t "lint: a ruleset other than .spectral.yaml is passed by its own name (.spectral.json)"
  mk_api flag; mk_q enforce off; results
  git -C "$R" mv .spectral.yaml .spectral.json
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 0
  expect_out "ruleset .spectral.json"

# ---------------------------------------------------------------------------
# api-spec-lint.sh: fail closed
# ---------------------------------------------------------------------------

t "lint: no OpenAPI document reads not covered, never a pass"
  mk_api flag; mk_q enforce off; results
  git -C "$R" rm -q openapi.yaml
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 3
  expect_out "api-lint: not covered — no OpenAPI document in the repository"
  no_call

t "lint: no ruleset reads not covered: Sparkle never falls back to a ruleset of its own"
  mk_api flag; mk_q enforce off; results
  git -C "$R" rm -q .spectral.yaml
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 3
  expect_out "api-lint: not covered — no Spectral ruleset (.spectral.yaml) at the project root"
  no_call

t "lint: Spectral missing reads not covered, with the install line (real PATH, no stub)"
  mk_api flag; mk_q enforce off
  OUTPUT=$(PATH="$NOTOOL" bash "$LINT" --quality "$Q" --task "$T" "$R" 2>&1); STATUS=$?
  expect_exit 3
  expect_out "api-lint: not covered — spectral not found on PATH or in node_modules/.bin: npm install --save-dev @stoplight/spectral-cli@6.17.0"

t "lint: control — the project's node_modules/.bin/spectral is used when PATH has none"
  mk_api flag; mk_q enforce off; results
  mkdir -p "$R/node_modules/.bin"; cp "$STUB/spectral" "$R/node_modules/.bin/spectral"
  OUTPUT=$(PATH="$NOTOOL" bash "$LINT" --quality "$Q" --task "$T" "$R" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "api-lint: 0 error(s)"

t "lint: Spectral exit 2 (it could not run) reads not covered, with its error"
  mk_api flag; mk_q enforce off; results; SPECTRAL_RC=2 SPECTRAL_ERR="Ruleset must have rules or extends or overrides defined"; export SPECTRAL_RC SPECTRAL_ERR
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 3
  expect_out "api-lint: not covered — spectral could not lint (exit 2): Ruleset must have rules"
  unset SPECTRAL_RC SPECTRAL_ERR

t "lint: exit 1 with no error result disagrees with itself: not covered"
  mk_api flag; mk_q enforce off; results "$W1"; SPECTRAL_RC=1; export SPECTRAL_RC
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 3
  expect_out "api-lint: not covered — spectral exit 1 disagrees with its 0 error result(s)"
  unset SPECTRAL_RC

t "lint: exit 0 with an error result disagrees with itself: not covered, never a pass"
  mk_api flag; mk_q enforce off; results "$E1"
  run_lint --quality "$Q" --task "$T" "$R"
  expect_exit 3
  expect_out "api-lint: not covered — spectral exit 0 disagrees with its 1 error result(s)"

t "lint: no override flag"
  mk_api flag
  run_lint --force --task "$T" "$R"
  expect_exit 2

# ---------------------------------------------------------------------------
# api-breaking.sh
# ---------------------------------------------------------------------------

t "break: api-compatibility off is skipped, and oasdiff is never run"
  mk_api flag; mk_q enforce off
  printf '%s\n# changed\n' "$OAS" > "$R/openapi.yaml"
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 0
  last_is "api-break: skipped — api-compatibility is off in quality.md"
  no_call

t "break: a phase with no API surface is skipped"
  mk_api; mk_q off enforce
  write_file "$R" src/util.py "x = 1"
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 0
  expect_out "api-break: skipped — the phase touches no API surface"

t "break: no OpenAPI document changed since HEAD is skipped (a flagged task with an untouched document)"
  mk_api flag; mk_q off enforce
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 0
  expect_out "api-break: skipped — no OpenAPI document changed since HEAD (1 checked, 0 new"
  no_call

t "break: a new document has no earlier version to compare: skipped"
  mk_api flag; mk_q off enforce
  printf 'openapi: 3.1.0\ninfo: {title: y, version: "1"}\npaths: {}\n' > "$R/billing.yaml"
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 0
  expect_out "api-break: skipped — no OpenAPI document changed since HEAD (2 checked, 1 new"

t "break: a changed document with another name (api.yaml) is compared with no task flag, not skipped"
  mk_api; mk_q off enforce
  git -C "$R" mv openapi.yaml api.yaml && git -C "$R" commit -qm rename
  printf '%s\n# changed\n' "$OAS" > "$R/api.yaml"
  OASDIFF_OUT='1 changes: 1 error, 0 warning, 0 info'; export OASDIFF_OUT
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 1
  last_is "api-break: 1 breaking change(s), 0 warning(s) in 1 changed OpenAPI document(s)"
  unset OASDIFF_OUT

# A split document keeps its operations in files that carry no root field.
mk_split() {
  mk_api flag; mk_q off enforce
  mkdir -p "$R/paths"
  printf 'openapi: 3.0.3\ninfo:\n  title: Shop\n  version: "1"\npaths:\n  /v1/refunds:\n    $ref: "./paths/refunds.yaml"\n' > "$R/openapi.yaml"
  printf 'post:\n  responses:\n    "201":\n      description: created\n' > "$R/paths/refunds.yaml"
  git -C "$R" add -A && git -C "$R" commit -qm split
}

t "break: a changed file the document \$refs is not covered, never read as no document changed"
  mk_split
  printf '{}\n' > "$R/paths/refunds.yaml"
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 3
  expect_out "api-break: not covered — paths/refunds.yaml changed and openapi.yaml refers to it with \$ref"
  no_call

t "break: a changed JSON or YAML file no document refers to does not stop the skip"
  mk_split
  printf '{"name": "x"}\n' > "$R/package.json"
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 0
  expect_out "api-break: skipped — no OpenAPI document changed since HEAD"

t "break: a referenced file and its document both changed: the document is compared"
  mk_split
  printf '{}\n' > "$R/paths/refunds.yaml"
  printf '# changed\n' >> "$R/openapi.yaml"
  run_break --quality "$Q" --task "$T" "$R"
  OUTPUT=$(cat "$LOG")
  expect_out "oasdiff breaking HEAD:openapi.yaml openapi.yaml --format singleline"

t "break: a changed document is compared with HEAD's by its git revision; ERR is the reading, exit 1"
  mk_api; mk_q off enforce
  printf '%s\n# changed\n' "$OAS" > "$R/openapi.yaml"
  OASDIFF_OUT='3 changes: 2 error, 1 warning, 0 info
error, in API GET /v1/orders removed the success response with the status 200 [response-success-status-removed].

warning, in API GET /v1/orders deleted the description [x].'
  export OASDIFF_OUT
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 1
  last_is "api-break: 2 breaking change(s), 1 warning(s) in 1 changed OpenAPI document(s)"
  expect_out "openapi.yaml: 3 changes: 2 error, 1 warning, 0 info"
  expect_out "  error, in API GET /v1/orders removed"
  OUTPUT=$(cat "$LOG")
  expect_out "oasdiff breaking HEAD:openapi.yaml openapi.yaml --format singleline"
  unset OASDIFF_OUT

t "break: no breaking change is 0, exit 0"
  mk_api; mk_q off enforce
  printf '%s\n# changed\n' "$OAS" > "$R/openapi.yaml"
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 0
  last_is "api-break: 0 breaking change(s), 0 warning(s) in 1 changed OpenAPI document(s)"

t "break: a deleted document reads not covered: every operation it held is gone"
  mk_api flag; mk_q off enforce
  git -C "$R" rm -q openapi.yaml
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 3
  expect_out "api-break: not covered — openapi.yaml is in HEAD and gone from the phase"

t "break: oasdiff missing reads not covered, with the install line (real PATH, no stub)"
  mk_api; mk_q off enforce
  printf '%s\n# changed\n' "$OAS" > "$R/openapi.yaml"
  OUTPUT=$(PATH="$NOTOOL" bash "$BREAK" --quality "$Q" --task "$T" "$R" 2>&1); STATUS=$?
  expect_exit 3
  expect_out "api-break: not covered — oasdiff not found on PATH: go install github.com/oasdiff/oasdiff@v1.34.1"

t "break: oasdiff failing reads not covered"
  mk_api; mk_q off enforce
  printf '%s\n# changed\n' "$OAS" > "$R/openapi.yaml"
  OASDIFF_RC=1 OASDIFF_OUT="Error: failed to load base spec"; export OASDIFF_RC OASDIFF_OUT
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 3
  expect_out "api-break: not covered — oasdiff could not compare openapi.yaml (exit 1): Error: failed to load base spec"
  unset OASDIFF_RC OASDIFF_OUT

t "break: output with no count reads not covered, never 0"
  mk_api; mk_q off enforce
  printf '%s\n# changed\n' "$OAS" > "$R/openapi.yaml"
  OASDIFF_OUT="something else"; export OASDIFF_OUT
  run_break --quality "$Q" --task "$T" "$R"
  expect_exit 3
  expect_out "api-break: not covered — oasdiff gave no count for openapi.yaml: something else"
  unset OASDIFF_OUT

# ---------------------------------------------------------------------------
# The evidence lines (scripts/quality-evidence.sh runs both scripts itself)
# ---------------------------------------------------------------------------

run_qe() {
  OUTPUT=$(cd "$R" && PATH="$STUB:$PATH" bash "$QE" --quality "$Q" "$T" - 2>&1); STATUS=$?
  IL=$(grep 'interoperability |' "$T" | tr -d '\r')
  AL=$(grep 'api-compatibility |' "$T" | tr -d '\r')
}
expect_line() { # <got> <want>
  [ "$1" = "$2" ] && _ok || _no "evidence line" "want: $2
got:  $1
$OUTPUT"
}

t "evidence: Spectral errors are the interoperability reading, and fail against 0"
  mk_api flag; mk_q enforce enforce; results "$E1" "$E2"; SPECTRAL_RC=1; export SPECTRAL_RC
  run_qe
  expect_exit 0
  expect_line "$IL" '    - interoperability | enforce | scripts/api-spec-lint.sh | 2 | 0 | fail'
  expect_line "$AL" '    - api-compatibility | enforce | scripts/api-breaking.sh | - | 0 | skipped — no OpenAPI document changed since HEAD (1 checked, 0 new, with no earlier version to compare)'
  unset SPECTRAL_RC

t "evidence: control — no error passes"
  mk_api flag; mk_q enforce enforce; results "$W1"
  run_qe
  expect_line "$IL" '    - interoperability | enforce | scripts/api-spec-lint.sh | 0 | 0 | pass'

t "evidence: a breaking change is the api-compatibility reading, and fails"
  mk_api; mk_q advise enforce; results
  printf '%s\n# changed\n' "$OAS" > "$R/openapi.yaml"
  OASDIFF_OUT='1 changes: 1 error, 0 warning, 0 info'; export OASDIFF_OUT
  run_qe
  expect_line "$AL" '    - api-compatibility | enforce | scripts/api-breaking.sh | 1 | 0 | fail'
  expect_line "$IL" '    - interoperability | advise | scripts/api-spec-lint.sh | 0 | 0 | pass'
  unset OASDIFF_OUT

t "evidence: a tool missing is copied as not covered, never a pass"
  mk_api flag; mk_q enforce off
  OUTPUT=$(cd "$R" && PATH="$NOTOOL" bash "$QE" --quality "$Q" "$T" - 2>&1); STATUS=$?
  IL=$(grep 'interoperability |' "$T" | tr -d '\r')
  expect_line "$IL" '    - interoperability | enforce | scripts/api-spec-lint.sh | - | 0 | not covered — spectral not found on PATH or in node_modules/.bin: npm install --save-dev @stoplight/spectral-cli@6.17.0'

# ---------------------------------------------------------------------------
# The registry, the proposal, and the probe
# ---------------------------------------------------------------------------

t "propose: an API surface recommends api-compatibility, and interoperability once it has a ruleset"
  run_cmd bash "$TOPO" --propose api
  expect_exit 0
  expect_no_out "  - id: interoperability"
  expect_out "  #   interoperability — needs a Spectral ruleset (.spectral.yaml) first"
  expect_out "  - id: api-compatibility"
  run_cmd bash "$TOPO" --propose api --have interoperability
  expect_out "  - id: interoperability"

t "propose: control — a UI alone recommends neither"
  run_cmd bash "$TOPO" --propose ui
  expect_no_out "  - id: interoperability"
  expect_no_out "  - id: api-compatibility"

t "probe: scripts/lib/api-spec.sh finds OpenAPI documents with the probe's own pattern"
  # shellcheck source=../../scripts/lib/api-spec.sh
  lib_re=$(. "$LIB"; printf '%s' "$API_SPEC_OAS_ERE")
  # shellcheck disable=SC2154  # oas_re is set by the eval of the probe's own two lines
  probe_re=$(eval "$(grep -E '^oas_re=' "$PROBE")"; printf '%s' "$oas_re")
  if [ -n "$lib_re" ] && [ "$lib_re" = "$probe_re" ]; then _ok; else _no "the two patterns differ" "lib:   $lib_re
probe: $probe_re"; fi

t "lib: a YAML OpenAPI document saved with a byte-order mark is found, by the library and by the probe"
  R=$(mk_repo)
  printf '\xef\xbb\xbfopenapi: 3.0.3\ninfo: {title: x, version: "1"}\npaths: {}\n' > "$R/bom.yaml"
  printf 'name: x\n' > "$R/plain.yaml"
  git -C "$R" add -A && git -C "$R" commit -qm bom
  OUTPUT=$(. "$LIB"; api_spec_docs "$R")
  expect_out "bom.yaml"
  expect_no_out "plain.yaml"
  OUTPUT=$(. "$LIB"; api_spec_head_docs "$R")
  expect_out "bom.yaml"
  OUTPUT=$(cd "$R" && bash "$PROBE" 2>&1)
  expect_out "surface: api bom.yaml"

t "template: every Sparkle rule in the ruleset template is named in its header, and errors fail"
  OUTPUT=$(grep -oE '^  sparkle-[a-z0-9-]+:' "$TEMPLATE" | tr -d ' :' | sort -u)
  n=$(printf '%s\n' "$OUTPUT" | grep -c .)
  [ "$n" -ge 9 ] && _ok || _no "nine Sparkle rules" "$OUTPUT"
  hdr=$(sed -n '1,/^extends:/p' "$TEMPLATE")
  missing=$(printf '%s\n' "$OUTPUT" | while IFS= read -r r; do printf '%s\n' "$hdr" | grep -q "$r" || printf '%s ' "$r"; done)
  [ -z "$missing" ] && _ok || _no "rules the header does not name" "$missing"
  OUTPUT=$(cat "$TEMPLATE")
  expect_out 'extends: ["spectral:oas"]'

# ---------------------------------------------------------------------------
# The generated CI (scripts/quality-ci.sh)
# ---------------------------------------------------------------------------

# mk_ci -- R ready for quality-ci.sh: a metadata branch in sparkle-config.md.
mk_ci() {
  mk_api
  printf -- '---\nmetadata_branch: sparkle-meta\n---\n' > "$R/.sparkle/sparkle-config.md"
  git -C "$R" add -A && git -C "$R" commit -qm cfg
}
# shellcheck disable=SC2120  # no case passes an argument now; "$@" stays for one that needs a flag
run_ci() { [ -f "$R/.sparkle/profile.md" ] || write_commands_profile "$R" "npm test"; OUTPUT=$(cd "$R" && bash "$CI" --quality "$Q" --out wf "$@" 2>&1); STATUS=$?; WF=$(cat "$R/wf/sparkle-quality-per-pr.yml" 2>/dev/null); }
wf_has() { case "$WF" in *"$1"*) _ok ;; *) _no "the workflow has: $1" "$WF" ;; esac; }
wf_lacks() { case "$WF" in *"$1"*) _no "the workflow lacks: $1" "$WF" ;; *) _ok ;; esac; }

t "ci: both off writes no API step (the file is what it was before Phase 91)"
  mk_ci; mk_q off off
  run_ci
  expect_exit 0
  wf_lacks "api-spec-lint"
  wf_lacks "api-breaking"
  wf_lacks "setup-go"

t "ci: interoperability enforced runs Spectral, pinned, with the project's ruleset over each document"
  mk_ci; mk_q enforce off
  run_ci
  expect_exit 0
  wf_has "      - name: api-spec-lint
        run: |
          npx --yes --package=@stoplight/spectral-cli@6.17.0 -- spectral lint --ruleset .spectral.yaml --fail-severity error './openapi.yaml'"
  wf_lacks "continue-on-error"
  wf_lacks "api-breaking"

t "ci: advise adds continue-on-error, so the step reports and the job passes"
  mk_ci; mk_q advise off
  run_ci
  wf_has "      - name: api-spec-lint
        continue-on-error: true"

t "ci: api-compatibility enforced runs oasdiff against the base branch, failing on ERR"
  mk_ci; mk_q off enforce
  run_ci
  expect_exit 0
  wf_has "      - uses: $PIN_SETUP_GO"
  wf_has "          go install github.com/oasdiff/oasdiff@v1.34.1"
  wf_has 'git fetch --no-tags --depth=1 origin "+refs/heads/$BASE_REF:refs/remotes/origin/$BASE_REF"'
  wf_has "          for f in './openapi.yaml'; do"
  wf_has '"$bin/oasdiff" breaking "origin/$BASE_REF:${f#./}" "$f" --fail-on ERR || rc=1'
  wf_lacks "spectral"

t "ci: no ruleset writes a not-covered comment, never a step that passes"
  mk_ci; mk_q enforce off
  git -C "$R" rm -q .spectral.yaml
  run_ci
  expect_exit 0
  wf_has "      # api-spec-lint: not covered — no Spectral ruleset (.spectral.yaml) at the project root"
  wf_lacks "      - name: api-spec-lint"

t "ci: no OpenAPI document writes a not-covered comment for both"
  mk_ci; mk_q enforce enforce
  git -C "$R" rm -q openapi.yaml
  run_ci
  wf_has "      # api-spec-lint: not covered — no OpenAPI document in the repository"
  wf_has "      # api-breaking: not covered — no OpenAPI document in the repository"

t "ci: api — a document added after the file was written fails --check; control passes"
  mk_ci; mk_q enforce enforce
  run_ci
  OUTPUT=$(cd "$R" && bash "$CI" --check --quality "$Q" --out wf 2>&1); STATUS=$?
  expect_exit 0
  expect_out "VERDICT: PASS"
  printf 'openapi: 3.1.0\ninfo: {title: y, version: "1"}\npaths: {}\n' > "$R/billing.yaml"
  OUTPUT=$(cd "$R" && bash "$CI" --check --quality "$Q" --out wf 2>&1); STATUS=$?
  expect_exit 1
  expect_out "api      "

t "ci: api — the ruleset removed after the file was written fails --check"
  mk_ci; mk_q enforce off
  run_ci
  rm -f "$R/.spectral.yaml"
  OUTPUT=$(cd "$R" && bash "$CI" --check --quality "$Q" --out wf 2>&1); STATUS=$?
  expect_exit 1
  expect_out "api      "
