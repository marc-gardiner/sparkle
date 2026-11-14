#!/usr/bin/env bash
# Tests for the wiring that shows the sparkle profile's text table in the trust package and in
# `/sparkle:go status` (ROADMAP.md Phase 87, Wave 3c item 1c; docs/quality-programme-design.md
# § 22 D8 and § 23).
#
# The wiring is prose, so most cases read it: context/close/trust-package.md runs
# scripts/quality-profile.sh with --task on the task being closed and pastes what it prints, word
# for word, folded under its own heading; commands/go.md's status runs it with no --task. Both say
# what to do on exit 1 and exit 2, and neither may hand-write the table.
#
# The last cases run the real script, to prove the facts the prose leans on: the task file must
# be saved under its own slug, or the task is counted twice; a project with no quality.md and no
# task file still gets a table; and a metadata branch that is not there is one line, exit 2.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TP="$REPO_ROOT/context/close/trust-package.md"
GO="$REPO_ROOT/commands/go.md"
QP="$REPO_ROOT/scripts/quality-profile.sh"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up
# to, not including, the next line matching stop (to the end when stop never matches). Carriage
# returns are taken off, so a CRLF checkout reads the same.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

STATUS=0

# ---------------------------------------------------------------------------
# The trust package: context/close/trust-package.md
# ---------------------------------------------------------------------------

t "the trust package lists the profile as a source, read only through the script"
  OUTPUT=$(section "$TP" '^## Sources' '^---')
  expect_out '| Sparkle profile | `scripts/quality-profile.sh --ref <metadata_branch> --task "$TASK_FILE"` (below)'

t "the template has a folded Sparkle profile subsection, after Not covered, holding the output verbatim"
  OUTPUT=$(section "$TP" '^## The rendered section' '^[*][*]The Quality bullet')
  expect_out '### Sparkle profile'
  expect_out '<details><summary>Where the project stands on every dimension it chose, with this task counted</summary>'
  expect_out '<the output of `scripts/quality-profile.sh`, verbatim>'
  nc=$(printf '%s\n' "$OUTPUT" | grep -n '^### Not covered' | cut -d: -f1)
  sp=$(printf '%s\n' "$OUTPUT" | grep -n '^### Sparkle profile' | cut -d: -f1)
  if [ -n "$nc" ] && [ -n "$sp" ] && [ "$sp" -gt "$nc" ]; then _ok
  else _no "expected ### Sparkle profile after ### Not covered (lines: not covered=$nc, profile=$sp)"; fi

t "the task file is saved under its own slug, and the profile runs on it with --task"
  OUTPUT=$(section "$TP" '^[*][*]The Quality bullet' '^[*][*]The known-gaps line')
  expect_out 'TASK_FILE="$TASKDIR/<slug>.md"'
  expect_out 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/tasks/<slug>.md > "$TASK_FILE" || { rm -f "$TASK_FILE"; exit 1; }'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-profile.sh --ref <metadata_branch> --quality "$Q" --task "$TASK_FILE" --as-of "$(date -u +%Y-%m-%d)" 2>&1'
  expect_out 'any other name would count the task twice'

t "exit 0 is pasted word for word, with nothing added"
  expect_out '- **Exit 0** → paste everything the profile script printed inside the `<details>` block, word for word.'
  expect_out 'there is no overall score'

t "exit 1 shows the FAIL lines in place of the table and says so in Not covered"
  expect_out '- **Exit 1** → a task file'"'"'s evidence lines, or the quality topology, fail their check.'
  expect_out 'Paste the lines it printed under `### Sparkle profile` in place of the table'
  expect_out 'The sparkle profile — not shown: `scripts/quality-profile.sh` failed (below).'

t "exit 2 shows its one line in place of the table and says so in Not covered"
  expect_out '- **Exit 2** → it could not run'
  expect_out 'paste its one line in place of the table, and add the same `### Not covered` bullet.'

t "the table is never hand-written"
  expect_out 'Never hand-write the table, and never drop the subsection.'

t "the one-screen bound leaves the folded profile out"
  OUTPUT=$(section "$TP" '^[*][*]Bound[*][*]' '^[*][*]No new judgement')
  expect_out 'folded in its `<details>` block'

# ---------------------------------------------------------------------------
# /sparkle:go status: commands/go.md
# ---------------------------------------------------------------------------

t "status runs the profile over the whole project, with no --task"
  OUTPUT=$(section "$GO" '^## `status`' '^## Usage')
  expect_out 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh" . "$Q" &&'
  expect_out 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/quality-profile.sh" --ref <metadata_branch> --quality "$Q" --as-of "$(date -u +%Y-%m-%d)" 2>&1'
  expect_no_out 'quality-profile.sh" --ref <metadata_branch> --task'
  expect_out 'paste what the profile script prints, word for word'

t "status's format shows where the profile goes, before Next likely"
  sp=$(printf '%s\n' "$OUTPUT" | grep -n '^Sparkle profile' | head -1 | cut -d: -f1)
  nl=$(printf '%s\n' "$OUTPUT" | grep -n '^Next likely' | head -1 | cut -d: -f1)
  if [ -n "$sp" ] && [ -n "$nl" ] && [ "$sp" -lt "$nl" ]; then _ok
  else _no "expected 'Sparkle profile' before 'Next likely' in the format block (profile=$sp, next=$nl)"; fi

