# Structural checks over the record stream from graph-parse.awk.
#
# Lives in its own file rather than inline in graph-validator.sh on purpose:
# an awk program embedded in a single-quoted shell string cannot contain an
# apostrophe, and the first draft of this file silently lost its variable
# interpolation to exactly that. Violation messages need to quote identifiers,
# so the program is a file and the shell only ever invokes it.
#
# Checks G1-G12 are documented in scripts/graph-validator.sh.
# Expects: -v graph=<path>. Exits 0 pass, 1 fail, 2 unusable input.

BEGIN {
  FS = "\t"
  split("guard fork work gate loop end", k, " ")
  for (i in k) valid_kind[k[i]] = 1
  split("human observed config state", c, " ")
  for (i in c) valid_class[c[i]] = 1

  # suffix -> the one kind it may carry (design §4). A work node carries none.
  sfx["-check"] = "guard"; sfx["-fork"] = "fork"; sfx["-gate"] = "gate"
  sfx["-each"]  = "loop";  sfx["-end"]  = "end"

  # field -> the kinds allowed to declare it ("*" = any)
  allow["halt_on_fail"] = "guard"
  allow["skip_when"]    = "guard"
  allow["branches"]     = "fork"
  allow["body"]         = "loop"
  allow["until"]        = "loop"
  allow["budget"]       = "loop"
  allow["escalate"]     = "loop"
  allow["agent"]        = "work"
  allow["gate_script"]  = "gate"
  allow["on_fail"]      = "gate"
  allow["decided_by"]   = "fork gate loop"
  allow["does"]         = "*"
  allow["kind"]         = "*"
  allow["next"]         = "*"
  allow["context"]      = "*"
  allow["command"]      = "*"
}

function report(msg) { fail = 1; printf "  - %s\n", msg }
function words(s,   a) { return split(s, a, /[ \t]+/) }

# Forward edges are the ones the acyclicity check runs over. A loop back-edge
# and a gate failure edge are legal cycles by construction (design §4: a gate
# "may route backward"), so they are recorded but kept out of the forward set.
#
# They still count for REACHABILITY, though, which is why a non-forward edge
# lands in `extra` — the set reach() walks and dfs() does not. A node a run can
# only arrive at by failing a gate is genuinely reachable; treating it as dead
# would force every failure edge to point at somewhere the happy path also goes,
# and `entry.phase-gate`'s does not: a precondition that is not met stops the
# run at `entry.halt-end`, which nothing else leads to.
function edge(from, to, forward) {
  inbound[to]++
  nedge++; all_from[nedge] = from; all_to[nedge] = to
  if (forward) fwd[from] = fwd[from] " " to
  else         extra[from] = extra[from] " " to
}

function dfs(u,   parts, i, m, v) {
  color[u] = 1
  m = split(fwd[u], parts, /[ \t]+/)
  for (i = 1; i <= m; i++) {
    v = parts[i]
    if (v == "" || !isnode[v]) continue
    if (color[v] == 1) {
      report("G7 cycle: " u " -> " v " closes a cycle that is neither a declared loop body nor a gate failure edge")
      continue
    }
    if (color[v] == 0) dfs(v)
  }
  color[u] = 2
}

function reach(u,   parts, i, m, v) {
  if (seen_reach[u]++) return
  m = split(fwd[u] " " extra[u], parts, /[ \t]+/)
  for (i = 1; i <= m; i++) { v = parts[i]; if (v != "" && isnode[v]) reach(v) }
}

# --- collect ---------------------------------------------------------------

$1 == "PARSE"   { report("G1 parse: line " $2 ": " $3); next }
$1 == "ERRORS"  { parse_errors = $2; seen_errors = 1; next }
$1 == "VERSION" { version = $2; next }
$1 == "LIST" && $2 == "-" && $3 == "lanes"        { lane[$5] = 1; next }
$1 == "LIST" && $2 == "-" && $3 == "entry_points" { entry[$5] = 1; entry_order[++nentry] = $5; next }
$1 == "NODE"    { nodes[++n] = $2; next }
$1 == "F"       { f[$2, $3] = $4; has[$2, $3] = 1; next }
$1 == "LIST"    {
                  has[$2, $3] = 1
                  if ($3 == "body") { body[$2] = body[$2] " " $5; bodyn[$2]++; bodylast[$2] = $5 }
                  next
                }
$1 == "BRANCH"  {
                  has[$2, "branches"] = 1
                  nbranch[$2]++; branch[$2, nbranch[$2]] = $4
                  next
                }

# --- check -----------------------------------------------------------------

