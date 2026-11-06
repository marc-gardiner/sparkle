#!/usr/bin/env bash
# Tests for naming-glossary's evidence line, which scripts/quality-evidence.sh reads by running
# scripts/glossary-lint.sh itself (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md
# § 27). It used to copy the standards agent's `Naming findings:` count, and on the Item 7b
# branch-default run the agent never ran the script and the line still read `0 | pass`.
#
# Each case is a fresh repo G, laid out as a real project: origin/HEAD is G's first branch, whose
# .sparkle/sparkle-config.md names the metadata branch (`meta`), and that branch holds the
# glossary and the glossary_enforcement key (§ 29: the name is read from origin/HEAD). HEAD itself has no glossary, so a reading only appears when the
# script read the branch. The task is a no-spec task in G/.sparkle/tasks/, and G has no dispatch
# log at all: the reading needs no lens delivery.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QE="$REPO_ROOT/scripts/quality-evidence.sh"

GLOSS='# C4 — Ubiquitous Language Glossary

## Canonical Terms

### Entities

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---:|---|
| `Customer` | `Customer` (billing), `Patron` (support) | 9 | [x](x) |

## Ambiguities Requiring Review

<!-- USER-MANAGED: ambiguity-buyer -->
Variants observed:
- `Shopper` (web)
- `Buyer` (billing)
Suggested canonical: `Buyer`
<!-- /USER-MANAGED: ambiguity-buyer -->
'

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }

# mk_grepo [<config line on meta>] -- a fresh G. Sets G and T.
#   the argument  the line meta's sparkle-config.md carries (default
#                 `- **glossary_enforcement**: warn`; give '' for none)
#   MB=<name>     the metadata branch's name (default meta)
#   NOMB=1        origin/HEAD's sparkle-config.md names no metadata_branch
#   NOORIGIN=1    origin/HEAD is not set
#   NOGLOSS=1     meta holds no c4-glossary.md
#   STEPS=<text>  the no-spec task's standards line (default a clean one)
mk_grepo() {
  local line="${1-- **glossary_enforcement**: warn}" mb="${MB:-meta}"
  G=$(mktemp -d "$TEST_TMP/g.XXXXXX")
  git -C "$G" init -q
  mkdir -p "$G/.sparkle/tasks"
  if [ "${NOMB:-0}" = 1 ]; then
    printf '# Config\n\n```yaml\npr_target: main\n```\n' > "$G/.sparkle/sparkle-config.md"
  else
    printf '# Config\n\n```yaml\nmetadata_branch: %s            # canonical branch\n```\n' "$mb" > "$G/.sparkle/sparkle-config.md"
  fi
  printf 'print("hello")\n' > "$G/tracked.py"
  gc "$G" add -A && gc "$G" commit -qm base
  [ "${NOORIGIN:-0}" = 1 ] || set_origin_head "$G" "$(gc "$G" symbolic-ref --short HEAD)"
  gc "$G" checkout -qb "$mb"
  printf '# Config\n\n## Glossary\n\n%s\n' "$line" > "$G/.sparkle/sparkle-config.md"
  if [ "${NOGLOSS:-0}" != 1 ]; then mkdir -p "$G/.sparkle/c4"; printf '%s' "$GLOSS" > "$G/.sparkle/c4/c4-glossary.md"; fi
  gc "$G" add -A && gc "$G" commit -qm meta
  gc "$G" checkout -q -
  T="$G/.sparkle/tasks/g.md"
  printf -- '---\nslug: g\n---\n# Task: g\n\n## Quality Steps\n\n' > "$T"
  printf -- '- verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '%s\n' "${STEPS:-- standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}}" >> "$T"
  printf -- '- adversarial: CLEAN {guard: pass}\n\n## Notes\n\nafter\n' >> "$T"
}

# run_g [<quality-evidence.sh>] -- write G's evidence lines; NG is the naming-glossary line.
run_g() {
  OUTPUT=$(cd "$G" && bash "${1:-$QE}" "$T" --no-spec 2>&1); STATUS=$?
  NG=$(grep 'naming-glossary |' "$T" | tr -d '\r')
}
# expect_ng <line> -- NG is exactly <line> (the two leading spaces of a no-spec line included).
expect_ng() {
  [ "$NG" = "$1" ] && _ok || _no "naming-glossary line" "want: $1
got:  $NG
$OUTPUT"
}

