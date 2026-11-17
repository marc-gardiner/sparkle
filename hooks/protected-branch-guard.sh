#!/bin/bash
# PreToolUse backstop for three of Sparkle's riskiest invariants, all in the
# same file family and none of them enforced anywhere else. See ROADMAP.md
# Phase 2 and ${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md.
#
# 1. Never commit OR merge locally into a branch in protected_branches.
#    Two verbs, not one: `git commit` while HEAD is on a protected branch,
#    and `git merge` while HEAD is on a protected branch (a merge commit
#    lands without ever invoking `git commit` as its own subcommand).
#    Several files state "never merge locally into a protected branch"
#    specifically (commands/close.md, context/git-operations.md) --
#    catching only `commit` would leave that half of the documented
#    invariant unenforced while the prose claims it is. `git merge --abort`
#    is exempted: it discards a merge in progress rather than landing one,
#    so it is the safe case, not the risk. `git revert`, `git cherry-pick` and
#    `git am` land a commit the same way and are judged the same way (their
#    `--abort`/`--quit`/`--skip` exempted, and revert's and cherry-pick's
#    `--no-commit`, which lands nothing), and so is a `git pull` that can
#    create a merge commit; a pull that can only fast-forward or rebase is
#    allowed (bug hunt 2026-11-06, BUG-108). That allowance is for "get latest",
#    the branch's own upstream: a pull that names any other branch lands that
#    branch's commits, so it is judged like the `git merge` it runs, with or
#    without `--ff-only` or `--rebase` (bug hunt 2026-11-07, BUG-277). The same
#    "get latest" is allowed spelled as a merge: `git merge --ff-only <remote>/<this
#    branch>`, for a branch with no upstream set (merge_is_own_ff). A here-document's
#    text is not read as commands (hook_strip_heredocs).
#
# 2. Never merge a PR -- unconditional, no config lookup. commands/close.md
#    and context/close/merge-and-pr.md both state "never auto-merge the PR
#    under any condition." Auto-merging bypasses human review entirely, the
#    single most consequential unsupervised action Sparkle could take. Two
#    spellings: the CLI's `pr merge`, and the REST endpoint it wraps,
#    `gh api ... pulls/<n>/merge` (or GraphQL's mergePullRequest) (BUG-116).
#    Judged per segment, on a segment that runs `gh`, never on text a command
#    only quotes: a commit message or a grep that mentions the words is not a
#    merge (BUG-117).
#
# 3. Never rebase or force-push a shared rolling branch -- fixed names
#    (sparkle/admin, sparkle/learning; see context/branch-routing.md), not read from
#    config: multiple writers may already have pushed to it, so rewriting its
#    history (rebase while checked out on it) or force-pushing over
#    it (--force/-f/--force-with-lease -- "safer" force-with-lease still
#    rewrites shared history) can silently drop someone else's commit. A
#    `git rebase <upstream> <branch>` naming the rolling branch rewrites it
#    from anywhere: git switches to <branch> first (BUG-105).
#    `git rebase --abort/--continue/--skip` are exempted: they finish or
#    discard a rebase already in flight rather than starting a new rewrite --
#    this is what the sanctioned recovery in branch-routing.md ("git pull
#    --rebase origin sparkle/admin to replay your own un-pushed
#    commits") can legitimately need mid-conflict.
#
# Defense in depth, not a replacement for GitHub branch protection (see
# CHANGELOG.md's "local backstop" reframe): this fires locally, before the
# write exists, and does not assume any given consumer repo has server-side
# branch protection or required-reviewer rules configured at all.
#
# Claude Code PreToolUse hook contract: stdin carries tool_input.command;
# exit 2 blocks unconditionally, regardless of any JSON printed.
# https://code.claude.com/docs/en/hooks
#
# Scoped to `git commit`/`merge`/`revert`/`cherry-pick`/`am`/`pull`/`rebase`/
# `push` and a PR merge through `gh` only, and fast-exits on every other Bash call before any filesystem or git
# I/O -- a hook on the hottest path costs more than it catches and gets
# disabled (the same caution hooks/hooks.json and ROADMAP.md Phase 6 already
# state for this event: do NOT scope to Read).
#
# There is deliberately NO override -- same no-override convention as
# scripts/commit-guard.sh and scripts/pr-body-guard.sh.

set -o pipefail

ROLLING_BRANCHES="sparkle/admin sparkle/learning"

# shellcheck source=lib/hook-common.sh
. "$(dirname "$0")/lib/hook-common.sh"
hook_read_input
COMMAND="$HOOK_COMMAND"