END {
  if (!seen_errors) {
    print "graph-validate: parser produced no ERRORS record — refusing to report a pass" > "/dev/stderr"
    exit 2
  }
  if (parse_errors > 0) {
    printf "FAIL  %s\n", graph
    printf "  (%d parse error(s) above. No structural check ran: a file that does\n", parse_errors
    printf "   not parse has no structure to check, and reporting it as an empty\n"
    printf "   graph would pass every remaining check vacuously.)\n"
    exit 1
  }

  if (n == 0) report("G2 the graph declares no nodes")
  if (nentry == 0) report("G6 no entry_points declared — completeness is unanswerable without one")
  if (version == "") report("G2 no top-level version")

  for (i = 1; i <= n; i++) isnode[nodes[i]] = 1
  for (i = 1; i <= nentry; i++)
    if (!isnode[entry_order[i]]) report("G6 entry point '" entry_order[i] "' is not a node")

  for (i = 1; i <= n; i++) {
    id = nodes[i]
    kd = f[id, "kind"]
    nm = ""

    if (kd == "") { report("G2 " id ": no kind"); continue }
    if (!valid_kind[kd]) { report("G3 " id ": unknown kind '" kd "'"); continue }

    # --- G4 id shape, lane, suffix agreement ------------------------------
    if (id !~ /^[a-z]+\.[a-z0-9]+(-[a-z0-9]+)*$/) {
      report("G4 " id ": id must be <lane>.<name><kind-suffix>, lowercase")
    } else {
      ln = id; sub(/\..*$/, "", ln)
      nm = id; sub(/^[^.]*\./, "", nm)
      if (!lane[ln]) report("G4 " id ": lane '" ln "' is not in the declared lane list")
      want = "work"
      for (s in sfx) if (nm ~ (s "$")) want = sfx[s]
      if (want != kd) {
        if (want == "work")
          report("G4 " id ": kind is '" kd "' but the id carries no kind suffix — a " kd " id has to say so in its name")
        else
          report("G4 " id ": id suffix says '" want "' but kind is '" kd "'")
      }
    }

    # --- G12 does is a road sign ------------------------------------------
    d = f[id, "does"]
    if (d == "") {
      report("G12 " id ": no 'does' line — any node may be the one a developer lands on, so a node without one is a missing road sign")
    } else {
      bare = tolower(d);  gsub(/[^a-z0-9]/, "", bare)
      idb  = tolower(id); gsub(/[^a-z0-9]/, "", idb)
      nmb  = tolower(nm); gsub(/[^a-z0-9]/, "", nmb)
      if (bare == idb || (nmb != "" && bare == nmb))
        report("G12 " id ": 'does' only restates the id — say what to actually do")
      else if (words(d) < 4)
        report("G12 " id ": 'does' is too terse to read aloud when it fires (" words(d) " words)")
    }

    # --- G13 the command that performs this node --------------------------
    # `command` is what lets /sparkle:go dispatch from the graph instead of
    # from a hand-maintained table. A malformed one would silently route a
    # user at nothing, which is the failure the table already had.
    #
    # It names the INVOCATION, not the file — one optional subcommand token is
    # allowed after the command name, because since the v5.1.0 merges several
    # nodes share one command file and are told apart only by a subcommand
    # (`sparkle:verify e2e`, `sparkle:ignite ux`). Printing the bare command for
    # those would route a user at the wrong branch of the file, which is the
    # same silent misroute this rule exists to catch.
    cm = f[id, "command"]
    if (cm != "" && cm !~ /^sparkle:[a-z][a-z0-9-]*( [a-z][a-z0-9-]*)?$/)
      report("G13 " id ": command '" cm "' is not of the form sparkle:<name> or sparkle:<name> <subcommand>")

    # --- G11 fields that have no meaning on this kind ---------------------
    # `skip_when` is a guard field, but entry.phase-gate is the one gate a whole
    # class of commands (go, doctor, roadmap, research, brainstorm, rules-index,
    # task, the build dispatcher) reaches with no precondition to check — it
    # needs a legal, recordable skip like any other prologue node. P4 in
    # provenance-validate.awk already skip-checks it regardless of kind.
    for (key in allow) {
      if (!has[id, key] || allow[key] == "*") continue
      if (key == "skip_when" && id == "entry.phase-gate") continue
      ok = 0
      m = split(allow[key], aa, " ")
      for (j = 1; j <= m; j++) if (aa[j] == kd) ok = 1
      if (!ok) report("G11 " id ": '" key "' has no meaning on a " kd " node")
    }

    # --- G2/G5/G8/G9/G10 per-kind requirements ----------------------------
    nx = f[id, "next"]

    if (kd == "fork") {
      if (nx != "") report("G2 " id ": a fork selects its edge through 'branches', so it must not also declare 'next'")
      if (nbranch[id] < 2) report("G2 " id ": a fork needs at least two branches")
      for (j = 1; j <= nbranch[id]; j++) edge(id, branch[id, j], 1)
    } else if (kd == "end") {
      if (nx != "") report("G2 " id ": an end node stops the run, so it must not declare 'next'")
    } else {
      if (nx == "") report("G2 " id ": no 'next'")
      else edge(id, nx, 1)
    }

    if (kd == "gate") {
      of = f[id, "on_fail"]
      if (of == "") report("G9 " id ": a gate must declare its failure edge ('on_fail') — a GPS that cannot re-route is a map")
      else edge(id, of, 0)
    }

    if (kd == "loop") {
      if (f[id, "until"] == "") report("G8 " id ": a loop must declare 'until'")
      if (f[id, "budget"] == "")
        report("G8 " id ": a loop must declare 'budget' — an unbounded loop makes skip and conformance checks unanswerable")
      else if (f[id, "budget"] !~ /^[0-9]+$/ && f[id, "budget"] !~ /^plan:[a-z_]+$/)
        report("G8 " id ": budget must be an integer or plan:<key>, a ceiling the itinerary fixes — got '" f[id, "budget"] "'")
      if (bodyn[id] == 0) {
        report("G8 " id ": a loop must declare a 'body'")
      } else {
        m = split(body[id], bb, /[ \t]+/)
        first = ""
        for (j = 1; j <= m; j++) if (bb[j] != "" && first == "") first = bb[j]
        edge(id, first, 1)
        back[bodylast[id], id] = 1
      }
    }

    if (kd == "fork" || kd == "gate" || kd == "loop") {
      db = f[id, "decided_by"]
      if (db == "")
        report("G10 " id ": does not name the input class that decides its outgoing edge — an edge with no named decider can never be recorded, so it can never be replayed or skip-checked")
      else if (!valid_class[db])
        report("G10 " id ": decided_by '" db "' is not one of human/observed/config/state")
    }
  }

  # --- G5 every edge resolves --------------------------------------------
  for (i = 1; i <= nedge; i++)
    if (!isnode[all_to[i]])
      report("G5 " all_from[i] ": edge points at '" all_to[i] "', which is not a node")

  for (i = 1; i <= n; i++) {
    id = nodes[i]
    if (bodyn[id] == 0) continue
    m = split(body[id], bb, /[ \t]+/)
    for (j = 1; j <= m; j++)
      if (bb[j] != "" && !isnode[bb[j]])
        report("G5 " id ": loop body names '" bb[j] "', which is not a node")
  }

  # A back-edge is the last body node returning to its loop head. It was
  # recorded as forward above; move it aside so the acyclicity check does not
  # flag the very loop the graph declares.
  for (i = 1; i <= n; i++) {
    id = nodes[i]
    if (f[id, "kind"] == "loop") continue
    for (j = 1; j <= n; j++) {
      h = nodes[j]
      if (!back[id, h]) continue
      if (f[id, "next"] != h && f[id, "on_fail"] != h)
        report("G8 " h ": the last node of its body (" id ") does not return to it — a loop body must close")
      stripped = ""
      m = split(fwd[id], pp, /[ \t]+/)
      for (q = 1; q <= m; q++) if (pp[q] != "" && pp[q] != h) stripped = stripped " " pp[q]
      fwd[id] = stripped
      extra[id] = extra[id] " " h
    }
  }

  # --- G7 acyclicity over forward edges -----------------------------------
  for (i = 1; i <= n; i++) if (color[nodes[i]] == 0) dfs(nodes[i])

  # --- G6 reachability ----------------------------------------------------
  for (i = 1; i <= nentry; i++) if (isnode[entry_order[i]]) reach(entry_order[i])
  for (i = 1; i <= n; i++) {
    id = nodes[i]
    if (f[id, "kind"] == "end") endcount++
    if (!seen_reach[id]) report("G6 " id ": unreachable from any entry point")
    else if (!entry[id] && !inbound[id]) report("G6 " id ": no inbound edge and not a declared entry point")
  }
  if (endcount == 0) report("G6 the graph has no end node — no path can ever be complete")

  if (fail) { printf "FAIL  %s\n", graph; exit 1 }
  printf "PASS  %s (%d nodes, %d edges, %d entry point(s))\n", graph, n, nedge, nentry
}
