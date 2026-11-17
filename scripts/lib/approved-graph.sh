# shellcheck shell=bash
# Reads a task's fields from Scout's approved graph. Sourced, not run.
# Shared by scripts/commit-guard.sh (workers-dispatched: which quality steps a task that drops spec owes, and whether it drops spec at all),
# scripts/step-dropped.sh (which /sparkle:close and /sparkle:verify ask whether `verify`
# was dropped) and scripts/task-model.sh (the model and effort a task's agents run at), so
# they cannot disagree about where the graph is.
#
# The caller sets two variables first:
#   WT   a worktree (or any checkout) of the repository
#   REF  the commit under check: its task file names the feature. Neither Scout's graph nor
#        the metadata branch's name is read from it, unless:
#   AG_REF_IS_METADATA=1  REF is the metadata branch itself (scripts/scout-misses.sh, whose
#        callers pass that branch), so its tree IS the approved graph's home and is read first.
#
# The metadata branch's name comes from scripts/lib/metadata-branch.sh, sourced below: its
# mb_name reads it from origin/HEAD, never from REF (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD).

# shellcheck source=metadata-branch.sh
. "$(dirname "${BASH_SOURCE[0]}")/metadata-branch.sh"

# ag_excused_steps -- stdin: a `dropped` value like `[spec: why; adversarial: why]`.
# Prints each step dropped WITH a non-empty reason, one per line. A step named with no
# reason excuses nothing: scripts/scout-graph-check.sh's `reason` and `quality-reason` checks refuse that graph, so a
# reader must not treat it as approved either.
ag_excused_steps() {
  sed -e 's/^[[:space:]]*\[//' -e 's/\][[:space:]]*$//' | awk -v RS=';' '
    { i = index($0, ":"); if (i == 0) next
      st = substr($0, 1, i - 1); rs = substr($0, i + 1)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", st); gsub(/^[[:space:]]+|[[:space:]]+$/, "", rs)
      if (rs != "") print st }'
}

# ag_reason_of <step> -- stdin: a `dropped` value. Prints the reason given for <step> and
# exits 0, or prints nothing and exits 1 when <step> is not in it or has no reason.
ag_reason_of() {
  sed -e 's/^[[:space:]]*\[//' -e 's/\][[:space:]]*$//' | awk -v RS=';' -v want="$1" '
    { i = index($0, ":"); if (i == 0) next
      st = substr($0, 1, i - 1); rs = substr($0, i + 1)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", st); gsub(/^[[:space:]]+|[[:space:]]+$/, "", rs)
      if (st == want && rs != "") { print rs; found = 1; exit } }
    END { exit found ? 0 : 1 }'
}

