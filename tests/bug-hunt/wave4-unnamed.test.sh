#!/usr/bin/env bash
# Repro cases from wave 4 of the 2026-11-13 bug hunt, hunter E: scripts no earlier hunt named
# (the OpenAPI checks, the rule-frontmatter reader). Not fixed yet. Gated by bug_gate
# (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/wave4-unnamed

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
LINT="$ROOT/scripts/api-spec-lint.sh"
BREAK="$ROOT/scripts/api-breaking.sh"
INDEXER="$ROOT/scripts/rules-index.sh"
TEMPLATE="$ROOT/templates/spectral-template.yaml"

# Stubs for spectral and oasdiff, as tests/scripts/api-spec-lint.test.sh has them: each logs its
# arguments to $LOG; oasdiff prints OASDIFF_OUT.
STUB=$(mktemp -d "$TEST_TMP/stub.XXXXXX")
LOG="$TEST_TMP/calls.log"
cat > "$STUB/spectral" <<'EOF'
#!/usr/bin/env bash
printf 'spectral %s\n' "$*" >> "$LOG"
exit 0
EOF
cat > "$STUB/oasdiff" <<'EOF'
#!/usr/bin/env bash
printf 'oasdiff %s\n' "$*" >> "$LOG"
printf '%s\n' "${OASDIFF_OUT:-No breaking changes to report}"
exit 0
EOF
chmod +x "$STUB/spectral" "$STUB/oasdiff"
export LOG

# mk_q -- Q, a quality.md with interoperability and api-compatibility enforced.
mk_q() {
  Q=$(mktemp "$TEST_TMP/quality.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: interoperability\n    mode: enforce\n  - id: api-compatibility\n    mode: enforce\n```\n' > "$Q"
}
# mk_task [flag] -- T, a task file in R; with `flag` it says `REST API: Yes`.
mk_task() {
  mkdir -p "$R/.sparkle/tasks"
  T="$R/.sparkle/tasks/a.md"
  printf -- '---\nslug: a\n---\n# Task: a\n\n' > "$T"
  [ "${1:-}" != flag ] || printf 'REST API: Yes\n\n' >> "$T"
  printf -- '## Notes\n\nafter\n' >> "$T"
}
run_lint() { OUTPUT=$(PATH="$STUB:$PATH" bash "$LINT" "$@" 2>&1); STATUS=$?; }
run_break() { OUTPUT=$(PATH="$STUB:$PATH" bash "$BREAK" "$@" 2>&1); STATUS=$?; }
last_line() { printf '%s\n' "$OUTPUT" | grep . | tail -n 1; }
last_not_skipped() {
  local got; got=$(last_line)
  case "$got" in
    *": skipped"*) _no "a changed contract is never read as skipped" "got: $got
$OUTPUT" ;;
    *) _ok ;;
  esac
}

OAS_HEAD='openapi: 3.0.3
info:
  title: Shop
  version: "1"
paths:
  /v1/orders:
    get:
      responses:
        "200":
          description: ok
  /v1/refunds:
    post:
      responses:
        "201":
          description: created'
# The same document with /v1/refunds removed: a breaking change.
OAS_PHASE='openapi: 3.0.3
info:
  title: Shop
  version: "1"
paths:
  /v1/orders:
    get:
      responses:
        "200":
          description: ok'
BREAKING='1 changes: 1 error, 0 warning, 0 info'

# ---------------------------------------------------------------------------------------------
# Control (runs always): a changed document NAMED openapi.yaml, task not flagged, is compared.
# ---------------------------------------------------------------------------------------------
t "control: a changed openapi.yaml with no task flag is compared by oasdiff"
  R=$(mk_repo); mk_task; mk_q
  printf '%s\n' "$OAS_HEAD" > "$R/openapi.yaml"
  git -C "$R" add -A && git -C "$R" commit -qm api
  printf '%s\n' "$OAS_PHASE" > "$R/openapi.yaml"
  rm -f "$LOG"
  OASDIFF_OUT="$BREAKING" run_break --quality "$Q" --task "$T" "$R"
  expect_exit 1
