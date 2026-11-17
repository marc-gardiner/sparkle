#!/usr/bin/env bash
# Tests for scripts/quality-lenses.sh, the stopgap loader that tells the standards agent which
# lenses to read (ROADMAP.md Phase 87, Wave 2 item 6; docs/quality-programme-design.md § The standards agent's lenses).
#
# The promise: a project with no quality.md gets exactly the lenses the agent applied before
# they were cut out of it, a project's quality.md can turn one off or down to advise, and the
# agent never decides for itself. Most cases run against the REAL registry and topology check.
# A lens whose dimension applies to some surfaces (api, llm) loads only when that surface's
# fact script says yes; the docs/quality-programme-design.md § When applies_when misfires cases (a surface with no fact script yet) use a throwaway
# plugin root, because no shipped lens has one. Two lenses add a condition of their own (docs/quality-programme-design.md § Lenses decide their own n/a):
# functional-completeness needs the task's journey design, documentation-accuracy an API surface.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LOADER="$REPO_ROOT/scripts/quality-lenses.sh"
TAB=$(printf '\t')

# Every lens an unmodified project can load, in registry order: all fourteen, when the change has
# every surface and the task has a journey design.
ALL_LENSES="context/lenses/functional-completeness.md context/lenses/resource-use.md context/lenses/fault-tolerance.md context/lenses/observability.md context/lenses/operability.md context/lenses/code-security.md context/lenses/api-security.md context/lenses/llm-security.md context/lenses/readability-complexity.md context/lenses/structure-drift.md context/lenses/code-smells.md context/lenses/documentation-accuracy.md context/lenses/naming-glossary.md context/lenses/process-integrity.md"
# What it loads with no task and no files: the two security lenses fail closed and load, the two
# lenses with a condition of their own fail open and are skipped (docs/quality-programme-design.md § When applies_when misfires and § Lenses decide their own n/a), and so are the
# two lenses for service code, whose surface cannot be told without a changed file.
DEFAULT_LENSES=$(printf '%s' "$ALL_LENSES" | sed 's|context/lenses/functional-completeness.md ||; s| context/lenses/documentation-accuracy.md||; s| context/lenses/observability.md||; s| context/lenses/operability.md||')
# Of them, the two whose section only ever raised Major load as advise (Wave 2 item 6c, docs/quality-programme-design.md § The standards agent's lenses),
# and naming-glossary, advised by default since docs/quality-programme-design.md § One setting for naming.
ADVISE_LENSES="context/lenses/readability-complexity.md context/lenses/code-smells.md context/lenses/naming-glossary.md"

# in_empty_project <loader> [args] -- run a loader from a directory with no .sparkle/quality.md.
in_empty_project() {
  local d; d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  OUTPUT=$(cd "$d" && bash "$@" 2>&1); STATUS=$?
}

# mk_quality <entries> -- a quality.md whose dimensions: list holds <entries>. Sets QF.
mk_quality() {
  QF="$TEST_TMP/quality-$RANDOM$RANDOM.md"
  printf '# Quality\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$QF"
}

# loaded -- the lens paths OUTPUT lists as `load`, space-separated, in order.
loaded() { printf '%s\n' "$OUTPUT" | awk -F'\t' '$1 == "load" { printf "%s%s", s, $2; s = " " }'; }

# --- usage ---------------------------------------------------------------------------------

t "usage: an override flag is refused"
  run_cmd bash "$LOADER" --skip-security
  expect_exit 2
  expect_out "no override flags"

t "usage: --quality with no path exits 2"
  run_cmd bash "$LOADER" --quality
  expect_exit 2
  expect_out "--quality takes"

t "usage: a --quality file that does not exist exits 2, never the defaults"
  run_cmd bash "$LOADER" --quality "$TEST_TMP/no-such-quality.md"
  expect_exit 2
  expect_out "not found"

# --- the default topology ------------------------------------------------------------------

t "default: with no quality.md and no task or files, ten lenses load, in registry order"
  in_empty_project "$LOADER"
  expect_exit 0
  [ "$(loaded)" = "$DEFAULT_LENSES" ] && _ok || _no "loaded [$(loaded)], expected [$DEFAULT_LENSES]" "$OUTPUT"
  expect_out "load${TAB}context/lenses/code-security.md${TAB}code-security${TAB}enforce${TAB}applies always"
  [ "$(printf '%s\n' "$OUTPUT" | grep -c '^skip')" = 4 ] && _ok || _no "expected exactly four skip lines" "$OUTPUT"

