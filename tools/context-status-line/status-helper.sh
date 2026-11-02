#!/usr/bin/env bash
# ============================================================
# Claude Code 2.x — Always-On Context Status Line (helper)
# ============================================================
# Invoked by Claude Code's `statusLine` setting. Prints a single
# line like:  Context: 18% | 35.5k/200k | Sonnet 4 🎯
#
# How it knows which Claude Code session it belongs to:
#   1. Walk up the process tree from $PPID.
#   2. For each ancestor PID, look for ~/.claude/sessions/*.json
#      (Claude Code 2.x writes these natively, keyed by PID).
#   3. Read .sessionId from the matching file.
#   4. Read context from $TMPDIR/claude-ctx-<SESSION_ID>.json
#      ($TMPDIR defaults to /tmp), refreshed in the background by
#      context-poller.sh.
#
# Indicators:
#   🎯  Fresh data from your session (<45s old)
#   📍  Slightly stale (<90s old)
#   ⏱️   Time-based estimate (no session data yet)
# ============================================================

set -u
CACHE_DIR="${TMPDIR:-/tmp}"; CACHE_DIR="${CACHE_DIR%/}"
LOCK_FILE="$CACHE_DIR/claude-context-poller.lock"
STALE_LOCK_SECONDS=25

# ── Cross-platform mtime ─────────────────────────────────────
mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }

# ── Model display name ───────────────────────────────────────
# Every jq read below drops a trailing CR: Windows builds of jq end lines with
# CRLF. Git Bash happens to strip it inside $(...), but not in `read`, which
# left the last field as "session\r" and the fresh indicator (🎯) never showed.
RAW_MODEL=$(jq -r '.model // "sonnet"' "$HOME/.claude/settings.json" 2>/dev/null)
RAW_MODEL=${RAW_MODEL%$'\r'}
case "$RAW_MODEL" in
    *sonnet-4-6*)              MODEL_DISPLAY="Sonnet 4.6" ;;
    *sonnet-4*|sonnet)         MODEL_DISPLAY="Sonnet 4" ;;
    *opus*)                    MODEL_DISPLAY="Opus" ;;
    *haiku*)                   MODEL_DISPLAY="Haiku" ;;
    *)                         MODEL_DISPLAY="$RAW_MODEL" ;;
esac

# ── PID walk → session match ─────────────────────────────────
SESSION_ID=""
WALK=$PPID
for _ in 1 2 3 4 5 6 7 8; do
    [ -z "$WALK" ] || [ "$WALK" = "1" ] && break
    # The non-digit (or end of line) after the PID is the closing boundary.
    # Without it `"pid":12` also matched `"pid":123`, and the status line
    # showed another session's context as its own (BUG-39, Phase 85).
    MATCH=$(grep -rlE "\"pid\":${WALK}([^0-9]|\$)" "$HOME/.claude/sessions/" 2>/dev/null | head -1)
    if [ -n "$MATCH" ]; then
        SESSION_ID=$(jq -r '.sessionId' "$MATCH" 2>/dev/null)
        SESSION_ID=${SESSION_ID%$'\r'}
        break
    fi
    WALK=$(ps -p "$WALK" -o ppid= 2>/dev/null | tr -d ' ')
done

# ── Cache freshness ──────────────────────────────────────────
CACHE_FILE=""
CACHE_AGE=9999
if [ -n "$SESSION_ID" ] && [ "$SESSION_ID" != "null" ]; then
    CACHE_FILE="$CACHE_DIR/claude-ctx-${SESSION_ID}.json"
    if [ -f "$CACHE_FILE" ]; then
        CACHE_AGE=$(( $(date +%s) - $(mtime "$CACHE_FILE") ))
    fi
fi

# ── Recover from stale poller locks ──────────────────────────
if [ -f "$LOCK_FILE" ]; then
    LOCK_AGE=$(( $(date +%s) - $(mtime "$LOCK_FILE") ))
    [ "$LOCK_AGE" -gt "$STALE_LOCK_SECONDS" ] && rm -f "$LOCK_FILE"
fi

# ── Kick off a background refresh if stale ───────────────────
if [ "$CACHE_AGE" -gt 30 ] && [ ! -f "$LOCK_FILE" ]; then
    bash "$HOME/.claude/context-poller.sh" "$SESSION_ID" &>/dev/null &
fi

# ── Display ──────────────────────────────────────────────────
if [ -n "$CACHE_FILE" ] && [ -f "$CACHE_FILE" ] && [ "$CACHE_AGE" -lt 300 ]; then
    # One jq for all four fields, not one each: this runs on every status-line
    # refresh, the hottest path the tool has. `tostring` keeps a missing field
    # printing as "null", exactly as four separate `jq -r` calls did.
    IFS=$'\t' read -r PERCENT USED_K TOTAL_K SOURCE < <(jq -r \
        '[.percent, .tokens_used, .tokens_total, .source] | map(tostring) | join("\t")' \
        "$CACHE_FILE" 2>/dev/null)
    SOURCE=${SOURCE%$'\r'}

    if   [ "$CACHE_AGE" -lt 45 ] && [ "$SOURCE" = "session" ]; then INDICATOR="🎯"
    elif [ "$CACHE_AGE" -lt 90 ];                              then INDICATOR="📍"
    else                                                            INDICATOR="⏱️"
    fi
    echo "Context: ${PERCENT}% | ${USED_K}/${TOTAL_K} | ${MODEL_DISPLAY} ${INDICATOR}"
else
    # Fallback: rough time-based estimate while we wait for the
    # first real poll to land.
    SESSION_FILE="$CACHE_DIR/claude-session-${SESSION_ID:-default}"
    [ ! -f "$SESSION_FILE" ] && date +%s > "$SESSION_FILE"
    START=$(cat "$SESSION_FILE" 2>/dev/null || date +%s)
    MINS=$(( ($(date +%s) - START) / 60 ))
    EST=$(( MINS < 60 ? MINS / 3 : 20 + (MINS - 60) / 10 ))
    [ "$EST" -gt 85 ] && EST=85
    echo "Context: ~${EST}% | ?/200k | ${MODEL_DISPLAY} ⏱️"
fi
