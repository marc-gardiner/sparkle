# Answers the four GPS questions for one work item
# (docs/workflow-graph-design.md §3b) from the graph plus the item's ledger.
#
#   where am I        the last node on the ledger
#   what's next       its next / branches, plus that node's `does` line
#   what's left       the remaining nodes to the nearest end
#   where do I go back to    the gate's failure edge
#
# Reads the same combined stream as provenance-validate.awk: graph records
# prefixed `G`, ledger records prefixed `L`.
#
# Modes (-v mode=...): report (default), next, command, remaining, on-fail.
# The default report is deliberately the GPS answer and not the whole map: a
# GPS shows the next turn, not the trip. `remaining` is the full path on
# request — settling design §10's "how much does a user see at once".

BEGIN { FS = "\t"; if (mode == "") mode = "report" }

# Unlike provenance-validate.awk (which reads this same combined stream and
# explicitly refuses to report a pass when `!gseen || !lseen`), this file had
# no pattern rule at all for a PARSE or ERRORS record on either stream. A
# ledger line that failed to parse was not treated as empty — it was simply
# invisible, silently dropped from the partial data the rest of this program
# kept building on, so a "resume here" answer could be printed with full
# confidence from a ledger provenance-validator.sh correctly refuses to
# certify at all (bug hunt 2026-09-26, BUG-49).
$1 == "G" && $2 == "PARSE"  { gerr++; next }
$1 == "G" && $2 == "ERRORS" { gseen = 1; next }
$1 == "L" && $2 == "PARSE"  { lerr++; next }
$1 == "L" && $2 == "ERRORS" { lseen = 1; next }

$1 == "G" && $2 == "NODE"   { isnode[$3] = 1; next }
$1 == "G" && $2 == "F"      { gf[$3, $4] = $5; next }
$1 == "G" && $2 == "LIST" && $4 == "body" { if (firstbody[$3] == "") firstbody[$3] = $6; next }
$1 == "G" && $2 == "BRANCH" { gbranch[$3] = gbranch[$3] " " $5; bcond[$3, $5] = $4; next }

$1 == "L" && $2 == "ITIN"     { itf[$3, $4] = $5; if (!known[$3]++) order[++nitin] = $3; next }
$1 == "L" && $2 == "ITINNODE" { itnode[$3, $4] = $5; if ($4 + 0 > itn[$3]) itn[$3] = $4 + 0; next }
$1 == "L" && $2 == "ITINBUDGET" { itbudget[$3, $4] = $5; next }
$1 == "L" && $2 == "ENT"      { nent = $3; etype[$3] = $4; eval[$3] = $5; next }
$1 == "L" && $2 == "ENTF"     { ef[$3, $4] = $5; next }

function label() { return (item != "") ? item : "work item" }