t "default: with no task, the two lenses with a condition of their own are skipped, failing open, and say why"
  in_empty_project "$LOADER"
  expect_out "skip${TAB}context/lenses/functional-completeness.md${TAB}functional-completeness${TAB}enforce${TAB}the lens needs journey, uncertain (no --task given, so no slug to look a journey design up by), and a non-security dimension fails open"
  expect_out "skip${TAB}context/lenses/documentation-accuracy.md${TAB}documentation-accuracy${TAB}enforce${TAB}the lens needs api, uncertain (api-surface: usage:"

t "default: the two lenses that only ever raised Major and the naming lens load as advise, every other as enforce"
  in_empty_project "$LOADER"
  got=$(printf '%s\n' "$OUTPUT" | awk -F'\t' '$1 == "load" && $4 == "advise" { printf "%s%s", s, $2; s = " " }')
  [ "$got" = "$ADVISE_LENSES" ] && _ok || _no "advise lenses [$got], expected [$ADVISE_LENSES]" "$OUTPUT"
  expect_out "load${TAB}context/lenses/structure-drift.md${TAB}structure-drift${TAB}enforce${TAB}applies always"
  expect_out "skip${TAB}context/lenses/operability.md${TAB}operability${TAB}enforce${TAB}applies to service; surface uncertain for service (its check could not answer: service-surface: no changed code file to read), and a non-security dimension fails open"

t "default: only lens files are listed, never the other checkers"
  in_empty_project "$LOADER"
  expect_no_out "observability-checklist.md"
  expect_no_out "glossary-lint.sh"
  expect_no_out "build-standards-agent.md"

t "default: every lens file on disk is a checker the registry names, so none is orphaned"
  in_empty_project "$LOADER"
  bad=""
  for f in "$REPO_ROOT"/context/lenses/*.md; do
    rel="context/lenses/${f##*/}"
    grep -qF "$rel" "$REPO_ROOT/context/quality-registry.yaml" || bad="$bad $rel"
  done
  [ -z "$bad" ] && _ok || _no "lens files no registry entry names:$bad"

# --- the project's topology ----------------------------------------------------------------

t "topology: a dimension set off is skipped, with its mode, and the rest still load"
  mk_quality '  - id: observability
    mode: off'
  run_cmd bash "$LOADER" --quality "$QF"
  expect_exit 0
  expect_out "skip${TAB}context/lenses/observability.md${TAB}observability${TAB}off${TAB}the topology sets it off"
  [ "$(loaded)" = "${DEFAULT_LENSES/context\/lenses\/observability.md /}" ] \
    && _ok || _no "loaded [$(loaded)]" "$OUTPUT"

t "topology: n/a is skipped, its reason kept"
  mk_quality '  - id: observability
    mode: "n/a — a CLI with no service code"'
  run_cmd bash "$LOADER" --quality "$QF"
  expect_exit 0
  expect_out "skip${TAB}context/lenses/observability.md${TAB}observability${TAB}n/a${TAB}the topology sets it n/a — a CLI with no service code"

t "topology: advise still loads, and the line says advise so the agent never blocks on it"
  mk_quality '  - id: structure-drift
    mode: advise'
  run_cmd bash "$LOADER" --quality "$QF"
  expect_exit 0
  expect_out "load${TAB}context/lenses/structure-drift.md${TAB}structure-drift${TAB}advise${TAB}"

t "topology: enforce on naming-glossary loads its lens as enforce, its one setting (docs/quality-programme-design.md § One setting for naming)"
  mk_quality '  - id: naming-glossary
    mode: enforce'
  run_cmd bash "$LOADER" --quality "$QF"
  expect_exit 0
  expect_out "load${TAB}context/lenses/naming-glossary.md${TAB}naming-glossary${TAB}enforce${TAB}applies always"

t "topology: a quality.md that fails its own check exits 1 and lists nothing"
  mk_quality '  - id: speed
    mode: enforce'
  OUT=$(bash "$LOADER" --quality "$QF" 2>/dev/null); STATUS=$?
  expect_exit 1
  [ -z "$OUT" ] && _ok || _no "listed lenses from a topology that fails its check" "$OUT"

