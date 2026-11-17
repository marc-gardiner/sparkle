#!/usr/bin/env bash
# Which attack techniques the adversarial verifier runs on a phase
# (ROADMAP.md Phase 87 Wave 1a; docs/quality-programme-design.md
# § The adversarial record's open decisions).
#
# A fact about the diff and the task file, not the agent's call: the session that dispatches
# build-adversarial-verifier-agent runs this first and pastes the result into the
# prompt as TECHNIQUES (context/build-steps/adversarial-verification.md).
# The agent reads the list; it never decides it.
#
#   mutation, edge-case   always
#   fault-injection       a changed production line carries an error-handling
#                         keyword (try/catch/except/raise/throw, retry, backoff,
#                         timeout, fallback, circuit breaker, `err != nil`, ...)
#   contract              the task crosses a service boundary: a changed production
#                         file is a client, adapter or gateway module (by its file
#                         name, or a clients/ adapters/ gateways/ folder; a bare
#                         client/ folder is a web front end, so it does not count)
#                         or an interface schema (openapi*, swagger*, asyncapi*,
#                         .proto, .graphql, or a JSON or YAML file whose first 4 KB carry
#                         the OpenAPI root field, whatever its name); or the task file flags `REST API: Yes`
#                         / `GraphQL API: Yes`, or names OpenAPI, Swagger, AsyncAPI,
#                         gRPC, protobuf, a webhook, or an external or third-party
#                         API, service or system
#   characterization      the task file's Work Item Type is exactly `Technology`:
#                         a swap of what the code is built on, which must not change
#                         what it does. Phase 60 adds that value; until it does, no
#                         task that passes scripts/taxonomy-lint.sh carries it, so
#                         this never fires
#
# "Changed" is everything between <base-ref> and the working tree: committed,
# uncommitted and untracked, added lines and removed ones. Build's adversarial check runs
# before the phase commit, and a task that drops `spec` commits nothing before its quality
# steps, so a diff of commits alone would see neither.
# "Production" leaves out test files and prose (.md .txt .rst ...): a test that
# expects an exception, or a README that says "retries", adds no seam to attack.
# The task file is read down to its `## Trust Ledger` (or `## Guard & Recovery Log`): below that is the record of earlier runs, including
# this script's own why: lines, which must not decide the next run.
#
# It is a keyword heuristic, deliberately (Phase 87 Wave 0 D1). So every decision is
# printed with its reason, fired or not, and the session copies those lines into the
# phase's Trust Ledger, where a wrong call is visible and can be corrected.
#
# Usage: adversarial-techniques.sh <repo> <base-ref> <task-file>
# Output:
#   TECHNIQUES: mutation, edge-case[, fault-injection][, contract][, characterization]
#   why: mutation, edge-case: always
#   why: fault-injection: <file> ("<keyword>": <line>)[; ...][; and N more file(s)]
#     or  why: fault-injection: not run — no changed production line handles an error
#   why: contract: [task file ("<words>": <line>); ]<file> (<what it is>)[; ...][; and N more]
#     or  why: contract: not run — <the reason>
#   why: characterization: task file (Work Item Type: Technology)
#     or  why: characterization: not run — Technology work-item type does not exist yet (Phase 60)
# Exit 0 = resolved, 2 = usage/error. No flags.

set -uo pipefail

die() { printf 'adversarial-techniques: %s\n' "$1" >&2; exit 2; }

# The API flag and the interface-schema names, shared with scripts/api-surface.sh.
# shellcheck source=lib/api-patterns.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/api-patterns.sh"
# shellcheck source=lib/api-spec.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/api-spec.sh"

case "${1:-}" in
  -*) die "unknown flag '$1' — this script has no flags" ;;
