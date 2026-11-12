#!/usr/bin/env bash
# Tests for scripts/agent-registry-guard.sh — the Tier 0 check that every agent
# file is a complete registration and every dispatch resolves to one.
#
# The guard's whole value is catching a pairing nothing else looks at: an agent
# that silently dispatches as something other than itself. No test of an agent's
# own behaviour can see that, so the guard has to be right — which means it needs
# tests of its own.
#
# Fixtures are throwaway agents/ + commands/ trees, never the real ones: a test
# that asserted against the shipped files would pass or fail for reasons that
# have nothing to do with the guard. One case at the end DOES run against the
# real repo, because "the plugin as shipped is consistent" is the property the
# guard exists to hold.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GUARD_SH="$REPO_ROOT/scripts/agent-registry-guard.sh"

run_registry() { run_cmd bash "$GUARD_SH" "$@"; }

# mk_tree — a fixture repo root with agents/ and commands/.
mk_tree() {
  local d
  d=$(mktemp -d "$TEST_TMP/tree.XXXXXX")
  mkdir -p "$d/agents" "$d/commands"
  printf '%s' "$d"
}

# add_agent <tree> <name> [frontmatter-body] — a well-formed agent unless overridden.
add_agent() {
  local tree="$1" name="$2" fm="${3:-}"
  if [ -z "$fm" ]; then
    fm="name: $name
description: A fixture agent.
model: haiku
tools: Read, Glob"
  fi
  printf -- '---\n%s\n---\n\n# %s\n' "$fm" "$name" > "$tree/agents/$name.md"
}

add_command() {
  printf '%s\n' "$3" > "$1/commands/$2.md"
}

# add_shapes <tree> <assignment-lines> [shape-lines] — the context/capability-shapes.md
# that --map reads. Two fenced blocks, same idiom as context/canonical-taxonomy.md.
add_shapes() {
  local tree="$1" rows="$2" shapes="${3:-walk
extract
aggregate
author
verify
mutate
orchestrate}"
  mkdir -p "$tree/context"
  {
    printf '# Capability Shapes\n\nALLOWED SHAPES (exact strings, case-sensitive):\n\n'
    printf '```\n%s\n```\n\n' "$shapes"
    printf 'AGENT SHAPES (agent -> shape):\n\n'
    printf '```\n%s\n```\n' "$rows"
  } > "$tree/context/capability-shapes.md"
}

# ---------------------------------------------------------------------------
# Usage and error paths
# ---------------------------------------------------------------------------

t "usage: a root with no agents/ directory exits 2"
  run_registry "$TEST_TMP"
  expect_exit 2
  expect_out "no agents/ directory"

t "usage: an agents/ directory with no agent files exits 2"
  tree=$(mk_tree)
  run_registry "$tree"
  expect_exit 2
  expect_out "no agent files"

# ---------------------------------------------------------------------------
# A1 — the agent file is a complete registration
# ---------------------------------------------------------------------------

t "A1: a well-formed agent passes"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  run_registry "$tree"
  expect_exit 0
  expect_out "VERDICT: PASS"

# The exact state all 13 c4-*/e2e-* agents were in before ROADMAP Phase 3: a
# methodology file with no frontmatter, dispatched as general-purpose.
t "A1: an agent with no frontmatter at all fails"
  tree=$(mk_tree)
  printf '# Alpha Agent\n\nYou are a fixture.\n' > "$tree/agents/alpha-agent.md"
  run_registry "$tree"
  expect_exit 1
  expect_out "no YAML frontmatter"

# The failure the guard was originally written for during the agent rename: the
# file is named one thing and declares another, so sparkle:<file> resolves to
# nothing and the dispatch silently falls back.
t "A1: a name that does not match the filename fails"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent "name: beta-agent
description: A fixture agent.
model: haiku
tools: Read"
  run_registry "$tree"
  expect_exit 1
  expect_out "frontmatter name is 'beta-agent'"

# Omitting tools: is not a small lapse — Claude Code then inherits EVERY tool
# available to subagents, which is exactly the unbounded surface Phase 3 closed.
t "A1: a missing tools: line fails"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent "name: alpha-agent
description: A fixture agent.
model: haiku"
  run_registry "$tree"
  expect_exit 1
  expect_out "no 'tools:' in frontmatter"