# --- 2. a PR merge -- unconditional, no git I/O, checked first --------------

# gh_merges <segment> — true when the segment runs gh to merge a PR:
#   * `gh pr merge`
#   * `gh api` on a pull's merge endpoint, `.../pulls/<n>/merge`, with any method
#     but GET (https://docs.github.com/en/rest/pulls/pulls#merge-a-pull-request).
#     GET there only reports whether the PR is merged, and gh sends GET unless a
#     method or a field is given (https://cli.github.com/manual/gh_api).
#   * `gh api graphql` carrying a mergePullRequest or enablePullRequestAutoMerge
#     mutation (the query's own braces split it across segments, so the whole
#     command is searched for the name)
# The segment's words are read (hook_words), so a quoted mention is one word and
# never `gh`: `git commit -m "why we never merge with gh pr ..."` runs git, not gh.
gh_merges() {
  local i=0 n w take="" method="" fields="" merge_path="" k=0
  local -a pos=()
  hook_words "$1"
  n=${#HOOK_WORDS[@]}
  while [ "$i" -lt "$n" ]; do
    case ${HOOK_WORDS[$i]} in gh|*/gh|gh.exe|*/gh.exe) break ;; esac
    i=$((i + 1))
  done
  [ "$i" -lt "$n" ] || return 1
  for w in "${HOOK_WORDS[@]:$((i + 1))}"; do
    if [ -n "$take" ]; then
      case $take in method) method=$w ;; field) fields=yes ;; esac
      take=""; continue
    fi
    case $w in
      -X|--method) take=method ;;
      -X*) method=${w#-X} ;;
      --method=*) method=${w#--method=} ;;
      -f|-F|--field|--raw-field|--input) take=field ;;
      -f*|-F*|--field=*|--raw-field=*|--input=*) fields=yes ;;
      -R|--repo|-H|--header|-q|--jq|-t|--template|--hostname|--cache|-p|--preview) take=other ;;
      -*) ;;
      *) pos+=("$w"); k=$((k + 1))
         case $w in *pulls/*/merge|*pulls/*/merge/) [ "$k" -gt 1 ] && merge_path=yes ;; esac ;;
    esac
  done
  [ "${pos[0]-}" = pr ] && [ "${pos[1]-}" = merge ] && return 0
  [ "${pos[0]-}" = api ] || return 1
  if [ "${pos[1]-}" = graphql ]; then
    printf '%s' "$COMMAND" | grep -qE 'mergePullRequest|enablePullRequestAutoMerge'
    return
  fi
  [ -n "$merge_path" ] || return 1
  if [ -n "$method" ]; then
    case $method in [Gg][Ee][Tt]) return 1 ;; *) return 0 ;; esac
  fi
  [ -n "$fields" ]
}

# Only a command that names gh as a word is split and read: an in-process test,
# no fork, for the overwhelming majority of Bash calls.
GH_WORD='(^|[^[:alnum:]_.-])gh(\.exe)?([[:space:]]|$)'
if [[ $COMMAND =~ $GH_WORD ]]; then
  while IFS= read -r seg; do
    case $seg in *gh*) ;; *) continue ;; esac
    if gh_merges "$seg"; then
      {
        echo "protected-branch-guard: blocked a PR merge -- Sparkle never auto-merges a PR under any condition."
        echo "See \${CLAUDE_PLUGIN_ROOT}/commands/close.md and \${CLAUDE_PLUGIN_ROOT}/context/close/merge-and-pr.md."
        echo "Merge it yourself once you're satisfied, or ask a human to."
      } >&2
      exit 2
    fi
  done < <(hook_segments "$COMMAND")
fi

# Fast path: not a git invocation that can land or rewrite a commit.
# No I/O below this line for the overwhelming majority of Bash calls.
VERBS_RE='commit|merge|revert|cherry-pick|am|pull|rebase|push'
# The text of a here-document is not a command: a note that names `git merge` is not a merge
# (hook_strip_heredocs says when a body is kept). The PR-merge check above reads the whole
# command, so a GraphQL query fed in a here-document is still found.
HOOK_COMMAND=$(hook_strip_heredocs "$HOOK_COMMAND")
hook_mentions_git "$VERBS_RE" || exit 0