esac
[ $# -eq 3 ] || die "usage: adversarial-techniques.sh <repo> <base-ref> <task-file>"
REPO=$1
BASE=$2
TASK=$3
git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1 || die "not a git repository: $REPO"
git -C "$REPO" rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || die "base ref not found: $BASE"
[ -f "$TASK" ] || die "task file not found: $TASK"

# Read at the top level, so a failed git call stops the script rather than looking
# like a diff with nothing in it. The a/ and b/ prefixes are pinned, like the colour and the
# external diff: the walker below drops two characters from each path, and a repo setting
# diff.noprefix or diff.srcPrefix/dstPrefix would otherwise turn clients/x.py into ients/x.py (BUG-151).
DIFF=$(git -C "$REPO" -c core.quotePath=false diff --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ --no-renames -U0 "$BASE" --) \
  || die "git diff failed against $BASE"
UNTRACKED=$(git -C "$REPO" -c core.quotePath=false ls-files --others --exclude-standard) \
  || die "git ls-files failed"

# Every changed line as "<path><TAB><line>". The awk walks the diff's own structure:
# a file's header runs from `diff --git` to its first `@@`, and only lines after
# that are content — so a removed line reading `--x` or an added `++i` is content,
# and a hunk header's function context (`@@ ... @@ def retry_fetch():`) is not.

changed_lines() {
  printf '%s\n' "$DIFF" \
    | awk '
        /^diff --git / { header = 1; path = ""; next }
        header && /^\+\+\+ / { p = substr($0, 5); sub(/\t$/, "", p); if (p != "/dev/null") path = substr(p, 3); next }
        header && /^--- / { p = substr($0, 5); sub(/\t$/, "", p); if (path == "" && p != "/dev/null") path = substr(p, 3); next }
        /^@@/ { header = 0; next }
        !header && path != "" && /^[-+]/ { print path "\t" substr($0, 2) }
      '
  local f
  while IFS= read -r f; do
    [ -n "$f" ] && [ -f "$REPO/$f" ] || continue
    grep -Iq . "$REPO/$f" 2>/dev/null || continue   # binary or empty
    awk -v p="$f" '{ print p "\t" $0 }' "$REPO/$f"
  done <<< "$UNTRACKED"
}

# The changed production lines, which both triggers below read.
PROD=$(changed_lines | awk -F '\t' '
  function production(p,   b) {
    if (p ~ /\.(md|markdown|rst|txt|adoc)$/) return 0
    if (p ~ /(^|\/)(test|tests|__tests__|spec|specs)\//) return 0
    b = p; sub(/.*\//, "", b)
    if (b ~ /^test_/ || b ~ /_test\.[^.]+$/ || b ~ /\.(test|spec)\./) return 0
    return 1
  }
  production($1)')

# The match. mawk (Ubuntu's awk) has no \b or \y, so a short keyword's word
# boundary is spelled out as "not a letter, digit or underscore" — `entry` and
# `country` do not hold a `try`. The longer keywords match anywhere in a word, so
# `withRetry` and `requestTimeout` do.
FIRED=$(printf '%s\n' "$PROD" | awk -F '\t' '
  BEGIN {
    W = "(^|[^a-z0-9_])(try|catch|except|finally|raise|throws?|rescue|recover)([^a-z0-9_]|$)"
    L = "retr(y|ies|ying)|backoff|timeout|timed_?out|fallback|circuit_?breaker|on_?error|err != nil"
  }
  {
    path = $1; line = substr($0, length($1) + 2); sub(/\r$/, "", line)
    if (path == "" || path in seen) next
    low = tolower(line)
    if (match(low, W) || match(low, L)) {
      kw = substr(low, RSTART, RLENGTH); gsub(/^[^a-z]+|[^a-z]+$/, "", kw)
      gsub(/^[ \t]+|[ \t]+$/, "", line)
      if (length(line) > 60) line = substr(line, 1, 57) "..."
      seen[path] = 1; n++
      if (n <= 3) out = out (out == "" ? "" : "; ") path " (\"" kw "\": " line ")"
    }
  }
  END {
    if (n > 3) out = out "; and " (n - 3) " more file(s)"
    print out
  }')

# Contract, from the task file: its first line that names a service boundary.
# `REST API: Yes` / `GraphQL API: Yes` is the flag the spec stage writes
# (context/stages/spec.md § API analysis), API_FLAG_ERE in scripts/lib/api-patterns.sh.
TASK_HIT=$(awk -v flag="$API_FLAG_ERE" '
  BEGIN {
    B = "(^|[^a-z0-9_])"; E = "([^a-z0-9_]|$)"
    YES = B flag E
    NAMED = B "(openapi|swagger|asyncapi|grpc|protobuf|webhooks?)" E
    OUTSIDE = B "(external|third[- ]party) (apis?|services?|systems?)" E
  }
  { line = $0; sub(/\r$/, "", line); low = tolower(line) }
  low ~ /^## (trust ledger|guard & recovery log)/ { exit }
  match(low, YES) || match(low, NAMED) || match(low, OUTSIDE) {
    kw = substr(low, RSTART, RLENGTH); gsub(/^[^a-z]+|[^a-z]+$/, "", kw)
    gsub(/^[ \t]+|[ \t]+$/, "", line)
    if (length(line) > 60) line = substr(line, 1, 57) "..."
    print "task file (\"" kw "\": " line ")"
    exit
  }' "$TASK") || die "could not read task file: $TASK"

# BUG-480: an OpenAPI document is known by its root field as well as its name (api.yaml, or
# MyApi.json from ASP.NET Core), the way scripts/api-surface.sh reads it, through the same
# scripts/lib/api-spec.sh helpers. SCHEMA_DOCS lists the changed production files that carry it.
SCHEMA_DOCS=$(printf '%s\n' "$PROD" | cut -f1 | sort -u | while IFS= read -r f; do
  [ -n "$f" ] || continue
  api_spec_candidate "$f" && [ -f "$REPO/$f" ] && api_spec_is_doc "$REPO/$f" && printf '%s\n' "$f"
done)

# Contract, from the diff: each changed production file that is a client, adapter
# or gateway module, or an interface schema. Matched on the lowercased path.
CONTRACT=$( { [ -z "$TASK_HIT" ] || printf '%s\n' "$TASK_HIT"
  printf '%s\n' "$PROD" | cut -f1 | SCHEMA_DOCS="$SCHEMA_DOCS" awk -v schema="$API_SCHEMA_ERE" '
    BEGIN { ndoc = split(ENVIRON["SCHEMA_DOCS"], docarr, "\n"); for (k = 1; k <= ndoc; k++) if (docarr[k] != "") isdoc[docarr[k]] = 1 }
    $0 == "" || seen[$0]++ { next }
    {
      p = tolower($0); b = p; sub(/.*\//, "", b)
      if (b ~ schema || ($0 in isdoc)) {
        print $0 " (interface schema)"
      } else if (match(b, /client|adapter|gateway/)) {
        print $0 " (" substr(b, RSTART, RLENGTH) " module)"
      } else if (match(p, /(^|\/)(clients|adapters?|gateways?)\//)) {
        d = substr(p, RSTART, RLENGTH); gsub(/\//, "", d)
        print $0 " (" d "/ directory)"
      }
    }'
} | awk '
  { n++; if (n <= 3) out = out (out == "" ? "" : "; ") $0 }
  END { if (n > 3) out = out "; and " (n - 3) " more"; print out }')

# Characterization, from the task file's first `Work Item Type:` field (bold or not,
# as scripts/taxonomy-lint.sh reads it), matched exactly, as taxonomy-lint's work-item-type check does.
CHAR_HIT=$(awk '
  { line = $0; sub(/\r$/, "", line) }
  tolower(line) ~ /^## (trust ledger|guard & recovery log)/ { exit }
  match(line, /^(\*\*Work Item Type\*\*|Work Item Type):/) {
    v = substr(line, RLENGTH + 1); gsub(/^[ \t]+|[ \t]+$/, "", v)
    if (v == "Technology") print "task file (Work Item Type: Technology)"
    exit
  }' "$TASK") || die "could not read task file: $TASK"

TECH='mutation, edge-case'
if [ -n "$FIRED" ]; then
  TECH="$TECH, fault-injection"
  WHY_FI="why: fault-injection: $FIRED"
else
  WHY_FI='why: fault-injection: not run — no changed production line handles an error'
fi
if [ -n "$CONTRACT" ]; then
  TECH="$TECH, contract"
  WHY_CT="why: contract: $CONTRACT"
else
  WHY_CT='why: contract: not run — the task file names no service boundary, and no changed production file is a client, adapter, gateway or interface schema'
fi
if [ -n "$CHAR_HIT" ]; then
  TECH="$TECH, characterization"
  WHY_CH="why: characterization: $CHAR_HIT"
else
  # When Phase 60 makes Technology a legal value, say the task's type here instead;
  # tests/scripts/adversarial-techniques.test.sh goes red until this line changes.
  WHY_CH='why: characterization: not run — Technology work-item type does not exist yet (Phase 60)'
fi
printf 'TECHNIQUES: %s\n' "$TECH"
printf 'why: mutation, edge-case: always\n'
printf '%s\n' "$WHY_FI" "$WHY_CT" "$WHY_CH"
exit 0