t "A1: a missing description: line fails"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent "name: alpha-agent
model: haiku
tools: Read"
  run_registry "$tree"
  expect_exit 1
  expect_out "no 'description:' in frontmatter"

t "A1: a missing model: line fails"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent "name: alpha-agent
description: A fixture agent.
tools: Read"
  run_registry "$tree"
  expect_exit 1
  expect_out "no 'model:' in frontmatter"

# A present-but-empty key is the copy-paste failure a `grep -q "^tools:"` would
# wave through, so the check requires a non-blank value.
t "A1: a tools: key with an empty value fails"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent "name: alpha-agent
description: A fixture agent.
model: haiku
tools:"
  run_registry "$tree"
  expect_exit 1
  expect_out "no 'tools:' in frontmatter"

# The frontmatter ends at the second ---. A `tools:` written in the body is not
# a registration, and must not satisfy the check.
t "A1: a tools: line in the body does not satisfy the frontmatter check"
  tree=$(mk_tree)
  printf -- '---\nname: alpha-agent\ndescription: A fixture agent.\nmodel: haiku\n---\n\n# Alpha\n\ntools: Read, Write\n' > "$tree/agents/alpha-agent.md"
  run_registry "$tree"
  expect_exit 1
  expect_out "no 'tools:' in frontmatter"

t "A1: every offending agent is reported, not just the first"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent "name: alpha-agent
description: A fixture agent.
model: haiku"
  add_agent "$tree" beta-agent "name: wrong-name
description: A fixture agent.
model: haiku
tools: Read"
  run_registry "$tree"
  expect_exit 1
  expect_out "alpha-agent"
  expect_out "beta-agent"

# ---------------------------------------------------------------------------
# A2 — dispatches resolve, and no command re-reads a system prompt
# ---------------------------------------------------------------------------

t "A2: a dispatch naming a real agent passes"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_command "$tree" go '- `subagent_type: "sparkle:alpha-agent"`
- `run_in_background: false`'
  run_registry "$tree"
  expect_exit 0

t "A2: a dispatch naming no agent fails"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_command "$tree" go '- `subagent_type: "sparkle:ghost-agent"`'
  run_registry "$tree"
  expect_exit 1
  expect_out "dispatches sparkle:ghost-agent"

# The per-dispatch read turn Phase 3 removed: the agent already HAS this file as
# its system prompt, so the instruction buys a round-trip for nothing.
t "A2: a prompt telling an agent to read its own methodology file fails"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_command "$tree" go '  1. Methodology: read `${CLAUDE_PLUGIN_ROOT}/agents/alpha-agent.md`'
  run_registry "$tree"
  expect_exit 1
  expect_out "already that agent's system prompt"

t "A2: the 'read from' phrasing is caught too, not just 'read'"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_command "$tree" go '  1. The full methodology — read from `${CLAUDE_PLUGIN_ROOT}/agents/alpha-agent.md`'
  run_registry "$tree"
  expect_exit 1
  expect_out "already that agent's system prompt"

# Several commands legitimately tell an agent NOT to read its file. Flagging
# those would make the guard fire on the very fix it is enforcing.
t "A2: a 'do NOT read' note is not flagged"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_command "$tree" go '**Your methodology is your system prompt** — do NOT read `${CLAUDE_PLUGIN_ROOT}/agents/alpha-agent.md` from disk.'
  run_registry "$tree"
  expect_exit 0

# An agent's dispatch (build-documentation-agent's, before v16.4.0) sat unmigrated through
# the whole Phase 3 prose pass precisely because it was not in commands/. A guard that only
# reads commands/ would have blessed it.
t "A2: a dangling dispatch inside an AGENT file is caught, not just in commands/"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  printf -- '---\nname: caller-agent\ndescription: A fixture agent.\nmodel: haiku\ntools: Task\n---\n\n# Caller\n\n- `subagent_type: "sparkle:ghost-agent"`\n' > "$tree/agents/caller-agent.md"
  run_registry "$tree"
  expect_exit 1
  expect_out "dispatches sparkle:ghost-agent"

# The build's step files hold most of /sparkle:build's dispatches (the four C6 workers, the
# documentation agent, the C4 verifier). Until v16.4.1 A2 read only commands/ and agents/,
# so a misspelled name in a step file passed.
t "A2: a dangling dispatch inside a context/ step file is caught (v16.4.1)"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  mkdir -p "$tree/context/build-steps"
  printf -- '### Step 9\n\n- subagent_type: "sparkle:ghost-agent"\n' > "$tree/context/build-steps/step9-x.md"
  run_registry "$tree"
  expect_exit 1
  expect_out "dispatches sparkle:ghost-agent"