# ag_frontmatter_value <key> -- stdin: a file; prints the value of `<key>:` from its frontmatter,
# the way mb_config_key reads a config value: a trailing ` # comment` and one pair of
# surrounding quotes are removed. BUG-422: templates/task-template.md writes `feature: <slug>
# # the feature whose ...`, and a quoted value is valid YAML; neither used to name the feature.
# A value that starts with `[` is a list (`dropped: [spec: fix #12; ...]`): a `#` inside the
# brackets belongs to a reason, so only a comment after the closing `]` is removed.
ag_frontmatter_value() {
  awk -v k="$1" '
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    index($0, k ":") == 1 {
      v = substr($0, length(k) + 2); sub(/^[[:space:]]+/, "", v)
      if (v ~ /^\[/) sub(/\][[:space:]]+#.*$/, "]", v)
      else sub(/(^|[[:space:]]+)#.*$/, "", v)
      sub(/[[:space:]]+$/, "", v)
      n = length(v)
      if (n >= 2 && ((substr(v, 1, 1) == "\"" && substr(v, n, 1) == "\"") || (substr(v, 1, 1) == "\047" && substr(v, n, 1) == "\047"))) v = substr(v, 2, n - 2)
      print v; exit }'
}

# ag_graph_field <slug> <field>... -- stdin: a roadmap feature file. Prints the entry for <slug>'s
# values for those fields, tab-separated (exit 0). Prints nothing and exits 1 when the file has no
# such entry, or the entry lacks one of the fields.
ag_graph_field() {
  local slug="$1"; shift
  awk -f "$(dirname "${BASH_SOURCE[0]}")/scout-graph-parse.awk" 2>/dev/null \
    | awk -F'\t' -v s="$slug" -v fields="$*" '
        BEGIN { n = split(fields, f, " ") }
        $1 == "F" && $4 == "slug" && $5 == s { want[$2] = 1 }
        $1 == "F" { v[$2, $4] = $5; has[$2, $4] = 1 }
        END {
          for (i in want) {
            line = ""; ok = 1
            for (j = 1; j <= n; j++) {
              if (!((i, f[j]) in has)) { ok = 0; break }
              line = line (j > 1 ? "\t" : "") v[i, f[j]]
            }
            if (ok) { print line; exit 0 }
          }
          exit 1
        }'
}

# ag_approved_field <slug> <feature> <field>... -- those fields from Scout's graph, wherever the
# graph is. Prints them tab-separated and exits 0, exits 1 when no graph has an entry for <slug>
# with all of them, or exits 2 when the metadata branch cannot be named (mb_name: origin/HEAD not
# set, or no `metadata_branch:` there; the caller prints mb_why). All the values come from one
# graph, so two fields can never mix two graphs.
# Looked up in:
#   1. the metadata branch, named by `metadata_branch:` in origin/HEAD's sparkle-config.md
#   2. the sparkle/admin tip, where a graph waits until its admin PR merges
# The remote-tracking ref is tried first because it is the fresher one.
# Never in the checked commit's own tree: a feature branch does not write the graph (it goes
# through the admin PR, context/scout.md), so a copy there is one the commit under check
# wrote itself. Read first, it let one phase commit rewrite its own entry to drop `build`
# (workers-dispatched then demanded no worker) or `verify` (bug hunt 2026-11-06, BUG-104). Nor under a name
# that commit wrote: the name came from its own sparkle-config.md before docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD fixed it, so a commit could
# point it at a branch holding a graph of its own making.
# Exit 2 is fail-closed: with no name, the admin tip is not read on its own either, because the
# metadata branch is read before it so that a merged re-scout wins over an older admin graph.
# With AG_REF_IS_METADATA, REF IS the metadata branch, read first as always, so a missing name
# changes nothing there: REF, then the admin tip.
ag_approved_field() {
  local slug="$1" feature="$2" mb ref
  local -a refs
  shift 2
  if mb=$(mb_name "$WT"); then
    refs=(${AG_REF_IS_METADATA:+"$REF"} "origin/$mb" "$mb")
  else
    [ -n "${AG_REF_IS_METADATA:-}" ] || return 2
    refs=("$REF")
  fi
  for ref in "${refs[@]}" origin/sparkle/admin sparkle/admin; do
    _ag_field_at "$ref" "$slug" "$feature" "$@" && return 0
  done
  return 1
}

# _ag_field_at <ref> <slug> <feature> <field>... -- ag_graph_field over <ref>'s copy of the
# feature file. Prints the fields and exits 0, or exits 1.
_ag_field_at() {
  local ref="$1" slug="$2" feature="$3" gf out
  shift 3
  # Resolve the name to a commit id first. Under Git Bash on Windows, an argument like
  # `sparkle/admin:.sparkle/roadmap/x.md` (a slash before the colon) is rewritten as a
  # path list before git sees it, so `git show` of a slashed branch name fails there. A
  # commit id has no slash, so `<id>:<path>` is passed through untouched.
  ref=$(git -C "$WT" rev-parse --verify --quiet "$ref^{commit}" 2>/dev/null) || return 1
  gf=$(git -C "$WT" show "$ref:.sparkle/roadmap/$feature.md" 2>/dev/null | tr -d '\r')
  [ -n "$gf" ] || return 1
  out=$(printf '%s\n' "$gf" | ag_graph_field "$slug" "$@") && [ -n "$out" ] || return 1
  printf '%s\n' "$out"
}

# ag_excused <slug> <task-file text> -- the steps <slug> dropped WITH a reason, one per line
# (ag_excused_steps), looked up in this order:
#   1. the task's entry in Scout's graph (ag_approved_field), when the task file names a feature.
#      A human approved that graph, so it wins over the task file.
#   2. only when no graph has the entry anywhere: the `dropped:` line in the task file's
#      frontmatter, which /sparkle:build copied from the graph entry. The model wrote that copy,
#      so it is the fallback and never the first choice.
#   3. neither: nothing was dropped.
# When the task names a feature but the metadata branch cannot be named (ag_approved_field exit
# 2), the graph was not read, so 2 is skipped too and nothing is excused (fail closed, docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD).
# scripts/commit-guard.sh's workers-dispatched check and scripts/quality-evidence.sh both ask this, so the step it
# demands and the step an evidence line reads as skipped cannot disagree (bug hunt 2026-11-07,
# BUG-270: the evidence script took a `- standards: skipped — <any words>` line at its word).
ag_excused() {
  local slug="$1" tf="$2" feature dropped="" rc=0
  feature=$(printf '%s\n' "$tf" | ag_frontmatter_value feature)
  case "$feature" in ""|*[!a-z0-9-]*) feature="" ;; esac
  if [ -n "$feature" ]; then
    dropped=$(ag_approved_field "$slug" "$feature" dropped) || { rc=$?; dropped=""; }
  fi
  [ -n "$dropped" ] || [ "$rc" -eq 2 ] || dropped=$(printf '%s\n' "$tf" | ag_frontmatter_value dropped)
  printf '%s' "$dropped" | ag_excused_steps
}

# ag_task_feature <slug> -- the feature slug in the task file at $REF, or nothing. REF may be a
# branch name: it is resolved to a commit id here, so no caller has to. Under Git Bash on
# Windows, `git show fix/demo:.sparkle/tasks/demo.md` is rewritten as a path list before git
# sees it, and the feature was never found (BUG-421); `<id>:<path>` passes through untouched.
ag_task_feature() {
  local feature id
  id=$(git -C "$WT" rev-parse --verify --quiet "$REF^{commit}" 2>/dev/null) || return 1
  feature=$(git -C "$WT" show "$id:.sparkle/tasks/$1.md" 2>/dev/null | tr -d '\r' | ag_frontmatter_value feature)
  case "$feature" in ""|*[!a-z0-9-]*) return 1 ;; esac
  printf '%s\n' "$feature"
}