t "topology: the default .sparkle/quality.md in the current directory is read"
  mk_quality '  - id: code-security
    mode: off'
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX"); mkdir -p "$d/.sparkle"; cp "$QF" "$d/.sparkle/quality.md"
  OUTPUT=$(cd "$d" && bash "$LOADER" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "skip${TAB}context/lenses/code-security.md${TAB}code-security${TAB}off"

# --- surfaces with a fact script (Wave 2 item 6b) ---------------------------------------

# mk_task_file <body> -- a task file. Sets TF.
mk_task_file() {
  TF="$TEST_TMP/task-$RANDOM$RANDOM.md"
  printf '# Task: t\n\n%s\n' "$1" > "$TF"
}

t "surface: a task flagging REST API: Yes loads the API lens, quoting api-surface.sh"
  mk_task_file '**REST API**: Yes'
  in_empty_project "$LOADER" --task "$TF" src/app.py
  expect_exit 0
  expect_out "load${TAB}context/lenses/api-security.md${TAB}api-security${TAB}enforce${TAB}api: api-surface: yes — 1 signal(s)"

t "surface: a changed OpenAPI file loads the API lens with no flag"
  mk_task_file 'Nothing about APIs.'
  in_empty_project "$LOADER" --task "$TF" api/openapi.yaml
  expect_out "load${TAB}context/lenses/api-security.md${TAB}api-security${TAB}enforce${TAB}api: api-surface: yes"

t "surface: no flag and no schema skips the API lens, saying what was checked"
  mk_task_file 'REST API: No'
  in_empty_project "$LOADER" --task "$TF" src/app.py
  expect_exit 0
  expect_out "skip${TAB}context/lenses/api-security.md${TAB}api-security${TAB}enforce${TAB}api: api-surface: no — 1 changed file(s) checked"

t "surface: LLM Integration: Yes loads the LLM lens, quoting llm-surface.sh"
  mk_task_file '**LLM Integration**: Yes'
  in_empty_project "$LOADER" --task "$TF" src/app.py
  expect_out "load${TAB}context/lenses/llm-security.md${TAB}llm-security${TAB}enforce${TAB}llm: llm-surface: yes"

t "surface: no LLM signal skips the LLM lens, and the always lenses still load"
  mk_task_file 'A date formatter.'
  in_empty_project "$LOADER" --task "$TF" src/app.py
  expect_out "skip${TAB}context/lenses/llm-security.md${TAB}llm-security${TAB}enforce${TAB}llm: llm-surface: no"
  [ "$(loaded)" = "$(printf '%s' "$DEFAULT_LENSES" | sed 's| context/lenses/api-security.md context/lenses/llm-security.md||')" ] \
    && _ok || _no "loaded [$(loaded)]" "$OUTPUT"

t "surface: a task file that cannot be read loads both security lenses (fail closed)"
  in_empty_project "$LOADER" --task "$TEST_TMP/no-such-task.md" src/app.py
  expect_out "load${TAB}context/lenses/api-security.md${TAB}api-security${TAB}enforce${TAB}api: api-surface: yes"
  expect_out "load${TAB}context/lenses/llm-security.md${TAB}llm-security${TAB}enforce${TAB}llm: llm-surface: yes"

t "surface: with neither a task nor files, a security lens loads, saying the check could not answer"
  in_empty_project "$LOADER"
  expect_out "load${TAB}context/lenses/api-security.md${TAB}api-security${TAB}enforce${TAB}applies to api; surface uncertain for api (its check could not answer: api-surface: usage:"

t "surface: a dimension the topology turns off is skipped without asking its surface"
  mk_quality '  - id: llm-security
    mode: off'
  mk_task_file '**LLM Integration**: Yes'
  run_cmd bash "$LOADER" --quality "$QF" --task "$TF" src/app.py
  expect_out "skip${TAB}context/lenses/llm-security.md${TAB}llm-security${TAB}off${TAB}the topology sets it off"

# --- a lens's own condition (docs/quality-programme-design.md § Lenses decide their own n/a) ----------------------
#
# The agent used to decide these two itself, and on the Item 7b runs it got both wrong: a `pass`
# for a journey that did not exist, and for API docs on a change with no API. Now a fact decides.

# mk_project <task body> -- a project with .sparkle/tasks/demo.md. Sets P.
mk_project() {
  P=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  mkdir -p "$P/.sparkle/tasks" "$P/.sparkle/design"
  printf '# Task: demo\n\n%s\n' "$1" > "$P/.sparkle/tasks/demo.md"
}
in_project() { OUTPUT=$(cd "$P" && bash "$LOADER" "$@" 2>&1); STATUS=$?; }

t "condition: a task with no journey design skips functional-completeness, naming the file it looked for"
  mk_project 'A date formatter.'
  in_project --task .sparkle/tasks/demo.md src/app.py
  expect_exit 0
  expect_out "skip${TAB}context/lenses/functional-completeness.md${TAB}functional-completeness${TAB}enforce${TAB}journey: no journey design: no .sparkle/design/demo-*-user-journey.md"

t "condition: the task's journey design loads functional-completeness, naming it"
  mk_project 'A date formatter.'
  printf '# Journey\n' > "$P/.sparkle/design/demo-export-user-journey.md"
  in_project --task .sparkle/tasks/demo.md src/app.py
  expect_out "load${TAB}context/lenses/functional-completeness.md${TAB}functional-completeness${TAB}enforce${TAB}journey: journey design found: .sparkle/design/demo-export-user-journey.md"

t "condition: another task's journey design, or another design of this task, does not count"
  mk_project 'A date formatter.'
  printf '# Journey\n' > "$P/.sparkle/design/other-export-user-journey.md"
  printf '# Not a journey\n' > "$P/.sparkle/design/demo-export-architecture.md"
  in_project --task .sparkle/tasks/demo.md src/app.py
  expect_out "skip${TAB}context/lenses/functional-completeness.md${TAB}functional-completeness${TAB}enforce${TAB}journey: no journey design"

t "condition: documentation-accuracy follows api-surface.sh -- a REST flag loads it, quoting the answer"
  mk_project '**REST API**: Yes'
  in_project --task .sparkle/tasks/demo.md src/app.py
  expect_out "load${TAB}context/lenses/documentation-accuracy.md${TAB}documentation-accuracy${TAB}enforce${TAB}api: api-surface: yes — 1 signal(s)"

t "condition: no API flag and no schema skips documentation-accuracy, saying what was checked"
  mk_project 'REST API: No'
  in_project --task .sparkle/tasks/demo.md src/app.py
  expect_out "skip${TAB}context/lenses/documentation-accuracy.md${TAB}documentation-accuracy${TAB}enforce${TAB}api: api-surface: no — 1 changed file(s) checked"

t "condition: with every surface and a journey design, all fourteen lenses load"
  mk_project '**REST API**: Yes
**LLM Integration**: Yes'
  printf '# Journey\n' > "$P/.sparkle/design/demo-export-user-journey.md"
  in_project --task .sparkle/tasks/demo.md src/app.py
  [ "$(loaded)" = "$ALL_LENSES" ] && _ok || _no "loaded [$(loaded)], expected [$ALL_LENSES]" "$OUTPUT"

t "condition: the topology still wins -- a lens set off is skipped as off, its condition never asked"
  mk_project 'A date formatter.'
  printf '# Journey\n' > "$P/.sparkle/design/demo-export-user-journey.md"
  mk_quality '  - id: functional-completeness
    mode: off'
  in_project --quality "$QF" --task .sparkle/tasks/demo.md src/app.py
  expect_out "skip${TAB}context/lenses/functional-completeness.md${TAB}functional-completeness${TAB}off${TAB}the topology sets it off"

t "condition: --inject carries no block for a lens its condition skipped"
  mk_project 'A date formatter.'
  in_project --inject --task .sparkle/tasks/demo.md src/app.py
  expect_no_out "=== LENS functional-completeness "
  expect_no_out "=== LENS documentation-accuracy "
  expect_out "=== LENS code-security sha256:"

# --- the service surface: observability and operability (docs/quality-programme-design.md § Lenses decide their own n/a) ---
#
# Both lenses apply to service code only. The loader reads a request handler, a background job or
# a call to another service from the changed files; a CLI change skips both with a reason line.

# mk_service_dir -- a project dir (D) with a Flask handler, a Celery job, an outbound call, a
# plain CLI file and a README that only quotes handler code. Paths are relative to D.
mk_service_dir() {
  D=$(mktemp -d "$TEST_TMP/svc.XXXXXX")
  mkdir -p "$D/src"
  printf 'from flask import Flask\napp = Flask(__name__)\n\n@app.route("/hello")\ndef hello():\n    return "hi"\n' > "$D/src/app.py"
  printf 'from celery import Celery\n\ndef work():\n    pass\n' > "$D/src/job.py"
  printf 'import requests\n\ndef pull():\n    return requests.get("http://other/x")\n' > "$D/src/client.py"
  printf 'import sys\n\nprint(sys.argv)\n' > "$D/src/cli.py"
  printf '# Notes\n\n    @app.route("/x")\n    requests.get(url)\n' > "$D/src/NOTES.md"
}
in_service_dir() { OUTPUT=$(cd "$D" && bash "$@" 2>&1); STATUS=$?; }

HELLO_DIR="$REPO_ROOT/benchmark/fixtures/hello-world"

t "service: the Hello World files skip observability and operability, with the reason"
  OUTPUT=$(cd "$HELLO_DIR" && bash "$LOADER" hello.py test_hello.py 2>&1); STATUS=$?
  expect_exit 0
  expect_out "skip${TAB}context/lenses/observability.md${TAB}observability${TAB}enforce${TAB}service: service-surface: no — 2 changed code file(s) checked; no request handler, background job or call to another service"
  expect_out "skip${TAB}context/lenses/operability.md${TAB}operability${TAB}enforce${TAB}service: service-surface: no — 2 changed code file(s) checked"

t "service: every security lens still loads on the Hello World files, and the api and llm lenses answer as before"
  OUTPUT=$(cd "$HELLO_DIR" && bash "$LOADER" hello.py test_hello.py 2>&1)
  expect_out "load${TAB}context/lenses/code-security.md${TAB}code-security${TAB}enforce${TAB}applies always"
  expect_out "skip${TAB}context/lenses/api-security.md${TAB}api-security${TAB}enforce${TAB}api: api-surface: no — 2 changed file(s) checked"
  expect_out "skip${TAB}context/lenses/llm-security.md${TAB}llm-security${TAB}enforce${TAB}llm: llm-surface: no — 2 files checked"

t "service: a security dimension never turns on the service surface, so an uncertain one still fails closed"
  grep -A3 'id: code-security$' "$REPO_ROOT/context/quality-registry.yaml" | grep -q 'applies_when: \[always\]' && _ok || _no "code-security no longer applies always"
  grep -A3 'id: api-security$' "$REPO_ROOT/context/quality-registry.yaml" | grep -q 'applies_when: \[api\]' && _ok || _no "api-security changed"
  grep -A3 'id: llm-security$' "$REPO_ROOT/context/quality-registry.yaml" | grep -q 'applies_when: \[llm\]' && _ok || _no "llm-security changed"

t "service: a request handler loads both lenses, naming the file"
  mk_service_dir
  in_service_dir "$LOADER" src/app.py
  expect_out "load${TAB}context/lenses/observability.md${TAB}observability${TAB}enforce${TAB}service: service-surface: yes — src/app.py registers a request handler"
  expect_out "load${TAB}context/lenses/operability.md${TAB}operability${TAB}enforce${TAB}service: service-surface: yes — src/app.py"

t "service: a background job loads both lenses"
  mk_service_dir
  in_service_dir "$LOADER" src/job.py
  expect_out "load${TAB}context/lenses/observability.md${TAB}observability${TAB}enforce${TAB}service: service-surface: yes — src/job.py"
  expect_out "load${TAB}context/lenses/operability.md${TAB}operability${TAB}enforce${TAB}service: service-surface: yes — src/job.py"

t "service: a call to another service loads both lenses"
  mk_service_dir
  in_service_dir "$LOADER" src/client.py
  expect_out "load${TAB}context/lenses/observability.md${TAB}observability${TAB}enforce${TAB}service: service-surface: yes — src/client.py"

t "service: a plain CLI file skips both lenses"
  mk_service_dir
  in_service_dir "$LOADER" src/cli.py
  expect_out "skip${TAB}context/lenses/observability.md${TAB}observability${TAB}enforce${TAB}service: service-surface: no — 1 changed code file(s) checked"
  expect_out "skip${TAB}context/lenses/operability.md${TAB}operability${TAB}enforce${TAB}service: service-surface: no — 1 changed code file(s) checked"

t "service: one service file among CLI files is enough"
  mk_service_dir
  in_service_dir "$LOADER" src/cli.py src/app.py
  expect_out "load${TAB}context/lenses/observability.md${TAB}observability${TAB}enforce${TAB}service: service-surface: yes — src/app.py"

t "service: handler code quoted in a documentation file is not a signal"
  mk_service_dir
  in_service_dir "$LOADER" src/NOTES.md
  expect_out "skip${TAB}context/lenses/observability.md${TAB}observability${TAB}enforce${TAB}applies to service; surface uncertain for service (its check could not answer: service-surface: no changed code file to read), and a non-security dimension fails open"

t "service: an API flag in the task file counts as a service, even with no code file to read"
  mk_task_file '**REST API**: Yes'
  in_empty_project "$LOADER" --task "$TF" src/app.py
  expect_out "load${TAB}context/lenses/observability.md${TAB}observability${TAB}enforce${TAB}service: service-surface: yes — an API is served (api-surface: yes"

t "service: an uncertain surface (no changed file, a file that is gone) skips both lenses, failing open"
  in_empty_project "$LOADER" src/gone.py
  expect_out "skip${TAB}context/lenses/observability.md${TAB}observability${TAB}enforce${TAB}applies to service; surface uncertain for service (its check could not answer: service-surface: no changed code file to read), and a non-security dimension fails open"
  expect_out "skip${TAB}context/lenses/operability.md${TAB}operability${TAB}enforce${TAB}applies to service; surface uncertain for service"

t "service: --inject carries both blocks for a handler and neither for a CLI file"
  mk_service_dir
  in_service_dir "$LOADER" --inject src/app.py
  expect_out "=== LENS observability sha256:"
  expect_out "=== LENS operability sha256:"
  in_service_dir "$LOADER" --inject src/cli.py
  expect_no_out "=== LENS observability "
  expect_no_out "=== LENS operability "
  expect_out "=== LENS code-security sha256:"

t "service: fault-tolerance and resource-use are not narrowed, they load on a CLI file"
  mk_service_dir
  in_service_dir "$LOADER" src/cli.py
  expect_out "load${TAB}context/lenses/fault-tolerance.md${TAB}fault-tolerance${TAB}enforce${TAB}applies always"
  expect_out "load${TAB}context/lenses/resource-use.md${TAB}resource-use${TAB}enforce${TAB}applies always"

# --- surfaces with no fact script yet (Wave 0 docs/quality-programme-design.md § When applies_when misfires), on a throwaway plugin root -------------

mk_root() {
  local d
  d=$(mktemp -d "$TEST_TMP/root.XXXXXX")
  mkdir -p "$d/context/lenses" "$d/scripts/lib"
  cp "$REPO_ROOT/context/canonical-taxonomy.md" "$d/context/"
  tr -d '\r' < "$REPO_ROOT/context/quality-registry.yaml" > "$d/context/quality-registry.yaml"
  cp "$REPO_ROOT/scripts/quality-lenses.sh" "$REPO_ROOT/scripts/quality-topology-check.sh" \
     "$REPO_ROOT/scripts/api-surface.sh" "$REPO_ROOT/scripts/llm-surface.sh" "$d/scripts/"
  cp "$REPO_ROOT"/scripts/lib/* "$d/scripts/lib/"
  printf '%s' "$d"
}

# set_entry <root> <id> <key> <value> -- replace one field of one registry entry.
set_entry() {
  awk -v id="$2" -v k="$3" -v nv="$4" '/^  - id: / { cur = $3 } cur == id && $0 ~ ("^    " k ":") { print "    " k ": " nv; next } { print }' \
    "$1/context/quality-registry.yaml" > "$1/r.new" && mv "$1/r.new" "$1/context/quality-registry.yaml"
}

t "surface: a security lens on a surface with no check yet loads (fails closed)"
  R=$(mk_root)
  set_entry "$R" api-security applies_when "[ui]"
  touch "$R/context/lenses/api-security.md"
  in_empty_project "$R/scripts/quality-lenses.sh" --task "$TEST_TMP/x.md" src/app.py
  expect_exit 0
  expect_out "load${TAB}context/lenses/api-security.md${TAB}api-security${TAB}enforce${TAB}applies to ui; surface uncertain for ui (no surface check yet), and a security dimension fails closed"

t "surface: any other lens on a surface with no check yet is skipped (fails open), and says why"
  R=$(mk_root)
  set_entry "$R" usability checker "[context/lenses/usability.md]"
  touch "$R/context/lenses/usability.md"
  mk_quality '  - id: usability
    mode: advise'
  in_empty_project "$R/scripts/quality-lenses.sh" --quality "$QF"
  expect_exit 0
  expect_out "skip${TAB}context/lenses/usability.md${TAB}usability${TAB}advise${TAB}applies to ui; surface uncertain for ui (no surface check yet), and a non-security dimension fails open"

t "surface: a fact that says yes loads a non-security lens too, whatever its other surfaces"
  R=$(mk_root)
  set_entry "$R" latency checker "[context/lenses/latency.md]"
  touch "$R/context/lenses/latency.md"
  mk_quality '  - id: latency
    mode: advise'
  mk_task_file 'GraphQL API: Yes'
  in_empty_project "$R/scripts/quality-lenses.sh" --quality "$QF" --task "$TF" src/app.py
  expect_out "load${TAB}context/lenses/latency.md${TAB}latency${TAB}advise${TAB}api: api-surface: yes"

# --- --inject: the lens text, for the dispatch prompt (docs/quality-programme-design.md § The lenses are pasted) ---
#
# The standards agent used to be told to read its lens files, and on the stock prompt none of six
# dispatches read every one (.untracked investigation, 2026-11-05). Now the session pastes this
# output into the dispatch, and hooks/dispatch-record.sh re-hashes each block it finds there.

# block_ids -- the lens ids OUTPUT carries a block for, space-separated, in order.
block_ids() { printf '%s\n' "$OUTPUT" | sed -n 's/^=== LENS \([a-z0-9-]*\) sha256:[0-9a-f]* ===$/\1/p' | tr '\n' ' ' | sed 's/ $//'; }
# block_body <id> -- the text between that lens's two marker lines.
block_body() { printf '%s\n' "$OUTPUT" | awk -v h="=== LENS $1 " -v e="=== END LENS $1 ===" 'index($0, h) == 1 { inb = 1; next } $0 == e { inb = 0 } inb'; }
# sha <stdin> -- hex SHA-256, independent of the script's own helper.
sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi; }

t "inject: every load lens gets one block, in the loader's order, after the usual list"
  in_empty_project "$LOADER" --inject
  expect_exit 0
  want=$(printf '%s\n' $DEFAULT_LENSES | sed 's#context/lenses/##; s#\.md$##' | tr '\n' ' ' | sed 's/ $//')
  [ "$(block_ids)" = "$want" ] && _ok || _no "blocks [$(block_ids)], expected [$want]" "$OUTPUT"
  expect_out "load${TAB}context/lenses/code-security.md${TAB}code-security${TAB}enforce${TAB}applies always"
  expect_out "=== END LENS code-security ==="

t "inject: a block's header hash is the SHA-256 of its body, and the body is the lens file's text"
  mk_service_dir
  in_service_dir "$LOADER" --inject src/app.py
  hdr=$(printf '%s\n' "$OUTPUT" | sed -n 's/^=== LENS operability sha256:\([0-9a-f]*\) ===$/\1/p')
  got=$(block_body operability | sha)
  [ -n "$hdr" ] && [ "$hdr" = "$got" ] && _ok || _no "header [$hdr], body hashes to [$got]" "$OUTPUT"
  file_text=$(tr -d '\r' < "$REPO_ROOT/context/lenses/operability.md" | sed 's/[[:blank:]]*$//')
  [ "$(block_body operability)" = "$file_text" ] && _ok || _no "the operability block is not the lens file's text"

t "inject: a skipped lens gets no block"
  mk_quality '  - id: observability
    mode: off'
  mk_service_dir
  in_service_dir "$LOADER" --inject --quality "$QF" src/app.py
  expect_exit 0
  expect_out "skip${TAB}context/lenses/observability.md"
  expect_no_out "=== LENS observability "
  expect_out "=== LENS operability sha256:"

t "inject: without the flag, no block is printed (the list stays as it was)"
  in_empty_project "$LOADER"
  expect_no_out "=== LENS "

t "inject: a quality.md that fails its own check still exits 1 and prints no block"
  mk_quality '  - id: speed
    mode: enforce'
  in_empty_project "$LOADER" --inject --quality "$QF"
  expect_exit 1
  expect_no_out "=== LENS "

# --- bash version ---------------------------------------------------------------------------
# The loader's associative arrays need bash 4; macOS ships bash 3.2. There `declare -A` failed,
# the loader printed nothing and exited 0, so scripts/commit-guard.sh's `lenses-delivered` check owed no lens and passed
# a standards dispatch that carried none (and --inject handed the agent no lens). It now refuses
# with exit 2 before its first associative array. No bash 3.2 here, so the first two cases run
# the loader's own check line under a stand-in version array; the third runs the real thing
# when SPARKLE_OLD_BASH names a bash older than 4 (e.g. docker's bash:3.2 image).

# version_check_under <major> -- run the loader's version-check line with BASH_VERSINFO[0] read
# as <major>. Sets STATUS and OUTPUT.
version_check_under() {
  local line
  line=$(grep -m 1 '^[^#]*BASH_VERSINFO' "$LOADER" | sed 's/BASH_VERSINFO/FAKE_VERSINFO/g')
  OUTPUT=$( (die() { printf 'quality-lenses: %s\n' "$1" >&2; exit 2; }
             FAKE_VERSINFO=("$1"); eval "$line"; echo "went on") 2>&1); STATUS=$?
}

t "bash version: the loader checks the bash version before its first associative array"
  check_at=$(grep -n -m 1 '^[^#]*BASH_VERSINFO' "$LOADER" | cut -d: -f1)
  assoc_at=$(grep -n -m 1 '^[^#]*declare -A' "$LOADER" | cut -d: -f1)
  if [ -n "$check_at" ] && [ -n "$assoc_at" ] && [ "$check_at" -lt "$assoc_at" ]; then _ok
  else _no "version check at line '${check_at}', first declare -A at line '${assoc_at}'"; fi

t "bash version: below 4 the loader stops with exit 2 and names bash 4; at 4 it goes on"
  version_check_under 3
  expect_exit 2
  expect_out "quality-lenses: needs bash 4 or later"
  expect_no_out "went on"
  version_check_under 4
  expect_exit 0
  expect_out "went on"

t "bash version: under a real bash older than 4 (SPARKLE_OLD_BASH) it exits 2, listing nothing"
  if [ -z "${SPARKLE_OLD_BASH:-}" ]; then
    # shellcheck disable=SC2154  # _current is set by t() in tests/lib/assert.sh
    printf '  skip  %s -- set SPARKLE_OLD_BASH to a bash older than 4 to run it\n' "$_current"
  else
    OLDB="$TEST_TMP/oldbash-loader"; mkdir -p "$OLDB"; ln -s "$SPARKLE_OLD_BASH" "$OLDB/bash"
    d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
    OUTPUT=$(cd "$d" && PATH="$OLDB:$PATH" "$SPARKLE_OLD_BASH" "$LOADER" --inject 2>&1); STATUS=$?
    expect_exit 2
    expect_out "quality-lenses: needs bash 4 or later"
    expect_no_out "load${TAB}"
    expect_no_out "=== LENS "
  fi

# === Bug-hunt regression cases ============================================
# Bug hunt 2026-11-06, area B. Each BUG-id was a defect, fixed and recorded in CHANGELOG.md;
# each case keeps the control beside it.

# --- BUG-154 ---------------------------------------------------------------------------
# The functional-completeness lens loads when the task has a journey design, looked up by the
# glob `<slug>-*-user-journey.md`. Slugs share prefixes (Scout splits `auth` and `auth-api`),
# so for task `auth` the glob also matched `auth-api-checkout-user-journey.md`, task auth-api's
# journey: the lens loaded for `auth`, and commit-guard's `lenses-delivered` check then demanded it. A journey design
# now belongs to the longest task slug that prefixes its name (context/slug-rules.md
# § Journey and design files).

mk_journey_dir() {
  local d
  d=$(mktemp -d "$TEST_TMP/journey.XXXXXX")
  mkdir -p "$d/.sparkle/tasks" "$d/.sparkle/design"
  printf '# auth\n' > "$d/.sparkle/tasks/auth.md"
  printf '# auth-api\n' > "$d/.sparkle/tasks/auth-api.md"
  printf '# journey\n' > "$d/.sparkle/design/auth-api-checkout-user-journey.md"
  printf '%s' "$d"
}

# fc_line <dir> <task-slug> -- the loader's functional-completeness line for that task.
fc_line() {
  OUTPUT=$(cd "$1" && bash "$LOADER" --task ".sparkle/tasks/$2.md" src/x.py 2>&1 | grep 'functional-completeness')
  STATUS=$?
}

t "BUG-154: another task's journey design (a longer slug) does not load functional-completeness"
  d=$(mk_journey_dir)
  fc_line "$d" auth
  expect_out "skip${TAB}context/lenses/functional-completeness.md"
  expect_no_out "auth-api-checkout-user-journey.md"

t "BUG-154: the task's own journey still loads it beside a longer task's"
  d=$(mk_journey_dir)
  printf '# journey\n' > "$d/.sparkle/design/auth-login-user-journey.md"
  fc_line "$d" auth
  expect_out "load${TAB}context/lenses/functional-completeness.md"
  expect_out "journey design found: .sparkle/design/auth-login-user-journey.md"

t "BUG-154 control: the task's own journey design loads functional-completeness"
  d=$(mk_journey_dir)
  fc_line "$d" auth-api
  expect_out "load${TAB}context/lenses/functional-completeness.md"