t "control: its reading is the breaking change"
  expect_out "api-break: 1 breaking change(s), 0 warning(s) in 1 changed OpenAPI document(s)"

# ---------------------------------------------------------------------------------------------
# BUG-480  scripts/api-surface.sh (schema names only) as the gate in scripts/api-breaking.sh and
#          scripts/api-spec-lint.sh, "is this phase API work".
#
# Both scripts find OpenAPI documents by their root field, never by name (lib/api-spec.sh: "a
# name rule would miss" ASP.NET's MyApi.json). But before they look, they ask api-surface.sh,
# which knows a schema only by its base name (openapi*, swagger*, asyncapi*). A task with no
# `REST API: Yes` line (every spec-dropped fix, which never runs the spec stage) that changes
# api.yaml or MyApi.json is "not API work": the breaking change reads `skipped`, exit 0, and the
# document is never linted.
# ---------------------------------------------------------------------------------------------
t "BUG-480: a breaking change to api.yaml (no task flag) is compared, never skipped"
  if bug_gate "BUG-480"; then
    R=$(mk_repo); mk_task; mk_q
    printf '%s\n' "$OAS_HEAD" > "$R/api.yaml"
    git -C "$R" add -A && git -C "$R" commit -qm api
    printf '%s\n' "$OAS_PHASE" > "$R/api.yaml"
    rm -f "$LOG"
    OASDIFF_OUT="$BREAKING" run_break --quality "$Q" --task "$T" "$R"
    last_not_skipped
  fi
t "BUG-480: ... and its breaking change fails the reading (exit 1)"
  if bug_gate "BUG-480"; then
    expect_exit 1
  fi
t "BUG-480: a changed MyApi.json (an OpenAPI document by its root field) is linted, never skipped"
  if bug_gate "BUG-480"; then
    R=$(mk_repo); mk_task; mk_q
    cp "$TEMPLATE" "$R/.spectral.yaml"
    printf '{\n  "openapi": "3.0.1",\n  "info": {"title": "x", "version": "1"},\n  "paths": {}\n}\n' > "$R/MyApi.json"
    git -C "$R" add -A && git -C "$R" commit -qm api
    printf '{\n  "openapi": "3.0.1",\n  "info": {"title": "x", "version": "2"},\n  "paths": {}\n}\n' > "$R/MyApi.json"
    rm -f "$LOG"
    run_lint --quality "$Q" --task "$T" "$R"
    last_not_skipped
  fi

# ---------------------------------------------------------------------------------------------
# BUG-481  scripts/api-breaking.sh, the CHANGED list: only a file that is itself an OpenAPI
#          document (root field) counts as a changed contract.
#
# A split document (openapi.yaml whose paths are `$ref: ./paths/refunds.yaml`) keeps its
# operations in files that have no `openapi:` root field. A phase that edits only such a file
# changes the contract, but no OpenAPI document is in CHANGED, so the answer is `skipped — no
# OpenAPI document changed since HEAD`, exit 0, even on a task flagged `REST API: Yes`.
# ---------------------------------------------------------------------------------------------
t "BUG-481: a change to a file the OpenAPI document \$refs is never read as 'no document changed'"
  if bug_gate "BUG-481"; then
    R=$(mk_repo); mk_task flag; mk_q
    mkdir -p "$R/paths"
    printf 'openapi: 3.0.3\ninfo:\n  title: Shop\n  version: "1"\npaths:\n  /v1/refunds:\n    $ref: "./paths/refunds.yaml"\n' > "$R/openapi.yaml"
    printf 'post:\n  responses:\n    "201":\n      description: created\n' > "$R/paths/refunds.yaml"
    git -C "$R" add -A && git -C "$R" commit -qm api
    # The phase removes the operation: the path item is now empty.
    printf '{}\n' > "$R/paths/refunds.yaml"
    rm -f "$LOG"
    OASDIFF_OUT="$BREAKING" run_break --quality "$Q" --task "$T" "$R"
    last_not_skipped
  fi

