# Strict parser for a work item's workflow ledger — the itineraries it
# committed to and the provenance of the path it actually took.
#
# Same discipline as graph-parse.awk: a documented subset, and everything
# outside it is a parse error rather than a guess. The ledger is the evidence
# that a run was legal, so a parser that silently drops a line it did not
# understand would be dropping exactly the entry a check needs.
#
# Subset (indentation is exact, not "at least"):
#
#   itineraries:
#     - version: 1
#       status: active                    # active | superseded
#       confirmed_by: marc
#       confirmed_at: 2026-08-15T09:12:00Z
#       nodes: [spec.intake, spec.plan]
#       budgets:
#         build.phase-each: 3
#   provenance:
#     - node: spec.intake
#       entered: 2026-08-15T09:02:11Z
#       completed: 2026-08-15T09:11:40Z
#       input: {class: state, result: created}
#       next: spec.complexity-fork
#     - event: replan
#       at: 2026-08-15T16:00:00Z
#       input: {class: human, approved_by: marc}
#       itinerary: 2
#       reason: the decomposition split the wrong seam
#
# `input` is an inline map and its values may not contain a comma — free text
# belongs in `reason`, which is an ordinary field.
#
# Emits tab-separated records:
#
#   ITIN       <version> <key>  <value>
#   ITINNODE   <version> <index> <node-id>
#   ITINBUDGET <version> <node-id> <ceiling>
#   ENT        <index>   <node|event> <value>
#   ENTF       <index>   <key>  <value>
#   ENTIN      <index>   <key>  <value>      # a sub-key of `input`
#   PARSE      <line>    <message>
#   ERRORS     <count>

BEGIN { OFS = "\t"; section = ""; itin = ""; ent = 0; in_budgets = 0; errors = 0 }

function err(msg) { print "PARSE", NR, msg; errors++ }
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }

function emitnodes(version, s,   n, a, i, v, idx) {
  sub(/^\[/, "", s); sub(/\]$/, "", s)
  n = split(s, a, ",")
  for (i = 1; i <= n; i++) {
    v = trim(a[i])
    if (v != "") print "ITINNODE", version, ++idx, v
  }
}

function emitinput(eidx, s,   n, a, i, kv, key, val) {
  sub(/^\{/, "", s); sub(/\}$/, "", s)
  n = split(s, a, ",")
  for (i = 1; i <= n; i++) {
    kv = trim(a[i])
    if (kv == "") continue
    if (kv !~ /^[a-z_]+: ./) { err("input entry '" kv "' is not 'key: value'"); continue }
    key = kv; sub(/:.*$/, "", key)
    val = kv; sub(/^[a-z_]+:[ ]?/, "", val)
    print "ENTIN", eidx, key, val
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
  if (line ~ /^[ \t]*#/) next
  sub(/[ \t]+#.*$/, "", line)
  sub(/[ \t]+$/, "", line)
  if (line == "") next

  # --- top-level section --------------------------------------------------
  if (line ~ /^[a-z_]+:/) {
    in_budgets = 0
    key = line; sub(/:.*$/, "", key)
    val = line; sub(/^[a-z_]+:[ ]?/, "", val)
    if (key != "itineraries" && key != "provenance") { err("unknown top-level key '" key "'"); next }
    if (val != "") { err("'" key "' takes indented entries, not an inline value"); next }
    section = key
    next
  }

  # --- itinerary start ----------------------------------------------------
  if (line ~ /^  - version: /) {
    in_budgets = 0
    if (section != "itineraries") { err("'- version:' outside the itineraries section"); next }
    itin = trim(substr(line, 14))
    if (itin !~ /^[0-9]+$/) { err("itinerary version must be an integer, got '" itin "'"); next }
    if (seen_itin[itin]++) err("duplicate itinerary version " itin)
    print "ITIN", itin, "version", itin
    next
  }

  # --- provenance entry start ---------------------------------------------
  if (line ~ /^  - (node|event): /) {
    in_budgets = 0
    if (section != "provenance") { err("'- node:'/'- event:' outside the provenance section"); next }
    f = line; sub(/^  - /, "", f)
    key = f; sub(/:.*$/, "", key)
    val = trim(substr(f, length(key) + 2))
    if (val == "") { err("entry has an empty " key); next }
    print "ENT", ++ent, key, val
    next
  }

  # --- field on the current item ------------------------------------------
  if (line ~ /^    [a-z_]+:/) {
    in_budgets = 0
    f = line; sub(/^    /, "", f)
    key = f; sub(/:.*$/, "", key)
    val = f; sub(/^[a-z_]+:[ ]?/, "", val)

    if (section == "itineraries") {
      if (itin == "") { err("field before any itinerary"); next }
      if (key == "budgets") {
        if (val != "") err("budgets: takes indented entries, not an inline value")
        in_budgets = 1
        next
      }
      if (key == "nodes") {
        if (val !~ /^\[.*\]$/) err("itinerary 'nodes' must be an inline list")
        else emitnodes(itin, val)
        next
      }
      if (val == "") { err("itinerary field '" key "' has an empty value"); next }
      print "ITIN", itin, key, val
      next
    }

    if (section == "provenance") {
      if (ent == 0) { err("field before any provenance entry"); next }
      if (key == "input") {
        if (val !~ /^\{.*\}$/) { err("'input' must be an inline map, e.g. {class: observed, result: green}"); next }
        emitinput(ent, val)
        next
      }
      if (val == "") { err("field '" key "' has an empty value"); next }
      # `reason` is free text and is the one field allowed to contain ': '.
      if (key != "reason" && val ~ /: /) { err("value of '" key "' contains ': ' — put free text in 'reason'"); next }
      print "ENTF", ent, key, val
      next
    }

    err("field outside any section")
    next
  }

  # --- budgets sub-entry --------------------------------------------------
  if (line ~ /^      [a-z]+\.[a-z0-9-]+:/) {
    if (!in_budgets) { err("indented entry outside a 'budgets:' block"); next }
    f = line; sub(/^      /, "", f)
    key = f; sub(/:.*$/, "", key)
    val = trim(substr(f, length(key) + 2))
    if (val !~ /^[0-9]+$/) { err("budget for '" key "' must be an integer, got '" val "'"); next }
    print "ITINBUDGET", itin, key, val
    next
  }

  err("unrecognised line — check indentation against the subset rules")
}

END { print "ERRORS", errors }
