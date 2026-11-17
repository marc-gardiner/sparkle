#!/usr/bin/env bash
# Tests for naming-glossary's evidence line, which scripts/quality-evidence.sh reads by running
# scripts/glossary-lint.sh itself (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md
# § Naming-glossary is read from the script). It used to copy the standards agent's `Naming findings:` count, and on the Item 7b
# branch-default run the agent never ran the script and the line still read `0 | pass`.
#
# Each case is a fresh repo G, laid out as a real project: origin/HEAD is G's first branch, whose
# .sparkle/sparkle-config.md names the metadata branch (`meta`), and that branch holds the
# glossary (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD: the name is read from origin/HEAD). HEAD itself has no glossary, so a reading
# only appears when the script read the branch. The task is a task that drops spec in G/.sparkle/tasks/,
# and G has no dispatch log at all: the reading needs no lens delivery.
#
# naming-glossary has one setting, quality.md's mode (docs/quality-programme-design.md § One setting for naming). The default is advise, so with no
# quality.md a RENAME is reported and fails no enforced dimension. The old sparkle-config.md key,
# glossary_enforcement, is not read at all: no case here reads it, and one checks that no shipped
# plugin file names it.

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
#   the argument  an extra line meta's sparkle-config.md carries (default none)
#   MB=<name>     the metadata branch's name (default meta)
#   NOMB=1        origin/HEAD's sparkle-config.md names no metadata_branch
#   NOORIGIN=1    origin/HEAD is not set
#   NOGLOSS=1     meta holds no c4-glossary.md
#   MODE=<mode>   G's .sparkle/quality.md sets naming-glossary to <mode> (default: no quality.md)
#   STEPS=<text>  the task's standards line (default a clean one)
mk_grepo() {
  local line="${1-}" mb="${MB:-meta}"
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
  printf '# Config\n\n%s\n' "$line" > "$G/.sparkle/sparkle-config.md"
  if [ "${NOGLOSS:-0}" != 1 ]; then mkdir -p "$G/.sparkle/c4"; printf '%s' "$GLOSS" > "$G/.sparkle/c4/c4-glossary.md"; fi
  gc "$G" add -A && gc "$G" commit -qm meta
  gc "$G" checkout -q -
  if [ -n "${MODE:-}" ]; then
    printf '# Quality\n\n```yaml\ndimensions:\n  - id: naming-glossary\n    mode: %s\n```\n' "$MODE" > "$G/.sparkle/quality.md"
  fi
  T="$G/.sparkle/tasks/g.md"
  printf -- '---\nslug: g\n---\n# Task: g\n\n## Trust Ledger\n\n```yaml\n- phase: -\n' > "$T"
  printf -- '  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '%s\n' "${STEPS:-  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}}" >> "$T"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$T"
}

# run_g [<quality-evidence.sh>] -- write G's evidence lines; NG is the naming-glossary line.
run_g() {
  OUTPUT=$(cd "$G" && bash "${1:-$QE}" "$T" - 2>&1); STATUS=$?
  NG=$(grep 'naming-glossary |' "$T" | tr -d '\r')
}
# expect_ng <line> -- NG is exactly <line> (the four leading spaces of a line in the block included).
expect_ng() {
  [ "$NG" = "$1" ] && _ok || _no "naming-glossary line" "want: $1
got:  $NG
$OUTPUT"
}

# The default mode is advise (docs/quality-programme-design.md § One setting for naming): with no quality.md, a RENAME is a reading, never an
# enforced fail.
NG_PASS='    - naming-glossary | advise | scripts/glossary-lint.sh | 0 | 0 | pass'
NG_FAIL1='    - naming-glossary | advise | scripts/glossary-lint.sh | 1 | 0 | fail'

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
  STEPS='  standards: no Blockers {security: pass, observability: n/a — no service code, naming: 0, llm_surface: no, api_security: n/a, llm_security: n/a}' mk_grepo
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
  expect_ng '    - naming-glossary | advise | scripts/glossary-lint.sh | - | 0 | skipped — no changed file to check (.sparkle/ files are not linted)'

t "a standards step Scout dropped does not skip it: the reading needs no agent"
  # Since BUG-270 the task file's `skipped` line alone drops nothing: the drop is Scout's,
  # from the approved graph or (no graph entry) the frontmatter's `dropped:`. Without it the
  # drop never happens and this case cannot tell a skip-on-drop from no skip at all.
  STEPS='  standards: skipped — docs only' mk_grepo
  sed -i 's/^slug: g$/slug: g\ndropped: [standards: docs only]/' "$T"
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"
  # ...and the drop did take: the lens dimensions read skipped.
  OUTPUT=$(tr -d '\r' < "$T")
  expect_out "skipped — standards dropped: docs only"

# ---------------------------------------------------------------------------
# One setting: quality.md's mode (docs/quality-programme-design.md § One setting for naming)
# ---------------------------------------------------------------------------

