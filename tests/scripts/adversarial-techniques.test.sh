#!/usr/bin/env bash
# Tests for scripts/adversarial-techniques.sh — which attack techniques the adversarial
# verifier runs on a phase (ROADMAP.md Phase 87 Wave 1a; docs/quality-programme-design.md
# § The adversarial record's open decisions).
#
# The script, not the agent, decides this. What is pinned hardest:
#   1. `mutation, edge-case` always run, and are the whole list when nothing else fires —
#      the common case must cost nothing extra.
#   2. `fault-injection` fires on an error-handling keyword in a CHANGED PRODUCTION line:
#      committed, uncommitted or untracked, added or removed. Not on a test, not on prose,
#      not on a line that was already there, not on a word that only contains the keyword.
#   3. Every decision is printed with its reason (Wave 0 D1), fired or not.
#   4. `contract` fires when the task file names a service boundary, or a changed production
#      file is a client, adapter or gateway module or an interface schema. Not on what the
#      task file's Trust Ledger says, not on a front end's `client/` folder, not on the
#      shipped task template.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
TECH="$ROOT/scripts/adversarial-techniques.sh"

# A task file that names no service boundary: what most tests pass.
NOTASK="$TEST_TMP/notask.md"
printf '# total: add up a list\n\n## Task Description\n\nSum the numbers.\n' > "$NOTASK"

run_tech() { run_cmd bash "$TECH" "$@"; }

# put <repo> <path> <content> — writes a file (printf %b, so \n works), no commit.
put() {
  mkdir -p "$1/$(dirname "$2")"
  printf '%b' "$3" > "$1/$2"
}
commit() { git -C "$1" add -A && git -C "$1" commit -qm "${2:-phase}"; }

ALWAYS='TECHNIQUES: mutation, edge-case'
FIRED='TECHNIQUES: mutation, edge-case, fault-injection'

# --- usage (exit 2) ---------------------------------------------------------

t "usage: no arguments exits 2"
  run_tech
  expect_exit 2
  expect_out "usage"

t "usage: a flag exits 2 — there are no flags"
  run_tech --all
  expect_exit 2
  expect_out "no flags"

t "usage: a directory that is not a git repo exits 2"
  run_tech "$TEST_TMP" HEAD "$NOTASK"
  expect_exit 2
  expect_out "not a git repository"

t "usage: a base ref that does not exist exits 2"
  repo=$(mk_repo)
  run_tech "$repo" no-such-ref "$NOTASK"
  expect_exit 2
  expect_out "base ref not found"

t "usage: two arguments exits 2 — the task file is required"
  repo=$(mk_repo)
  run_tech "$repo" HEAD
  expect_exit 2
  expect_out "usage"

t "usage: a task file that does not exist exits 2"
  repo=$(mk_repo)
  run_tech "$repo" HEAD "$TEST_TMP/no-such-task.md"
  expect_exit 2
  expect_out "task file not found"

# --- the always-on pair ----------------------------------------------------

t "a diff with no error handling runs only mutation and edge-case"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/total.py 'def total(xs):\n    return sum(xs)\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_exit 0
  expect_out "$ALWAYS"$'\n'
  expect_no_out "fault-injection, "
  expect_out "why: mutation, edge-case: always"

t "the decision not to run fault-injection is logged with its reason"
  expect_out "why: fault-injection: not run"

t "the decision not to run contract is logged with its reason"
  expect_out "why: contract: not run"

t "an empty diff still prints the always-on pair, exit 0"
  repo=$(mk_repo)
  run_tech "$repo" HEAD "$NOTASK"
  expect_exit 0
  expect_out "$ALWAYS"

# --- fault-injection fires --------------------------------------------------

t "a committed except branch fires fault-injection, naming the file and keyword"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/client.py 'def fetch(c):\n    try:\n        return c.get()\n    except TimeoutError:\n        return None\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_exit 0
  expect_out "$FIRED"
  expect_out "why: fault-injection: src/client.py"

t "an uncommitted change fires — the adversarial check runs before the phase commit"
  repo=$(mk_repo)
  put "$repo" src/a.py 'x = 1\n'
  commit "$repo" base
  base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/a.py 'x = 1\nfor attempt in retry(3):\n    pass\n'
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$FIRED"

