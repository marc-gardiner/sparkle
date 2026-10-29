# Strict-subset parser for Scout's task graph (ROADMAP.md Phase 89), shared by
# scripts/scout-graph-check.sh and scripts/scout-ready.sh so the gate and the
# query cannot read one file two ways.
#
# The list lives in the frontmatter (between the first two `---` lines) under a
# column-0 `tasks:` key. Emits:
#   F <TAB> task-index <TAB> line <TAB> key <TAB> value
#   BAD <TAB> line <TAB> text           a line inside the list it cannot read
#   NOFM                                no frontmatter at all
function unquote(v) {
  if (v ~ /^".*"$/ || v ~ /^\047.*\047$/) v = substr(v, 2, length(v) - 2)
  return v
}
NR == 1 { if ($0 != "---") { print "NOFM"; exit } ; next }
$0 == "---" { exit }
/^tasks:[[:space:]]*$/ { in_tasks = 1; next }
!in_tasks { next }
/^[^[:space:]]/ { in_tasks = 0; next }           # the next top-level key
/^[[:space:]]*$/ || /^[[:space:]]*#/ { next }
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
  printf "F\t%d\t%d\t%s\t%s\n", n, NR, key, unquote(val)
}