END {
  # A stream that produced no ERRORS record at all means the upstream parser
  # pipeline itself is broken — genuinely a tooling problem, exit 2, mirroring
  # provenance-validate.awk's identical refusal.
  if (!gseen || !lseen) {
    print "workflow-position: an input produced no ERRORS record — refusing to report a position" > "/dev/stderr"
    exit 2
  }
  # A well-formed pipeline that still logged parse errors means the DATA
  # itself is unreliable — not a tooling failure, so this is "no answer
  # available" (exit 1), the position script's own documented contract, not
  # "usage/error" (exit 2).
  if (gerr > 0 || lerr > 0) {
    print "workflow-position: the graph or ledger did not parse cleanly — no reliable position to report" > "/dev/stderr"
    exit 1
  }

  # active itinerary
  act = ""
  for (i = 1; i <= nitin; i++) if (itf[order[i], "status"] == "active") act = order[i]

  # last node entry
  last = 0
  for (i = nent; i >= 1; i--) if (etype[i] == "node") { last = i; break }

  if (last == 0) {
    if (mode == "report") {
      printf "%s  ·  not started\n", label()
      print  "→ Nothing recorded yet. The first node on the graph is the way in."
    }
    exit 0
  }

  cur  = eval[last]
  open = (ef[last, "completed"] == "")

  # The node to act on: the one still open, or the one it handed to.
  if (open) { target = cur } else { target = ef[last, "next"] }

  # A completed `end` node hands to nothing. That is the finish line, not a
  # missing answer, and it must not render as a blank position.
  if (target == "" && !open && gf[cur, "kind"] == "end") {
    if (mode == "report") {
      printf "%s  ·  %s  (done)\n", label(), cur
      printf "→ %s\n", gf[cur, "does"]
    }
    exit 0
  }

  if (mode == "next")    { print target; exit (target == "" ? 1 : 0) }
  # `target`, not `cur`: "where do I go back to" is asked about the node you
  # are about to do, which is the one that can still fail.
  if (mode == "on-fail") { print gf[target, "on_fail"]; exit (gf[target, "on_fail"] == "" ? 1 : 0) }

  # position within the committed itinerary
  pos = 0; total = 0
  if (act != "") {
    total = itn[act]
    for (i = 1; i <= total; i++) if (itnode[act, i] == target) { pos = i; break }
    if (pos == 0) for (i = 1; i <= total; i++) if (itnode[act, i] == cur) { pos = i; break }
  }

  if (mode == "remaining") {
    if (act == "" || pos == 0) { print "unknown"; exit 1 }
    for (i = pos; i <= total; i++) print itnode[act, i]
    exit 0
  }

  # The command to run. A fork or a gate is a decision inside a command rather
  # than a command of its own, so walk forward to the first node that names one
  # — that is what makes go.md's routing table derivable instead of restated.
  if (mode == "command") {
    c = command_at(target, 0)
    print c
    exit (c == "" ? 1 : 0)
  }

  # --- report ---------------------------------------------------------------
  if (pos > 0) printf "%s  ·  %s  (%d of %d)\n", label(), target, pos, total
  else         printf "%s  ·  %s\n", label(), target

  d = gf[target, "does"]
  if (d != "") printf "→ %s\n", d

  if (open) print  "  (entered but not completed — this is where the run was interrupted; resume here)"

  # budget, when the item is inside a loop
  for (L in firstbody) {
    if (firstbody[L] != target && L != target) continue
    used = 0
    for (i = 1; i <= nent; i++) if (etype[i] == "node" && eval[i] == firstbody[L]) used++
    ceil = gf[L, "budget"]
    if (ceil ~ /^plan:/) ceil = (act != "") ? itbudget[act, L] : ""
    if (ceil != "") printf "  budget: %d of %s used in %s\n", used, ceil, L
  }

  c = command_at(target, 0)
  if (c != "") {
    printf "  run: /%s\n", c
  } else if (gf[target, "kind"] == "fork" || gf[target, "kind"] == "loop") {
    # The ways out lead to different commands, so the decision comes first.
    # Naming what decides it is the whole point of `decided_by`.
    printf "  decided by: %s\n", gf[target, "decided_by"]
    m = split(outs(target), bb, /[ \t]+/)
    for (i = 1; i <= m; i++) {
      if (bb[i] == "") continue
      bc = command_at(bb[i], 0)
      printf "    if %s → %s%s\n", outcond(target, bb[i]), bb[i], (bc != "" ? " (/" bc ")" : "")
    }
  }

  if (gf[target, "kind"] == "gate" && gf[target, "on_fail"] != "")
    printf "  if it fails: back to %s\n", gf[target, "on_fail"]

  if (pos > 0 && total > 0) {
    remaining = total - pos
    printf "  left: %d node(s) to %s\n", remaining, itnode[act, total]
  }
}

# The first command on the path from `id` forward. Forks and gates do not carry
# one — they are decisions inside a command — so this walks ahead to the first
# node that does. That walk is what makes go.md's routing table derivable
# rather than restated, so it has to answer honestly at a fork too: if every
# branch reaches the same command the fork does not change what to run, and if
# they differ there is no single answer and the caller must show the choice.
function command_at(id, depth,   m, bb, i, first, c) {
  if (id == "" || depth > 32) return ""
  if (gf[id, "command"] != "") return gf[id, "command"]

  m = split(outs(id), bb, /[ \t]+/)
  first = ""
  for (i = 1; i <= m; i++) {
    if (bb[i] == "") continue
    c = command_at(bb[i], depth + 1)
    if (c == "") return ""
    if (first == "") first = c
    else if (c != first) return ""
  }
  return first
}

# The successors a reader has to choose between at this node. A fork has its
# branches; a LOOP has two — iterate into the body, or take the exit — and
# collapsing that to `next` is what made the GPS point at the loop's exit while
# the item still had phases to build.
function outs(id) {
  if (gf[id, "kind"] == "fork") return gbranch[id]
  if (gf[id, "kind"] == "loop") return firstbody[id] " " gf[id, "next"]
  return gf[id, "next"]
}

# What decides each of those successors, for display.
function outcond(id, target) {
  if (gf[id, "kind"] == "fork") return bcond[id, target]
  if (gf[id, "kind"] == "loop") return (target == gf[id, "next"]) ? gf[id, "until"] : "another iteration"
  return ""
}
