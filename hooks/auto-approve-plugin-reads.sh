#!/bin/bash
# Auto-approve read operations from the plugin's own directory
# This prevents permission prompts when the plugin reads its context, templates, and agent files

set -e

# Read the hook input from stdin
HOOK_INPUT=$(cat)

# Extract the requested path from the hook input
# The format may vary - try to extract path from various possible fields
REQUESTED_PATH=$(echo "$HOOK_INPUT" | jq -r '.path // .requestedPath // .file // empty' 2>/dev/null || echo "")

# Get the plugin root directory
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-}"

# If we have both a path and plugin root, check if the path is within plugin root
if [[ -n "$REQUESTED_PATH" && -n "$PLUGIN_ROOT" ]]; then
    # Normalize paths (resolve symlinks, remove trailing slashes)
    NORMALIZED_PATH=$(realpath -m "$REQUESTED_PATH" 2>/dev/null || echo "$REQUESTED_PATH")
    NORMALIZED_ROOT=$(realpath -m "$PLUGIN_ROOT" 2>/dev/null || echo "$PLUGIN_ROOT")

    # Check if the requested path is the plugin root or falls under it. A bare
    # prefix match (no separator boundary) would auto-approve a sibling like
    # /plugin/root-evil/secret against root /plugin/root — require the "/"
    # boundary, or exact equality for the root itself.
    if [[ "$NORMALIZED_PATH" == "$NORMALIZED_ROOT" || "$NORMALIZED_PATH" == "$NORMALIZED_ROOT/"* ]]; then
        # Auto-approve reads from plugin directory
        echo '{"decision":"allow"}'
        exit 0
    fi
fi

# For all other cases, let the normal permission flow handle it
# Exit with non-zero to indicate we're not handling this request
exit 1
