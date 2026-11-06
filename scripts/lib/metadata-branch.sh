# shellcheck shell=bash
# Reads a project's metadata branch. Sourced, not run.
# Shared by scripts/lib/approved-graph.sh (where Scout's graph is) and
# scripts/quality-evidence.sh (the glossary and glossary_enforcement behind naming-glossary's
# reading, docs/quality-programme-design.md § 27), so they cannot disagree about which branch it
# is or how a file is read from it. scripts/scout-graph-check.sh and scripts/scout-misses.sh
# read their context budgets with mb_config_count, the one sparkle-config.md key reader.

# mb_name <checkout> -- the `metadata_branch:` value in the .sparkle/sparkle-config.md on
# origin/HEAD, the remote's default branch (docs/quality-programme-design.md § 29). Never the
# commit under check's own copy: a task commit could point it at a branch the commit wrote
# itself, and the approved graph and the glossary would then be read from there. Changing
# origin/HEAD's copy takes a merged PR. The key is read by mb_config_key below, so a quoted
# `"main"` is main (bug hunt 2026-11-06, BUG-205). Prints the name and exits 0, or prints
# nothing and exits 1 when origin/HEAD is not set, has no config, has no such key, or the value
# is not a plain branch name; mb_why says which, with the one-line fix. A caller that gets 1
# fails closed: it never falls back to the commit's own tree.
mb_name() {
  _mb_lookup "$1" || return 1
  printf '%s\n' "$MB_NAME"
}

# mb_why <checkout> -- one line on why mb_name found no name, ending with the fix. Prints
# nothing when it found one.
mb_why() {
  _mb_lookup "$1" && return 0
  printf '%s\n' "$MB_WHY"
}

# _mb_lookup <checkout> -- sets MB_NAME (exit 0) or MB_WHY (exit 1). origin/HEAD is resolved to
# a commit id first, for the Git Bash reason given at mb_commit below. It is the full ref name,
# so a local branch called `origin/HEAD` cannot stand in for it.
_mb_lookup() {
  local id cfg fix="run: git remote set-head origin --auto"
  MB_NAME=""; MB_WHY=""
  if ! id=$(git -C "$1" rev-parse --verify --quiet "refs/remotes/origin/HEAD^{commit}" 2>/dev/null); then
    MB_WHY="origin/HEAD is not set, so the metadata branch cannot be named -- $fix"; return 1
  fi
  if ! cfg=$(git -C "$1" show "$id:.sparkle/sparkle-config.md" 2>/dev/null); then
    MB_WHY="origin/HEAD (${id:0:12}) has no .sparkle/sparkle-config.md, so the metadata branch cannot be named -- $fix, or merge the config into the default branch"; return 1
  fi
  MB_NAME=$(printf '%s\n' "$cfg" | mb_config_key metadata_branch)
  case "$MB_NAME" in
    "") MB_WHY="origin/HEAD's .sparkle/sparkle-config.md has no metadata_branch key, so the metadata branch cannot be named -- $fix, or merge a config that names it"; return 1 ;;
    *[!A-Za-z0-9._/-]*) MB_NAME=""; MB_WHY="origin/HEAD's metadata_branch is not a plain branch name, so the metadata branch cannot be named -- fix it on the default branch"; return 1 ;;
  esac
  return 0
}

# mb_commit <checkout> <branch> -- the commit id to read <branch> from: origin/<branch> when it
# resolves (the preflight fetches, so it is the fresher one), else <branch>. Exits 1 when
# neither resolves.
# The name is resolved to an id first. Under Git Bash on Windows, an argument like
# `team/dev:.sparkle/x.md` (a slash before the colon) is rewritten as a path list before git
# sees it, so `git show` of a slashed branch name fails there. A commit id has no slash, so
# `<id>:<path>` is passed through untouched.
mb_commit() {
  local r id
  for r in "origin/$2" "$2"; do
    id=$(git -C "$1" rev-parse --verify --quiet "$r^{commit}" 2>/dev/null) || continue
    printf '%s\n' "$id"; return 0
  done
  return 1
}

# mb_config_key <key> -- stdin: a sparkle-config.md. Prints <key>'s value: the template's
# `- **<key>**: <value>` or a plain `<key>: <value>`, a trailing `# comment` and surrounding
# quotes removed, the first match winning. Prints nothing when the key is absent.
mb_config_key() {
  local line val
  line=$(tr -d '\r' | grep -E "^[[:space:]]*(-[[:space:]]*)?(\*\*)?$1(\*\*)?[[:space:]]*:" | head -1)
  [ -n "$line" ] || return 0
  val=${line#*:}; val=${val%%#*}
  val=$(printf '%s' "$val" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
  case "$val" in
    \"*\") val=${val#\"}; val=${val%\"} ;;
    \'*\') val=${val#\'}; val=${val%\'} ;;
  esac
  printf '%s\n' "$val"
}

# mb_config_count <key> <default> -- stdin: a sparkle-config.md. <key>'s value, read by
# mb_config_key, as a whole number: `200000`, `200,000`, `200_000` and `"200000"` are all
# 200000. Prints <default> when the key is absent or empty. Prints nothing and exits 1 when it
# is set to anything else, or to more than 15 digits: a budget written `200,000` used to become
# the default without a word (bug hunt 2026-11-06, BUG-202). scripts/scout-graph-check.sh (G8)
# and scripts/scout-misses.sh both read context_budget_<model> through it, so they agree.
mb_config_count() {
  local v
  v=$(mb_config_key "$1")
  v=${v//,/}; v=${v//_/}
  case "$v" in
    "") printf '%s\n' "$2" ;;
    *[!0-9]*) return 1 ;;
    *) [ "${#v}" -le 15 ] || return 1; printf '%s\n' "$((10#$v))" ;;
  esac
}