t "A2: a methodology-read line inside an AGENT file is caught too"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  printf -- '---\nname: caller-agent\ndescription: A fixture agent.\nmodel: haiku\ntools: Task\n---\n\n# Caller\n\n  1. Methodology: read `${CLAUDE_PLUGIN_ROOT}/agents/alpha-agent.md`\n' > "$tree/agents/caller-agent.md"
  run_registry "$tree"
  expect_exit 1
  expect_out "already that agent's system prompt"

# Every registered agent carries this line, so a false positive here would fail the
# shipped repo on all 40 files at once.
t "A2: an agent's own 'Do NOT read this file from disk' callout is not flagged"
  tree=$(mk_tree)
  printf -- '---\nname: alpha-agent\ndescription: A fixture agent.\nmodel: haiku\ntools: Read\n---\n\n# Alpha\n\n> This file IS your system prompt (dispatched as `sparkle:alpha-agent`).\n> Do NOT read this file from disk — begin work directly.\n' > "$tree/agents/alpha-agent.md"
  run_registry "$tree"
  expect_exit 0

t "A2: a tree with no commands/ directory is fine (agents can ship alone)"
  tree=$(mk_tree)
  rmdir "$tree/commands"
  add_agent "$tree" alpha-agent
  run_registry "$tree"
  expect_exit 0

# ---------------------------------------------------------------------------
# A3 — no agent file in a subfolder of agents/ (ROADMAP.md Phase 52)
#
# A1 and A2 glob agents/*.md, so a well-formed agent moved one level down used to
# pass with nothing said: it simply dropped out of the check.
# ---------------------------------------------------------------------------

t "A3: a well-formed agent in a subfolder fails and names its path"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  mkdir -p "$tree/agents/build"
  add_agent "$tree" beta-agent
  mv "$tree/agents/beta-agent.md" "$tree/agents/build/beta-agent.md"
  run_registry "$tree"
  expect_exit 1
  expect_out "A3 agents/build/beta-agent.md"
  expect_out "VERDICT: FAIL"

t "A3: any depth counts, and every nested file is reported"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  mkdir -p "$tree/agents/one/two"
  printf 'x\n' > "$tree/agents/one/first.md"
  printf 'x\n' > "$tree/agents/one/two/second.md"
  run_registry "$tree"
  expect_exit 1
  expect_out "A3 agents/one/first.md"
  expect_out "A3 agents/one/two/second.md"

# Claude Code registers agents from Markdown files only, so an asset beside them
# (an image, a JSON fixture) registers nothing and has nothing to check.
t "A3: a non-.md file in a subfolder is not a finding"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  mkdir -p "$tree/agents/assets"
  printf '{}\n' > "$tree/agents/assets/fixture.json"
  printf 'x\n' > "$tree/agents/assets/notes.txt"
  run_registry "$tree"
  expect_exit 0
  expect_out "VERDICT: PASS"

# Every agent moved down a level is the same defect, louder — a FAIL that names
# the files, not the "no agent files" usage error that names none.
t "A3: a tree whose only agents are in subfolders fails, not a usage error"
  tree=$(mk_tree)
  mkdir -p "$tree/agents/build"
  add_agent "$tree" alpha-agent
  mv "$tree/agents/alpha-agent.md" "$tree/agents/build/alpha-agent.md"
  run_registry "$tree"
  expect_exit 1
  expect_out "A3 agents/build/alpha-agent.md"

t "A3: --map prints no map while an agent sits in a subfolder"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_shapes "$tree" "alpha-agent  walk"
  mkdir -p "$tree/agents/build"
  printf 'x\n' > "$tree/agents/build/beta-agent.md"
  run_registry --map "$tree"
  expect_exit 1
  expect_out "A3 agents/build/beta-agent.md"
  expect_no_out "CAPABILITY MAP"

# ---------------------------------------------------------------------------
# The shipped plugin
#
# The one case that runs against the real agents/ and commands/. "Sparkle as
# shipped is internally consistent" is the property the guard exists to hold, so
# it is worth one assertion — and it is what turns a future unregistered agent
# or dangling dispatch into a red test rather than a silent runtime fallback.
# ---------------------------------------------------------------------------

