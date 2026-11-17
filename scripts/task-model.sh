#!/usr/bin/env bash
# What model and effort did Scout's approved graph give <slug>?
#
# Usage: task-model.sh <worktree> <slug> [ref]
#
#   Exit 0  prints `model: <value>` and `effort: <value>`, then a `warning:` line for each
#           setting of the user's that will override one of them. A warning never changes
#           the exit code: an override is the user's right, and they only need to know.
#   Exit 1  no usable entry: no task file, no `feature:` key, no graph with this task, a
#           value outside its closed set, or a metadata branch that cannot be named because
#           origin/HEAD is not set or its config names none (those two print a `warning:`,
#           the second with the fix). The dispatch leaves both fields out, so the agent runs
#           at its own frontmatter.
#   Exit 2  usage error
#
# The /sparkle:build session (its "Read the task's graph entry" step) and the pass for a task that drops spec pass these two
# values on every TDD dispatch; commands/build.md shows the warnings.
# The rule that sets the values, and what no script can detect, is context/model-map.md.
#
# The lookup is scripts/lib/approved-graph.sh, shared with commit-guard's workers-dispatched check and step-dropped.sh,
# so the three cannot disagree about where the graph is. ROADMAP.md Phase 89.

set -o pipefail

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
  echo "task-model: usage: task-model.sh <worktree> <slug> [ref]" >&2; exit 2
fi
WT="$1"; slug="$2"; REF="${3:-HEAD}"
case "$slug" in ""|*[!a-z0-9-]*) echo "task-model: '$slug' is not a task slug (a-z, 0-9 and -)" >&2; exit 2 ;; esac
case "$REF" in -*) echo "task-model: '$REF' is not a ref (this script has no flags)" >&2; exit 2 ;; esac
# A commit id, because Git Bash rewrites an argument like `fix/x:path` before git sees it.
REF=$(git -C "$WT" rev-parse --verify --quiet "$REF^{commit}" 2>/dev/null) \
  || { echo "task-model: '${3:-HEAD}' is not a commit in '$WT'" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/approved-graph.sh
. "$SCRIPT_DIR/lib/approved-graph.sh"
# shellcheck source=lib/taxonomy-sets.sh
. "$SCRIPT_DIR/lib/taxonomy-sets.sh"
taxonomy_load "$SCRIPT_DIR/../context/canonical-taxonomy.md" task-model SCOUT_MODELS SCOUT_EFFORTS || exit 2

feature=$(ag_task_feature "$slug") || exit 1
fields=$(ag_approved_field "$slug" "$feature" model effort); rc=$?
if [ "$rc" -eq 2 ]; then
  # Fail closed: no graph is read, so the agents run at their frontmatter (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD).
  echo "warning: Scout's graph was not read for $slug, so the agents run at their frontmatter: $(mb_why "$WT")"
  exit 1
fi
[ "$rc" -eq 0 ] || exit 1
model=${fields%%$'\t'*}
effort=${fields#*$'\t'}

# A value gets here only if someone edited the graph past the gate's `values` check. It would go into a dispatch, so
# it is refused rather than passed on.
if ! taxonomy_in_list "$model" SCOUT_MODELS || ! taxonomy_in_list "$effort" SCOUT_EFFORTS; then
  echo "warning: $slug has model '$model' and effort '$effort' in its graph, and one is not an allowed value. Running at the agents' frontmatter."
  exit 1
fi

printf 'model: %s\neffort: %s\n' "$model" "$effort"

# CLAUDE_CODE_EFFORT_LEVEL beats a per-call effort, and auto or unset sends no level at all.
level="${CLAUDE_CODE_EFFORT_LEVEL:-}"
if [ -n "$level" ] && [ "$level" != "$effort" ]; then
  echo "warning: Scout recommended effort $effort for $slug, but CLAUDE_CODE_EFFORT_LEVEL=$level overrides it. Carrying on."
fi

# CLAUDE_CODE_SUBAGENT_MODEL alone ranks below a per-call model, so it overrides nothing here.
# With _FORCE on, Claude Code ignores the per-call model altogether.
case "${CLAUDE_CODE_SUBAGENT_MODEL_FORCE:-}" in
  ""|0|false) ;;
  *)
    forced="${CLAUDE_CODE_SUBAGENT_MODEL:-}"
    case "$forced" in
      "$model") ;;
      ""|inherit) echo "warning: Scout recommended model $model for $slug, but CLAUDE_CODE_SUBAGENT_MODEL_FORCE runs every subagent on the main conversation's model. Carrying on." ;;
      *) echo "warning: Scout recommended model $model for $slug, but CLAUDE_CODE_SUBAGENT_MODEL_FORCE runs every subagent on $forced. Carrying on." ;;
    esac
    ;;
esac
exit 0