t "an untracked new file fires — a task that drops spec commits nothing before the step"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/new_client.go 'func get() error {\n\tif err != nil {\n\t\treturn err\n\t}\n}\n'
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$FIRED"
  expect_out "src/new_client.go"

t "a removed fallback line fires — removing handling touches it"
  repo=$(mk_repo)
  put "$repo" src/b.ts 'const v = load() ?? fallbackValue;\nconst w = 2;\n'
  commit "$repo" base
  base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/b.ts 'const v = load();\nconst w = 2;\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$FIRED"

t "a keyword inside a camelCase name fires (withRetry, requestTimeout)"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/c.js 'const r = await withRetry(call, { requestTimeout: 5 });\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$FIRED"

t "a CRLF file is read the same as an LF one"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/d.py 'try:\r\n    go()\r\nexcept:\r\n    pass\r\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$FIRED"
  expect_no_out $'\r'

# --- fault-injection does NOT fire ------------------------------------------

t "a short keyword inside another word does not fire (entry, country)"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/e.py 'entry = country_code\nretrieve = 1\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$ALWAYS"$'\n'

t "control: the same short keyword as a whole word fires"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/e.py 'entry = country_code\ntry:\n    go()\nfinally:\n    stop()\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$FIRED"

t "a keyword only in test files does not fire (tests/, test_*, *_test.*, *.test.*, *.spec.*)"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" tests/helpers.py 'try:\n    x()\nexcept: pass\n'
  put "$repo" src/test_client.py 'with pytest.raises(TimeoutError): pass\n'
  put "$repo" pkg/client_test.go 'if err != nil { t.Fatal(err) }\n'
  put "$repo" web/client.test.ts 'expect(() => f()).toThrow(); // retry\n'
  put "$repo" web/client.spec.ts 'it("falls back", () => fallback());\n'
  put "$repo" src/total.py 'def total(xs):\n    return sum(xs)\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$ALWAYS"$'\n'

t "a keyword only in prose does not fire (.md, .txt, .rst)"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" README.md 'Calls retry three times, then falls back.\n'
  put "$repo" docs/notes.txt 'timeout is 5s\n'
  put "$repo" docs/guide.rst 'raise on failure\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$ALWAYS"$'\n'

t "control: the same keyword in a production file beside them fires"
  put "$repo" src/f.py 'raise ValueError()\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$FIRED"
  expect_out "src/f.py"
  expect_no_out "README.md"

t "error handling that was already there before the base does not fire"
  repo=$(mk_repo)
  put "$repo" src/g.py 'def f():\n    try:\n        go()\n    except Exception:\n        pass\n\nx = 1\n'
  commit "$repo" base
  base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/g.py 'def f():\n    try:\n        go()\n    except Exception:\n        pass\n\nx = 2\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$ALWAYS"$'\n'

t "a keyword only in a hunk header's function name does not fire"
  repo=$(mk_repo)
  put "$repo" src/h.py 'def retry_fetch():\n    a = 1\n    b = 2\n    c = 3\n    d = 4\n'
  commit "$repo" base
  base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/h.py 'def retry_fetch():\n    a = 1\n    b = 2\n    c = 3\n    d = 5\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$ALWAYS"$'\n'

t "a changed line that starts with ++ is still read as content, not a header"
  repo=$(mk_repo)
  put "$repo" src/i.c 'int f() {\n  i = 0;\n}\n'
  commit "$repo" base
  base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/i.c 'int f() {\n++ retries;\n}\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$FIRED"

# --- the evidence stays short ----------------------------------------------

t "many matching files: three are named, the rest counted"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  for n in 1 2 3 4 5; do put "$repo" "src/m$n.py" 'raise X\n'; done
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$FIRED"
  expect_out "and 2 more file(s)"
  expect_no_out "src/m4.py"

# --- contract fires: the diff ------------------------------------------------

CONTRACT_ONLY='TECHNIQUES: mutation, edge-case, contract'

t "a changed client module fires contract, naming the file"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/payments/stripe_client.py 'def charge(amount):\n    return post("/charges", amount)\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_exit 0
  expect_out "$CONTRACT_ONLY"$'\n'
  expect_out "why: contract: src/payments/stripe_client.py (client module)"

t "an adapter or gateway in a CamelCase file name fires (RatesAdapter.ts, PaymentGateway.java)"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/RatesAdapter.ts 'export const rates = () => 1;\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$CONTRACT_ONLY"
  expect_out "(adapter module)"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/main/java/PaymentGateway.java 'class PaymentGateway {}\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$CONTRACT_ONLY"
  expect_out "(gateway module)"

