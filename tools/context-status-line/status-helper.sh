#!/bin/sh
# ============================================================
# Claude Code — Context Status Line (helper)
# ============================================================
# Invoked by Claude Code's `statusLine` setting. Prints one line like:
#   sparkle (feat/batch-4) | Opus 5.5 (high) | 42% ctx | session: 31% (at 3:45 PM) | weekly: 20% (+9%)
#
# Claude Code passes the session's data to the command as JSON on stdin, so there
# is nothing to look up and nothing to poll. Fields read
# (https://code.claude.com/docs/en/statusline):
#   .workspace.current_dir (or .cwd)            folder name, and its git branch
#   .model.display_name, .effort.level          model and effort
#   .context_window.used_percentage             context used: green, amber at 70%, red at 90%
#   .rate_limits.five_hour.used_percentage      session use, with its reset time
#   .rate_limits.seven_day.used_percentage      weekly use, with its pace against budget
# A segment whose field is missing is left out.
# ============================================================

input=$(cat)

# j <filter> -- one field from the JSON on stdin. printf, not echo: a shell's echo can
# rewrite the backslashes in a Windows path. Windows builds of jq end lines with CRLF,
# so the CR is dropped.
j() { printf '%s' "$input" | jq -r "$1" 2>/dev/null | tr -d '\r'; }

# ANSI color codes
RESET='\033[0m'
BOLD='\033[1m'
BOLD_OFF='\033[22m'

# Segment colors
COLOR_DIR='\033[38;5;75m'       # Steel blue  — directory + git branch
COLOR_MODEL='\033[38;5;141m'    # Soft purple  — model name
COLOR_CTX='\033[38;5;114m'      # Soft green   — context used
COLOR_CTX_WARN='\033[38;5;215m' # Amber        — context used (>70%)
COLOR_CTX_HIGH='\033[38;5;203m' # Red-orange   — context used (>90%)
COLOR_RATE='\033[38;5;173m'     # Warm orange  — rate limit
COLOR_SEP='\033[38;5;240m'      # Dark grey    — separator
COLOR_ZERO='\033[38;5;75m'      # Steel blue   — weekly pace exactly on budget

SEP="${COLOR_SEP} | ${RESET}"

cwd=$(j '.workspace.current_dir // .cwd // ""' | sed 's|\\|/|g')
dir=$(basename "$cwd" 2>/dev/null || echo "")
model=$(j '.model.display_name // ""')
used=$(j '.context_window.used_percentage // empty')
effort=$(j '.effort.level // empty')
rate=$(j '.rate_limits.five_hour.used_percentage // empty')
weekly=$(j '.rate_limits.seven_day.used_percentage // empty')
rate_resets=$(j '.rate_limits.five_hour.resets_at // empty')
weekly_resets=$(j '.rate_limits.seven_day.resets_at // empty')

# Git branch (skip optional locks to avoid conflicts); none when there is no folder
branch=""
[ -n "$cwd" ] && branch=$(git -C "$cwd" --no-optional-locks branch --show-current 2>/dev/null || echo "")

# Directory + branch segment (blue)
if [ -n "$branch" ]; then
  dir_seg="${COLOR_DIR}${BOLD}${dir}${BOLD_OFF} (${branch})${RESET}"
else
  dir_seg="${COLOR_DIR}${BOLD}${dir}${RESET}"
fi

# Model + effort segment (purple)
if [ -n "$model" ] && [ -n "$effort" ]; then
  model_seg="${COLOR_MODEL}${model} (${effort})${RESET}"
elif [ -n "$model" ]; then
  model_seg="${COLOR_MODEL}${model}${RESET}"
else
  model_seg=""
fi

# Context segment — color shifts with pressure
if [ -n "$used" ]; then
  used_int=$(printf '%.0f' "$used")
  if [ "$used_int" -ge 90 ]; then
    ctx_color="$COLOR_CTX_HIGH"
  elif [ "$used_int" -ge 70 ]; then
    ctx_color="$COLOR_CTX_WARN"
  else
    ctx_color="$COLOR_CTX"
  fi
  ctx_seg="${ctx_color}${used_int}% ctx${RESET}"
else
  ctx_seg=""
fi

# clock <epoch> -- the local wall-clock time of <epoch>, like "3:45 PM". GNU date
# takes -d @epoch, BSD/macOS date takes -r epoch.
clock() {
  t=$(date -d "@$1" +"%l:%M %p" 2>/dev/null) || t=$(date -r "$1" +"%l:%M %p" 2>/dev/null)
  printf '%s' "$t" | sed 's/^ *//'
}

