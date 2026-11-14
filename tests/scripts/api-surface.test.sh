#!/usr/bin/env bash
# Tests for scripts/api-surface.sh (ROADMAP.md Phase 87, Wave 2 item 6b) -- does this phase touch
# an API surface, so scripts/quality-lenses.sh loads the api-security lens?
#
# The property worth pinning: the answer is a fact about the task file's `REST API: Yes` /
# `GraphQL API: Yes` flag or a changed file's name (an interface schema), it fails closed when
# the task file cannot be read, and every answer, yes or no, prints why. Each signal has a case
# that fires and a near-miss that must not.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

GUARD="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/api-surface.sh"

# task <body> -- a task file. Sets TF.
task() {
  TF="$TEST_TMP/task-$RANDOM$RANDOM.md"
  printf '# Task: t\n\n%s\n' "$1" > "$TF"
}

# --- usage -----------------------------------------------------------------

t "usage: no task file and no changed files exits 2"
  run_guard
  expect_exit 2
  expect_out "usage"

t "usage: an unknown flag exits 2, there are no override flags"
  run_guard --force
  expect_exit 2

t "usage: --task with no path exits 2"
  run_guard --task
  expect_exit 2

# --- the task file's flag --------------------------------------------------

t "flag: REST API: Yes fires, naming the line"
  task 'REST API: Yes'
  run_guard --task "$TF"
  expect_exit 0
  expect_out "api-surface: yes — 1 signal(s)"
  expect_out ":3  flag  REST API: Yes"

t "flag: the bold form of GraphQL API: Yes fires"
  task '- **GraphQL API**: Yes'
  run_guard --task "$TF"
  expect_exit 0
  expect_out "flag  - **GraphQL API**: Yes"

t "flag: REST API: No does not fire"
  task 'REST API: No'
  run_guard --task "$TF"
  expect_exit 1
  expect_out "api-surface: no — 0 changed file(s) checked; none is an interface schema; the task file flags no REST or GraphQL API"

t "flag: a bare mention of an API does not fire (a library's own API is not an API surface)"
  task 'Expose a cleaner public API for the parser.'
  run_guard --task "$TF"
  expect_exit 1

t "flag: a flag below the Trust Ledger is an earlier run's record, and does not fire"
  task '## Trust Ledger

REST API: Yes'
  run_guard --task "$TF"
  expect_exit 1

t "flag: a task file that cannot be read fires as uncertain (fail closed)"
  run_guard --task "$TEST_TMP/no-such-task.md"
  expect_exit 0
  expect_out "uncertain  task file not found or unreadable"

# --- changed files: interface schemas --------------------------------------

for f in api/openapi.yaml spec/OpenAPI.v3.json docs/swagger.yml events/asyncapi.yaml proto/user.proto schema.graphql schema/types.graphqls query.gql; do
  t "schema: $f fires"
    run_guard "$f"
    expect_exit 0
    expect_out "$f  schema  an interface schema"
done

for f in src/openapi_client.py docs/openapi.md src/protocol.ts graphql/resolvers.ts api/routes.py; do
  t "schema: $f does not fire"
    run_guard "$f"
    expect_exit 1
    expect_out "api-surface: no — 1 changed file(s) checked"
done

t "schema: a schema that no longer exists (deleted in the phase) still counts"
  run_guard "$TEST_TMP/gone/openapi.yaml"
  expect_exit 0

# An OpenAPI document is known by its root field, whatever its name (ASP.NET writes MyApi.json).
# The file is looked for under --root.
OAS_ROOT="$TEST_TMP/oasroot"
mkdir -p "$OAS_ROOT/spec"
printf 'openapi: 3.0.3\ninfo:\n  title: x\n  version: "1"\npaths: {}\n' > "$OAS_ROOT/api.yaml"
printf '{\n  "openapi": "3.0.1",\n  "info": {"title": "x", "version": "1"},\n  "paths": {}\n}\n' > "$OAS_ROOT/MyApi.json"
printf 'openapi: 3.0.3\ninfo: {}\n' > "$OAS_ROOT/spec/shop.yaml"
printf '\xef\xbb\xbfopenapi: 3.0.3\ninfo: {}\n' > "$OAS_ROOT/bom.yaml"
printf 'name: x\nversion: 1\n' > "$OAS_ROOT/config.yaml"
printf '{"name": "x"}\n' > "$OAS_ROOT/package.json"

for f in api.yaml MyApi.json spec/shop.yaml bom.yaml; do
  t "schema: $f, an OpenAPI document by its root field, fires"
    run_guard --root "$OAS_ROOT" "$f"
    expect_exit 0
    expect_out "$f  schema  an OpenAPI document (root field)"
done

for f in config.yaml package.json; do
  t "schema: $f, with no OpenAPI root field, does not fire"
    run_guard --root "$OAS_ROOT" "$f"
    expect_exit 1
done

t "schema: a file with the root field that is gone from the phase is matched by name only"
  run_guard --root "$OAS_ROOT" gone/api.yaml
  expect_exit 1

t "usage: --root with no folder exits 2"
  run_guard --root
  expect_exit 2

t "both: a flag and a schema are each a signal"
  task 'REST API: Yes'
  run_guard --task "$TF" src/app.py api/openapi.yaml
  expect_exit 0
  expect_out "api-surface: yes — 2 signal(s); 2 changed file(s) checked"

# --- one definition, shared ------------------------------------------------

t "shared: adversarial-techniques.sh reads the same patterns file"
  ROOT="$(cd "$(dirname "$ASSERT")/../.." && pwd)"
  if grep -q 'lib/api-patterns.sh' "$ROOT/scripts/adversarial-techniques.sh" &&
     grep -q 'API_FLAG_ERE' "$ROOT/scripts/adversarial-techniques.sh" &&
     grep -q 'API_SCHEMA_ERE' "$ROOT/scripts/adversarial-techniques.sh"; then _ok
  else _no "adversarial-techniques.sh no longer reads scripts/lib/api-patterns.sh's two patterns"; fi