t "status says what a fresh project gets: the default topology, and every dimension hollow"
  expect_out 'A project with no `.sparkle/quality.md` gets the registry'"'"'s default topology'
  expect_out '"Readings from 0 task file(s)"'

t "status shows exit 1's FAIL lines and exit 2's line, never a hand-written or missing table"
  expect_out 'Exit 1 (a task file'"'"'s evidence lines on `<metadata_branch>`, or `quality.md`, fail their check) → paste its FAIL lines in place of the table'
  expect_out 'Exit 2 (it could not run, e.g. `<metadata_branch>` not found) → paste its one line.'
  expect_out 'Never hand-write the table, and never drop it silently.'

t "only the explicit status subcommand runs it; bare go does not"
  expect_out '**Sparkle profile** (`/sparkle:go status` only)'
  expect_out 'Bare `/sparkle:go` shows the status display without this section'

t "the usage line says status shows the profile"
  OUTPUT=$(section "$GO" '^## Usage' '^## ')
  expect_out '/sparkle:go status         # team-aware status display, with the sparkle profile'

# ---------------------------------------------------------------------------
# What the prose leans on, against the real script
# ---------------------------------------------------------------------------

nospec() { # nospec <file> <measured> <result>: a task that drops spec, one functional-correctness line
  printf '# Task\n\n## Trust Ledger\n\n```yaml\n- phase: -\n  quality:   # dimension | mode | checker | measured | threshold | result\n    - functional-correctness | enforce | build-verifier-agent | %s | yes | %s\n' "$2" "$3" > "$1"
}

r=$(mk_repo wiring)
mkdir -p "$r/.sparkle/tasks"
nospec "$r/.sparkle/tasks/my-task.md" yes pass
git -C "$r" add -A && git -C "$r" commit -qm "my-task on the metadata branch"
rm -rf "$r/.sparkle/tasks"
tmp=$(mktemp -d "$TEST_TMP/taskfile.XXXXXX")

t "saved as <slug>.md, the task being closed replaces the branch's copy of itself"
  nospec "$tmp/my-task.md" no fail
  OUTPUT=$(cd "$r" && bash "$QP" --ref HEAD --task "$tmp/my-task.md" 2>&1); STATUS=$?
  expect_exit 0
  expect_out 'Readings from 0 task file(s) on HEAD, and the working copy of'
  expect_out '| functional-correctness | behaves-correctly | enforce | no | yes | 0.00 | below | my-task task |'

t "saved under any other name, the same task is counted twice"
  cp "$tmp/my-task.md" "$tmp/task-file.md"
  OUTPUT=$(cd "$r" && bash "$QP" --ref HEAD --task "$tmp/task-file.md" 2>&1); STATUS=$?
  expect_exit 0
  expect_out 'Readings from 1 task file(s) on HEAD, and the working copy of'

t "a project with no quality.md and no task file still gets a table, every dimension hollow"
  r2=$(mk_repo fresh)
  OUTPUT=$(cd "$r2" && bash "$QP" --ref HEAD 2>&1); STATUS=$?
  expect_exit 0
  expect_out 'SPARKLE PROFILE'
  expect_out 'Readings from 0 task file(s) on HEAD.'
  expect_out '| functional-correctness | behaves-correctly | enforce | - | yes | - | hollow | - | no reading |'

t "a metadata branch that is not there is one line, exit 2"
  OUTPUT=$(cd "$r2" && bash "$QP" --ref sparkle-metadata 2>&1); STATUS=$?
  expect_exit 2
  expect_out "quality-profile: ref 'sparkle-metadata' not found in this repository"
  n=$(printf '%s\n' "$OUTPUT" | grep -c .)
  if [ "$n" -eq 1 ]; then _ok; else _no "expected one line, got $n" "$OUTPUT"; fi

t "a PR body with the profile pasted after Not covered still passes the trust-package gate (B4)"
  # The subsection the template adds must not end, or empty, `### Not covered` for
  # scripts/pr-body-guard.sh --require-trust-package, which /sparkle:close always runs.
  profile=$(cd "$r2" && bash "$QP" --ref HEAD 2>&1)
  body="$r2/body.md"
  { printf '## Intent\n\nOne sentence.\n\n## Story\n\n- 🎯 **Goal** — why.\n\n## Verification\n\n- ✅ Tests pass\n\n'
    printf '## Trust package\n\n- **Tests** — 10/10 (`build-verifier-agent`, phase 1).\n\n'
    printf '### Not covered\n\n- retry path — deferred to the reflection.\n\n'
    printf '### Sparkle profile\n\n<details><summary>Where the project stands on every dimension it chose, with this task counted</summary>\n\n'
    printf '%s\n\n</details>\n' "$profile"
  } > "$body"
  OUTPUT=$(cd "$r2" && bash "$REPO_ROOT/scripts/pr-body-guard.sh" --require-trust-package "$body" HEAD 2>&1); STATUS=$?
  expect_exit 0
  expect_out "ok    B4"