# Format a seconds-remaining value.
# When < 5 hours away, show the wall-clock time of reset (e.g. "(at 3:45 PM)").
# Otherwise show a compact duration (e.g. "(2h 11m)" or "(3d 13h 51m)").
fmt_countdown() {
  secs=$1
  reset_epoch=$2
  if [ "$secs" -le 0 ]; then echo "(now)"; return; fi
  if [ "$secs" -lt 18000 ] && [ -n "$reset_epoch" ]; then
    printf "(at %s)" "$(clock "$reset_epoch")"
    return
  fi
  days=$((secs / 86400))
  hrs=$(((secs % 86400) / 3600))
  mins=$(((secs % 3600) / 60))
  if [ "$days" -gt 0 ]; then
    printf "(%dd %dh %dm)" "$days" "$hrs" "$mins"
  else
    printf "(%dh %dm)" "$hrs" "$mins"
  fi
}

# Rate limit segments (warm orange). resets_at is a Unix epoch in seconds.
if [ -n "$rate" ]; then
  rate_int=$(printf '%.0f' "$rate")
  if [ -n "$rate_resets" ]; then
    now=$(date +%s)
    countdown=$(fmt_countdown $((rate_resets - now)) "$rate_resets")
    rate_seg="${COLOR_RATE}session: ${rate_int}% ${countdown}${RESET}"
  else
    rate_seg="${COLOR_RATE}session: ${rate_int}%${RESET}"
  fi
else
  rate_seg=""
fi

# Local-midnight epoch for a given epoch (calendar day boundary, not a 24h offset).
# BSD/macOS date fills unparsed fields from the current time, so the time is given.
midnight_epoch() {
  d=$(date -d "@$1" +%Y-%m-%d 2>/dev/null) || d=$(date -r "$1" +%Y-%m-%d 2>/dev/null)
  date -d "$d" +%s 2>/dev/null || date -j -f "%Y-%m-%d %H:%M:%S" "$d 00:00:00" +%s 2>/dev/null
}

if [ -n "$weekly" ]; then
  weekly_int=$(printf '%.0f' "$weekly")
  if [ -n "$weekly_resets" ]; then
    now=$(date +%s)
    week_start=$((weekly_resets - 604800))
    today_mid=$(midnight_epoch "$now")
    week_start_mid=$(midnight_epoch "$week_start")
    # A day's 1/7 is credited when that day completes (at the following
    # midnight), not when it begins — so pace reads 0% right after reset
    # and 100% only once the full 7 days have elapsed.
    days_elapsed=$(( (today_mid - week_start_mid) / 86400 ))
    [ "$days_elapsed" -lt 0 ] && days_elapsed=0
    [ "$days_elapsed" -gt 7 ] && days_elapsed=7
    # Sign shows surplus/deficit vs. expected pace: + (green) = under budget
    # and banking headroom, - (red) = over budget and burning through it.
    # A rounded diff of exactly 0 gets no sign and is shown in blue instead.
    pace=$(awk -v a="$weekly" -v d="$days_elapsed" \
      'BEGIN{diff=(d/7*100)-a; rounded=(diff<0)?int(diff-0.5):int(diff+0.5);
       if(rounded==0){printf "zero 0"} else {cls=(diff<0)?"over":"under"; printf "%s %+.0f", cls, diff}}')
    pace_cls=${pace%% *}
    pace_fmt=${pace#* }
    if [ "$pace_cls" = "zero" ]; then
      pace_color="$COLOR_ZERO"
    elif [ "$pace_cls" = "over" ]; then
      pace_color="$COLOR_CTX_HIGH"
    else
      pace_color="$COLOR_CTX"
    fi
    weekly_seg="${COLOR_RATE}weekly: ${weekly_int}% ${pace_color}(${pace_fmt}%)${RESET}"
  else
    weekly_seg="${COLOR_RATE}weekly: ${weekly_int}%${RESET}"
  fi
else
  weekly_seg=""
fi

# Assemble — join non-empty segments with colored separator
output="$dir_seg"
[ -n "$model_seg" ]  && output="${output}${SEP}${model_seg}"
[ -n "$ctx_seg" ]    && output="${output}${SEP}${ctx_seg}"
[ -n "$rate_seg" ]   && output="${output}${SEP}${rate_seg}"
[ -n "$weekly_seg" ] && output="${output}${SEP}${weekly_seg}"

printf "%b" "$output"
exit 0
