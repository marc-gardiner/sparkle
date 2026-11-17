#!/usr/bin/env bash
# Tests for what goes into a project's sparkle-config.md, and by whom.
#
# 1. The E2E section is written only by /sparkle:verify's first-run setup (context/verify/e2e-init.md),
#    never by ignite or the template,
#    so a project with no web interface has none. A missing section means "not configured" to
#    every reader, with a fallback and no error.
# 2. worktree_root is shared as the generic `~/sparkle-wt/<repo-slug>/` (never a filled-in,
#    personal path), and one script, scripts/worktree-root.sh, says where worktrees live.
#
# The flow is prose, so these cases read the files that carry each rule.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TEMPLATE="$REPO_ROOT/templates/sparkle-config-template.md"
E2E_INIT="$REPO_ROOT/context/verify/e2e-init.md"
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"
GITOPS="$REPO_ROOT/context/git-operations.md"
BUILD="$REPO_ROOT/commands/build.md"
E2E_RUN="$REPO_ROOT/context/verify/e2e.md"
E2E_GATE="$REPO_ROOT/context/phase-gates/e2e-gate.md"

# section <file> <start-pattern> <stop-pattern> -- lines from the first start match up to, not
# including, the next stop match. Carriage returns are taken off.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

STATUS=0

# ---------------------------------------------------------------------------
# E2E section
# ---------------------------------------------------------------------------

t "the config template has no ## E2E section"
  OUTPUT=$(grep -n '^## E2E' "$TEMPLATE")
  [ -z "$OUTPUT" ] && _ok || _no "the template still carries: $OUTPUT"

t "the config template carries none of the E2E keys"
  OUTPUT=$(grep -n 'default_sections\|default_environment\|default_skip_ux_check\|artifact_git_policy' "$TEMPLATE")
  [ -z "$OUTPUT" ] && _ok || _no "the template still carries: $OUTPUT"

t "the first-run setup adds the ## E2E section, with its four keys"
  OUTPUT=$(section "$E2E_INIT" '^### Add the E2E Section' '^### Verify')
  for k in '^## E2E' 'default_sections' 'default_skip_ux_check' 'default_environment' 'artifact_git_policy'; do
    printf '%s\n' "$OUTPUT" | grep -q "$k" || { _no "the step does not carry: $k" "$OUTPUT"; k=""; break; }
  done
  [ -n "$k" ] && _ok

t "the first-run setup adds the section only when absent, never over an edited one"
  OUTPUT=$(section "$E2E_INIT" '^### Add the E2E Section' '^### Verify')
  case "$OUTPUT" in *"is already there (never overwrite"*) _ok ;; *) _no "no add-only-when-absent rule" "$OUTPUT" ;; esac

t "ignite's default flow does not write the E2E section"
  OUTPUT=$(tr -d '\r' < "$FLOW" | grep -n 'default_sections\|## E2E')
  [ -z "$OUTPUT" ] && _ok || _no "ignite-flow.md writes it: $OUTPUT"

t "every reader of the E2E keys says what a missing section means"
  tr -d '\r' < "$E2E_RUN" | grep -q 'No section means every key takes its fallback' && _ok || _no "e2e.md does not say it"

t "the sections fallback is still the built-in happy,mobile"
  tr -d '\r' < "$E2E_RUN" | grep -q 'Built-in fallback: `happy,mobile`' && _ok || _no "no built-in fallback for default_sections"

t "the prod gate takes the first Default environment when there is no section"
  tr -d '\r' < "$E2E_GATE" | grep -q 'no such section or key means the first env marked Default' && _ok || _no "the e2e gate does not say it"

# ---------------------------------------------------------------------------
# worktree_root
# ---------------------------------------------------------------------------

t "the config template shares the generic worktree_root"
  tr -d '\r' < "$TEMPLATE" | grep -q '^worktree_root: ~/sparkle-wt/<repo-slug>/' && _ok || _no "template worktree_root is not the generic one"

t "ignite writes worktree_root with the placeholder left in, not a personal path"
  OUTPUT=$(section "$FLOW" '^#### Write the Git & Branching' '^Then, still within')
  case "$OUTPUT" in *'worktree_root: ~/sparkle-wt/<repo-slug>/'*'placeholder left in'*) _ok ;; *) _no "ignite-flow.md does not say to leave <repo-slug> in" "$OUTPUT" ;; esac

t "ignite does not tell the agent to fill the repo name into the shared value"
  OUTPUT=$(tr -d '\r' < "$FLOW" | grep -n '`<repo-slug>` is the repository directory name')
  [ -z "$OUTPUT" ] && _ok || _no "the old fill-in instruction is back: $OUTPUT"

t "git-operations says the root comes from scripts/worktree-root.sh and names the override file"
  OUTPUT=$(section "$GITOPS" '^### Worktree Location' '^### Create Worktree')
  case "$OUTPUT" in *'scripts/worktree-root.sh'*'.sparkle/.local/worktree_root'*) _ok ;; *) _no "the one description is missing" "$OUTPUT" ;; esac

t "no command reads worktree_root out of the config by hand any more"
  OUTPUT=$(grep -rn "grep -oP 'worktree_root" "$REPO_ROOT/commands" "$REPO_ROOT/context")
  [ -z "$OUTPUT" ] && _ok || _no "a hand-rolled read is back: $OUTPUT"

t "build's § Create the worktree gets the root from worktree-root.sh"
  OUTPUT=$(section "$BUILD" '^### Create the worktree' '^[|] Exit')
  # The call itself: worktree-setup.sh's root argument is worktree-root.sh's answer, on one line.
  # A sentence elsewhere in the step also names worktree-root.sh, so matching the section is not enough.
  if printf '%s\n' "$OUTPUT" | grep -q 'worktree-setup\.sh".*"\$(bash "\${CLAUDE_PLUGIN_ROOT}/scripts/worktree-root\.sh"'; then _ok
  else _no "§ Create the worktree does not pass worktree-root.sh's answer to worktree-setup.sh" "$OUTPUT"; fi
