#!/usr/bin/env bash
# Tests for scripts/profile-check.sh, the one check of .sparkle/profile.md (ROADMAP.md Phase 69):
# its ten checks, --print, --provenance, and the line between a stale source (a warning) and
# a failing one. scripts/lib/profile.sh's reader and doc list have their own file,
# profile-lib.test.sh.
#
# Every case starts from mk_prof: a repo with README.md, docs/VISION.md and a profile that passes,
# with its blob ids taken from the repo, then breaks one thing.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PCHECK="$REPO_ROOT/scripts/profile-check.sh"
PF=".sparkle/profile.md"

# mk_prof -- R, a repo whose profile passes. purpose is derived from README.md and docs/VISION.md,
# personas is owner-given, layout and commands are values, external-systems is a gap named in
# .sparkle/roadmap/profile-gaps.md, and the rest are none.
mk_prof() {
  R=$(mk_repo)
  mkdir -p "$R/docs" "$R/.sparkle/roadmap"
  printf '# Vision\n\nThis tool helps authors write rules and check that every rule holds across the whole universe of stories.\n' > "$R/docs/VISION.md"
  printf '# Readme\nA thing.\n' > "$R/README.md"
  printf -- '- external-systems — nobody has said\n' > "$R/.sparkle/roadmap/profile-gaps.md"
  git -C "$R" add -A && git -C "$R" commit -qm docs
  B_README=$(git -C "$R" rev-parse HEAD:README.md | cut -c1-12)
  B_VISION=$(git -C "$R" rev-parse HEAD:docs/VISION.md | cut -c1-12)
  cat > "$R/$PF" <<EOF
# Project profile

<!-- sparkle:profile 1 · format: templates/profile-template.md · checked by scripts/profile-check.sh -->

## Purpose
> Derived from README.md, docs/VISION.md — re-run /sparkle:ignite to refresh; edit the source, not this.
- A thing for authors (README, Readme)

## Personas
> Owner-given 2026-11-11 — no project doc holds this; edit it here.
- \`author\` — writes rules

## Layout
| Path | Role | New files | Tests |
|---|---|---|---|
| nsm/ | engine | .py | tests/test_<module>.py |

## Commands
### Install
\`\`\`bash
pip install -e ".[dev]"
\`\`\`
### Test
\`\`\`bash
python -m pytest <files> -q
\`\`\`
One test: \`python -m pytest <file>::<name>\`
### Full Suite
\`\`\`bash
python -m pytest tests/ -q
\`\`\`
### Lint
None: no linter is configured.
### Coverage
\`\`\`bash
python -m pytest --cov --cov-report=xml
\`\`\`
Report: coverage.xml

## Sources
| Question | State | Source | Checked |
|---|---|---|---|
| purpose | derived | README.md, docs/VISION.md | blob $B_README, blob $B_VISION |
| personas | owner | given at ignite | 2026-11-11 |
| principles | none | confirmed at ignite | 2026-11-11 |
| architecture | none | confirmed at ignite | 2026-11-11 |
| layout | value | git ls-files | 2026-11-11 |
| testing | none | confirmed at ignite | 2026-11-11 |
| stack | none | confirmed at ignite | 2026-11-11 |
| external-systems | gap | .sparkle/roadmap/profile-gaps.md | 2026-11-11 |
| commands | value | README.md | blob $B_README |
| known-failures | none | ran at ignite, none failing | 2026-11-11 |
EOF
}

# swap <old> <new> -- replace the first <old> in R's profile with <new> (both literal).
swap() { local c; c=$(cat "$R/$PF"); printf '%s\n' "${c/"$1"/"$2"}" > "$R/$PF"; }
# drop <text> -- remove every line of R's profile holding <text>.
drop() { local c; c=$(grep -vF -- "$1" "$R/$PF"); printf '%s\n' "$c" > "$R/$PF"; }
# chk <args>... -- profile-check from inside R, as a command runs it.
chk() { OUTPUT=$(cd "$R" && bash "$PCHECK" "$@" 2>&1 | tr -d '\r'; exit "${PIPESTATUS[0]}"); STATUS=$?; }

# ---------------------------------------------------------------------------
t "a good profile passes"
  mk_prof; chk
  expect_exit 0
  expect_out "profile-check: PASS"
  expect_no_out "FAIL"

t "a CRLF profile passes the same"
  mk_prof; sed -i 's/$/\r/' "$R/$PF"; chk
  expect_exit 0

t "usage: an unknown flag, a missing profile and a stray argument exit 2"
  mk_prof; chk --skip
  expect_exit 2; expect_out "no override flags"
  chk --file nope.md
  expect_exit 2; expect_out "not found: nope.md"
  chk stray
  expect_exit 2

t "usage: outside a git checkout exits 2"
  d=$(mktemp -d "$TEST_TMP/nogit.XXXXXX"); OUTPUT=$(cd "$d" && bash "$PCHECK" 2>&1); STATUS=$?
  expect_exit 2; expect_out "not a git checkout"

t "the Hello World fixture's profile passes"
  mk_prof; FIX="$REPO_ROOT/benchmark/fixtures/hello-world/.sparkle/profile.md"
  chk --file "$FIX"
  expect_exit 0
  expect_out "profile-check: PASS"

# --- shape shape -----------------------------------------------------------------------------
t "shape: a first line that is not the H1 fails"
  mk_prof; swap "# Project profile" "# Profile"; chk
  expect_exit 1; expect_out "FAIL shape: the first line must be '# Project profile'"

t "shape: no format comment fails"
  mk_prof; drop "sparkle:profile 1"; chk
  expect_exit 1; expect_out "FAIL shape: no '<!-- sparkle:profile N"

t "shape: no Sources section, and two of them, fail"
  mk_prof; swap "## Sources" "## Origins"; chk
  expect_exit 1; expect_out "FAIL shape: expected one '## Sources' section, found 0"
  mk_prof; printf '\n## Sources\n| Question | State | Source | Checked |\n' >> "$R/$PF"; chk
  expect_exit 1; expect_out "found 2"

# --- questions questions, states states ----------------------------------------------------------------
t "questions: a question with no Sources row fails"
  mk_prof; drop "| stack | none"; chk
  expect_exit 1; expect_out "FAIL questions: 'stack' has no row"

t "questions: a question with two rows fails"
  mk_prof; printf '| stack | none | confirmed at ignite | 2026-11-11 |\n| stack | none | again | 2026-11-11 |\n' >> "$R/$PF"; chk
  expect_exit 1; expect_out "FAIL questions: 'stack' has 3 rows"

t "questions: an id that is not a question fails, and so does a row with the wrong column count"
  mk_prof; printf '| risks | none | confirmed at ignite | 2026-11-11 |\n' >> "$R/$PF"; chk
  expect_exit 1; expect_out "FAIL questions: 'risks' in ## Sources is not a question"
  mk_prof; swap "| stack | none | confirmed at ignite | 2026-11-11 |" "| stack | none | confirmed at ignite |"; chk
  expect_exit 1; expect_out "FAIL questions: the Sources row for 'stack' does not have four columns"

t "states: a state outside the five fails"
  mk_prof; swap "| stack | none |" "| stack | maybe |"; chk
  expect_exit 1; expect_out "FAIL states: 'stack' has state 'maybe'"

# --- sections sections ----------------------------------------------------------------------------
t "sections: a gap or none question with a section fails; a value question with none fails"
  mk_prof; swap "## Commands" "## External systems
- a thing

## Commands"; chk
  expect_exit 1; expect_out "FAIL sections: 'external-systems' is gap, so ## External systems must be left out"
  mk_prof; swap "| testing | none |" "| testing | value |"; chk
  expect_exit 1; expect_out "FAIL sections: 'testing' is value, so ## Testing must exist"

t "sections: a section outside the format fails, and so does a repeated one"
  mk_prof; swap "## Commands" "## Risks
- a thing

## Commands"; chk
  expect_exit 1; expect_out "FAIL sections: '## Risks'"
  mk_prof; swap "## Commands" "## Layout
- again

## Commands"; chk
  expect_exit 1; expect_out "FAIL sections: '## Layout' appears twice"

t "sections: a derived section's marker must be there and name the Sources row's paths"
  mk_prof; swap "> Derived from README.md, docs/VISION.md — re-run" "> Derived from README.md — re-run"; chk
  expect_exit 1; expect_out "FAIL sections: ## Purpose says it is derived from 'README.md' but its Sources row says 'README.md, docs/VISION.md'"
  mk_prof; drop "> Derived from README.md"; chk
  expect_exit 1; expect_out "FAIL sections: ## Purpose is derived, so its first line must be"

t "sections: an owner section's marker must be there and carry the Checked date"
  mk_prof; swap "> Owner-given 2026-11-11" "> Owner-given 2026-01-01"; chk
  expect_exit 1; expect_out "says owner-given 2026-01-01 but its Sources row says '2026-11-11'"
  mk_prof; drop "> Owner-given"; chk
  expect_exit 1; expect_out "FAIL sections: ## Personas is owner-given, so its first line must be"

t "sections: a value section carries no derived or owner marker"
  mk_prof; swap "## Layout" "## Layout
> Owner-given 2026-11-11 — no project doc holds this; edit it here."; chk
  expect_exit 1; expect_out "FAIL sections: ## Layout is value (read from the code), so it carries no derived or owner marker"

t "sections: commands and known-failures are Sparkle's own values, never derived or owner"
  mk_prof; swap "| commands | value |" "| commands | owner |"; chk
  expect_exit 1; expect_out "FAIL sections: 'commands' is Sparkle's own value, not owner"

# --- sources sources -----------------------------------------------------------------------------
t "sources: a source that moved is a STALE warning, and the check still passes"
  mk_prof; printf 'a new line\n' >> "$R/docs/VISION.md"; git -C "$R" commit -qam vision; chk
  expect_exit 0
  expect_out "STALE purpose docs/VISION.md"
  expect_no_out "STALE purpose README.md"
  expect_out "profile-check: PASS"

t "sources: a source gone at the ref fails"
  mk_prof; swap "README.md, docs/VISION.md | blob" "README.md, docs/GONE.md | blob"; swap "> Derived from README.md, docs/VISION.md" "> Derived from README.md, docs/GONE.md"; chk
  expect_exit 1; expect_out "FAIL sources: purpose: docs/GONE.md does not exist at HEAD"

t "sources: a derived row with no blob, or the wrong number, or a bad one, fails"
  mk_prof; swap "| blob $B_README, blob $B_VISION |" "| 2026-11-11 |"; chk
  expect_exit 1; expect_out "FAIL sources: purpose: a derived row's Checked cell must hold a 'blob <12 hex>' for each source path"
  mk_prof; swap "blob $B_README, blob $B_VISION" "blob $B_README"; chk
  expect_exit 1; expect_out "FAIL sources: purpose: 2 source path(s) but 1 blob(s)"
  mk_prof; swap "blob $B_README, blob $B_VISION" "blob $B_README, blob xyz"; chk
  expect_exit 1; expect_out "FAIL sources: purpose: 'blob xyz' is not 'blob <12 hex>'"

t "sources: --ref reads the profile and its sources at that ref, not the working tree"
  mk_prof; git -C "$R" add -A; git -C "$R" commit -qm profile
  printf 'more\n' >> "$R/README.md"; git -C "$R" commit -qam readme
  chk --ref HEAD~1
  expect_exit 0; expect_no_out "STALE"
  chk --ref HEAD
  expect_out "STALE purpose README.md"
  swap "# Project profile" "# Other"
  chk --ref HEAD
  expect_exit 0; expect_no_out "FAIL"

t "BUG-521: --ref takes a slashed branch name (Git Bash would rewrite feat/x:path), for the profile, a gap and a source"
  mk_prof; git -C "$R" add -A; git -C "$R" commit -qm profile
  git -C "$R" branch feat/prof
  rm "$R/$PF"
  chk --ref feat/prof
  expect_exit 0; expect_out "profile-check: PASS"
  chk --ref feat/prof --print layout
  expect_exit 0; expect_out "| nsm/ |"

t "BUG-521: --ref that names no commit exits 2 with the ref in the message, and reads nothing"
  mk_prof; git -C "$R" add -A; git -C "$R" commit -qm profile
  git -C "$R" add -A
  chk --ref no/such-branch
  expect_exit 2; expect_out "ref 'no/such-branch' not found"
  chk --ref no/such-branch --print layout
  expect_exit 2; expect_out "ref 'no/such-branch' not found"

# --- gaps gaps --------------------------------------------------------------------------------
t "gaps: a gap row must point at the gaps file, and the file must list the question"
  mk_prof; swap "| external-systems | gap | .sparkle/roadmap/profile-gaps.md |" "| external-systems | gap | elsewhere.md |"; chk
  expect_exit 1; expect_out "FAIL gaps: 'external-systems' is a gap, so its Source must be .sparkle/roadmap/profile-gaps.md"
  mk_prof; printf -- '- stack — x\n' > "$R/.sparkle/roadmap/profile-gaps.md"; chk
  expect_exit 1; expect_out "FAIL gaps: .sparkle/roadmap/profile-gaps.md has no bullet for 'external-systems'"
  mk_prof; rm "$R/.sparkle/roadmap/profile-gaps.md"; chk
  expect_exit 1; expect_out "does not exist or is empty"

t "gaps: a backticked bullet counts, and a bullet naming a longer id does not"
  mk_prof; printf -- '- `external-systems`: x\n' > "$R/.sparkle/roadmap/profile-gaps.md"; chk
  expect_exit 0
  mk_prof; printf -- '- external-systems-extra — x\n' > "$R/.sparkle/roadmap/profile-gaps.md"; chk
  expect_exit 1

# --- commands commands ----------------------------------------------------------------------------
t "commands: a heading outside the closed set, and a repeated one, fail"
  mk_prof; swap "### Lint" "### Deploy"; chk
  expect_exit 1; expect_out "FAIL commands: '### Deploy' is not a command"
  mk_prof; swap "### Lint" "### Install"; chk
  expect_exit 1; expect_out "FAIL commands: '### Install' appears twice"

t "commands: a subsection with a block and a None line, or neither, fails"
  mk_prof; swap "None: no linter is configured." "None: no linter is configured.
\`\`\`bash
ruff check .
\`\`\`"; chk
  expect_exit 1; expect_out "FAIL commands: ### Lint needs exactly one fenced block or exactly one 'None: <reason>' line (found 1 block(s), 1 None line(s))"
  mk_prof; swap "None: no linter is configured." "Nothing here."; chk
  expect_exit 1; expect_out "### Lint needs exactly one fenced block"

t "commands: a block with only comments, and a fence that never closes, fail"
  mk_prof; swap 'pip install -e ".[dev]"' '# nothing'; chk
  expect_exit 1; expect_out "FAIL commands: ### Install has a block with no command line"
  mk_prof
  # an unclosed fence swallows every heading after it, so ## Sources goes ahead of ## Commands
  head=$(sed '/^## Commands/,$d' "$R/$PF"); cmds=$(sed -n '/^## Commands/,/^## Sources/p' "$R/$PF" | sed '$d'); src=$(sed -n '/^## Sources/,$p' "$R/$PF")
  printf '%s\n%s\n%s\n### Run\n```bash\npython app.py\n' "$head" "$src" "$cmds" > "$R/$PF"; chk
  expect_exit 1; expect_out "### Run has a fence that never closes"

t "commands: ## Commands with no subsection fails"
  mk_prof; swap "### Install" "Nothing yet."; for n in Test "Full Suite" Lint Coverage; do swap "### $n" "Text."; done; chk
  expect_exit 1; expect_out "FAIL commands: ## Commands has no ### subsection"

t "commands: Evals and Latency take exactly one command line"
  mk_prof; swap "### Lint" "### Evals
\`\`\`bash
make evals
make more
\`\`\`
### Lint"; chk
  expect_exit 1; expect_out "FAIL commands: ### Evals needs exactly one command line (found 2)"
  mk_prof; swap "### Lint" "### Latency
\`\`\`bash
bash bench.sh
\`\`\`
### Lint"; chk
  expect_exit 0

t "commands: a Coverage block needs a Report line"
  mk_prof; drop "Report: coverage.xml"; chk
  expect_exit 1; expect_out "FAIL commands: ### Coverage has a block but no 'Report: <path>' line"

t "commands: a test line like [ -f x ] is a command, not a placeholder"
  mk_prof; swap 'pip install -e ".[dev]"' '[ -f package-lock.json ] && npm ci'; chk
  expect_exit 0

t "commands: a [[ -f x ]] && test line is a command, not a placeholder (BUG-330)"
  mk_prof; swap 'pip install -e ".[dev]"' '[[ -f package-lock.json ]] && npm ci'; chk
  expect_exit 0

# --- filler filler ------------------------------------------------------------------------------
t "filler: To be determined, TBD, N/A and **Assessed** fail, in any case"
  for w in "To be determined" "tbd" "N/A" "**Assessed**"; do
    mk_prof; swap "- \`author\` — writes rules" "- \`author\` — $w"; chk
    expect_exit 1; expect_out "FAIL filler: line"
  done

t "filler: a [bracketed placeholder] fails, a markdown link and a code span do not"
  mk_prof; swap "- \`author\` — writes rules" "- \`author\` — [Who uses it]"; chk
  expect_exit 1; expect_out "holds a [bracketed placeholder]"
  mk_prof; swap "- \`author\` — writes rules" "- \`author\` — see [the guide](docs/guide.md) and \`tests[0]\`"; chk
  expect_exit 0

t "filler: a whole-line [placeholder] command in a block fails"
  mk_prof; swap 'pip install -e ".[dev]"' '[Your install command, e.g., npm ci]'; chk
  expect_exit 1; expect_out "is a [placeholder] command"

t "filler: words that only contain tbd or n/a do not fail"
  mk_prof; swap "- \`author\` — writes rules" "- \`author\` — writes rules for a tbdx and an in/arc"; chk
  expect_exit 0

t "filler: a <placeholder> in a command block fails and names the command (Chronium's Full Suite and Run)"
  mk_prof; swap 'python -m pytest tests/ -q' 'python -m pytest tests/ -q --junitxml=<the build output file>'; chk
  expect_exit 1; expect_out "FAIL filler: line"; expect_out "in ### Full Suite, holds a <placeholder>"
  mk_prof; swap 'pip install -e ".[dev]"' 'pip install -e ".[dev]" --index-url <url>'; chk
  expect_exit 1; expect_out "in ### Install, holds a <placeholder>"

t "filler: Test's <files> placeholder, a redirection and a <placeholder> outside a block do not fail"
  mk_prof; chk
  expect_exit 0
  mk_prof; swap 'python -m pytest tests/ -q' 'python -m pytest tests/ -q <in.txt >out.txt 2>&1'; chk
  expect_exit 0

# --- secrets secrets -----------------------------------------------------------------------------
# Each fake credential is put together at run time, so this file never holds one: the secrets
# guard reads every commit of it.
PW="Pass""word=chronium_dev_pw"
t "secrets: a password copied into a command fails, naming the line and the pattern (Chronium's Run)"
  mk_prof; swap 'python -m pytest tests/ -q' "python -m pytest tests/ -q --db \"Host=localhost;$PW\""; chk
  expect_exit 1
  expect_out "FAIL secrets: line"; expect_out "Generic secret-looking assignment"
  expect_out "never its value"

t "secrets: a token in prose fails too, once per line, with the token's own label"
  mk_prof; swap "- \`author\` — writes rules" "- \`author\` — uses ghp_$(printf 'a%.0s' $(seq 1 36)) $PW"; chk
  expect_exit 1; expect_out "(GitHub token)"
  [ "$(printf '%s\n' "$OUTPUT" | grep -c 'FAIL secrets:')" = 1 ] && _ok || _no "one secrets line for one line" "$OUTPUT"

t "secrets: a pointer to where the credential lives passes"
  mk_prof; swap 'python -m pytest tests/ -q' 'python -m pytest tests/ -q --db "$CHRONIUM_DB"   # the password is in docker-compose.yml'; chk
  expect_exit 0

# --- size size --------------------------------------------------------------------------------
t "size: a derived section may hold 15 body lines, not 16"
  mk_prof; for i in $(seq 1 14); do swap "- A thing for authors" "- line $i
- A thing for authors"; done; chk
  expect_exit 0
  swap "- A thing for authors" "- one too many
- A thing for authors"; chk
  expect_exit 1; expect_out "FAIL size: ## Purpose has 16 body lines, at most 15"

t "size: an owner section is bounded the same way"
  mk_prof; for i in $(seq 1 15); do swap "- \`author\`" "- line $i
- \`author\`"; done; chk
  expect_exit 1; expect_out "FAIL size: ## Personas has 16 body lines"

t "size: a profile may have 250 lines, not 251"
  mk_prof; n=$(wc -l < "$R/$PF"); pad=$((250 - n)); blank=""
  for i in $(seq 1 "$pad"); do blank="$blank
"; done
  swap "## Sources" "${blank}## Sources"; chk
  expect_exit 0
  swap "## Sources" "
## Sources"; chk
  expect_exit 1; expect_out "FAIL size: the profile has 251 lines, at most 250"

# --- --print --------------------------------------------------------------------------------
t "--print: prints the sections asked for, verbatim, in the order asked, and nothing else"
  mk_prof; chk --print layout,purpose
  expect_exit 0
  expect_out "## Layout
| Path | Role | New files | Tests |
|---|---|---|---|
| nsm/ | engine | .py | tests/test_<module>.py |

## Purpose
> Derived from README.md, docs/VISION.md"
  expect_no_out "## Personas"
  expect_no_out "## Commands"

t "--print: a question with no section prints nothing"
  mk_prof; chk --print stack
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "--print: a STALE line comes first for a stale source of a question asked for"
  mk_prof; printf 'x\n' >> "$R/docs/VISION.md"; git -C "$R" commit -qam v; chk --print layout,purpose
  first=$(printf '%s\n' "$OUTPUT" | head -1)
  [ "$first" = "STALE purpose docs/VISION.md" ] && _ok || _no "first line was '$first'"
  chk --print layout
  expect_no_out "STALE"

t "--print: an unknown id exits 2; --ref reads the profile at the ref"
  mk_prof; chk --print risks
  expect_exit 2; expect_out "unknown question id 'risks'"
  git -C "$R" add -A; git -C "$R" commit -qm p; swap "nsm/" "other/"
  chk --ref HEAD --print layout
  expect_out "| nsm/ |"
  expect_no_out "other/"

# --- --provenance ---------------------------------------------------------------------------
GUIDE_1='Always write the failing test first and only then write the code that makes it pass'
GUIDE_2='Every public function needs a docstring that names its inputs and what it returns'
GUIDE_3='Keep each module small enough that one person can hold the whole thing in mind'
GUIDE_4='Run the linter before every commit so that style never becomes a review topic'

# add_testing <line>... -- a Testing section of those lines, and its Sources row as a value.
add_testing() {
  local body="" l
  for l in "$@"; do body="$body$l
"; done
  swap "| testing | none | confirmed at ignite | 2026-11-11 |" "| testing | value | git ls-files | 2026-11-11 |"
  swap "## Commands" "## Testing
${body}
## Commands"
}
# prov_docs -- R, the good profile, and a tracked docs/GUIDE.md holding the four GUIDE sentences.
prov_docs() {
  mk_prof
  printf '# Guide\n\n%s\n\n%s\n\n%s\n\n%s\n' "$GUIDE_1" "$GUIDE_2" "$GUIDE_3" "$GUIDE_4" > "$R/docs/GUIDE.md"
  git -C "$R" add -A; git -C "$R" commit -qm guide
}
# prov_prof <copied> <filler> -- prov_docs, and a Testing section of <copied> lines copied from the
# guide and <filler> lines that are not.
prov_prof() {
  prov_docs
  local lines=() i g
  for i in $(seq 1 "$1"); do eval "g=\$GUIDE_$i"; lines+=("- $g"); done
  for i in $(seq 1 "$2"); do lines+=("- own note number $i about this project"); done
  add_testing "${lines[@]}"
}

t "provenance: a profile with no copy and no template line reports nothing"
  mk_prof; chk --provenance
  expect_exit 0
  expect_out "profile-check --provenance: .sparkle/profile.md"
  expect_out "template  0 of "
  expect_out "copied    0 of "
  expect_out "findings  none"

t "provenance: a line identical to a template line that holds a <placeholder> counts as template text"
  mk_prof
  add_testing "- <framework, file naming, grouping, mocking, what is not tested, E2E framework: one line each, only those found>"
  chk --provenance
  expect_exit 0
  expect_out "template  1 of "

t "provenance: lines that repeat a run of 8 words from a doc, in a section that is not derived, are copies"
  prov_prof 1 3; chk --provenance
  expect_exit 0
  expect_out "copied    1 of "
  expect_out "findings  none"

t "provenance: 30% of a section is not a finding; over 30% is"
  prov_prof 3 7; chk --provenance
  expect_out "copied    3 of "
  expect_out "findings  none"
  prov_prof 4 6; chk --provenance
  expect_out "FINDING   § Testing: 4 of 10 lines (40%) repeat the project docs with no pointer"
  expect_exit 0

t "provenance: a derived section is never a copy"
  prov_docs; swap "- A thing for authors (README, Readme)" "- $GUIDE_1"; chk --provenance
  expect_out "copied    0 of "

t "provenance: 7 words are not a run of 8"
  prov_docs
  add_testing "- Always write the failing test first and"
  chk --provenance
  expect_out "copied    0 of "

t "provenance: a doc that is gitignored is not compared; tracked, it is"
  mk_prof
  printf 'docs/private/\n' > "$R/.gitignore"; mkdir -p "$R/docs/private"
  printf '# Notes\n\n%s\n' "$GUIDE_1" > "$R/docs/private/notes.md"
  git -C "$R" add .gitignore; git -C "$R" commit -qm ignore
  add_testing "- $GUIDE_1"
  chk --provenance
  expect_out "copied    0 of "
  git -C "$R" add -f docs/private/notes.md; git -C "$R" commit -qm notes; chk --provenance
  expect_out "copied    1 of "

t "provenance: a file named on the command line is the one read; a missing one exits 2"
  mk_prof; cp "$R/$PF" "$R/other.md"; chk --provenance other.md
  expect_exit 0; expect_out "profile-check --provenance: other.md"
  chk --provenance nope.md
  expect_exit 2