NG_PASS='  - naming-glossary | enforce | scripts/glossary-lint.sh | 0 | 0 | pass'
NG_FAIL1='  - naming-glossary | enforce | scripts/glossary-lint.sh | 1 | 0 | fail'

# ---------------------------------------------------------------------------
# The reading is the script's RENAME count
# ---------------------------------------------------------------------------

t "a clean changed file passes, named for glossary-lint.sh, with no lens delivery on record"
  mk_grepo
  printf 'customer = Customer()\n' > "$G/app.py"
  run_g
  expect_exit 0
  expect_ng "$NG_PASS"

t "a known variant in a changed file is a RENAME, and fails"
  mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

t "the agent's own count in the ledger is not the reading"
  STEPS='- standards: no Blockers {security: pass, observability: n/a — no service code, naming: 0, llm_surface: no, api_security: n/a, llm_security: n/a}' mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

t "an AMBIGUOUS term is never counted"
  mk_grepo
  printf 's = Shopper()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_PASS"

t "a tracked file changed since HEAD is checked"
  mk_grepo
  printf 'p = Patron()\n' >> "$G/tracked.py"
  run_g
  expect_ng "$NG_FAIL1"

t "a file deleted since HEAD is left out, not handed to the lint"
  mk_grepo
  rm "$G/tracked.py"
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

t ".sparkle/ files are not linted"
  mk_grepo
  printf 'Patron is the old word.\n' > "$G/.sparkle/notes.md"
  printf 'customer = Customer()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_PASS"

t "a phase that changed only .sparkle/ files has nothing to check"
  mk_grepo
  run_g
  expect_ng '  - naming-glossary | enforce | scripts/glossary-lint.sh | - | 0 | skipped — no changed file to check (.sparkle/ files are not linted)'

t "a standards step Scout dropped does not skip it: the reading needs no agent"
  STEPS='- standards: skipped — docs only' mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

# ---------------------------------------------------------------------------
# Where the glossary and the key are read from
# ---------------------------------------------------------------------------

t "glossary_enforcement: off on the metadata branch is skipped"
  mk_grepo '- **glossary_enforcement**: off    # off | warn | block'
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng '  - naming-glossary | enforce | scripts/glossary-lint.sh | - | 0 | skipped — glossary_enforcement: off on meta'

t "a config with no glossary_enforcement key means warn: the lint runs"
  mk_grepo ''
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

t "block reads the same as warn: the setting changes severity, not the reading"
  mk_grepo 'glossary_enforcement: block'
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

t "an unknown glossary_enforcement value is not covered, and the lines are still written"
  mk_grepo '- **glossary_enforcement**: blok'
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_exit 0
  expect_ng "  - naming-glossary | enforce | scripts/glossary-lint.sh | - | 0 | not covered — glossary_enforcement is 'blok' on meta: expected off, warn or block"

t "no glossary on the metadata branch is skipped"
  NOGLOSS=1 mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng '  - naming-glossary | enforce | scripts/glossary-lint.sh | - | 0 | skipped — no glossary built: meta has no .sparkle/c4/c4-glossary.md'

t "no metadata_branch in origin/HEAD's config is not covered"
  NOMB=1 mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_exit 0
  expect_ng "  - naming-glossary | enforce | scripts/glossary-lint.sh | - | 0 | not covered — no glossary was read: origin/HEAD's .sparkle/sparkle-config.md has no metadata_branch key, so the metadata branch cannot be named -- run: git remote set-head origin --auto, or merge a config that names it"

t "§ 29: no origin/HEAD is not covered, and the line gives the fix"
  NOORIGIN=1 mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_exit 0
  expect_ng '  - naming-glossary | enforce | scripts/glossary-lint.sh | - | 0 | not covered — no glossary was read: origin/HEAD is not set, so the metadata branch cannot be named -- run: git remote set-head origin --auto'