# EVERY git invocation in the command is judged on its own (hook_each_git_segment
# in lib/hook-common.sh). The old shape picked ONE verb for the whole command by
# precedence (push > rebase > merge > commit), so `git commit -m x && git push`
# was typed as a push, took the push branch, and exited 0 -- a commit straight
# onto a protected branch sailed past the rule against committing on one whenever it was chained
# with a push, which is how agents usually write it. The same whole-command
# reading exempted `git merge --abort; git merge feature` (the second merge
# lands) because `--abort` appeared SOMEWHERE in the command, and judged
# `cd <worktree> && git commit` against the session's directory rather than the
# worktree the commit lands in (bug hunt 2026-09-27).

# rolling_block <what> <branch> — the append-only rolling-branch refusal.
rolling_block() {
  {
    echo "protected-branch-guard: blocked a $1 on '$2', a shared rolling branch."
    echo "It is append-only -- other writers may already have pushed to it -- see \${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md."
    echo "If your own push was rejected non-fast-forward, 'git pull --rebase origin $2' to replay your un-pushed commits is the sanctioned recovery."
  } >&2
  exit 2
}

# --- 3. rebase/force-push on a shared rolling branch -----------------------
check_rolling() {  # <rebase|force-push> <dir> <segment>
  local what="$1" dir="$2" seg="$3" b b_re current
  if [ "$what" = "force-push" ]; then
    # An explicit rolling-branch name in the command (e.g. a refspec target)
    # is enough to block a force-push without needing to resolve HEAD.
    #
    # Match the name as a whole token, never as a substring: `sparkle/admin-backup`
    # is a different branch (BUG-10, ROADMAP.md Phase 54). A rolling
    # branch appears bounded by whitespace, a `:` in a refspec, a `/` in a
    # fully-qualified ref, or the `+` of a forcing refspec; the name is escaped
    # so a regex metacharacter cannot widen the match.
    for b in $ROLLING_BRANCHES; do
      b_re=$(printf '%s' "$b" | sed 's/[][\\.^$*+?(){}|]/\\&/g')
      printf '%s' "$seg" | grep -qE -- "(^|[[:space:]:/+])${b_re}([[:space:]:]|\$)" && rolling_block "$what" "$b"
    done
  fi
  if [ "$what" = "rebase" ]; then
    # `git rebase [<upstream> [<branch>]]` (`--root [<branch>]`) switches to
    # <branch> first, so naming the rolling branch there rewrites it from any
    # checkout (https://git-scm.com/docs/git-rebase). Rebasing ONTO it, as
    # <upstream> or --onto, rewrites only the branch being rebased.
    b=$(rebase_branch_arg)
    b=${b#refs/heads/}
    for current in $ROLLING_BRANCHES; do
      [ "$b" = "$current" ] && rolling_block "$what" "$b"
    done
  fi
  current=${HOOK_BRANCH:-$(git -C "$dir" symbolic-ref --quiet --short HEAD 2>/dev/null)}
  for b in $ROLLING_BRANCHES; do
    [ "$b" = "$current" ] && rolling_block "$what" "$b"
  done
  return 0
}

# rebase_branch_arg — the <branch> word of the `git rebase` hook_git_parse just
# read (HG_ARGS), or nothing when it names none.
rebase_branch_arg() {
  local a take="" root="" k=0
  local -a pos=()
  for a in "${HG_ARGS[@]}"; do
    if [ -n "$take" ]; then take=""; continue; fi
    case $a in
      --onto|-s|--strategy|-X|--strategy-option|-x|--exec) take=yes ;;
      --root) root=yes ;;
      --) ;;
      -*) ;;
      *) pos+=("$a"); k=$((k + 1)) ;;
    esac
  done
  if [ -n "$root" ]; then
    [ "$k" -ge 1 ] && printf '%s' "${pos[0]}"
  else
    [ "$k" -ge 2 ] && printf '%s' "${pos[1]}"
  fi
  return 0
}

# is_force_push <segment> — `--force`, `--force-with-lease` ("safer" still
# rewrites shared history), `-f` alone or inside a short-flag cluster (`-uf`,
# BUG-32), or a `+<refspec>`: a leading `+` on a refspec is git's per-ref force
# flag (https://git-scm.com/docs/git-push#Documentation/git-push.txt-ltrefspecgt82308203),
# and `git push origin +HEAD:sparkle/admin` rewrote a rolling branch with no
# force flag in sight (bug hunt 2026-09-27).
is_force_push() {
  printf '%s' "$1" | grep -qE -- '(^|[[:space:]])(-[a-zA-Z]*f[a-zA-Z]*|--force|--force-with-lease)([[:space:]=]|$)' && return 0
  printf '%s' "$1" | grep -qE -- '[[:space:]]push([[:space:]]+[^[:space:]]+)*[[:space:]]+\+[^[:space:]]'
}