t "shipped: every agent in this repo is registered and every dispatch resolves"
  run_registry "$REPO_ROOT"
  expect_exit 0
  expect_out "VERDICT: PASS"

# ---------------------------------------------------------------------------
# --map — the capability map
#
# The map is a different OUTPUT, not a different gate: A1 and A2 still run, and
# the default path must be untouched by its existence. The cases below hold both
# halves — that --map's own M1..M3 fail closed, and that adding them changed
# nothing about the run the rest of the plugin depends on.
# ---------------------------------------------------------------------------

t "flags: an unknown flag is a usage error, not a repo root"
  run_registry --nope
  expect_exit 2
  expect_out "unknown flag"

t "flags: two repo roots is a usage error"
  tree=$(mk_tree)
  run_registry "$tree" "$tree"
  expect_exit 2
  expect_out "too many arguments"

t "--map: a classified roster prints the map and passes"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_shapes "$tree" "alpha-agent  extract"
  run_registry --map "$tree"
  expect_exit 0
  expect_out "CAPABILITY MAP"
  expect_out "extract (1)"
  expect_out "VERDICT: PASS"

# The map claims to be a whole view of the roster. An agent nobody classified
# makes it a partial one that still says PASS, which is the drift a hand-written
# table has and this mode exists to avoid.
t "--map: M1 — a registered agent with no shape row fails"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_agent "$tree" beta-agent
  add_shapes "$tree" "alpha-agent  extract"
  run_registry --map "$tree"
  expect_exit 1
  expect_out "M1 beta-agent"

t "--map: M2 — a shape row naming no agent fails"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_shapes "$tree" "alpha-agent  extract
ghost-agent  verify"
  run_registry --map "$tree"
  expect_exit 1
  expect_out "M2 capability-shapes.md: row for 'ghost-agent'"

t "--map: M3 — a shape outside the closed set fails"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_shapes "$tree" "alpha-agent  transmogrify"
  run_registry --map "$tree"
  expect_exit 1
  expect_out "M3 alpha-agent: shape 'transmogrify'"

t "--map: no capability-shapes.md is a tooling error, not a verdict"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  run_registry --map "$tree"
  expect_exit 2
  expect_out "no context/capability-shapes.md"

# An empty parse would classify nothing and report M1 against every agent — a
# format change reading as 37 unclassified agents. It must look like a broken
# tool instead.
t "--map: a shapes file whose blocks do not parse is a tooling error"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  mkdir -p "$tree/context"
  printf '# Capability Shapes\n\nNo blocks here at all.\n' > "$tree/context/capability-shapes.md"
  run_registry --map "$tree"
  expect_exit 2
  expect_out "parsed zero shapes"

# A1/A2 are not skipped for a map run: a map of a broken registry is a map of
# something that does not dispatch.
t "--map: a registry that fails A1 prints no map"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent "name: alpha-agent
description: A fixture agent.
model: haiku"
  add_shapes "$tree" "alpha-agent  extract"
  run_registry --map "$tree"
  expect_exit 1
  expect_out "no 'tools:' in frontmatter"
  expect_no_out "CAPABILITY MAP"

# The signal the map is built to produce: same shape AND same tool grant means two
# agents whose capability and permissions are indistinguishable. Computed from the
# roster, never asserted — which is what makes it evidence rather than an opinion.
t "--map: two agents sharing a shape and a tool grant are reported as a pair"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_agent "$tree" beta-agent
  add_shapes "$tree" "alpha-agent  walk
beta-agent   walk"
  run_registry --map "$tree"
  expect_exit 0
  expect_out "SAME SHAPE, SAME TOOL GRANT"
  expect_out "alpha-agent beta-agent"

t "--map: a differing tool grant is not reported as a pair"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_agent "$tree" beta-agent "name: beta-agent
description: A fixture agent.
model: haiku
tools: Read, Glob, Bash"
  add_shapes "$tree" "alpha-agent  walk
beta-agent   walk"
  run_registry --map "$tree"
  expect_exit 0
  expect_out "(none)"

# Grants are compared as SETS: the same tools in a different order, or with
# different spacing, are the same permission surface and must fingerprint alike.
t "--map: tool order and spacing do not change the grant fingerprint"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_agent "$tree" beta-agent "name: beta-agent
description: A fixture agent.
model: haiku
tools:   Glob,Read"
  add_shapes "$tree" "alpha-agent  walk
