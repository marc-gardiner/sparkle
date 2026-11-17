#!/usr/bin/env bash
# Deterministic spec gate: validate a project's Story Complete universe with
# `nsm-validate` (ROADMAP.md Phase 18a).
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. The /sparkle:build session
# (the verifier, via build-verifier-agent) and the pass for a task that drops spec
# (context/build-steps/spec-dropped.md) run it and obey the exit code; neither decides. Its last output line is the `spec:` line the verifier
# copies into its return verbatim.
#
# Usage:
#   spec-gate.sh [--presence] [--config <file>] <project-root>
#     <project-root>   the checkout to validate in — the feature worktree at the verifier
#     --config <file>  read `universe_path` from this file instead of
#                      <project-root>/.sparkle/sparkle-config.md. Callers that must read
#                      config from a branch tip, never the working tree, materialize it with
#                      `scripts/show-at.sh <metadata_branch> .sparkle/sparkle-config.md > <file>`
#                      (stopping when that fails). A file that is empty or unreadable is
#                      `spec: ERROR`, never `n/a`: a failed read must not switch the gate off.
#     --presence       the build-entry check: confirm a universe exists and can be
#                      validated, without validating it. "Refuse to build without a
#                      universe", for projects that opted in.
#
# Opt-in. A project with no `universe_path` key, or an empty one, gets `spec: n/a` and
# exit 0 — nothing else runs, installed or not. That is the whole of the "projects that
# don't set the key behave exactly as today" rule, and it is checked first.
#
# Results — the last line always starts `spec:`:
#   spec: n/a (...)     exit 0   no universe configured
#   spec: ready (...)   exit 0   --presence only: universe present, validator installed
#   spec: PASS (...)    exit 0   nsm-validate exit 0. "with warnings" when its Overall
#                                was WARN: nsm-validate itself exits 0 on WARN, and the
#                                gate stays binary until Phase 77's WARN state exists
#   spec: FAIL (...)    exit 1   nsm-validate exit 1 — the spec has a problem
#   spec: ERROR (...)   exit 2   this was run wrong, or there is nothing to validate:
#                                not installed, universe missing or holding no nodes,
#                                a path outside the project, nsm-validate exit 2 (its own
#                                "cannot tell you anything trustworthy" code), a crash,
#                                or a usage error here
#
# FAIL and ERROR both block, and they are kept apart on purpose: FAIL sends someone to
# fix the spec, ERROR sends them to fix the setup. Collapsing them sends one of the two
# to the wrong place.
#
# Two things this script checks itself rather than trusting nsm-validate for:
#   * The directory exists. `nsm-validate --path X` exits 1 when X is not a directory —
#     the spec-problem code for a run-wrong problem. Checked first, so a 1 from the
#     validator below can only mean the spec.
#   * The universe holds at least one node file. Story Complete's v0.2.0 release, and any
#     build before its BUG-A03 fix (2026-09-24), reports `Overall: PASS`, exit 0, over an
#     empty directory. A node file is a *.md whose name starts with one of the type
#     prefixes below — the same filename rule Story Complete's loader uses
#     (nsm/_node_io.py TYPE_PREFIXES); a README beside the nodes is not one.
#
# What a PASS does NOT mean: the universe is present and internally valid. Whether the
# tests cover it is Test Continuity — ROADMAP.md Phase 18b, not this script.
#
# No override flag, per scripts/commit-guard.sh: every unusable argument exits 2 rather
# than running a weaker check.

set -o pipefail

NODE_PREFIXES="character location object scene story arc rule condition eval_result universe"

INSTALL_HINT='  nsm-validate is the validator from Story Complete: the Python package
  `story-complete`, which installs the `nsm-validate` command. Install it with pipx so
  the command lands on PATH (git hooks and Claude Code run with no virtualenv active):

    pipx install "story-complete @ git+https://github.com/marc-gardiner/story-complete"

  Add @<tag> to pin a release (Story Complete docs/SETUP.md). Then check that
  `nsm-validate --help` works from any directory, and re-run.'

result() {  # result <exit> <line>
  printf 'spec: %s\n' "$2"
  exit "$1"
}

usage() {
  echo "spec-gate: $1" >&2
  echo "spec-gate: usage: spec-gate.sh [--presence] [--config <file>] <project-root>" >&2
  result 2 "ERROR (spec-gate usage: $1)"
}

PRESENCE=0; CONFIG=""; config_set=0; ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --presence) PRESENCE=1 ;;
    --config)
      case "${2:-}" in
        "") usage "--config requires a file path" ;;
        -*) usage "--config requires a file path, got flag $2" ;;
      esac
      CONFIG="$2"; config_set=1; shift ;;
    -*) usage "unknown flag $1" ;;
    *)
      [ -n "$ROOT" ] && usage "unexpected extra argument $1"
      ROOT="$1" ;;
  esac
  shift
done

[ -n "$ROOT" ] || usage "a project root is required"
[ -d "$ROOT" ] || usage "project root is not a directory: $ROOT"
ROOT=$(cd "$ROOT" && pwd) || usage "cannot enter project root: $ROOT"

if [ "$config_set" = 1 ]; then
  [ -f "$CONFIG" ] || usage "--config file does not exist: $CONFIG"
  # A config the caller passed is a config the caller meant to read. An empty one is a read
  # that failed (`git show ... > file` leaves an empty file on a miss), and reading "no
  # universe_path" out of it would turn the gate off without a word.
  if [ ! -r "$CONFIG" ] || ! grep -q '[^[:space:]]' "$CONFIG" 2>/dev/null; then
    echo "spec-gate: --config file is empty or unreadable: $CONFIG" >&2
    echo "spec-gate: read it with scripts/show-at.sh and stop when that fails; an empty file is not 'no universe_path'." >&2
    result 2 "ERROR (--config file is empty or unreadable: $CONFIG)"
  fi
