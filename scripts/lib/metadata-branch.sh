# shellcheck shell=bash
# Reads a project's metadata branch. Sourced, not run.
# Shared by scripts/lib/approved-graph.sh (where Scout's graph is) and
# scripts/quality-evidence.sh (the glossary and glossary_enforcement behind naming-glossary's
# reading, docs/quality-programme-design.md § 27), so they cannot disagree about which branch it
# is or how a file is read from it.

# mb_name <checkout> <ref> -- the `metadata_branch:` value in <ref>'s .sparkle/sparkle-config.md
# (its yaml block: `metadata_branch: main   # comment`). Prints it and exits 0, or prints nothing
# and exits 1 when there is no such key or the value is not a plain branch name.
mb_name() {
  local mb
  mb=$(git -C "$1" show "$2:.sparkle/sparkle-config.md" 2>/dev/null | tr -d '\r' \
    | awk '/^metadata_branch:/ { v = $2; sub(/#.*/, "", v); print v; exit }')
  case "$mb" in ""|*[!A-Za-z0-9._/-]*) return 1 ;; esac
  printf '%s\n' "$mb"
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