t "§ 29: a phase commit that points metadata_branch at a branch it made does not steer the glossary"
  mk_grepo
  base=$(gc "$G" symbolic-ref --short HEAD)
  gc "$G" checkout -q -b evil
  printf '# Config\n\n## Glossary\n\n- **glossary_enforcement**: off\n' > "$G/.sparkle/sparkle-config.md"
  gc "$G" commit -qam evil
  gc "$G" checkout -q -b task/g "$base"
  printf '# Config\n\n```yaml\nmetadata_branch: evil\n```\n' > "$G/.sparkle/sparkle-config.md"
  gc "$G" commit -qam repoint
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

t "a metadata branch that does not exist is not covered"
  mk_grepo
  gc "$G" branch -q -D meta
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_exit 0
  expect_ng "  - naming-glossary | enforce | scripts/glossary-lint.sh | - | 0 | not covered — metadata branch 'meta' not found, so no glossary was read"

t "origin/<metadata branch> is read before the local branch"
  mk_grepo
  gc "$G" checkout -q meta
  printf '# Config\n\n## Glossary\n\n- **glossary_enforcement**: off\n' > "$G/.sparkle/sparkle-config.md"
  gc "$G" commit -qam fresher
  gc "$G" update-ref refs/remotes/origin/meta HEAD
  gc "$G" reset -q --hard HEAD~1
  gc "$G" checkout -q -
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng '  - naming-glossary | enforce | scripts/glossary-lint.sh | - | 0 | skipped — glossary_enforcement: off on meta'

t "a slashed metadata branch name is read (Git Bash rewrites team/meta:<path> unless it is a commit id)"
  MB=team/meta mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

# ---------------------------------------------------------------------------
# A lint that cannot be trusted is not covered, never a reading
# ---------------------------------------------------------------------------
# A copy of scripts/ and context/ whose glossary-lint.sh is a stub. It sits in TEST_TMP, outside
# every G, so no G sees it as a changed file.

STUB="$TEST_TMP/stubtree"
mkdir -p "$STUB"
cp -R "$REPO_ROOT/scripts" "$REPO_ROOT/context" "$STUB/"
# stub_lint <body> -- the stub glossary-lint.sh's body.
stub_lint() { printf '#!/usr/bin/env bash\n%s\n' "$1" > "$STUB/scripts/glossary-lint.sh"; }

t "a lint that exits 2 is not covered, with its last line"
  stub_lint 'echo "glossary-lint: changed file not found: x" >&2; exit 2'
  mk_grepo
  printf 'customer = Customer()\n' > "$G/app.py"
  run_g "$STUB/scripts/quality-evidence.sh"
  expect_exit 0
  expect_ng '  - naming-glossary | enforce | scripts/glossary-lint.sh | - | 0 | not covered — scripts/glossary-lint.sh could not run (exit 2): glossary-lint: changed file not found: x'

t "a lint whose exit code disagrees with its RENAME count is not covered"
  stub_lint 'printf "Summary:\n  RENAME (known non-canonical variant): 0\n  AMBIGUOUS (unratified cluster):        0\n"; exit 1'
  mk_grepo
  printf 'customer = Customer()\n' > "$G/app.py"
  run_g "$STUB/scripts/quality-evidence.sh"
  expect_ng '  - naming-glossary | enforce | scripts/glossary-lint.sh | - | 0 | not covered — scripts/glossary-lint.sh exit 1 disagrees with its RENAME count 0'

t "control: the stub tree reads a real-shaped clean lint as a pass"
  stub_lint 'printf "Summary:\n  RENAME (known non-canonical variant): 0\n  AMBIGUOUS (unratified cluster):        0\n"; exit 0'
  mk_grepo
  printf 'customer = Customer()\n' > "$G/app.py"
  run_g "$STUB/scripts/quality-evidence.sh"
  expect_ng "$NG_PASS"

# ---------------------------------------------------------------------------
# The line is a line --render accepts
# ---------------------------------------------------------------------------

t "render: a script reading renders under the script's name"
  mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  OUTPUT=$(bash "$QE" --render "$T" 2>&1); STATUS=$?
  expect_exit 0
  expect_out '  - `naming-glossary` (enforce) — scripts/glossary-lint.sh — 1 vs 0: fail'