# --- 1. commit/merge on a protected branch ----------------------------------

# block_list <config> — the entries of a block-style `protected_branches:` list
# (one `- <name>` line each, after a bare key), comma-separated, or nothing.
block_list() {
  tr -d '\r' < "$1" | awk '
    on && /^[[:space:]]*-[[:space:]]*[^[:space:]]/ {
      v = $0; sub(/^[[:space:]]*-[[:space:]]*/, "", v); sub(/[[:space:]]+#.*$/, "", v); sub(/[[:space:]]+$/, "", v)
      out = out (out == "" ? "" : ", ") v; next }
    on && /^[[:space:]]*$/ { next }
    on { exit }
    /^[[:space:]]*protected_branches:[[:space:]]*(#.*)?$/ { on = 1 }
    END { print out }'
}

check_protected() {  # <commit|merge> <dir>
  local verb="$1" dir="$2" root config current raw list b
  # Not a git repo, no Sparkle config, or detached HEAD: nothing this hook can
  # enforce -- allow and let the normal permission flow handle it.
  root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 0
  config="$root/.sparkle/sparkle-config.md"
  [ -f "$config" ] || return 0
  # The branch an earlier checkout/switch in the same command moved to wins over
  # HEAD, which a PreToolUse hook reads before the command runs (BUG-101).
  if [ -n "${HOOK_BRANCH:-}" ]; then
    current=$HOOK_BRANCH
  else
    current=$(git -C "$dir" symbolic-ref --quiet --short HEAD 2>/dev/null) || return 0
  fi

  raw=$(grep -oE 'protected_branches:[[:space:]]*\[[^]]*\]' "$config" | head -1)
  if [ -z "$raw" ]; then
    # The same YAML list in block form -- `protected_branches:` and then one
    # `  - <name>` line per entry -- protected nothing: another spelling of the
    # list must not fail open (bug hunt 2026-11-06, BUG-113). A key that is
    # present with neither form fails closed, and says why.
    grep -qE '^[[:space:]]*protected_branches:' "$config" || return 0
    list=$(block_list "$config")
    if [ -z "$list" ]; then
      {
        echo "protected-branch-guard: blocked a $verb -- protected_branches in $config is neither a [a, b] list nor a '- name' list, so which branches it protects cannot be read."
        echo "Write it as 'protected_branches: [main]' -- see \${CLAUDE_PLUGIN_ROOT}/templates/sparkle-config-template.md."
      } >&2
      exit 2
    fi
    raw="protected_branches: [$list]"
  fi

  # "protected_branches: [dev, main]" -> "dev main". Quotes are stripped:
  # `["main", 'dev']` is the same YAML list, and matching the quoted spelling
  # against the bare branch name failed OPEN on every quoted entry (bug hunt
  # 2026-09-27).
  list=$(printf '%s' "$raw" | sed -E 's/^protected_branches:[[:space:]]*\[//; s/\]$//; s/,[[:space:]]*/ /g' | tr -d "\"'")

  for b in $list; do
    b=$(printf '%s' "$b" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
    if [ "$b" = "$current" ]; then
      {
        echo "protected-branch-guard: blocked a $verb on '$current', which is in protected_branches ($list)."
        echo "All writes to a protected branch go through a PR -- see \${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md."
        echo "Branch to <type>/<slug> (feat/<slug>, fix/<slug>, ...) or sparkle/admin instead."
        case $verb in
          merge|pull*)
            echo "To bring '$current' up to date with its remote, run 'git fetch' and then 'git merge --ff-only <remote>/$current', or 'git pull --ff-only'."
            echo "'git pull' needs an upstream: 'git branch --set-upstream-to=<remote>/$current $current' sets it." ;;
        esac
      } >&2
      exit 2
    fi
  done
  return 0
}

# has_arg <word>... — true when the git command hook_git_parse just read
# (HG_ARGS) carries one of the words as an argument of its own.
has_arg() {
  local a w
  for a in "${HG_ARGS[@]}"; do
    for w in "$@"; do [ "$a" = "$w" ] && return 0; done
  done
  return 1
}

# pull_can_merge <dir> — true when the `git pull` hook_git_parse just read
# (HG_ARGS) can create a merge commit: not `--rebase` (flag, branch.<name>.rebase
# or pull.rebase), not `--ff-only` (flag or pull.ff), not `--squash` (which only
# stages), and HEAD has a commit the branch it pulls lacks, so it cannot
# fast-forward. `--no-ff` always can. The remote-tracking ref is read as it is
# now, before the pull's own fetch: a pull that fast-forwards against it may
# still merge if the remote was rewritten since, which is git's own business
# (https://git-scm.com/docs/git-pull).
pull_can_merge() {
  local a take="" rebase="" ff="" k=0 cur cfg src n
  local -a pos=()
  for a in "${HG_ARGS[@]}"; do
    if [ -n "$take" ]; then take=""; continue; fi
    case $a in
      --ff-only) ff=only ;;
      --no-ff) ff=no ;;
      --ff) ff=yes ;;
      -r|--rebase|--rebase=*) [ "$a" = "--rebase=false" ] && rebase=no || rebase=yes ;;
      --no-rebase) rebase=no ;;
      --squash) return 1 ;;
      -s|--strategy|-X|--strategy-option|-o|--server-option|--depth|--deepen|--shallow-since|--shallow-exclude|--upload-pack|-j|--jobs|--negotiation-tip|--refmap) take=yes ;;
      -*) ;;
      *) pos+=("$a"); k=$((k + 1)) ;;
    esac
  done
  [ "$ff" = no ] && return 0
  cur=${HOOK_BRANCH:-$(git -C "$1" symbolic-ref --quiet --short HEAD 2>/dev/null)}
  if [ -z "$rebase" ]; then
    cfg=$(git -C "$1" config --get "branch.$cur.rebase" 2>/dev/null) \
      || cfg=$(git -C "$1" config --get pull.rebase 2>/dev/null)
    case $cfg in ""|false) rebase=no ;; *) rebase=yes ;; esac
  fi
  [ "$rebase" = yes ] && return 1
  [ -n "$ff" ] || ff=$(git -C "$1" config --get pull.ff 2>/dev/null)
  case $ff in only) return 1 ;; false) return 0 ;; esac
  if [ "$k" -ge 2 ]; then
    src=${pos[1]#+}; src=${src%%:*}
    src="refs/remotes/${pos[0]}/${src#refs/heads/}"
  else
    src='@{u}'
  fi
  n=$(git -C "$1" rev-list --count "$src..HEAD" 2>/dev/null) || return 0
  [ "$n" -gt 0 ]
}