else
  CONFIG="$ROOT/.sparkle/sparkle-config.md"
fi

# --- 1. Opt-in: read universe_path -------------------------------------------------
#
# Accepts the template's `- **universe_path**: <path>`, `- **universe_path:** <path>` and plain
# `universe_path: <path>`.
# A trailing `# comment` and surrounding quotes are stripped; the first match wins.
UNIVERSE=""
if [ -f "$CONFIG" ]; then
  line=$(tr -d '\r' < "$CONFIG" \
    | grep -E '^[[:space:]]*(-[[:space:]]*)?(\*\*)?universe_path(\*\*)?[[:space:]]*:' \
    | head -1)
  if [ -n "$line" ]; then
    val=${line#*:}
    val=${val%%#*}
    # `**universe_path:** <path>` (the colon inside the bold) leaves the closing ** (BUG-157).
    val=$(printf '%s' "$val" | sed -E 's/^[[:space:]]*\*\*//; s/^[[:space:]]+//; s/[[:space:]]+$//')
    case "$val" in
      \"*\") val=${val#\"}; val=${val%\"} ;;
      \'*\') val=${val#\'}; val=${val%\'} ;;
    esac
    UNIVERSE="$val"
  fi
fi

[ -n "$UNIVERSE" ] || result 0 "n/a (no universe_path in sparkle-config.md — spec check is opt-in)"

# --- 2. The universe must live inside the project -----------------------------------
#
# The spec is versioned with the code it specifies; a path that leaves the checkout
# validates something the phase commit does not carry.
UNIVERSE=$(printf '%s' "$UNIVERSE" | tr '\\' '/')
UNIVERSE=${UNIVERSE%/}
case "$UNIVERSE" in
  /*|\~*|[A-Za-z]:*)
    echo "universe_path must be repo-relative, got: $UNIVERSE"
    result 2 "ERROR (universe_path '$UNIVERSE' is not repo-relative)" ;;
esac
case "/$UNIVERSE/" in
  */../*)
    echo "universe_path must be repo-relative and stay inside the project, got: $UNIVERSE"
    result 2 "ERROR (universe_path '$UNIVERSE' is not repo-relative — it climbs out with ..)" ;;
esac

DIR="$ROOT/$UNIVERSE"

# --- 3. Something to validate --------------------------------------------------------
if [ ! -d "$DIR" ]; then
  echo "universe_path is set to '$UNIVERSE', but $DIR does not exist."
  echo "  Author the universe there, or correct universe_path in sparkle-config.md."
  result 2 "ERROR (universe '$UNIVERSE' does not exist)"
fi

name_args=()
for p in $NODE_PREFIXES; do
  [ ${#name_args[@]} -gt 0 ] && name_args+=(-o)
  name_args+=(-name "$p.*.md")
done
NODES=$(find "$DIR" -type f \( "${name_args[@]}" \) 2>/dev/null | wc -l | tr -d '[:space:]')

if [ "${NODES:-0}" -eq 0 ]; then
  echo "universe '$UNIVERSE' holds no node files (*.md named <type>.<id>.md)."
  echo "  A run over nothing is not a pass. Author the universe's nodes, or point"
  echo "  universe_path at the directory that holds them."
  result 2 "ERROR (universe '$UNIVERSE' holds no node files)"
fi

# --- 4. The validator is installed ---------------------------------------------------
if ! command -v nsm-validate >/dev/null 2>&1; then
  echo "nsm-validate is not installed, or not on PATH."
  echo "$INSTALL_HINT"
  result 2 "ERROR (nsm-validate is not installed — see the install line above)"
fi

if [ "$PRESENCE" = 1 ]; then
  result 0 "ready ($UNIVERSE, $NODES node files; nsm-validate on PATH)"
fi

# --- 5. Validate ---------------------------------------------------------------------
OUT=$(nsm-validate --path "$DIR" 2>&1)
RC=$?
[ -n "$OUT" ] && printf '%s\n' "$OUT"

# An uncaught Python exception exits 1 — the same code nsm-validate uses for "the spec
# has a problem". A traceback is a crash, not a verdict, so it is ERROR whatever the
# code. Found by hand on 2026-09-27: a node whose "id" is a number crashes Pass 1
# (Story Complete nsm/_pass1.py, _p1_check_id_prefix) instead of being reported.
if printf '%s\n' "$OUT" | grep -q '^Traceback (most recent call last):'; then
  result 2 "ERROR (nsm-validate crashed on $UNIVERSE — exit $RC with a Python traceback, not a verdict. A malformed node may have triggered it; the crash itself is a Story Complete bug)"
fi

case "$RC" in
  0)
    if printf '%s\n' "$OUT" | grep -q 'Overall:.*WARN'; then
      result 0 "PASS with warnings (nsm-validate --path $UNIVERSE, $NODES node files — Overall: WARN, which nsm-validate itself does not block on)"
    fi
    result 0 "PASS (nsm-validate --path $UNIVERSE, $NODES node files)" ;;
  1)
    result 1 "FAIL (nsm-validate found problems in the spec at $UNIVERSE — exit 1; fix the universe)" ;;
  2)
    result 2 "ERROR (nsm-validate could not validate $UNIVERSE — exit 2, run wrong or nothing to validate; fix the setup, not the spec)" ;;
  *)
    result 2 "ERROR (nsm-validate exited $RC — not a result it defines; treat as a broken install)" ;;
esac
