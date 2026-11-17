#!/usr/bin/env bash
# interoperability's reading: the project's OpenAPI documents linted by Spectral against the
# project's own ruleset (ROADMAP.md Phase 91; docs/quality-programme-design.md § API design conformance).
#
# Spectral is the OpenAPI linter: rules are YAML, `extends: spectral:oas` pulls in its built-in
# OpenAPI rules, and a project adds its own (https://github.com/stoplightio/spectral/blob/develop/docs/guides/4-custom-rulesets.md).
# The ruleset is the project's .spectral.yaml (or .yml, .json, .js), which /sparkle:ignite
# writes from templates/spectral-template.yaml: it lives in the project, so the same lint runs
# in the generated CI and on a laptop with no Sparkle installed. Sparkle passes it with
# --ruleset; it never falls back to a ruleset of its own.
#
# The run, from the project root (https://github.com/stoplightio/spectral/blob/develop/docs/guides/2-cli.md):
#   spectral lint --ruleset <ruleset> --format text --quiet --fail-severity error <doc>...
# The text format prints one result per line, `<file>:<line>:<col> <severity> <rule> "<message>"`,
# with severity error, warning, information or hint (packages/formatters/src/text.ts and
# utils/getSeverityName.ts in the Spectral repo). --quiet drops the "No results" line. Spectral
# exits 1 when a result is at --fail-severity or above, 0 when none is, and 2 when it could not
# run (packages/cli/src/commands/lint.ts). The reading is the count of `error` results; a
# warning is printed and counted, never read as a failure. Which rule is an error is the
# ruleset's choice, so the project decides what blocks (inside the ruleset;
# the dimension's mode decides whether a failed reading blocks the phase).
#
# Whether the phase is API work is decided here, from facts, never by a model:
#   interoperability off or n/a   `skipped — interoperability is <mode> in quality.md`
#   scripts/api-surface.sh no     `skipped — the phase touches no API surface (...)`
#   scripts/api-surface.sh yes    every OpenAPI document in the repository is linted, changed or
#                                 not: a task flagged `REST API: Yes` is API work even when its
#                                 diff has no spec in it
# Fail closed: no OpenAPI document, no ruleset, no `spectral` (on PATH, or the project's
# node_modules/.bin), a Spectral run that could not finish, or an exit code that disagrees with
# its own results is `not covered — <why>`, never a pass.
#
# Usage:
#   api-spec-lint.sh [--quality <quality.md>] --task <task-file> <checkout>
#       Build's verifier (build-verifier-agent, its `api-lint:` line) and the Sparkle-files update
#       (scripts/quality-evidence.sh), the same run both times: nothing is kept between them.
#
# The last line is the answer:
#   api-lint: <N> error(s), <W> warning(s) in <D> OpenAPI document(s), ruleset <file>
#   api-lint: skipped — <why>
#   api-lint: not covered — <why>
# The Spectral results, when there are any, are printed above it.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = no error (or skipped), 1 = errors found, 2 = usage/error, 3 = not covered.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/api-spec.sh
. "$SCRIPT_DIR/lib/api-spec.sh"

die() { printf 'api-spec-lint: %s\n' "$1" >&2; exit 2; }
answer() { printf 'api-lint: %s\n' "$2"; exit "$1"; }
uncovered() { answer 3 "not covered — $1"; }

USAGE="usage: api-spec-lint.sh [--quality <quality.md>] --task <task-file> <checkout>"
QUALITY="" TASK="" ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --quality) [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --task) [ $# -ge 2 ] && [ -n "$2" ] || die "--task takes the task file"; TASK="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — $USAGE" ;;
    *) [ -z "$ROOT" ] || die "one checkout only — $USAGE"; ROOT="$1"; shift ;;
  esac
done
[ -n "$TASK" ] && [ -n "$ROOT" ] || die "$USAGE"
[ -z "$QUALITY" ] || [ -f "$QUALITY" ] || die "not found: $QUALITY"
[ -d "$ROOT" ] || die "checkout not found: $ROOT"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git checkout: $ROOT"