# ---------------------------------------------------------------------------------------------
# Control (runs always): a block list of globs is indexed.
# ---------------------------------------------------------------------------------------------
# mk_rule <frontmatter body> -- S, a .sparkle root holding one human rule agent-rules/r.md.
mk_rule() {
  S=$(mktemp -d "$TEST_TMP/sparkle.XXXXXX")
  mkdir -p "$S/agent-rules"
  printf -- '---\nname: R\n%s\npriority: high\n---\n\n# R\n\n- Use strict mode.\n' "$1" > "$S/agent-rules/r.md"
}
t "control: a block list of globs is indexed"
  mk_rule $'globs:\n  - "*.ts"\n  - "*.tsx"'
  run_cmd bash "$INDEXER" "$S"
  expect_exit 0
t "control: ... with a row for *.tsx"
  OUTPUT=$(cat "$S/agent-rules-index.md")
  expect_out '| `*.tsx` | [r.md](agent-rules/r.md) | high |'

# ---------------------------------------------------------------------------------------------
# BUG-482  scripts/lib/rule-frontmatter.sh fm_list.
#
# Two valid YAML list shapes lose their items: a comment line inside a block list ends the block
# (`inblock && /^[[:space:]]*-/` is the only line that continues it), and a flow list written
# over several lines reads only its first line (`[`). The rule is indexed with no glob, so no task
# ever selects it; for a hand-written rule the only sign is one warning line in the index.
# ---------------------------------------------------------------------------------------------
t "BUG-482: a comment line inside a block list of globs does not drop the items after it"
  if bug_gate "BUG-482"; then
    mk_rule $'globs:\n  # TypeScript\n  - "*.ts"\n  - "*.tsx"'
    run_cmd bash "$INDEXER" "$S"
    OUTPUT=$(cat "$S/agent-rules-index.md")
    expect_out '| `*.tsx` | [r.md](agent-rules/r.md) | high |'
  fi
t "BUG-482: a flow list of globs written over several lines is read in full"
  if bug_gate "BUG-482"; then
    mk_rule $'globs: [\n  "*.ts",\n  "*.tsx"\n]'
    run_cmd bash "$INDEXER" "$S"
    OUTPUT=$(cat "$S/agent-rules-index.md")
    expect_out '| `*.tsx` | [r.md](agent-rules/r.md) | high |'
  fi

# ---------------------------------------------------------------------------------------------
# BUG-483  scripts/lib/rule-frontmatter.sh FM_AWK splitflow: `prev` is never assigned.
#
# splitflow copies uncomment's quote rule, "a quote opens only where an item starts"
# (index(" \t[,{", prev)), but never sets prev, and it is not a local, so it is always "". What
# index(s, "") returns differs by awk: gawk (Git Bash here) returns 1, so ANY ' or " opens a quote,
# and `[don't-panic, auth]` is read as one item `don't-panic, auth`. An awk that returns 0 never
# opens a quote, so `["auth, sessions", db]` splits inside the quotes. Each case below is red on
# one of the two; both pass once splitflow tracks prev as uncomment does.
# ---------------------------------------------------------------------------------------------
FMLIB="$ROOT/scripts/lib/rule-frontmatter.sh"
t "BUG-483: an apostrophe inside an unquoted flow item opens no quote (two items)"
  if bug_gate "BUG-483"; then
    run_cmd bash -c '. "$1"; fm_list "topics: [don'"'"'t-panic, auth]" topics' _ "$FMLIB"
    expect_out "auth"
    [ "$(printf '%s\n' "$OUTPUT" | grep -c .)" = 2 ] && _ok || _no "two items" "got:
$OUTPUT"
  fi
t "BUG-483: a comma inside a quoted flow item does not split it (two items)"
  if bug_gate "BUG-483"; then
    run_cmd bash -c '. "$1"; fm_list "topics: [\"auth, sessions\", db]" topics' _ "$FMLIB"
    expect_out "auth, sessions"
  fi
