#!/usr/bin/env bash
# ============================================================
# Claude Code 2.x — Always-On Context Status Line (helper)
# ============================================================
# Invoked by Claude Code's `statusLine` setting. Prints a single
# line like:  Context: 18% | 35.5k/200k | Opus
#
# Claude Code passes the session's data to the command as JSON on
# stdin, so there is nothing to look up and nothing to poll. Fields
# read (https://code.claude.com/docs/en/statusline):
#   .context_window.used_percentage      percent of the window used
#   .context_window.total_input_tokens   tokens now in the window
#   .context_window.context_window_size  size of the window in tokens
#   .model.display_name                  the running model's short name
# The percentage can be null early in a session; it prints as "?".
# ============================================================

set -u

# One jq for all four fields. `?` stands in for a missing one, so the tab-split `read`
# never sees an empty field (a run of tabs would collapse). Windows builds of jq end
# lines with CRLF, so the last field drops a trailing CR.
IFS=$'\t' read -r PERCENT USED TOTAL MODEL < <(jq -r '
    def k: if . == null then "?" else ((. / 100 | round) / 10 | tostring) + "k" end;
    [ (.context_window.used_percentage | if . == null then "?" else floor | tostring end),
      (.context_window.total_input_tokens | k),
      (.context_window.context_window_size | k),
      (.model.display_name // "?") ] | join("\t")' 2>/dev/null)
MODEL=${MODEL%$'\r'}

echo "Context: ${PERCENT:-?}% | ${USED:-?}/${TOTAL:-?} | ${MODEL:-?}"
