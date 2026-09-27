#!/usr/bin/env bash
# ============================================================
# Claude Code 2.x — Always-On Context Status Line Installer
# ============================================================
# Installs a persistent status line so Claude Code 2.x can show
# the real context usage at the bottom of every session, the way
# 1.x used to:
#
#   Context: 18% | 35.5k/200k | Sonnet 4 🎯
#
# What it does:
#   - Copies status-helper.sh and context-poller.sh to ~/.claude/
#   - Merges .statusLine into ~/.claude/settings.json (non-destructive)
#   - Backs up settings.json → settings.json.bak before touching it
#
# Requirements: bash, jq, the Claude Code CLI (`claude`)
# Tested on:    Linux (Ubuntu 22.04+) and macOS — no extra tooling
#               (context parsing uses POSIX sed; mtime has a BSD/GNU
#               shim; temp paths honor $TMPDIR).
# Windows:      run under WSL. Native Windows (cmd/PowerShell) is not
#               supported — these are bash scripts.
#
# Usage:
#   bash install.sh             # install
#   bash install.sh --install   # same, spelled out
#   bash install.sh --uninstall # remove everything this script wrote
# ============================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="$HOME/.claude"
SETTINGS="$CLAUDE_DIR/settings.json"

RED=$'\033[0;31m';   GREEN=$'\033[0;32m'; YELLOW=$'\033[1;33m'
CYAN=$'\033[0;36m';  BOLD=$'\033[1m';     RESET=$'\033[0m'

info()    { printf '%s▸%s %s\n' "$CYAN"   "$RESET" "$*"; }
success() { printf '%s✓%s %s\n' "$GREEN"  "$RESET" "$*"; }
warn()    { printf '%s⚠%s %s\n' "$YELLOW" "$RESET" "$*"; }
die()     { printf '%s✗ %s%s\n' "$RED"    "$*"    "$RESET" >&2; exit 1; }

# ── Preflight ────────────────────────────────────────────────
check_deps() {
    command -v jq     >/dev/null 2>&1 || die "jq is required. Install with: sudo apt install jq  (or: brew install jq)"
    command -v claude >/dev/null 2>&1 || die "claude CLI not found. Install Claude Code first."
    [ -d "$CLAUDE_DIR" ]               || die "$CLAUDE_DIR not found. Run 'claude' once to initialize."
}

# ── Uninstall ────────────────────────────────────────────────
uninstall() {
    info "Removing context status line scripts..."
    rm -f "$CLAUDE_DIR/status-helper.sh" "$CLAUDE_DIR/context-poller.sh"

    # Only the .statusLine THIS script wrote. An unconditional del(.statusLine)
    # also deleted a status line the user had configured themselves — one they
    # set before installing, or switched to after — which --uninstall ("remove
    # everything this script wrote") has no business touching (bug hunt
    # 2026-09-27, BUG-83).
    if [ -f "$SETTINGS" ]; then
        if jq -e '(.statusLine.command // "") | test("(^|/)status-helper\\.sh$")' "$SETTINGS" >/dev/null 2>&1; then
            info "Removing .statusLine from settings.json..."
            TMP=$(mktemp)
            jq 'del(.statusLine)' "$SETTINGS" > "$TMP" && mv "$TMP" "$SETTINGS"
            success "settings.json updated"
        elif jq -e 'has("statusLine")' "$SETTINGS" >/dev/null 2>&1; then
            warn "settings.json has a .statusLine this installer did not write — left in place"
        fi
    fi

    CACHE_DIR="${TMPDIR:-/tmp}"; CACHE_DIR="${CACHE_DIR%/}"
    rm -f "$CACHE_DIR"/claude-ctx-*.json "$CACHE_DIR"/claude-session-* "$CACHE_DIR"/claude-context-poller.lock 2>/dev/null || true

    success "Uninstall complete. Restart Claude Code to apply."
    exit 0
}

[ "${1:-}" = "--uninstall" ] && uninstall
# Stop at the first line that is not a comment. The old terminator was `# `
# plus eleven `=`; the file's separator is `# ` plus sixty, so it never
# matched and `--help` printed almost the whole installer (BUG-16, Phase 54).
[ "${1:-}" = "--help" ] && { sed -n '2,/^[^#]/p' "$0" | sed '$d'; exit 0; }
# The error below has always named --install as valid, but nothing accepted
# it, so the script rejected its own advertised flag (BUG-51, Phase 85).
[ "${1:-}" = "--install" ] && shift

# An unrecognised argument used to fall through and INSTALL — a typo'd
# `--uninstal` reinstalled and overwrote settings.json.bak with the already-
# modified settings, destroying the only copy of the original (BUG-16).
if [ -n "${1:-}" ]; then
  echo "install.sh: unknown argument '$1' (expected --install, --uninstall or --help)" >&2
  exit 2
fi

# ── Install ──────────────────────────────────────────────────
echo -e "\n${BOLD}Claude Code Context Status Line — Installer${RESET}\n"
check_deps

for f in status-helper.sh context-poller.sh; do
    [ -f "$SCRIPT_DIR/$f" ] || die "Expected sibling file not found: $SCRIPT_DIR/$f"
done

if [ -f "$SETTINGS" ]; then
    # A re-install finds settings.json already carrying the .statusLine this
    # script wrote. Copying it then overwrote the .bak holding the user's real
    # pre-install settings with the modified ones (BUG-52, Phase 85). Keep the
    # existing .bak in that case; back up whenever settings.json is the user's.
    if [ -f "${SETTINGS}.bak" ] \
        && jq -e '(.statusLine.command // "") | test("(^|/)status-helper\\.sh$")' "$SETTINGS" >/dev/null 2>&1; then
        info "Re-install: keeping the existing settings.json.bak (your pre-install settings)"
    else
        cp "$SETTINGS" "${SETTINGS}.bak"
        info "Backed up settings.json → settings.json.bak"
    fi
else
    echo '{}' > "$SETTINGS"
    info "Created empty settings.json"
fi

info "Installing status-helper.sh and context-poller.sh into $CLAUDE_DIR/"
install -m 0755 "$SCRIPT_DIR/status-helper.sh"   "$CLAUDE_DIR/status-helper.sh"
install -m 0755 "$SCRIPT_DIR/context-poller.sh"  "$CLAUDE_DIR/context-poller.sh"
success "Scripts installed"

info "Merging .statusLine into settings.json..."
TMP=$(mktemp)
jq '.statusLine = {"type": "command", "command": "~/.claude/status-helper.sh"}' \
    "$SETTINGS" > "$TMP" && mv "$TMP" "$SETTINGS"
success "settings.json updated"

# ── Done ─────────────────────────────────────────────────────
cat <<EOF

${BOLD}Installation complete.${RESET}

  Status line:  ${BOLD}Context: 18% | 35.5k/200k | Sonnet 4 🎯${RESET}

  Indicators:
    🎯  Fresh data from your session (<45s old)
    📍  Slightly stale (<90s old)
    ⏱️   Time-based estimate (no session data yet)

  Restart Claude Code for the new status line to take effect.

  To uninstall:  bash $(basename "$0") --uninstall

EOF