beta-agent   walk"
  run_registry --map "$tree"
  expect_exit 0
  expect_out "alpha-agent beta-agent"

# The shipped map. Every agent classified, every row live — the property that
# turns a future unclassified agent into a red test rather than a quietly
# partial map.
t "shipped: every agent in this repo carries a capability shape"
  run_registry --map "$REPO_ROOT"
  expect_exit 0
  expect_out "VERDICT: PASS"
  # v16.4.0 dropped the `orchestrate` shape with its last member, the build
  # orchestrator. The map prints one "<shape> (<count>)" heading per shape in the
  # closed set, so a shape that comes back shows up here.
  expect_no_out "orchestrate ("

# With `orchestrate` gone, no Sparkle agent may dispatch another: only a session does.
# An agent dispatches through the Agent tool (`Task` is its old name). An agent with no
# `tools:` line "Inherits every tool available to subagents if omitted"
# (https://code.claude.com/docs/en/sub-agents, "Frontmatter reference"), so a missing
# line counts as a grant too.
t "shipped: no agent can dispatch another (every agent lists its tools, and none lists Task or Agent)"
  OUTPUT=$(for f in "$REPO_ROOT"/agents/*.md; do
    tools=$(awk 'NR==1 && !/^---/ {exit} NR>1 && /^---/ {exit} /^tools:/ {sub(/\r$/, ""); print; exit}' "$f")
    if [ -z "$tools" ]; then echo "NO TOOLS LINE: $(basename "$f")"
    elif printf '%s\n' "$tools" | tr ',' '\n' | sed 's/^tools://; s/^[[:space:]]*//; s/[[:space:]]*$//' | grep -qxE 'Task|Agent'; then
      echo "DISPATCHES: $(basename "$f")"
    fi
  done); STATUS=0
  expect_no_out "NO TOOLS LINE"
  expect_no_out "DISPATCHES"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-77: a double-quoted frontmatter name is the same registration"
  T77=$(mk_tree)
  add_agent "$T77" quoted-agent $'name: "quoted-agent"\ndescription: A fixture agent.\nmodel: haiku\ntools: Read'
  run_registry "$T77"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "BUG-77: single quotes and trailing whitespace are accepted too"
  add_agent "$T77" single-agent $'name: \'single-agent\'   \ndescription: A fixture agent.\nmodel: haiku\ntools: Read'
  run_registry "$T77"
  expect_exit 0

t "BUG-77 control: a quoted name that does NOT match the filename still fails A1"
  add_agent "$T77" wrong-agent $'name: "other-agent"\ndescription: x\nmodel: haiku\ntools: Read'
  run_registry "$T77"
  expect_exit 1
  expect_out "A1 wrong-agent: frontmatter name is 'other-agent'"

t "ENH-07: --map counts and pairs grants from the cached normalization"
  T07=$(mk_tree)
  add_agent "$T07" one-agent $'name: one-agent\ndescription: x\nmodel: haiku\ntools: Read, Glob, Grep'
  add_agent "$T07" two-agent $'name: two-agent\ndescription: x\nmodel: haiku\ntools:\n  - Grep\n  - Read\n  - Glob'
  add_agent "$T07" solo-agent $'name: solo-agent\ndescription: x\nmodel: "sonnet"\ntools: Write'
  add_shapes "$T07" $'one-agent  extract\ntwo-agent  extract\nsolo-agent  author'
  run_registry --map "$T07"
  expect_exit 0
  expect_out "extract     G1    one-agent two-agent"
  expect_no_out "author      G"
  expect_out "sonnet"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-19  agent-registry-guard.sh:69
#
# A2 greps for `subagent_type: "sparkle:<name>"` -- the double-quoted form
# only. A single-quoted or unquoted dispatch is equally valid and is not
# scanned at all, so a dispatch naming an agent that does not exist passes
# clean. That is precisely the silent failure the guard exists to catch.
# ---------------------------------------------------------------------------

mk_agent_fixture() { # mk_agent_fixture <dispatch-line> -> prints root
  local root
  root=$(mktemp -d "$TEST_TMP/agentfix.XXXXXX")
  mkdir -p "$root/agents" "$root/commands"
  cat > "$root/agents/real-agent.md" <<'EOF'
---
name: real-agent
description: a real one
model: sonnet
tools: Read
---
body
EOF
  printf 'Dispatch it:\n\n  %s\n' "$1" > "$root/commands/go.md"
  printf '%s' "$root"
}