t "a file under an adapters/, clients/ or gateway/ directory fires"
  for d in adapters clients gateway; do
    repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
    put "$repo" "src/$d/stripe.py" 'x = 1\n'
    commit "$repo"
    run_tech "$repo" "$base" "$NOTASK"
    expect_out "$CONTRACT_ONLY"
    expect_out "($d/ directory)"
  done

t "an untracked client module fires — the same changes fault-injection reads"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" pkg/rates/http_client.go 'package rates\n'
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$CONTRACT_ONLY"

t "a changed interface schema fires (openapi.yaml, .proto, .graphql)"
  for f in api/openapi.yaml proto/rates.proto schema/rates.graphql; do
    repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
    put "$repo" "$f" 'rates: 1\n'
    commit "$repo"
    run_tech "$repo" "$base" "$NOTASK"
    expect_out "$CONTRACT_ONLY"
    expect_out "why: contract: $f (interface schema)"
  done

t "a file name is matched case-insensitively (OpenAPI.yml)"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" OpenAPI.yml 'openapi: 3.1.0\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$CONTRACT_ONLY"

t "BUG-480: an OpenAPI document under any name fires (MyApi.json, api.yaml), found by its root field"
  for pair in 'src/MyApi.json|{ "openapi": "3.0.1", "paths": {} }\n' 'api.yaml|openapi: 3.1.0\ninfo: {}\n'; do
    f=${pair%%|*}
    repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
    mkdir -p "$repo/$(dirname "$f")"
    put "$repo" "$f" "${pair#*|}"
    commit "$repo"
    run_tech "$repo" "$base" "$NOTASK"
    expect_out "$CONTRACT_ONLY"
    expect_out "why: contract: $f (interface schema)"
  done

t "BUG-480: a JSON or YAML file with no OpenAPI root field does not fire"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" config/settings.json '{ "name": "rates", "version": 1 }\n'
  put "$repo" config/other.yaml 'name: rates\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "why: contract: not run"

# --- contract does NOT fire: the diff ---------------------------------------

t "a front end's client/ folder does not fire — it is the web app, not an API client"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" client/src/App.tsx 'export const App = () => null;\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$ALWAYS"$'\n'

t "control: a client module inside that folder fires"
  put "$repo" client/src/apiClient.ts 'export const get = () => fetch("/x");\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$CONTRACT_ONLY"
  expect_out "client/src/apiClient.ts"
  expect_no_out "App.tsx"

t "a client-named test or prose file does not fire"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" tests/test_stripe_client.py 'def test_x(): pass\n'
  put "$repo" web/apiClient.spec.ts 'it("x", () => 1);\n'
  put "$repo" docs/gateway.md 'How the gateway works.\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$ALWAYS"$'\n'

t "a yaml or json file that is not a known schema does not fire"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" config/settings.yaml 'debug: true\n'
  put "$repo" package.json '{}\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$ALWAYS"$'\n'

# --- contract fires: the task file ------------------------------------------

# task <content> — writes a task file (printf %b) and prints its path.
task() {
  local f
  f=$(mktemp "$TEST_TMP/task.XXXXXX")
  printf '%b' "$1" > "$f"
  printf '%s' "$f"
}

t "a task file flagged REST API: Yes fires contract with an unrelated diff, naming the line"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/total.py 'def total(xs):\n    return sum(xs)\n'
  commit "$repo"
  run_tech "$repo" "$base" "$(task '# rates\n\n### API Requirements\n- **REST API**: Yes -> api/openapi.yaml\n')"
  expect_exit 0
  expect_out "$CONTRACT_ONLY"$'\n'
  expect_out "why: contract: task file"
  expect_out "**REST API**: Yes"

t "GraphQL API: Yes fires too"
  run_tech "$repo" "$base" "$(task '- **GraphQL API**: yes\n')"
  expect_out "$CONTRACT_ONLY"

t "REST API: No and GraphQL API: No do not fire"
  run_tech "$repo" "$base" "$(task '- **REST API**: No\n- **GraphQL API**: No\n')"
  expect_out "$ALWAYS"$'\n'

