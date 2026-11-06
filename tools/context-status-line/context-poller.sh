#!/usr/bin/env bash
# ============================================================
# Claude Code 2.x — Context Poller (background refresh)
# ============================================================
# Invoked in the background by status-helper.sh whenever the
# per-session cache is older than ~30 seconds. Queries the real
# context usage via `claude --resume <SESSION_ID> --fork-session`
# (a cheap forked /context call that does not disturb the live
# session) and writes the result to:
#
#   $TMPDIR/claude-ctx-<SESSION_ID>.json   ($TMPDIR defaults to /tmp)
#
# Concurrency: a single lock file at $TMPDIR/claude-context-poller.lock
# prevents more than one poller running at a time.
#
# GC: stale tmp files older than 2 hours are purged on each run.
# ============================================================

set -u
CACHE_DIR="${TMPDIR:-/tmp}"; CACHE_DIR="${CACHE_DIR%/}"
LOCK_FILE="$CACHE_DIR/claude-context-poller.lock"
CACHE_TTL=30

# ── Cross-platform mtime ─────────────────────────────────────
mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }

# ── Garbage collect stale tmp files ──────────────────────────
# Caches and locks after 2h. claude-session-* after 24h: it is status-helper.sh's
# fallback start time, written once and never touched, so a 2h GC deleted a live
# session's start and its estimate fell back to ~0% two hours in (bug hunt
# 2026-11-06, BUG-266). A few bytes each; mtime stays the start, so do not touch it.
find "$CACHE_DIR" -maxdepth 1 \( \
    \( \( -name "claude-ctx-*" -o -name "claude-context-*" \) -mmin +120 \) -o \
    \( -name "claude-session-*" -mmin +1440 \) \
\) -delete 2>/dev/null

# ── Lock (one poller at a time) ──────────────────────────────
if [ -f "$LOCK_FILE" ]; then
    LOCK_AGE=$(( $(date +%s) - $(mtime "$LOCK_FILE") ))
    [ "$LOCK_AGE" -lt 25 ] && exit 0
    rm -f "$LOCK_FILE"  # stale lock from a crashed/killed poller — force-remove
fi
touch "$LOCK_FILE"
# Single quotes: the expansion happens when the trap FIRES, with the variable
# quoted. Double quotes baked the path into the trap body unquoted, so a
# $TMPDIR containing a space — the ordinary Windows case — split it into
# separate arguments and the lock was never removed (BUG-17, Phase 54).
trap 'rm -f "$LOCK_FILE"' EXIT

# ── Bail if we don't know the session yet ────────────────────
SESSION_ID="${1:-}"
[ -z "$SESSION_ID" ] || [ "$SESSION_ID" = "null" ] && exit 1

CACHE_FILE="$CACHE_DIR/claude-ctx-${SESSION_ID}.json"
if [ -f "$CACHE_FILE" ]; then
    CACHE_AGE=$(( $(date +%s) - $(mtime "$CACHE_FILE") ))
    [ "$CACHE_AGE" -lt "$CACHE_TTL" ] && exit 0
fi

# ── Query real context via a forked /context call ────────────
RAW=$(echo "/context" | claude --resume "$SESSION_ID" --fork-session --print 2>/dev/null)
if [ -z "$RAW" ]; then
    RAW=$(echo "/context" | claude --print 2>/dev/null)
    SOURCE="approximate"
else
    SOURCE="session"
fi
[ -z "$RAW" ] && exit 1

# ── Parse `Tokens: …` line ───────────────────────────────────
# POSIX sed (works identically on BSD/macOS + GNU grep-less) — no grep -P needed.
TOKENS_LINE=$(echo "$RAW" | grep "Tokens:" | head -1)
PERCENT=$(echo "$TOKENS_LINE" | sed -nE 's/.*\(([0-9]+)%\).*/\1/p'                   | head -1)
USED_K=$( echo "$TOKENS_LINE" | sed -nE 's/.*[^0-9.]([0-9.]+k)[[:space:]]*\/.*/\1/p' | head -1)
TOTAL_K=$(echo "$TOKENS_LINE" | sed -nE 's/.*\/[[:space:]]*([0-9.]+k).*/\1/p'        | head -1)
MODEL=$(  echo "$RAW"         | sed -nE 's/.*\*\*Model:\*\* ([^[:space:]]+).*/\1/p'   | head -1)
TIMESTAMP=$(date +%s)

[ -z "$PERCENT" ] && exit 1

# ── Write cache ──────────────────────────────────────────────
jq -n \
    --argjson ts  "$TIMESTAMP" \
    --argjson pct "${PERCENT:-0}" \
    --arg used    "${USED_K:-?}" \
    --arg total   "${TOTAL_K:-200k}" \
    --arg model   "${MODEL:-unknown}" \
    --arg src     "$SOURCE" \
    '{timestamp: $ts, percent: $pct, tokens_used: $used, tokens_total: $total, model: $model, source: $src}' \
    > "$CACHE_FILE"