# pull_names_other <dir> — true when the `git pull` hook_git_parse just read
# (HG_ARGS) names a source branch that is not the current branch's own: neither
# the branch its upstream merges (branch.<name>.merge, on branch.<name>.remote)
# nor the same name on the remote it pulls from. `git pull`, `git pull origin`
# and `git pull origin main` while on main pull their own branch. On a protected
# branch, `git pull --ff-only origin feat/x` is the fast-forward merge that
# `git merge --ff-only feat/x` is, and `--rebase` replays the protected
# branch onto feat/x (bug hunt 2026-11-07, BUG-277).
pull_names_other() {
  local a take="" k=0 cur up_remote up_branch src i
  local -a pos=()
  for a in "${HG_ARGS[@]}"; do
    if [ -n "$take" ]; then take=""; continue; fi
    case $a in
      -s|--strategy|-X|--strategy-option|-o|--server-option|--depth|--deepen|--shallow-since|--shallow-exclude|--upload-pack|-j|--jobs|--negotiation-tip|--refmap) take=yes ;;
      -*) ;;
      *) pos+=("$a"); k=$((k + 1)) ;;
    esac
  done
  [ "$k" -ge 2 ] || return 1
  cur=${HOOK_BRANCH:-$(git -C "$1" symbolic-ref --quiet --short HEAD 2>/dev/null)}
  up_remote=$(git -C "$1" config --get "branch.$cur.remote" 2>/dev/null)
  up_branch=$(git -C "$1" config --get "branch.$cur.merge" 2>/dev/null)
  up_branch=${up_branch#refs/heads/}
  i=1
  while [ "$i" -lt "$k" ]; do
    src=${pos[$i]#+}; src=${src%%:*}; src=${src#refs/heads/}
    i=$((i + 1))
    [ "$src" = "$cur" ] && continue
    [ -n "$up_branch" ] && [ "$src" = "$up_branch" ] && [ "${pos[0]}" = "$up_remote" ] && continue
    return 0
  done
  return 1
}

# merge_is_own_ff <dir> — true when the `git merge` hook_git_parse just read (HG_ARGS) is a
# fast-forward-only merge of the current branch's own remote-tracking ref and nothing else:
# `git merge --ff-only origin/main` while on main. It lands only commits the remote already
# holds for this branch, which is what `git pull --ff-only` of the branch's own upstream does
# (and that is allowed), and it cannot create a merge commit: git refuses a merge that is not
# a fast-forward. Any other option, a second branch, another branch's ref, or a local branch
# or tag that shadows the name (git reads refs/heads and refs/tags before refs/remotes) is
# judged as the merge it is.
merge_is_own_ff() {
  local a ff="" k=0 cur spec r up_remote up_branch own=""
  local -a pos=()
  for a in "${HG_ARGS[@]}"; do
    case $a in
      --ff-only) ff=yes ;;
      -q|--quiet|-v|--verbose|--no-edit|--stat|--no-stat|-n) ;;
      -*) return 1 ;;
      *) pos+=("$a"); k=$((k + 1)) ;;
    esac
  done
  [ -n "$ff" ] && [ "$k" -eq 1 ] || return 1
  cur=${HOOK_BRANCH:-$(git -C "$1" symbolic-ref --quiet --short HEAD 2>/dev/null)}
  [ -n "$cur" ] || return 1
  spec=${pos[0]}
  case $spec in
    refs/remotes/*) spec=${spec#refs/remotes/} ;;
    *) git -C "$1" rev-parse --verify --quiet "refs/heads/$spec" >/dev/null 2>&1 && return 1
       git -C "$1" rev-parse --verify --quiet "refs/tags/$spec" >/dev/null 2>&1 && return 1 ;;
  esac
  for r in $(git -C "$1" remote 2>/dev/null); do
    [ "$spec" = "$r/$cur" ] && own=yes
  done
  if [ -z "$own" ]; then
    up_remote=$(git -C "$1" config --get "branch.$cur.remote" 2>/dev/null)
    up_branch=$(git -C "$1" config --get "branch.$cur.merge" 2>/dev/null)
    up_branch=${up_branch#refs/heads/}
    [ -n "$up_remote" ] && [ -n "$up_branch" ] && [ "$spec" = "$up_remote/$up_branch" ] && own=yes
  fi
  [ -n "$own" ] || return 1
  git -C "$1" rev-parse --verify --quiet "refs/remotes/$spec" >/dev/null 2>&1
}

judged=0
judge() {  # <verb> <dir> <segment>
  judged=$((judged + 1))
  case "$1" in
    commit) check_protected commit "$2" ;;
    # `git merge --abort` discards, it does not land -- not the risk this guards.
    # A fast-forward-only merge of the branch's own remote-tracking ref is "get latest"
    # (merge_is_own_ff).
    merge)  hook_unquoted "$3" | grep -qE -- '(^|[[:space:]])--abort([[:space:]]|$)' || merge_is_own_ff "$2" || check_protected merge "$2" ;;
    # Each lands a commit without `git commit` (BUG-108). Abandoning one in flight
    # lands nothing, and nor does `--no-commit`, which leaves the result staged
    # for a `git commit` this hook then judges; `--continue` does commit.
    revert|cherry-pick) has_arg --abort --quit --skip -n --no-commit || check_protected "$1" "$2" ;;
    am)     has_arg --abort --quit --skip --show-current-patch || check_protected am "$2" ;;
    pull)   pull_names_other "$2" && check_protected "pull of another branch" "$2"
            pull_can_merge "$2" && check_protected "pull that can create a merge commit" "$2" ;;
    # `git rebase --abort/--continue/--skip` finish or discard a rebase already in
    # flight -- blocking them would break the sanctioned `git pull --rebase`
    # recovery mid-conflict.
    rebase) hook_unquoted "$3" | grep -qE -- '(^|[[:space:]])--(abort|continue|skip)([[:space:]]|$)' || check_rolling rebase "$2" "$3" ;;
    push)   is_force_push "$(hook_unquoted "$3")" && check_rolling force-push "$2" "$3" ;;
  esac
  return 0
}

hook_each_git_segment "$VERBS_RE" judge

# The whole command could run a verb but no segment ran git at all (a shape the
# splitter cannot read, such as `xargs`-fed input or an unclosed quote). Fail
# closed the way the old whole-command reading did: judge it as a commit in the
# payload's directory. A segment that ran git with another subcommand is a
# reading, not a miss: `git log --grep merge` is a read and is not judged
# (bug hunt 2026-11-06, BUG-100).
[ "$judged" -eq 0 ] && [ "${HOOK_GIT_SEEN:-0}" -eq 0 ] && check_protected commit "${HOOK_CWD:-.}"

exit 0
