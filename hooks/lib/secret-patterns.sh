#!/bin/bash
# The credential shapes Sparkle refuses: hooks/secrets-scan-guard.sh blocks a commit or push that
# adds one, and scripts/profile-check.sh (its secrets check) fails a profile that holds one, so ignite finds it
# when it writes the profile and not at the commit. Sourced, never run.
#
# label<TAB>regex. Case-sensitive: token prefixes are fixed-case by spec
# (AKIA is always uppercase, ghp_ is always lowercase). A pattern is written so that it does not
# match its own line (`-{5}`, not five dashes): this file is committed through the guard it feeds.
CASE_SENSITIVE_PATTERNS='
AWS Access Key ID	AKIA[0-9A-Z]{16}
Private key block	-----BEGIN ((RSA|EC|DSA|OPENSSH|ENCRYPTED) )?PRIVATE KEY-----|-----BEGIN PGP PRIVATE KEY BLOCK-{5}
GitHub token	gh[pousr]_[A-Za-z0-9]{36}
GitHub fine-grained PAT	github_pat_[A-Za-z0-9_]{22,}
Slack token	xox[baprs]-[0-9A-Za-z-]{10,}
Stripe live key	sk_live_[0-9a-zA-Z]{24,}
Google API key	AIza[0-9A-Za-z_-]{35}
'

# Generic "name = 'looks like a secret'" assignment, matched case-insensitively (match_label).
GENERIC_SECRET_RE='(api[_-]?key|secret|password|passwd|access[_-]?key|private[_-]?key)[[:space:]]*[:=][[:space:]]*["'"'"']?[A-Za-z0-9/+=_-]{8,}["'"'"']?'

# match_label <added-text> — the first pattern's label that matches, or empty.
match_label() {
  local label regex
  while IFS=$'\t' read -r label regex; do
    [ -z "$label" ] && continue
    if printf '%s\n' "$1" | grep -qE -- "$regex"; then
      printf '%s' "$label"
      return 0
    fi
  done <<< "$CASE_SENSITIVE_PATTERNS"

  # Generic "name = 'looks like a secret'" assignment, case-insensitive since
  # variable naming case varies (API_KEY, api_key, apiKey). The value's quotes
  # are optional: real .env files and shell `export` lines are conventionally
  # UNQUOTED (a DATABASE_PASSWORD line, then an equals sign and the bare value), and a
  # quote-mandatory pattern never matched that -- the single most common
  # secret-file convention defeating the one pattern meant to catch what the
  # vendor-specific formats above miss (bug hunt 2026-09-26, BUG-33).
  if printf '%s\n' "$1" | grep -qiE -- "$GENERIC_SECRET_RE"; then
    printf '%s' "Generic secret-looking assignment"
  fi
  return 0
}
