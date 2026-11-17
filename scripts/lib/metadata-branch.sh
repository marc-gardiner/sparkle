# shellcheck shell=bash
# Reads a project's metadata branch. Sourced, not run.
# Shared by scripts/lib/approved-graph.sh (where Scout's graph is) and
# scripts/quality-evidence.sh (the glossary behind naming-glossary's reading,
# docs/quality-programme-design.md § Naming-glossary is read from the script), so they cannot disagree about which branch it
# is or how a file is read from it. scripts/scout-graph-check.sh and scripts/scout-misses.sh
# read their context budgets with mb_budget, from the same origin/HEAD config (docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD).

# mb_name <checkout> -- the `metadata_branch:` value in the .sparkle/sparkle-config.md on
# origin/HEAD, the remote's default branch (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD). Never the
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
  if ! id=$(mb_origin_head "$1"); then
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

# mb_origin_head <checkout> -- the commit id origin/HEAD points at, or exit 1 when it is not
# set. The full ref name, so a local branch called `origin/HEAD` cannot stand in for it.
mb_origin_head() {
  git -C "$1" rev-parse --verify --quiet "refs/remotes/origin/HEAD^{commit}" 2>/dev/null
}

# mb_budget <checkout> <model> <default> -- context_budget_<model> from the
# .sparkle/sparkle-config.md on origin/HEAD, never the commit under check's own copy: a task
# branch could raise its own budget there and pass the `budget` check (docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD).
# Sets MB_BUDGET and MB_BUDGET_FROM (where it came from: the gate prints it as its `budgets` line) and
# exits 0; or sets MB_WHY and exits 1 when origin/HEAD's value is set but is not a whole number
# (BUG-202), or 2 when there is an `origin` remote but origin/HEAD is not set. Run it in the
# caller's shell, not in $( ), or the variables are lost.
#   origin/HEAD has the config      its value, or <default> when the key is absent
#   origin/HEAD has no config       <default>: nothing on the default branch sets a budget
#   no origin remote at all         <default>: a new project with no remote has no default
#                                   branch to read, and the default is the documented cap
#   origin remote, no origin/HEAD   exit 2 with the fix, the fail-closed way: a remote exists, so its
#                                   config may set a lower budget the default would loosen
# scripts/scout-graph-check.sh (its `budget` check) and scripts/scout-misses.sh both read through it, so they
# agree (BUG-202).
# shellcheck disable=SC2034  # MB_BUDGET and MB_BUDGET_FROM are read by the scripts that source this
mb_budget() {
  local id
  MB_BUDGET=""; MB_BUDGET_FROM=""; MB_WHY=""
  if ! id=$(mb_origin_head "$1"); then
    if git -C "$1" remote get-url origin >/dev/null 2>&1; then
      MB_WHY="origin/HEAD is not set, so the context budgets cannot be read from the default branch -- run: git remote set-head origin --auto"
      return 2
    fi
    MB_BUDGET=$3; MB_BUDGET_FROM="the default $3: there is no origin remote, so there is no default branch to read them from"
    return 0
  fi
  if ! git -C "$1" cat-file -e "$id:.sparkle/sparkle-config.md" 2>/dev/null; then
    MB_BUDGET=$3; MB_BUDGET_FROM="the default $3: origin/HEAD (${id:0:12}) has no .sparkle/sparkle-config.md"
    return 0
  fi
  if ! MB_BUDGET=$(git -C "$1" show "$id:.sparkle/sparkle-config.md" | mb_config_count "context_budget_$2" "$3"); then
    MB_BUDGET=""
    MB_WHY="context_budget_$2 in origin/HEAD's .sparkle/sparkle-config.md is set but is not a whole number"
    return 1
  fi
  MB_BUDGET_FROM="read from origin/HEAD (${id:0:12})'s .sparkle/sparkle-config.md; a model it sets no budget for gets $3"
  return 0
}

# mb_quality_at <checkout> <commit-id> <out-file> -- writes <commit-id>'s .sparkle/quality.md
# to <out-file>; when that commit has none, a quality.md with an empty `dimensions:` list, which
# scripts/quality-topology-check.sh reads as every dimension at its registry default. Pass the
# file with --quality, so a reader never falls back to the working tree's own copy.
mb_quality_at() {
  if git -C "$1" cat-file -e "$2:.sparkle/quality.md" 2>/dev/null; then
    git -C "$1" show "$2:.sparkle/quality.md" > "$3" 2>/dev/null
  else
    printf '# Quality\n\nNo .sparkle/quality.md at %s: every dimension keeps its registry default.\n\n```yaml\ndimensions:\n```\n' "$2" > "$3"
  fi
}

# mb_base_quality <checkout> <out-file> -- the quality rules a change is judged by: the metadata
# branch's .sparkle/quality.md, written to <out-file> by mb_quality_at, never the change's own
# copy. The one reader of "which quality.md": commit-guard's lenses-delivered check, the standards report check, the graph gate's `quality` check,
# and through scripts/judged-quality.sh every prose step that hands a script --quality. They read
# three copies once (the worktree's, origin/HEAD's, the metadata branch's), so in a dev/main
# layout the standards prompt's Lenses block and the check of its report disagreed and every
# phase commit was refused (bug hunt 2026-11-13, BUG-520). A change that edits quality.md is not
# judged by its own edit (bug hunt 2026-11-07, CR-1); the edit takes effect once it is merged.
# The metadata branch is named by origin/HEAD's config (mb_name, docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD) and read at origin/<name>
# first (mb_commit). When origin/HEAD has no config or the config names no metadata branch, the
# default branch holds the project's state, and origin/HEAD's copy is read.
#   exit 0  written; sets MB_QUALITY_FROM (what was read) and MB_QUALITY_AT (the commit id)
#   exit 1  no origin remote at all: a project with no remote has no pull request and no shared
#           branch, and the caller reads the working tree's quality.md, as before
#   exit 2  sets MB_WHY: an origin remote but no origin/HEAD, a metadata_branch value that is not
#           a branch name, or a metadata branch that is not there (fail closed)
# Run it in the caller's shell, not in $( ), or the variables are lost.
# shellcheck disable=SC2034  # MB_QUALITY_FROM and MB_QUALITY_AT are read by the scripts that source this
mb_base_quality() {
  local id name at
  MB_QUALITY_FROM=""; MB_QUALITY_AT=""; MB_WHY=""
  if ! id=$(mb_origin_head "$1"); then
    git -C "$1" remote get-url origin >/dev/null 2>&1 || return 1
    MB_WHY="origin/HEAD is not set, so the quality rules cannot be read from the default branch -- run: git remote set-head origin --auto"
    return 2
  fi
  if _mb_lookup "$1"; then
    name=$MB_NAME
    if ! at=$(mb_commit "$1" "$name"); then
      MB_WHY="the metadata branch $name (origin/HEAD's metadata_branch) is not here, so the quality rules cannot be read -- run: git fetch origin $name"
      return 2
    fi
    MB_QUALITY_FROM="the metadata branch $name (${at:0:12})"
  else
    case "$MB_WHY" in
      *"not a plain branch name"*) return 2 ;;
    esac
    MB_WHY=""
    at=$id
    MB_QUALITY_FROM="origin/HEAD (${id:0:12}), which names no metadata branch"
  fi
  mb_quality_at "$1" "$at" "$2"
  MB_QUALITY_AT=$at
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
# the default without a word (bug hunt 2026-11-06, BUG-202). mb_budget above reads
# context_budget_<model> through it, for scripts/scout-graph-check.sh (its `budget` check) and
# scripts/scout-misses.sh both.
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
