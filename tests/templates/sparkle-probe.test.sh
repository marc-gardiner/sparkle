#!/usr/bin/env bash
# Tests for templates/sparkle-probe.sh's .sparkle/ directory detection.
#
# ROADMAP Phase 36 renamed the directory the probe checks for from
# memory-bank/ to .sparkle/, and its output keys from
# memory_bank_exists/porcelain_memory_bank to memory_exists/porcelain_memory;
# Phase 103 renamed those to sparkle_exists/porcelain_sparkle. Nothing else in
# the probe changed. Pins the
# new key names and the absence of the old ones, so a future edit that
# reintroduces memory-bank/ or the old keys goes red instead of silently
# breaking commands/ignite.md and commands/doctor.md, which parse this output
# by exact string.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

t "no .sparkle/ present: reports sparkle_exists: false"
  repo=$(mk_repo)
  cd "$repo" && OUTPUT=$(bash "$PROBE" 2>&1); cd - >/dev/null
  case "$OUTPUT" in
    *"sparkle_exists: false"*) _ok ;;
    *) _no "expected sparkle_exists: false"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
  esac

t ".sparkle/ present: reports sparkle_exists: true"
  repo=$(mk_repo)
  mkdir -p "$repo/.sparkle"
  cd "$repo" && OUTPUT=$(bash "$PROBE" 2>&1); cd - >/dev/null
  case "$OUTPUT" in
    *"sparkle_exists: true"*) _ok ;;
    *) _no "expected sparkle_exists: true"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
  esac

t "output uses the renamed keys, not the legacy memory_bank_* or memory_* forms"
  repo=$(mk_repo)
  mkdir -p "$repo/.sparkle"
  cd "$repo" && OUTPUT=$(bash "$PROBE" 2>&1); cd - >/dev/null
  case "$OUTPUT" in
    *"porcelain_sparkle:"*) _ok ;;
    *) _no "expected porcelain_sparkle: key"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
  esac
  case "$OUTPUT" in
    *"memory_bank"*|*"memory_exists"*|*"porcelain_memory"*) _no "legacy memory_* key leaked into output"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
    *) _ok ;;
  esac

t "uncommitted change under .sparkle/ is reported under porcelain_sparkle"
  repo=$(mk_repo)
  mkdir -p "$repo/.sparkle"
  echo "x" > "$repo/.sparkle/product.md"
  cd "$repo" && git add .sparkle/product.md && OUTPUT=$(bash "$PROBE" 2>&1); cd - >/dev/null
  case "$OUTPUT" in
    *"product.md"*) _ok ;;
    *) _no "expected staged .sparkle/product.md to appear under porcelain_sparkle"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
  esac