t "each named boundary fires: OpenAPI, Swagger, AsyncAPI, gRPC, protobuf, webhook, external or third-party API/service/system"
  for line in 'Publish the OpenAPI document' 'Serve swagger docs' 'Emit AsyncAPI events' \
              'A gRPC call to rates' 'Encode with protobuf' 'Handle the Stripe webhooks' \
              'Calls an external API' 'Wraps a third-party service' 'Talks to the external system'; do
    run_tech "$repo" "$base" "$(task "## Task Description\n\n$line.\n")"
    expect_out "$CONTRACT_ONLY"
  done

t "the task file is read case-insensitively and with CRLF line endings"
  run_tech "$repo" "$base" "$(task '## Task Description\r\n\r\nCALLS AN EXTERNAL API.\r\n')"
  expect_out "$CONTRACT_ONLY"
  expect_no_out $'\r'

# --- contract does NOT fire: the task file ----------------------------------

t "a bare API, an external dependency, or a keyword inside a word does not fire"
  run_tech "$repo" "$base" "$(task '## Task Description\n\nAdd a public API method. Bump an external dependency.\nThe webhooksmith and grpcurl tools stay.\n')"
  expect_out "$ALWAYS"$'\n'

t "a boundary named only in the Trust Ledger or the Guard & Recovery Log does not fire — that is the resolver's own record"
  run_tech "$repo" "$base" "$(task '# t\n\n## Trust Ledger\n\nCalls an external API.\n')"
  expect_out "$ALWAYS"$'\n'
  run_tech "$repo" "$base" "$(task '# t\n\n## Guard & Recovery Log\n\n- techniques: OpenAPI\n')"
  expect_out "$ALWAYS"$'\n'

t "control: the same words above the Trust Ledger fire"
  run_tech "$repo" "$base" "$(task '# t\n\nCalls an external API.\n\n## Trust Ledger\n')"
  expect_out "$CONTRACT_ONLY"

t "the shipped task template does not fire"
  run_tech "$repo" "$base" "$ROOT/templates/task-template.md"
  expect_out "$ALWAYS"$'\n'

# --- both, and the evidence --------------------------------------------------

t "both new techniques fire together, in a fixed order"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/rates_client.py 'try:\n    get()\nexcept TimeoutError:\n    pass\n'
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "TECHNIQUES: mutation, edge-case, fault-injection, contract"$'\n'
  expect_out "why: fault-injection: src/rates_client.py"
  expect_out "why: contract: src/rates_client.py (client module)"

t "many contract files: three are named, the rest counted"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  for n in 1 2 3 4 5; do put "$repo" "src/c${n}_client.py" 'x = 1\n'; done
  commit "$repo"
  run_tech "$repo" "$base" "$NOTASK"
  expect_out "$CONTRACT_ONLY"
  expect_out "and 2 more"
  expect_no_out "src/c4_client.py"

# --- characterization: only on a Technology task (Phase 60) -----------------

CHAR_ONLY='TECHNIQUES: mutation, edge-case, characterization'
CHAR_NOT_YET='why: characterization: not run — Technology work-item type does not exist yet (Phase 60)'

# The real Work Item Types, read from the taxonomy the linter enforces, so a value
# Phase 60 adds is tested here the day it lands.
# shellcheck source=../../scripts/lib/taxonomy-sets.sh
. "$ROOT/scripts/lib/taxonomy-sets.sh"
taxonomy_load "$ROOT/context/canonical-taxonomy.md" adversarial-techniques-test WORK_ITEM_TYPES

repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
put "$repo" src/total.py 'def total(xs):\n    return sum(xs)\n'
commit "$repo"

t "a task whose Work Item Type is Technology fires characterization, naming the field"
  run_tech "$repo" "$base" "$(task '# upgrade\n\n**Work Item Type**: Technology\n')"
  expect_exit 0
  expect_out "$CHAR_ONLY"$'\n'
  expect_out "why: characterization: task file (Work Item Type: Technology)"

t "the field without bold, with CRLF and spaces around the value, fires too"
  run_tech "$repo" "$base" "$(task 'Work Item Type:   Technology  \r\n')"
  expect_out "$CHAR_ONLY"
  expect_no_out $'\r'

t "no real Work Item Type fires characterization"
  for v in "${WORK_ITEM_TYPES[@]}"; do
    [ "$v" = Technology ] && continue
    run_tech "$repo" "$base" "$(task "# t\n\n**Work Item Type**: $v\n")"
    expect_out "$ALWAYS"$'\n'
    expect_out "why: characterization: not run"
  done