t "BUG-19: a single-quoted dispatch of a non-existent agent is caught"
  root=$(mk_agent_fixture "subagent_type: 'sparkle:ghost-agent'")
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 1
  expect_out "ghost-agent"

t "BUG-19: an unquoted dispatch of a non-existent agent is caught"
  root=$(mk_agent_fixture "subagent_type: sparkle:ghost-agent")
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 1
  expect_out "ghost-agent"

t "BUG-19 control: the double-quoted form IS caught"
  root=$(mk_agent_fixture 'subagent_type: "sparkle:ghost-agent"')
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 1

# ---------------------------------------------------------------------------
# BUG-36  scripts/agent-registry-guard.sh:84-86 (A1) — FIXED, kept as a
#         regression test
#
# The per-key frontmatter check used to be
# `grep -q "^${key}:[[:space:]]*[^[:space:]]"` — it demanded a non-whitespace
# value on the SAME line as the key. Standard YAML block-sequence style
# (`tools:` on its own line, `- Read` / `- Write` indented below it) has
# nothing after the colon, so a complete, valid agent file using that style
# was reported as missing `tools:` and failed the gate. scripts/rules-index.sh's
# own fm_list() explicitly supports both spellings ("Both spellings appear in
# the wild and neither is more correct") — this gate now shares that logic.
# ---------------------------------------------------------------------------

mk_registry_fixture() { # mk_registry_fixture <agent-file-body> -> prints root
  local root
  root=$(mktemp -d "$TEST_TMP/registry.XXXXXX")
  mkdir -p "$root/agents" "$root/commands"
  printf '%s' "$1" > "$root/agents/demo-agent.md"
  printf '%s' "$root"
}

