# shellcheck shell=bash
# Reads a task's fields from Scout's approved graph. Sourced, not run.
# Shared by scripts/commit-guard.sh (C6: which quality steps a no-spec task owes),
# scripts/step-dropped.sh (which /sparkle:close and /sparkle:verify ask whether `verify`
# was dropped) and scripts/task-model.sh (the model and effort a task's agents run at), so
# they cannot disagree about where the graph is.
#
# The caller sets two variables first:
#   WT   a worktree (or any checkout) of the repository
#   REF  the commit under check: its sparkle-config.md names the metadata branch, and its
#        task file names the feature. Scout's graph is not read from it, unless:
#   AG_REF_IS_METADATA=1  REF is the metadata branch itself (scripts/scout-misses.sh, whose
#        callers pass that branch), so its tree IS the approved graph's home and is read first.
#
# The metadata branch's name comes from scripts/lib/metadata-branch.sh, sourced below.

# shellcheck source=metadata-branch.sh
. "$(dirname "${BASH_SOURCE[0]}")/metadata-branch.sh"

# ag_excused_steps -- stdin: a `dropped` value like `[spec: why; adversarial: why]`.
# Prints each step dropped WITH a non-empty reason, one per line. A step named with no
# reason excuses nothing: scripts/scout-graph-check.sh G12/G13 refuse that graph, so a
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

# ag_frontmatter_value <key> -- stdin: a file; prints the value of `<key>:` from its frontmatter.
ag_frontmatter_value() {
  awk -v k="$1" '
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    index($0, k ":") == 1 { v = substr($0, length(k) + 2); sub(/^[[:space:]]+/, "", v); sub(/[[:space:]]+$/, "", v); print v; exit }'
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
# graph is. Prints them tab-separated and exits 0, or exits 1 when no graph has an entry for <slug>
# with all of them. All the values come from one graph, so two fields can never mix two graphs.
# Looked up in:
#   1. the metadata branch (its name is `metadata_branch:` in the tree's sparkle-config.md)
#   2. the chore/sparkle-admin tip, where a graph waits until its admin PR merges
# The remote-tracking ref is tried first because it is the fresher one.
# Never in the checked commit's own tree: a task branch does not write the graph (it goes
# through the admin PR, context/scout.md), so a copy there is one the commit under check
# wrote itself. Read first, it let one phase commit rewrite its own entry to drop `build`
# (C6 then demanded no worker) or `verify` (bug hunt 2026-11-06, BUG-104).
ag_approved_field() {
  local slug="$1" feature="$2" mb ref gf out
  shift 2
  mb=$(mb_name "$WT" "$REF") || mb=""
  for ref in ${AG_REF_IS_METADATA:+"$REF"} ${mb:+"origin/$mb" "$mb"} origin/chore/sparkle-admin chore/sparkle-admin; do
    # Resolve the name to a commit id first. Under Git Bash on Windows, an argument like
    # `chore/sparkle-admin:.sparkle/roadmap/x.md` (a slash before the colon) is rewritten as a
    # path list before git sees it, so `git show` of a slashed branch name fails there. A
    # commit id has no slash, so `<id>:<path>` is passed through untouched.
    ref=$(git -C "$WT" rev-parse --verify --quiet "$ref^{commit}" 2>/dev/null) || continue
    gf=$(git -C "$WT" show "$ref:.sparkle/roadmap/$feature.md" 2>/dev/null | tr -d '\r')
    [ -n "$gf" ] || continue
    if out=$(printf '%s\n' "$gf" | ag_graph_field "$slug" "$@") && [ -n "$out" ]; then
      printf '%s\n' "$out"; return 0
    fi
  done
  return 1
}

# ag_task_feature <slug> -- the feature slug in the task file at $REF, or nothing.
ag_task_feature() {
  local feature
  feature=$(git -C "$WT" show "$REF:.sparkle/tasks/$1.md" 2>/dev/null | tr -d '\r' | ag_frontmatter_value feature)
  case "$feature" in ""|*[!a-z0-9-]*) return 1 ;; esac
  printf '%s\n' "$feature"
}
