#!/usr/bin/env bash
# Tests for scripts/lib/profile.sh (ROADMAP.md Phase 69): profile_command, the one reader of
# .sparkle/profile.md's `## Commands` section; profile_command_state; and profile_docs, the list of
# the project's own docs that the probe's DOCS section and the provenance scan share.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
# shellcheck source=../../scripts/lib/profile.sh
. "$REPO_ROOT/scripts/lib/profile.sh"

# mk_pf <text> -- PF, a file holding <text>.
mk_pf() { PF=$(mktemp "$TEST_TMP/profile.XXXXXX"); printf '%s\n' "$1" > "$PF"; }

# ---------------------------------------------------------------------------
# profile_command
# ---------------------------------------------------------------------------

t "profile_command: the first block under ### <Name> in ## Commands"
  mk_pf '## Commands
### Install
```bash
pip install -e .
```
### Full Suite
```bash
pytest -q
```'
  [ "$(profile_command "$PF" Install)" = "pip install -e ." ] && _ok || _no "Install"
  [ "$(profile_command "$PF" "Full Suite")" = "pytest -q" ] && _ok || _no "Full Suite"

t "profile_command: a ### Install outside ## Commands is not read"
  mk_pf '## Testing
### Install
```bash
touch wrong
```
## Commands
### Test
```bash
pytest
```'
  [ -z "$(profile_command "$PF" Install)" ] && _ok || _no "read an Install outside ## Commands"
  [ "$(profile_command "$PF" Test)" = "pytest" ] && _ok || _no "Test"

t "profile_command: a heading in a later section ends ## Commands"
  mk_pf '## Commands
### Test
```bash
pytest
```
## Known Failures
### Install
```bash
touch wrong
```'
  [ -z "$(profile_command "$PF" Install)" ] && _ok || _no "read an Install after ## Commands ended"

t "profile_command: comments, blank lines and [placeholders] are left out; [ -f x ] is kept"
  mk_pf '## Commands
### Install
```bash
# a comment

[Your command, e.g., npm ci]
[ -f package-lock.json ] && npm ci
```'
  [ "$(profile_command "$PF" Install)" = "[ -f package-lock.json ] && npm ci" ] && _ok || _no "got '$(profile_command "$PF" Install)'"

t "profile_command: a [[ ]] test, a [ ] test and a [Type]:: call are commands (BUG-330)"
  mk_pf '## Commands
