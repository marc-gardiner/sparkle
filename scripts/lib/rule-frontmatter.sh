# shellcheck shell=bash
# Readers for a rule file's YAML frontmatter. Sourced, not run.
# Shared by scripts/rules-index.sh (which rules load, at what priority) and
# scripts/learned-rules-ratio.sh (the close-out's count of learned rules by `kind`), so the
# two cannot read a field two ways. Each takes the frontmatter text, without its `---` lines.
#
# FM_AWK — awk functions the two frontmatter readers share. A YAML value may end in
# a ` # comment` (the rule-file example in docs/agent-rules-examples.md writes it that way), and an
# inline list may hold a comma inside a quoted item or a brace glob. Splitting on
# every comma and keeping everything after `key:` indexed `*.tsx"]  # File patterns`
# as a token, read `priority: critical  # low | ...` as medium, and retired a rule
# whose empty `superseded_by:` kept its comment (bug hunt 2026-11-06, BUG-207, BUG-208).
#   uncomment(s)  s without a `#` that starts it or follows whitespace, outside quotes
#                 (a quote opens only where an item starts, so `don't` opens nothing)
#   splitflow(s, parts)  s's items split on commas outside quotes and {...}; the count
FM_AWK='
function uncomment(s,    i, c, q, prev) {
  q = ""; prev = " "
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1)
    if (q != "") { if (c == q) q = "" }
    else if ((c == "\"" || c == "'"'"'") && index(" \t[,{", prev)) q = c
    else if (c == "#" && prev ~ /[[:space:]]/) return substr(s, 1, i - 1)
    prev = c
  }
  return s
}
function splitflow(s, parts,    i, c, q, depth, n, cur, prev) {
  q = ""; depth = 0; n = 0; cur = ""; prev = " "
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1)
    if (q != "") { if (c == q) q = "" }
    else if ((c == "\"" || c == "'"'"'") && index(" \t[,{", prev)) q = c
    else if (c == "{") depth++
    else if (c == "}" && depth > 0) depth--
    else if (c == "," && depth == 0) { parts[++n] = cur; cur = ""; prev = c; continue }
    cur = cur c
    prev = c
  }
  parts[++n] = cur
  return n
}'

# fm_list <frontmatter> <key> — the values of a YAML list, one per line, whether
# it is written inline (`globs: ["*.ts", "*.tsx"]`) or as a block. Both spellings
# appear in the wild and neither is more correct, so both parse.
fm_list() {
  printf '%s\n' "$1" | awk -v k="$2" "$FM_AWK"'
    function emitflow(s,    n, i, parts) {
      gsub(/^\[|\][[:space:]]*$/, "", s)
      n = splitflow(s, parts)
      for (i = 1; i <= n; i++) print parts[i]
    }
    # A flow list written over several lines: keep reading until the line that ends in `]`
    # (or, for a list never closed, the next top-level key).
    inflow && /^[A-Za-z_][A-Za-z0-9_-]*:/ { emitflow(acc); inflow = 0 }
    inflow {
      line = uncomment($0); gsub(/^[[:space:]]+|[[:space:]]+$/, "", line)
      acc = acc " " line
      if (line ~ /\]$/) { emitflow(acc); inflow = 0 }
      next
    }
    $0 ~ "^" k ":" {
      rest = uncomment(substr($0, length(k) + 2))
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", rest)
      if (rest ~ /^\[/) {                       # flow sequence
        if (rest !~ /\]$/) { inflow = 1; acc = rest; next }
        emitflow(rest)
        next
      }
      if (rest != "") { print rest; next }
      inblock = 1; next                          # block sequence follows
    }
    # A blank or comment-only line does not end a block list.
    inblock && /^[[:space:]]*(#.*)?$/ { next }
    inblock && /^[[:space:]]*-[[:space:]]*/ { sub(/^[[:space:]]*-[[:space:]]*/, ""); print uncomment($0); next }
    inblock { inblock = 0 }
    END { if (inflow) emitflow(acc) }
  ' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s/^["'"'"']//; s/["'"'"']$//' | grep -v '^$'
}

fm_scalar() {
  printf '%s\n' "$1" | awk -v k="$2" "$FM_AWK"'
    $0 ~ "^" k ":" { print uncomment(substr($0, length(k) + 2)); exit }
  ' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s/^["'"'"']//; s/["'"'"']$//'
}