t "the not-run reason says Technology does not exist yet — and goes red the day Phase 60 adds it"
  run_tech "$repo" "$base" "$NOTASK"
  if taxonomy_in_list Technology WORK_ITEM_TYPES; then
    expect_no_out "does not exist yet"
  else
    expect_out "$CHAR_NOT_YET"
  fi

t "the value is matched exactly, as taxonomy-lint's work-item-type check does: not lower case, not a longer value"
  for v in technology 'Technology Upgrade' 'NFR Infrastructure (Technology)'; do
    run_tech "$repo" "$base" "$(task "**Work Item Type**: $v\n")"
    expect_out "$ALWAYS"$'\n'
  done

t "Technology in prose, or in another field, does not fire"
  run_tech "$repo" "$base" "$(task '# t\n\nUpgrade the Technology stack.\n**Radar Quadrant**: Technology\n')"
  expect_out "$ALWAYS"$'\n'

t "the first Work Item Type line decides"
  run_tech "$repo" "$base" "$(task '**Work Item Type**: End-User Feature\n**Work Item Type**: Technology\n')"
  expect_out "$ALWAYS"$'\n'

t "a Technology field below the Trust Ledger does not fire — that is the resolver's own record"
  run_tech "$repo" "$base" "$(task '# t\n\n## Trust Ledger\n\n**Work Item Type**: Technology\n')"
  expect_out "$ALWAYS"$'\n'

t "control: the same field above the Trust Ledger fires"
  run_tech "$repo" "$base" "$(task '# t\n\n**Work Item Type**: Technology\n\n## Trust Ledger\n')"
  expect_out "$CHAR_ONLY"

t "all four extra-cost techniques fire together, characterization last"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/rates_client.py 'try:\n    get()\nexcept TimeoutError:\n    pass\n'
  commit "$repo"
  run_tech "$repo" "$base" "$(task '**Work Item Type**: Technology\n')"
  expect_out "TECHNIQUES: mutation, edge-case, fault-injection, contract, characterization"$'\n'

# === Bug-hunt regression cases ============================================
# Bug hunt 2026-11-06, area B. Each BUG-id was a defect, fixed and recorded in CHANGELOG.md;
# each case keeps the control beside it.

# --- BUG-151 ---------------------------------------------------------------------------
# The changed-line walker takes a file's path from the diff's `+++ b/<path>` line and drops
# the first two characters, assuming git's a/ and b/ prefixes. A repo with diff.noprefix (or
# diff.srcPrefix / diff.dstPrefix) changed them, so clients/stripe.py
# was read as ients/stripe.py: no clients/ folder, and the contract technique did not run.
# The script now pins --src-prefix=a/ --dst-prefix=b/, as it pins --no-color.

# mk_contract_repo -- a baseline, then a phase commit adding a root-level clients/ module.
mk_contract_repo() {
  local d
  d=$(mk_repo tech-prefix)
  put "$d" task.md '# total: add up a list\n\n## Task Description\n\nSum the numbers.\n'
  commit "$d" task >/dev/null 2>&1
  put "$d" clients/stripe.py 'def charge():\n    return 1\n'
  commit "$d" >/dev/null 2>&1
  printf '%s' "$d"
}

t "BUG-151: a clients/ module triggers the contract technique when the repo sets diff.noprefix"
  repo=$(mk_contract_repo)
  git -C "$repo" config diff.noprefix true
  run_tech "$repo" "$(git -C "$repo" rev-parse HEAD~1)" "$repo/task.md"
  expect_exit 0
  expect_out "why: contract: clients/stripe.py"

t "BUG-151: ... and when it sets its own diff.srcPrefix and diff.dstPrefix"
  repo=$(mk_contract_repo)
  git -C "$repo" config diff.srcPrefix "old/"
  git -C "$repo" config diff.dstPrefix "new/"
  run_tech "$repo" "$(git -C "$repo" rev-parse HEAD~1)" "$repo/task.md"
  expect_exit 0
  expect_out "why: contract: clients/stripe.py"

t "BUG-151 control: the same module triggers the contract technique with git's default prefixes"
  repo=$(mk_contract_repo)
  run_tech "$repo" "$(git -C "$repo" rev-parse HEAD~1)" "$repo/task.md"
  expect_exit 0
  expect_out "why: contract: clients/stripe.py"
