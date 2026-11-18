#!/usr/bin/env bash
# Which commands the model may run on its own. `/sparkle:go` runs the next step's command itself
# (`run /sparkle:<first word> <slug>`), so every command it can reach stays invocable. ignite, c4,
# doctor, bug-hunt and docs-review are only ever started by a person, so they carry `disable-model-invocation: true`:
# their descriptions leave the skill listing the model sees, which keeps it under its budget
# (https://code.claude.com/docs/en/skills#control-who-invokes-a-skill; probed on Claude Code
# 2.1.322 with a throwaway plugin: the flagged command left the listing, the model's Skill call was
# refused, and typing the command still ran it). Each case is paired with a row in
# tests/mutants/model-invocation.tsv.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# frontmatter <command> -- the command file's frontmatter block, carriage returns off.
frontmatter() { tr -d '\r' < "$REPO_ROOT/commands/$1.md" | awk 'NR==1 && $0=="---"{f=1; next} f && $0=="---"{exit} f'; }

for c in ignite c4 doctor bug-hunt docs-review; do
  t "/sparkle:$c is started only by a person: it carries disable-model-invocation: true"
    OUTPUT=$(frontmatter "$c")
    expect_out 'disable-model-invocation: true'
done

for c in go spec build verify reflect close roadmap; do
  t "/sparkle:$c stays invocable by the model (go runs the next step's command)"
    OUTPUT=$(frontmatter "$c")
    expect_no_out 'disable-model-invocation'
done