# --- is interoperability on ---------------------------------------------------------------
mode=$(api_spec_mode interoperability "$QUALITY") \
  || die "scripts/quality-topology-check.sh refused the topology: $API_SPEC_ERR"
case "$mode" in
  enforce|advise) ;;
  *) answer 0 "skipped — interoperability is $mode in quality.md" ;;
esac

# --- is this phase API work ---------------------------------------------------------------
FILES=()
while IFS= read -r -d '' f; do
  [ -n "$f" ] && FILES+=("$f")
done < <(api_spec_changed "$ROOT")
surf=$(bash "$SCRIPT_DIR/api-surface.sh" --task "$TASK" --root "$ROOT" "${FILES[@]+"${FILES[@]}"}" 2>&1 < /dev/null); src=$?
surf=$(printf '%s\n' "$surf" | head -n 1 | tr -d '\r')
case "$src" in
  0) ;;
  1) answer 0 "skipped — the phase touches no API surface (${surf#api-surface: no — })" ;;
  *) uncovered "scripts/api-surface.sh could not answer (exit $src): ${surf:-no output}" ;;
esac

# --- what to lint, with what --------------------------------------------------------------
DOCS=()
while IFS= read -r f; do [ -n "$f" ] && DOCS+=("$f"); done < <(api_spec_docs "$ROOT")
[ "${#DOCS[@]}" -gt 0 ] \
  || uncovered "no OpenAPI document in the repository (a JSON or YAML file whose root field is openapi: 3.x or swagger: \"2.0\"): commit the API's document, or generate it at build time (context/api-rest-requirements.md § OpenAPI documents per stack)"
RULESET=$(api_spec_ruleset "$ROOT") \
  || uncovered "no Spectral ruleset (.spectral.yaml) at the project root: /sparkle:ignite writes one from templates/spectral-template.yaml"

SPECTRAL=""
if command -v spectral > /dev/null 2>&1; then SPECTRAL=spectral
elif [ -f "$ROOT/node_modules/.bin/spectral" ]; then SPECTRAL="$ROOT/node_modules/.bin/spectral"
fi
[ -n "$SPECTRAL" ] \
  || uncovered "spectral not found on PATH or in node_modules/.bin: npm install --save-dev $API_SPEC_SPECTRAL_PKG"

# --- the run ------------------------------------------------------------------------------
ARGS=()
for f in "${DOCS[@]}"; do ARGS+=("./$f"); done
err=$(mktemp "${TMPDIR:-/tmp}/api-lint-err.XXXXXX") || die "cannot make a temp file"
trap 'rm -f "$err"' EXIT
out=$(cd "$ROOT" && "$SPECTRAL" lint --ruleset "$RULESET" --format text --quiet --fail-severity error "${ARGS[@]}" 2> "$err" < /dev/null); rc=$?
out=$(printf '%s\n' "$out" | tr -d '\r')

if [ "$rc" -ne 0 ] && [ "$rc" -ne 1 ]; then
  last=$(tr -d '\r' < "$err" | grep . | tail -n 1)
  [ -n "$last" ] || last=$(printf '%s\n' "$out" | grep . | tail -n 1)
  uncovered "spectral could not lint (exit $rc): ${last:-no output}"
fi
n_err=$(printf '%s\n' "$out" | grep -cE '^.+:[0-9]+:[0-9]+ error ')
n_warn=$(printf '%s\n' "$out" | grep -cE '^.+:[0-9]+:[0-9]+ warning ')
if { [ "$rc" -eq 1 ] && [ "$n_err" -eq 0 ]; } || { [ "$rc" -eq 0 ] && [ "$n_err" -ne 0 ]; }; then
  uncovered "spectral exit $rc disagrees with its $n_err error result(s)"
fi
printf '%s\n' "$out" | grep -E '^.+:[0-9]+:[0-9]+ [a-z]+ ' || true
answer "$rc" "$n_err error(s), $n_warn warning(s) in ${#DOCS[@]} OpenAPI document(s), ruleset $RULESET"