t "enforce in quality.md: a RENAME fails an enforced dimension"
  MODE=enforce mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_exit 0
  expect_ng '    - naming-glossary | enforce | scripts/glossary-lint.sh | 1 | 0 | fail'

t "enforce in quality.md: a clean file passes"
  MODE=enforce mk_grepo
  printf 'customer = Customer()\n' > "$G/app.py"
  run_g
  expect_ng '    - naming-glossary | enforce | scripts/glossary-lint.sh | 0 | 0 | pass'

t "advise in quality.md reads the same as no quality.md"
  MODE=advise mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

t "off in quality.md: not covered, and the lint does not run"
  MODE=off mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_exit 0
  expect_ng '    - naming-glossary | off | context/lenses/naming-glossary.md | - | 0 | not covered — off in quality.md'

t "a glossary_enforcement key left in the metadata branch's config is not read: off does not skip"
  mk_grepo '- **glossary_enforcement**: off    # off | warn | block'
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

t "a glossary_enforcement key left in the config is not read: an unknown value is no reason"
  mk_grepo 'glossary_enforcement: blok'
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng "$NG_FAIL1"

t "no shipped plugin file names glossary_enforcement: the mode is the one setting"
  # The plugin's own surfaces: what a project's session reads, runs or copies. CHANGELOG.md,
  # ROADMAP.md, docs/ and tests/ are history and are not read by a session.
  hits=$(cd "$REPO_ROOT" && grep -rl 'glossary_enforcement' agents commands context hooks scripts skills templates tools 2>/dev/null)
  [ -z "$hits" ] && _ok || _no "files still naming glossary_enforcement" "$hits"

# ---------------------------------------------------------------------------
# Where the glossary is read from
# ---------------------------------------------------------------------------

t "no glossary on the metadata branch is skipped"
  NOGLOSS=1 mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng '    - naming-glossary | advise | scripts/glossary-lint.sh | - | 0 | skipped — no glossary built: meta has no .sparkle/c4/c4-glossary.md'

t "no metadata_branch in origin/HEAD's config is not covered"
  NOMB=1 mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_exit 0
  expect_ng "    - naming-glossary | advise | scripts/glossary-lint.sh | - | 0 | not covered — no glossary was read: origin/HEAD's .sparkle/sparkle-config.md has no metadata_branch key, so the metadata branch cannot be named -- run: git remote set-head origin --auto, or merge a config that names it"

t "docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD: no origin/HEAD is not covered, and the line gives the fix"
  NOORIGIN=1 mk_grepo
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_exit 0
  expect_ng '    - naming-glossary | advise | scripts/glossary-lint.sh | - | 0 | not covered — no glossary was read: origin/HEAD is not set, so the metadata branch cannot be named -- run: git remote set-head origin --auto'

t "docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD: a phase commit that points metadata_branch at a branch it made does not steer the glossary"
  mk_grepo
  base=$(gc "$G" symbolic-ref --short HEAD)
  gc "$G" checkout -q -b evil
  printf '# Config
' > "$G/.sparkle/sparkle-config.md"   # and no glossary: a reading from here would be skipped
  gc "$G" commit -qam evil
  gc "$G" checkout -q -b feat/g "$base"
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
  expect_ng "    - naming-glossary | advise | scripts/glossary-lint.sh | - | 0 | not covered — metadata branch 'meta' not found, so no glossary was read"

t "origin/<metadata branch> is read before the local branch"
  mk_grepo
  gc "$G" checkout -q meta
  gc "$G" rm -q .sparkle/c4/c4-glossary.md
  gc "$G" commit -qm fresher
  gc "$G" update-ref refs/remotes/origin/meta HEAD
  gc "$G" reset -q --hard HEAD~1
  gc "$G" checkout -q -
  printf 'p = Patron()\n' > "$G/app.py"
  run_g
  expect_ng '    - naming-glossary | advise | scripts/glossary-lint.sh | - | 0 | skipped — no glossary built: meta has no .sparkle/c4/c4-glossary.md'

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
  expect_ng '    - naming-glossary | advise | scripts/glossary-lint.sh | - | 0 | not covered — scripts/glossary-lint.sh could not run (exit 2): glossary-lint: changed file not found: x'

t "a lint whose exit code disagrees with its RENAME count is not covered"
  stub_lint 'printf "Summary:\n  RENAME (known non-canonical variant): 0\n  AMBIGUOUS (unratified cluster):        0\n"; exit 1'
  mk_grepo
  printf 'customer = Customer()\n' > "$G/app.py"
  run_g "$STUB/scripts/quality-evidence.sh"
  expect_ng '    - naming-glossary | advise | scripts/glossary-lint.sh | - | 0 | not covered — scripts/glossary-lint.sh exit 1 disagrees with its RENAME count 0'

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
  expect_out '  - `naming-glossary` (advise, does not block) — scripts/glossary-lint.sh — 1 vs 0: fail'
