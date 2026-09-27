# Strict parser for the Sparkle workflow-graph YAML subset.
#
# Shared by scripts/graph-validator.sh, scripts/provenance-validator.sh, and
# scripts/workflow-position.sh so the graph cannot parse one way for the gate
# and another way for the GPS. Written in awk because the test suite's only
# dependencies are bash and git (tests/README.md) — a YAML library would make
# the graph the first thing in Sparkle to need an install step.
#
# It parses a SUBSET and rejects everything else. That is the point: a parser
# that guesses turns a malformed graph into a wrong graph, which is worse than
# a failed build. The subset is documented at the top of graph/workflow-graph.yaml.
#
# Emits one tab-separated record per fact, for a consumer to validate:
#
#   VERSION <n>
#   LANE    <lane>
#   ENTRY   <node-id>
#   NODE    <node-id>  <line>
#   F       <node-id>  <key>   <value>
#   LIST    <node-id>  <key>   <index>  <value>
#   BRANCH  <node-id>  <condition>      <target>
#   PARSE   <line>     <message>
#   ERRORS  <count>
#
# The consumer MUST check the ERRORS record. A file that fails to parse emits
# no usable structure, and treating that as an empty graph would pass every
# structural check vacuously.

BEGIN { OFS = "\t"; node = ""; state = "top"; in_branches = 0; errors = 0 }

function err(msg) { print "PARSE", NR, msg; errors++ }
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }

function emitlist(id, key, s,   n, a, i, v) {
  sub(/^\[/, "", s); sub(/\]$/, "", s)
  n = split(s, a, ",")
  for (i = 1; i <= n; i++) {
    v = trim(a[i])
    if (v != "") print "LIST", id, key, i, v
  }
}

{
  line = $0
  # A CRLF file (a Windows checkout under core.autocrlf, or an editor that
  # writes CRLF) carries a trailing \r on every line. Every rule below anchors
  # on exact text, so each line failed its own shape and the whole file was
  # rejected — and a ledger that does not validate is one the transition hook
  # refuses every commit on (bug hunt 2026-09-27, BUG-68).
  sub(/\r$/, "", line)

  # Comments, YAML-style: a leading `#`, or a `#` preceded by whitespace.
  if (line ~ /^[ \t]*#/) next
  sub(/[ \t]+#.*$/, "", line)
  sub(/[ \t]+$/, "", line)
  if (line == "") next

  # --- top-level key ------------------------------------------------------
  if (line ~ /^[a-z_]+:/) {
    in_branches = 0
    key = line; sub(/:.*$/, "", key)
    val = line; sub(/^[a-z_]+:[ ]?/, "", val)

    if (key == "version") {
      if (val !~ /^[0-9]+$/) err("version must be an integer, got '" val "'")
      else print "VERSION", val
    } else if (key == "lanes") {
      if (val !~ /^\[.*\]$/) err("lanes must be an inline list")
      else emitlist("-", "lanes", val)
    } else if (key == "entry_points") {
      if (val !~ /^\[.*\]$/) err("entry_points must be an inline list")
      else emitlist("-", "entry_points", val)
    } else if (key == "nodes") {
      if (val != "") err("nodes: takes indented entries, not an inline value")
      state = "nodes"
    } else {
      err("unknown top-level key '" key "'")
    }
    next
  }

  # --- node start ---------------------------------------------------------
  if (line ~ /^  - id: /) {
    in_branches = 0
    if (state != "nodes") err("node listed before the 'nodes:' key")
    node = trim(substr(line, 9))
    if (node == "") err("node has an empty id")
    else if (seen[node]++) err("duplicate node id '" node "'")
    print "NODE", node, NR
    next
  }

  # --- node field ---------------------------------------------------------
  if (line ~ /^    [a-z_]+:/) {
    in_branches = 0
    if (node == "") { err("field appears before any node"); next }
    f = line; sub(/^    /, "", f)
    key = f; sub(/:.*$/, "", key)
    val = f; sub(/^[a-z_]+:[ ]?/, "", val)

    if (key == "id") { err("'id' must be the first line of a node, as '  - id: <value>'"); next }

    if (key == "branches") {
      if (val != "") err("branches: takes indented entries, not an inline value")
      in_branches = 1
      next
    }
    if (val == "") { err("field '" key "' has an empty value"); next }
    if (val ~ /^\[.*\]$/) { emitlist(node, key, val); next }
    # `: ` inside an unquoted scalar is ambiguous YAML — a reader and a parser
    # can disagree about where the value starts. Rejected rather than guessed.
    if (val ~ /: /) { err("value of '" key "' contains ': ' — rephrase, do not quote"); next }
    print "F", node, key, val
    next
  }

  # --- branch entry -------------------------------------------------------
  if (line ~ /^      [A-Za-z0-9_]+:/) {
    if (!in_branches) { err("indented entry outside a 'branches:' block"); next }
    f = line; sub(/^      /, "", f)
    cond = f; sub(/:.*$/, "", cond)
    tgt = f; sub(/^[A-Za-z0-9_]+:[ ]?/, "", tgt)
    if (tgt == "") { err("branch '" cond "' has no target"); next }
    print "BRANCH", node, cond, tgt
    next
  }

  err("unrecognised line — check indentation against the subset rules")
}

END { print "ERRORS", errors }
