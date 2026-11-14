# Strict-subset parser for Scout's task graph (ROADMAP.md Phase 89), shared by
# scripts/scout-graph-check.sh and scripts/scout-ready.sh so the gate and the
# query cannot read one file two ways.
#
# The list lives in the frontmatter (between the first two `---` lines) under a
# column-0 `tasks:` key. A column-0 `success_criteria:` key, before or after it, holds
# the feature's numbered success criteria, one `  - SC-<n>: <text>` line each. Emits:
#   F <TAB> task-index <TAB> line <TAB> key <TAB> value
#   BAD <TAB> line <TAB> text           a line inside the task list it cannot read
#   SC <TAB> line <TAB> id <TAB> text   one success criterion
#   SCBAD <TAB> line <TAB> text         a line inside success_criteria it cannot read
#   BARE <TAB> line <TAB> text          a value left unquoted that starts with a character YAML
#                                       reads as syntax (a backtick, @, %, !, &, *, | or >): the
#                                       awk readers take it as text, a YAML parser fails the file
#   MP <TAB> line <TAB> value           a column-0 `max_parallel:` line (how many tasks may run at once)
#   NOFM                                no frontmatter at all
# A reader that does not know a record kind ignores it, so adding SC, SCBAD, MP and BARE changed
# nothing for closeout-usage.sh or lib/approved-graph.sh. A list written at its key's indent
# (`- slug:` or `- SC-1:` in column 0) comes out as BAD or SCBAD: it is refused, never read short.
function bare(v) { return v ~ /^[`@%!&*|>]/ }  # an unquoted value starting with a YAML indicator
function unquote(v) {
  if (v ~ /^".*"$/ || v ~ /^\047.*\047$/) v = substr(v, 2, length(v) - 2)
  return v
}
{ sub(/\r$/, "") }                               # a CRLF graph reads as an LF one
NR == 1 { if ($0 != "---") { print "NOFM"; exit } ; next }
$0 == "---" { exit }
/^[[:space:]]*#/ { next }                        # a comment at any indent, column 0 too (BUG-440)
/^tasks:[[:space:]]*$/ { sect = "tasks"; next }
/^success_criteria:[[:space:]]*$/ { sect = "sc"; next }
/^max_parallel:/ {
  v = $0; sub(/^max_parallel:[[:space:]]*/, "", v); sub(/[[:space:]]+$/, "", v)
  printf "MP\t%d\t%s\n", NR, unquote(v)
  sect = ""; next
}
# A list written at its key's indent (`- slug: ...` or `- SC-1: ...` in column 0) is not read: it
# would end the section and drop what follows in silence. Refuse it as unreadable (BUG-441).
sect == "tasks" && /^-/ { printf "BAD\t%d\t%s\n", NR, $0; next }
sect == "sc" && /^-/ { printf "SCBAD\t%d\t%s\n", NR, $0; next }
/^[^[:space:]]/ { sect = ""; next }              # the next top-level key
sect == "" { next }
/^[[:space:]]*$/ { next }
sect == "sc" {
  if (match($0, /^  - SC-[0-9]+:/)) {
    id = substr($0, 5, RLENGTH - 5)
    text = substr($0, RLENGTH + 1); sub(/^[[:space:]]+/, "", text); sub(/[[:space:]]+$/, "", text)
    if (bare(text)) printf "BARE\t%d\t%s\n", NR, $0
    printf "SC\t%d\t%s\t%s\n", NR, id, unquote(text)
  } else printf "SCBAD\t%d\t%s\n", NR, $0
  next
}
match($0, /^  - [a-z_]+:/) {
  n++
  line = substr($0, 5)
}
!match($0, /^  - [a-z_]+:/) && match($0, /^    [a-z_]+:/) {
  if (n == 0) { printf "BAD\t%d\t%s\n", NR, $0; next }
  line = substr($0, 5)
}
!match($0, /^  - [a-z_]+:/) && !match($0, /^    [a-z_]+:/) { printf "BAD\t%d\t%s\n", NR, $0; next }
{
  key = line; sub(/:.*/, "", key)
  val = line; sub(/^[a-z_]+:[[:space:]]*/, "", val); sub(/[[:space:]]+$/, "", val)
  if (bare(val)) printf "BARE\t%d\t%s\n", NR, $0
  printf "F\t%d\t%d\t%s\t%s\n", n, NR, key, unquote(val)
}
