#!/usr/bin/env bash
# Tests for scripts/adversarial-techniques.sh — which attack techniques the adversarial
# verifier runs on a phase (ROADMAP.md Phase 87 Wave 1a; docs/adversarial-technique-gating-design.md § 6).
#
# The script, not the agent, decides this. What is pinned hardest:
#   1. `mutation, edge-case` always run, and are the whole list when nothing else fires —
#      the common case must cost nothing extra (design § 11.2).
#   2. `fault-injection` fires on an error-handling keyword in a CHANGED PRODUCTION line:
#      committed, uncommitted or untracked, added or removed. Not on a test, not on prose,
#      not on a line that was already there, not on a word that only contains the keyword.
#   3. Every decision is printed with its reason (Wave 0 D1), fired or not.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
TECH="$ROOT/scripts/adversarial-techniques.sh"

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
  run_tech "$TEST_TMP" HEAD
  expect_exit 2
  expect_out "not a git repository"

t "usage: a base ref that does not exist exits 2"
  repo=$(mk_repo)
  run_tech "$repo" no-such-ref
  expect_exit 2
  expect_out "base ref not found"

# --- the always-on pair ----------------------------------------------------

t "a diff with no error handling runs only mutation and edge-case"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/total.py 'def total(xs):\n    return sum(xs)\n'
  commit "$repo"
  run_tech "$repo" "$base"
  expect_exit 0
  expect_out "$ALWAYS"$'\n'
  expect_no_out "fault-injection, "
  expect_out "why: mutation, edge-case: always"

t "the decision not to run fault-injection is logged with its reason"
  expect_out "why: fault-injection: not run"

t "an empty diff still prints the always-on pair, exit 0"
  repo=$(mk_repo)
  run_tech "$repo" HEAD
  expect_exit 0
  expect_out "$ALWAYS"

# --- fault-injection fires --------------------------------------------------

t "a committed except branch fires fault-injection, naming the file and keyword"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/client.py 'def fetch(c):\n    try:\n        return c.get()\n    except TimeoutError:\n        return None\n'
  commit "$repo"
  run_tech "$repo" "$base"
  expect_exit 0
  expect_out "$FIRED"
  expect_out "why: fault-injection: src/client.py"

t "an uncommitted change fires — Step 8b runs before the phase commit"
  repo=$(mk_repo)
  put "$repo" src/a.py 'x = 1\n'
  commit "$repo" base
  base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/a.py 'x = 1\nfor attempt in retry(3):\n    pass\n'
  run_tech "$repo" "$base"
  expect_out "$FIRED"

t "an untracked new file fires — the no-spec path commits nothing before the step"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/new_client.go 'func get() error {\n\tif err != nil {\n\t\treturn err\n\t}\n}\n'
  run_tech "$repo" "$base"
  expect_out "$FIRED"
  expect_out "src/new_client.go"

t "a removed fallback line fires — removing handling touches it"
  repo=$(mk_repo)
  put "$repo" src/b.ts 'const v = load() ?? fallbackValue;\nconst w = 2;\n'
  commit "$repo" base
  base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/b.ts 'const v = load();\nconst w = 2;\n'
  commit "$repo"
  run_tech "$repo" "$base"
  expect_out "$FIRED"

t "a keyword inside a camelCase name fires (withRetry, requestTimeout)"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/c.js 'const r = await withRetry(call, { requestTimeout: 5 });\n'
  commit "$repo"
  run_tech "$repo" "$base"
  expect_out "$FIRED"

t "a CRLF file is read the same as an LF one"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/d.py 'try:\r\n    go()\r\nexcept:\r\n    pass\r\n'
  commit "$repo"
  run_tech "$repo" "$base"
  expect_out "$FIRED"
  expect_no_out $'\r'

# --- fault-injection does NOT fire ------------------------------------------

t "a short keyword inside another word does not fire (entry, country)"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/e.py 'entry = country_code\nretrieve = 1\n'
  commit "$repo"
  run_tech "$repo" "$base"
  expect_out "$ALWAYS"$'\n'

t "control: the same short keyword as a whole word fires"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/e.py 'entry = country_code\ntry:\n    go()\nfinally:\n    stop()\n'
  commit "$repo"
  run_tech "$repo" "$base"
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
  run_tech "$repo" "$base"
  expect_out "$ALWAYS"$'\n'

t "a keyword only in prose does not fire (.md, .txt, .rst)"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" README.md 'Calls retry three times, then falls back.\n'
  put "$repo" docs/notes.txt 'timeout is 5s\n'
  put "$repo" docs/guide.rst 'raise on failure\n'
  commit "$repo"
  run_tech "$repo" "$base"
  expect_out "$ALWAYS"$'\n'

t "control: the same keyword in a production file beside them fires"
  put "$repo" src/f.py 'raise ValueError()\n'
  commit "$repo"
  run_tech "$repo" "$base"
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
  run_tech "$repo" "$base"
  expect_out "$ALWAYS"$'\n'

t "a keyword only in a hunk header's function name does not fire"
  repo=$(mk_repo)
  put "$repo" src/h.py 'def retry_fetch():\n    a = 1\n    b = 2\n    c = 3\n    d = 4\n'
  commit "$repo" base
  base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/h.py 'def retry_fetch():\n    a = 1\n    b = 2\n    c = 3\n    d = 5\n'
  commit "$repo"
  run_tech "$repo" "$base"
  expect_out "$ALWAYS"$'\n'

t "a changed line that starts with ++ is still read as content, not a header"
  repo=$(mk_repo)
  put "$repo" src/i.c 'int f() {\n  i = 0;\n}\n'
  commit "$repo" base
  base=$(git -C "$repo" rev-parse HEAD)
  put "$repo" src/i.c 'int f() {\n++ retries;\n}\n'
  commit "$repo"
  run_tech "$repo" "$base"
  expect_out "$FIRED"

# --- the evidence stays short ----------------------------------------------

t "many matching files: three are named, the rest counted"
  repo=$(mk_repo); base=$(git -C "$repo" rev-parse HEAD)
  for n in 1 2 3 4 5; do put "$repo" "src/m$n.py" 'raise X\n'; done
  commit "$repo"
  run_tech "$repo" "$base"
  expect_out "$FIRED"
  expect_out "and 2 more file(s)"
  expect_no_out "src/m4.py"