### Test
```bash
[[ -f package.json ]] && npm test
[Environment]::Exit(0)
[your test command]
```'
  [ "$(profile_command "$PF" Test)" = "[[ -f package.json ]] && npm test
[Environment]::Exit(0)" ] && _ok || _no "got '$(profile_command "$PF" Test)'"

t "profile_command_state: a block of one [[ ]] line is a command (BUG-330)"
  mk_pf '## Commands
### Test
```bash
[[ -f package.json ]] && npm test
```'
  [ "$(profile_command_state "$PF" Test)" = command ] && _ok || _no "got '$(profile_command_state "$PF" Test)'"

t "profile_is_placeholder: only a whole [..] line is one (BUG-330)"
  profile_is_placeholder "[your command]" && _ok || _no "[your command] is a placeholder"
  profile_is_placeholder "  [your command]  " && _ok || _no "indented placeholder"
  profile_is_placeholder "[[ -f x ]] && y" && _no "[[ ]] && is a command" || _ok
  profile_is_placeholder "[Environment]::Exit(0)" && _no "a type literal is a command" || _ok

t "profile_command: a # comment line inside another block is never taken for a heading"
  mk_pf '## Commands
### Build
```bash
# ## Commands
make
```
### Install
```bash
npm ci
```'
  [ "$(profile_command "$PF" Install)" = "npm ci" ] && _ok || _no "Install"
  [ "$(profile_command "$PF" Build)" = "make" ] && _ok || _no "Build"

t "profile_command: only the first block, only the exact heading, only the first such heading"
  mk_pf '## Commands
### Installation
```bash
wrong
```
### Install
```bash
first
```
```bash
second
```
### Install
```bash
third
```'
  [ "$(profile_command "$PF" Install)" = "first" ] && _ok || _no "got '$(profile_command "$PF" Install)'"

t "profile_command: None: <reason> prints nothing; a missing heading or file prints nothing"
  mk_pf '## Commands
### Lint
None: no linter is configured.'
  [ -z "$(profile_command "$PF" Lint)" ] && _ok || _no "Lint"
  [ -z "$(profile_command "$PF" Build)" ] && _ok || _no "Build"
  [ -z "$(profile_command "$TEST_TMP/nope.md" Build)" ] && _ok || _no "missing file"

t "profile_command: a CRLF file is read without the CRs"
  mk_pf '## Commands
### Install
```bash
npm ci
```'
  sed -i 's/$/\r/' "$PF"
  [ "$(profile_command "$PF" Install)" = "npm ci" ] && _ok || _no "got '$(profile_command "$PF" Install | od -c | head -2)'"

t "profile_command: a multi-line command keeps every line"
  mk_pf '## Commands
### Install
```bash
cd app
npm ci
```'
  [ "$(profile_command "$PF" Install)" = "cd app
npm ci" ] && _ok || _no "lines lost"

# ---------------------------------------------------------------------------
# profile_command_state
# ---------------------------------------------------------------------------

t "profile_command_state: command, none, empty and absent"
  mk_pf '## Commands
### Install
```bash
npm ci
```
### Lint
None: no linter is configured.
### Build
```bash
# nothing yet
```
### Latency
Some text and no block.'
  [ "$(profile_command_state "$PF" Install)" = command ] && _ok || _no "Install"
  [ "$(profile_command_state "$PF" Lint)" = none ] && _ok || _no "Lint"
  [ "$(profile_command_state "$PF" Build)" = empty ] && _ok || _no "Build"
  [ "$(profile_command_state "$PF" Latency)" = empty ] && _ok || _no "Latency"
  [ "$(profile_command_state "$PF" Run)" = absent ] && _ok || _no "Run"
  [ "$(profile_command_state "$TEST_TMP/nope.md" Run)" = absent ] && _ok || _no "no file"

# ---------------------------------------------------------------------------
# profile_docs
# ---------------------------------------------------------------------------

# mk_docs <path>... -- R, a repo that tracks each path.
mk_docs() { R=$(mk_repo); commit_files "$R" "$@"; }

t "profile_docs: the root docs, docs/ to two levels, ADR folders, CI workflows"
  mk_docs README.md readme.rst CONTRIBUTING.md ARCHITECTURE.md AGENTS.md CLAUDE.md .editorconfig \
    docs/a.md docs/sub/b.md docs/sub/deep/c.md docs/adr/0001.md docs/decisions/0002.md adr/0003.md ADR-0004.md \
    .github/workflows/ci.yml .github/workflows/deploy.yaml .gitlab-ci.yml src/main.py LICENSE docs/notes.txt
  OUTPUT=$(profile_docs "$R")
  for p in README.md readme.rst CONTRIBUTING.md ARCHITECTURE.md AGENTS.md CLAUDE.md .editorconfig docs/a.md docs/sub/b.md \
           docs/adr/0001.md docs/decisions/0002.md adr/0003.md ADR-0004.md .github/workflows/ci.yml .github/workflows/deploy.yaml .gitlab-ci.yml; do
    expect_out "$p"
  done
  expect_no_out "docs/sub/deep/c.md"
  expect_no_out "src/main.py"
  expect_no_out "LICENSE"
  expect_no_out "docs/notes.txt"

t "profile_docs: names match without regard to case, at the root only"
  mk_docs Readme.md contributing.md src/README.md
  OUTPUT=$(profile_docs "$R")
  expect_out "Readme.md"
  expect_out "contributing.md"
  expect_no_out "src/README.md"

t "profile_docs: a gitignored or untracked path is never a doc"
  mk_docs README.md
  printf '.untracked/\n' > "$R/.gitignore"; mkdir -p "$R/.untracked"
  printf '# x\n' > "$R/.untracked/report.html"; printf '# y\n' > "$R/docs-extra.md"; mkdir -p "$R/docs"; printf '# z\n' > "$R/docs/new.md"
  git -C "$R" add .gitignore; git -C "$R" commit -qm ignore
  OUTPUT=$(profile_docs "$R")
  expect_out "README.md"
  expect_no_out ".untracked"
  expect_no_out "docs/new.md"

t "profile_docs: docs/ is capped at the first 40, ADR files at 40 more"
  files=(); for i in $(seq -w 1 45); do files+=("docs/g$i.md" "docs/adr/a$i.md"); done
  mk_docs "${files[@]}"
  n=$(profile_docs "$R" | grep -c '^docs/g'); [ "$n" = 40 ] && _ok || _no "docs: $n"
  n=$(profile_docs "$R" | grep -c '^docs/adr/'); [ "$n" = 40 ] && _ok || _no "adr: $n"

t "profile_docs: a doc whose name has a non-ASCII letter is listed (BUG-331)"
  mk_docs "docs/guía.md" docs/guide.md
  OUTPUT=$(profile_docs "$R")
  expect_out "docs/guide.md"
  expect_out "docs/guía.md"

t "profile_docs: not a git checkout prints nothing"
  d=$(mktemp -d "$TEST_TMP/plain.XXXXXX"); printf '# x\n' > "$d/README.md"
  [ -z "$(profile_docs "$d")" ] && _ok || _no "listed files outside a checkout"
