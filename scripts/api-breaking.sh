#!/usr/bin/env bash
# api-compatibility's reading: breaking changes between HEAD's OpenAPI documents and the
# phase's, found by oasdiff (ROADMAP.md Phase 91; docs/quality-programme-design.md § API design conformance).
#
# oasdiff (https://github.com/oasdiff/oasdiff, Apache-2.0) compares two OpenAPI documents.
# `oasdiff breaking <base> <revision>` reports the changes at level ERR ("definite breaking
# changes which should be avoided") and WARN ("potential breaking changes"); a base may be a
# git revision, `<ref>:<path>`, when it runs inside the repository
# (https://github.com/oasdiff/oasdiff/blob/main/docs/BREAKING-CHANGES.md,
# https://github.com/oasdiff/oasdiff/blob/main/docs/GIT-REVISION.md). With --format singleline
# its first line is `<n> changes: <e> error, <w> warning, <i> info`, and with no change it says
# so in one sentence (formatters/format_singleline.go and its test). Without --fail-on it exits
# 0 whatever it found, so any other exit is a run that failed. The reading is the ERR count.
#
# The phase's documents are compared with HEAD's, the commit the phase started from, so each
# phase answers for its own change. The generated CI compares the pull request with its base
# branch (scripts/quality-ci.sh).
#
# Whether there is anything to compare is decided here, from facts:
#   api-compatibility off or n/a   `skipped — api-compatibility is <mode> in quality.md`
#   scripts/api-surface.sh no      `skipped — the phase touches no API surface (...)`
#   no OpenAPI document changed    `skipped — no OpenAPI document changed since HEAD (...)`;
#                                  a new document has no earlier version, so it counts here
# Fail closed: no OpenAPI document at all, a document HEAD has that the phase deleted (every
# operation in it is gone, and oasdiff has nothing to compare with), no `oasdiff` on PATH, a
# failed run, or output with no count in it is `not covered — <why>`, never a pass.
#
# Usage:
#   api-breaking.sh [--quality <quality.md>] --task <task-file> <checkout>
#       Build's verifier (build-verifier-agent, its `api-break:` line) and the Sparkle-files update
#       (scripts/quality-evidence.sh), the same run both times.
#
# The last line is the answer:
#   api-break: <E> breaking change(s), <W> warning(s) in <C> changed OpenAPI document(s)
#   api-break: skipped — <why>
#   api-break: not covered — <why>
# What oasdiff reported for each document is printed above it.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = no breaking change (or skipped), 1 = breaking changes, 2 = usage/error, 3 = not covered.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/api-spec.sh
. "$SCRIPT_DIR/lib/api-spec.sh"

die() { printf 'api-breaking: %s\n' "$1" >&2; exit 2; }
answer() { printf 'api-break: %s\n' "$2"; exit "$1"; }
uncovered() { answer 3 "not covered — $1"; }

USAGE="usage: api-breaking.sh [--quality <quality.md>] --task <task-file> <checkout>"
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
git -C "$ROOT" rev-parse --verify -q HEAD > /dev/null || die "$ROOT has no HEAD commit"

# --- is api-compatibility on --------------------------------------------------------------
mode=$(api_spec_mode api-compatibility "$QUALITY") \
  || die "scripts/quality-topology-check.sh refused the topology: $API_SPEC_ERR"
case "$mode" in
  enforce|advise) ;;
  *) answer 0 "skipped — api-compatibility is $mode in quality.md" ;;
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

# --- which documents changed --------------------------------------------------------------
declare -A NOW=()
DOCS=() GONE=() CHANGED=() NEW=0
while IFS= read -r f; do [ -n "$f" ] && { DOCS+=("$f"); NOW[$f]=1; }; done < <(api_spec_docs "$ROOT")
while IFS= read -r f; do
  [ -n "$f" ] && [ -z "${NOW[$f]+x}" ] && GONE+=("$f")
done < <(api_spec_head_docs "$ROOT")
[ "${#DOCS[@]}" -gt 0 ] || [ "${#GONE[@]}" -gt 0 ] \
  || uncovered "no OpenAPI document in the repository, so there is no contract to compare (context/api-rest-requirements.md § OpenAPI documents per stack)"
[ "${#GONE[@]}" -eq 0 ] \
  || uncovered "${GONE[*]} is in HEAD and gone from the phase: every operation it described was removed, and oasdiff has no second document to compare"
for f in "${DOCS[@]}"; do
  if ! git -C "$ROOT" cat-file -e "HEAD:$f" 2>/dev/null; then NEW=$((NEW + 1))
  elif ! git -C "$ROOT" diff --quiet HEAD -- "$f" 2>/dev/null; then CHANGED+=("$f")
  fi
done
# BUG-481: a split document keeps its operations in files that carry no root field. A changed
# file some document `$ref`s changes the contract, and oasdiff is not shown it here, so the
# answer is not covered, never "no document changed". A document that is itself in CHANGED is
# compared as a whole.
declare -A IS_CHANGED=() IS_DOC=()
for f in "${CHANGED[@]+"${CHANGED[@]}"}"; do IS_CHANGED[$f]=1; done
for f in "${DOCS[@]}"; do IS_DOC[$f]=1; done
for f in "${FILES[@]+"${FILES[@]}"}"; do
  api_spec_candidate "$f" && [ -f "$ROOT/$f" ] && [ -z "${IS_DOC[$f]+x}" ] || continue
  for d in "${DOCS[@]}"; do
    [ -z "${IS_CHANGED[$d]+x}" ] || continue
    if grep -F '$ref' "$ROOT/$d" 2>/dev/null | grep -qF -- "${f##*/}"; then
      uncovered "$f changed and $d refers to it with \$ref: compare the bundled document, since oasdiff is not shown this file"
    fi
  done
done
[ "${#CHANGED[@]}" -gt 0 ] \
  || answer 0 "skipped — no OpenAPI document changed since HEAD (${#DOCS[@]} checked, $NEW new, with no earlier version to compare)"

command -v oasdiff > /dev/null 2>&1 \
  || uncovered "oasdiff not found on PATH: go install $API_SPEC_OASDIFF_MOD (or https://github.com/oasdiff/oasdiff#installation)"

# --- the run, one document at a time ------------------------------------------------------
E=0 W=0
for f in "${CHANGED[@]}"; do
  out=$(cd "$ROOT" && oasdiff breaking "HEAD:$f" "$f" --format singleline 2>&1 < /dev/null); rc=$?
  out=$(printf '%s\n' "$out" | tr -d '\r')
  first=$(printf '%s\n' "$out" | grep . | head -n 1)
  [ "$rc" -eq 0 ] || uncovered "oasdiff could not compare $f (exit $rc): ${first:-no output}"
  if [[ "$first" =~ ^[0-9]+\ changes:\ ([0-9]+)\ error,\ ([0-9]+)\ warning ]]; then
    e="${BASH_REMATCH[1]}" w="${BASH_REMATCH[2]}"
  elif [[ "$first" == "No breaking changes to report"* || "$first" == "No changes detected"* || "$first" == "No changes to report"* ]]; then
    e=0 w=0
  else
    uncovered "oasdiff gave no count for $f: ${first:-no output}"
  fi
  E=$((E + e)) W=$((W + w))
  printf '%s: %s\n' "$f" "$first"
  printf '%s\n' "$out" | sed -n '2,$p' | grep -E '^(error|warning),' | sed 's/^/  /'
done
rc=0; [ "$E" -eq 0 ] || rc=1
answer "$rc" "$E breaking change(s), $W warning(s) in ${#CHANGED[@]} changed OpenAPI document(s)"