t "BUG-36: block-style YAML 'tools:' list passes A1"
  root=$(mk_registry_fixture '---
name: demo-agent
description: does a thing for /sparkle:build
model: sonnet
tools:
  - Read
  - Write
---
body
')
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 0

t "BUG-36 control: the inline form passes A1"
  root=$(mk_registry_fixture '---
name: demo-agent
description: does a thing for /sparkle:build
model: sonnet
tools: Read, Write
---
body
')
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-37  scripts/agent-registry-guard.sh:74 (and scripts/rules-index.sh:119,
#         same defect, same fix) — FIXED, kept as a regression test
#
# Frontmatter detection used to be `[ "$(head -n 1 "$f")" != "---" ]`. `head`
# does not strip a trailing CR, so a CRLF-terminated file's first line read as
# the four-character string "---\r", which never equalled the literal
# three-dash string. A Windows-authored agent file with entirely valid
# frontmatter was reported as having none at all. CLAUDE.md's own "Running
# the Tests" section names this exact class of gap ("CI verifies POSIX
# only ... a Windows-only break stays invisible") in these same two scripts.
# Both scripts now strip CR from the whole file up front, before any
# line-anchored match — including the closing `---` delimiter, not just the
# opening one.
# ---------------------------------------------------------------------------

t "BUG-37: a CRLF-terminated agent file with valid frontmatter passes A1"
  root=$(mktemp -d "$TEST_TMP/crlf.XXXXXX")
  mkdir -p "$root/agents" "$root/commands"
  printf -- '---\r\nname: crlf-agent\r\ndescription: does a thing for /sparkle:build\r\nmodel: sonnet\r\ntools: Read\r\n---\r\nbody\r\n' \
    > "$root/agents/crlf-agent.md"
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 0

t "BUG-37 control: the identical LF-terminated file passes A1"
  root=$(mktemp -d "$TEST_TMP/lf.XXXXXX")
  mkdir -p "$root/agents" "$root/commands"
  printf -- '---\nname: crlf-agent\ndescription: does a thing for /sparkle:build\nmodel: sonnet\ntools: Read\n---\nbody\n' \
    > "$root/agents/crlf-agent.md"
  run_cmd bash "$GUARD_SH" "$root"
  expect_exit 0

# ---------------------------------------------------------------------------
# A4 — a dispatch's description starts with what it runs at (model letter, effort letter, " · ")
# ---------------------------------------------------------------------------

# a4_tree <dispatch lines> -- a fixture with alpha-agent (sonnet, medium) and one command holding them,
# then a `run_in_background: false` line so A5 has nothing to say about these cases.
a4_tree() {
  local tree
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent "name: alpha-agent
description: A fixture agent.
model: sonnet
effort: medium
tools: Read"
  add_command "$tree" go "$1
- run_in_background: false"
  printf '%s' "$tree"
}

t "A4: a description that starts with the agent's letters passes"
  tree=$(a4_tree '- subagent_type: "sparkle:alpha-agent"
- description: "SM · Do the thing"')
  run_registry "$tree"
  expect_exit 0

t "A4: wrong letters fail and name the file and line"
  tree=$(a4_tree '- subagent_type: "sparkle:alpha-agent"
- description: "OH · Do the thing"')
  run_registry "$tree"
  expect_exit 1
  expect_out "A4 go.md:1: dispatch of alpha-agent has description \"OH · Do the thing\""
  expect_out "must start \"SM · \""

t "A4: a description with no letters fails"
  tree=$(a4_tree '- subagent_type: "sparkle:alpha-agent"
- description: "Do the thing"')
  run_registry "$tree"
  expect_exit 1
  expect_out "A4"

t "A4: a dispatch with no description fails"
  tree=$(a4_tree '- subagent_type: "sparkle:alpha-agent"
- run_in_background: false')
  run_registry "$tree"
  expect_exit 1
  expect_out "has no description"

t "A4: the dispatch's own model overrides the frontmatter's letter"
  tree=$(a4_tree '- subagent_type: "sparkle:alpha-agent"
- model: "opus"
- description: "OM · Do the thing"')
  run_registry "$tree"
  expect_exit 0

t "A4: the frontmatter's letter is wrong once the dispatch overrides the model"
  tree=$(a4_tree '- subagent_type: "sparkle:alpha-agent"
- model: "opus"
- description: "SM · Do the thing"')
  run_registry "$tree"
  expect_exit 1
  expect_out "must start \"OM · \""

t "A4: the dispatch's own effort overrides the frontmatter's letter"
  tree=$(a4_tree '- subagent_type: "sparkle:alpha-agent"
- effort: "high"
- description: "SH · Do the thing"')
  run_registry "$tree"
  expect_exit 0

t "A4: a dispatch written on one line is read"
  tree=$(a4_tree 'Use the Task tool with `subagent_type: "sparkle:alpha-agent"`, `model: "haiku"`, `description: "HM · Do the thing"`.')
  run_registry "$tree"
  expect_exit 0

t "A4: the next dispatch's description is not read as this one's"
  tree=$(a4_tree '- subagent_type: "sparkle:alpha-agent"
- subagent_type: "sparkle:alpha-agent"
- description: "SM · Do the thing"')
  run_registry "$tree"
  expect_exit 1
  expect_out "A4 go.md:1"

t "A4: a description after a blank line belongs to no dispatch"
  tree=$(a4_tree '- subagent_type: "sparkle:alpha-agent"

- description: "SM · Do the thing"')
  run_registry "$tree"
  expect_exit 1
  expect_out "has no description"

t "A4: the TDD agent's description starts with the placeholder <me>"
  tree=$(a4_tree '- subagent_type: "sparkle:build-tdd-agent"
- description: "<me> · TDD for the phase"')
  add_agent "$tree" build-tdd-agent "name: build-tdd-agent
description: A fixture agent.
model: sonnet
effort: medium
tools: Read"
  run_registry "$tree"
  expect_exit 0

t "A4: the TDD agent with literal letters fails, since its value is the task's"
  tree=$(a4_tree '- subagent_type: "sparkle:build-tdd-agent"
- description: "SM · TDD for the phase"')
  add_agent "$tree" build-tdd-agent "name: build-tdd-agent
description: A fixture agent.
model: sonnet
effort: medium
tools: Read"
  run_registry "$tree"
  expect_exit 1
  expect_out "must start \"<me> · \""

t "A4: a built-in type takes its letters from the dispatch's own lines"
  tree=$(a4_tree '- subagent_type: "Explore"
- model: "sonnet"
- effort: "medium"
- description: "SM · Explore the repo"')
  run_registry "$tree"
  expect_exit 0

t "A4: a built-in type with the wrong letters fails"
  tree=$(a4_tree '- subagent_type: "Explore"
- model: "sonnet"
- effort: "medium"
- description: "OH · Explore the repo"')
  run_registry "$tree"
  expect_exit 1
  expect_out "dispatch of Explore has description"

t "A4: a built-in type that names no model or effort is model-tier-lint's to fail, not this guard's"
  tree=$(a4_tree '- subagent_type: "Explore"
- description: "Explore the repo"')
  run_registry "$tree"
  expect_exit 0

t "A4: a placeholder type is not a dispatch"
  tree=$(a4_tree '- subagent_type: "sparkle:<agent-name>"
- description: "[Agent type] for [component]"')
  run_registry "$tree"
  expect_exit 0

t "A4: an agent with no effort in its frontmatter is left to model-tier-lint L4"
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent
  add_command "$tree" go '- subagent_type: "sparkle:alpha-agent"
- run_in_background: false
- description: "Do the thing"'
  run_registry "$tree"
  expect_exit 0

# ---------------------------------------------------------------------------
# A5 — every dispatch pins run_in_background: false (context/subagent-dispatch.md rule 1)
# ---------------------------------------------------------------------------

# a5_tree <command text> -- alpha-agent (sonnet, medium) and one command, with nothing appended.
a5_tree() {
  local tree
  tree=$(mk_tree)
  add_agent "$tree" alpha-agent "name: alpha-agent
description: A fixture agent.
model: sonnet
effort: medium
tools: Read"
  add_command "$tree" go "$1"
  printf '%s' "$tree"
}

t "A5: a dispatch block with the pin passes"
  tree=$(a5_tree '- subagent_type: "sparkle:alpha-agent"
- description: "SM · Do the thing"
- run_in_background: false')
  run_registry "$tree"
  expect_exit 0

t "A5: a dispatch block without the pin fails and names the file and line"
  tree=$(a5_tree '- subagent_type: "sparkle:alpha-agent"
- description: "SM · Do the thing"')
  run_registry "$tree"
  expect_exit 1
  expect_out "A5 go.md:1: dispatch of alpha-agent does not pin run_in_background: false"

t "A5: a pin set to true is not a pin"
  tree=$(a5_tree '- subagent_type: "sparkle:alpha-agent"
- description: "SM · Do the thing"
- run_in_background: true')
  run_registry "$tree"
  expect_exit 1
  expect_out "A5 go.md:1"

t "A5: a one-line dispatch with the pin passes, without it fails"
  tree=$(a5_tree 'Dispatch: `subagent_type: "sparkle:alpha-agent"`, `run_in_background: false`, `description: "SM · Do the thing"`')
  run_registry "$tree"
  expect_exit 0
  tree=$(a5_tree 'Dispatch: `subagent_type: "sparkle:alpha-agent"`, `description: "SM · Do the thing"`')
  run_registry "$tree"
  expect_exit 1
  expect_out "A5 go.md:1"

t "A5: a table row carries its own pin; the next row's pin is not borrowed"
  tree=$(a5_tree '| A | `subagent_type: "sparkle:alpha-agent"`, `description: "SM · One"` |
| B | `subagent_type: "sparkle:alpha-agent"`, `run_in_background: false`, `description: "SM · Two"` |')
  run_registry "$tree"
  expect_exit 1
  expect_out "A5 go.md:1"
  expect_no_out "A5 go.md:2"

t "A5: a built-in type is a dispatch too"
  tree=$(a5_tree '- subagent_type: "Explore"
- model: "sonnet"
- effort: "medium"
- description: "SM · Explore the repo"')
  run_registry "$tree"
  expect_exit 1
  expect_out "A5 go.md:1: dispatch of Explore"

t "A5: a pin after a blank line belongs to no dispatch"
  tree=$(a5_tree '- subagent_type: "sparkle:alpha-agent"
- description: "SM · Do the thing"

- run_in_background: false')
  run_registry "$tree"
  expect_exit 1
  expect_out "A5 go.md:1"

t "A5: a placeholder type and prose that only names the word are not sites"
  tree=$(a5_tree '- subagent_type: "sparkle:design-<phase>-agent"
- subagent_type: "sparkle:<agent-name>"

Every dispatch sets its subagent_type, and the type decides the model.')
  run_registry "$tree"
  expect_exit 0

t "A5: a site in a context/ file is checked too"
  tree=$(a5_tree 'nothing here')
  mkdir -p "$tree/context/sub"
  printf -- '- subagent_type: "sparkle:alpha-agent"
- description: "SM · Do the thing"
' > "$tree/context/sub/x.md"
  run_registry "$tree"
  expect_exit 1
  expect_out "A5 x.md:1"
