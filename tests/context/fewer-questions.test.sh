#!/usr/bin/env bash
# Tests that a run asks fewer questions and its lines say why: every "in a fresh session" in a
# command's `Next likely:` line gives the same reason, the spec writer sorts its decisions and
# returns only a short summary and the "needs the owner" list, and the admin-tip fallbacks name a
# command to run on `origin/sparkle/admin`. Paired with rows in tests/mutants/fewer-questions.tsv.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
WRITER="$REPO_ROOT/agents/spec-writer-agent.md"
SPEC="$REPO_ROOT/commands/spec.md"
BUILD="$REPO_ROOT/commands/build.md"
FEATURE="$REPO_ROOT/context/spec/feature-spec.md"
REASON="in a fresh session: earlier steps' context adds cost"

STATUS=0

# flat <file> -- the file with line breaks turned into spaces, so a wrapped sentence reads as one.
flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' '; }

t "every 'fresh session' in a Next likely line carries the one reason"
  bad=""
  for f in commands/spec.md commands/build.md commands/close.md commands/reflect.md \
           context/build-steps/step11-git-completion.md context/verify/e2e.md \
           templates/e2e-report-template.md docs/user-guide.md; do
    while IFS= read -r line; do
      case "$line" in *"$REASON"*) ;; *) bad="$bad
$f: $line" ;; esac
    done < <(tr -d '\r' < "$REPO_ROOT/$f" | grep 'Next likely:.*fresh session')
  done
  if [ -z "$bad" ]; then _ok; else _no "a Next likely line has no or a different reason:$bad"; fi

t "each of the four command files has a Next likely line with the reason"
  for f in spec build close reflect; do
    if tr -d '\r' < "$REPO_ROOT/commands/$f.md" | grep -qF "$REASON"; then _ok
    else _no "commands/$f.md has no Next likely line with the reason"; fi
  done

t "the spec writer sorts its decisions and returns a short summary plus the owner list"
  OUTPUT=$(flat "$WRITER")
  expect_out '**Needs the owner**'
  expect_out '**Choices I made**'
  expect_out 'Your reply to the session is a short summary'

t "spec shows the owner list and the count of choices made, not every flagged question"
  OUTPUT=$(flat "$SPEC")
  expect_out 'Needs you: [None | the "Needs the owner" list'
  expect_out 'Choices made for you:'
  expect_no_out 'the questions the Spec Writer flagged'

t "after a feature spec the Next likely spec line says what that run adds"
  OUTPUT=$(flat "$FEATURE")
  expect_out "Next likely: /sparkle:spec <slug> (adds this task's own checklist and phases)"

t "a project's own rule on how to ask wins over rounds"
  OUTPUT=$(flat "$FEATURE")
  expect_out "A project's own rule on how to ask wins."

t "the admin-tip fallbacks name a command"
  OUTPUT=$(flat "$SPEC")
  expect_out 'fall back to the same command on `origin/sparkle/admin`'
  OUTPUT=$(flat "$BUILD")
  expect_out 'falling back to the same command on `origin/sparkle/admin`'
  expect_out 'the same `show-at.sh` call on `origin/sparkle/admin`'
