#!/bin/bash
# Auto-approve read operations from the plugin's own directory
# This prevents permission prompts when the plugin reads its context, templates, and agent files

set -e

# Read the hook input from stdin
HOOK_INPUT=$(cat)

# Extract the requested path from the hook input.
#
# Claude Code nests a tool's arguments under `tool_input`, so a Read's path
# arrives as `.tool_input.file_path` — the PermissionRequest input schema in
# https://code.claude.com/docs/en/hooks shows `tool_name` alongside a
# `tool_input` object carrying the tool's own arguments, and every other hook
# in hooks/hooks.json already reads `.tool_input.command`. This hook used to
# read only top-level `.path`/`.requestedPath`/`.file`, a shape no real payload
# carries, so it saw an empty path every time and never approved anything.
# Those three are kept as fallbacks for a caller that hand-rolls the payload
# (the test suite does), but the real key is checked first.
REQUESTED_PATH=$(echo "$HOOK_INPUT" | jq -r '.tool_input.file_path // .path // .requestedPath // .file // empty' 2>/dev/null || echo "")

# Get the plugin root directory
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-}"

# normalize_lexical <absolute-path> — collapse "." and ".." segments textually.
#
# The fallback for hosts without GNU realpath: macOS ships none, and BSD
# realpath has no `-m`, so on that platform the realpath branch below always
# fails. Purely textual, so it does not resolve symlinks the way realpath does
# — a symlink planted INSIDE the plugin root could still point out of it. That
# is a narrower exposure than the alternative, which is either falling back to
# the raw path (what this hook used to do — `..` segments survived and the
# prefix test below approved /plugin/root/../../etc/passwd) or refusing every
# request on macOS, making the feature inert there.
#
# Written for bash 3.2, which is what macOS ships: no negative array indices,
# no `unset arr[-1]`. A relative path returns 1 — the caller then fails closed.
normalize_lexical() {
    local path="$1" out="" seg rest
    case "$path" in
        /*) ;;
        *) return 1 ;;
    esac
    rest="$path"
    while [ -n "$rest" ]; do
        rest="${rest#/}"
        seg="${rest%%/*}"
        if [ "$seg" = "$rest" ]; then rest=""; else rest="${rest#*/}"; fi
        case "$seg" in
            ''|.) ;;
            ..) out="${out%/*}" ;;          # clamps at "" == the root
            *) out="$out/$seg" ;;
        esac
    done
    printf '%s' "${out:-/}"
}

# normalize <path> — realpath where it works, the lexical collapse where it
# does not. Never the raw path: a hook that cannot establish the path it is
# being asked about is not entitled to approve it.
normalize() {
    local raw="$1" out
    if out=$(realpath -m "$raw" 2>/dev/null) && [ -n "$out" ]; then
        printf '%s' "$out"
        return 0
    fi
    normalize_lexical "$raw"
}

# If we have both a path and plugin root, check if the path is within plugin root
if [[ -n "$REQUESTED_PATH" && -n "$PLUGIN_ROOT" ]]; then
    # Normalize both sides, or fail closed and let the normal flow decide.
    if ! NORMALIZED_PATH=$(normalize "$REQUESTED_PATH") \
        || ! NORMALIZED_ROOT=$(normalize "$PLUGIN_ROOT"); then
        exit 0
    fi

    # Check if the requested path is the plugin root or falls under it. A bare
    # prefix match (no separator boundary) would auto-approve a sibling like
    # /plugin/root-evil/secret against root /plugin/root — require the "/"
    # boundary, or exact equality for the root itself.
    if [[ "$NORMALIZED_PATH" == "$NORMALIZED_ROOT" || "$NORMALIZED_PATH" == "$NORMALIZED_ROOT/"* ]]; then
        # Auto-approve reads from plugin directory.
        #
        # The PermissionRequest decision lives under hookSpecificOutput, as
        # decision.behavior — "Only the `decision` object can grant or deny the
        # request" (https://code.claude.com/docs/en/hooks#permissionrequest-decision-control).
        # This hook used to print a bare top-level {"decision":"allow"}, a key
        # the event does not read, so the path check above ran on every Read
        # prompt and the prompt appeared anyway (bug hunt 2026-09-27).
        echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'
        exit 0
    fi
fi

# For all other cases, let the normal permission flow handle it: exit 0 with no
# output is the quiet "no decision". This used to exit 1, which the hooks docs
# treat as a non-blocking ERROR -- the transcript then showed a "hook error"
# notice on every Read prompt for a path outside the plugin
# (https://code.claude.com/docs/en/hooks#other-exit-codes; decision 11 in
# docs/bug-hunt-2026-09-27-decisions.md).
exit 0  # no decision
