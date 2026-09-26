#!/usr/bin/env bash
# Repro tests for scripts/reference-guard.sh, scripts/graph-validator.sh,
# scripts/glossary-lint.sh, scripts/provenance-validator.sh,
# scripts/workflow-position.sh, scripts/structure-scan.sh and
# scripts/pr-body-guard.sh. Found by the 2026-09-26 hunt, round 2
# (ROADMAP.md Phase 85). BUG-48 is fixed and its cases now run
# unconditionally. The rest are still gated (fixed separately, in sibling
# PRs, or still open).

. "$(dirname "$0")/gate.sh"

STRUCTURE_SCAN="$BUGHUNT_ROOT/scripts/structure-scan.sh"

# ---------------------------------------------------------------------------
# BUG-43  scripts/reference-guard.sh:159-165 (R1) vs :171-177 (R2)
#
# R2's loop calls `declared_missing "$ref"` before reporting a miss; R1's
# loop has no such call — it reports immediately whenever `resolves "$path"`
# fails. The identical DECLARED_MISSING target
# (`benchmark/baselines/hello-world-`) is exempted when cited in R2's
# backtick form but NOT when cited in R1's `${CLAUDE_PLUGIN_ROOT}/...` form —
# same path, same declared-missing status, opposite verdict purely from
# which of the two documented reference syntaxes was used.
# ---------------------------------------------------------------------------

mk_refguard_fixture() { # mk_refguard_fixture <content> -> prints root
  local root
  root=$(mktemp -d "$TEST_TMP/refguard.XXXXXX")
  mkdir -p "$root/context"
  # The path BUG-44's fixtures cite must actually exist IN THE FIXTURE ROOT —
  # reference-guard.sh resolves against the root it's given, never the real
  # sparkle repo this test runs from.
  printf '# Entry Lane\n' > "$root/context/entry-lane.md"
  printf '%s' "$1" > "$root/context/probe.md"
  printf '%s' "$root"
}

t "BUG-43: a declared-missing path cited in \${CLAUDE_PLUGIN_ROOT} form is exempt, same as backtick form"
  if bug_gate "BUG-43"; then
    root=$(mk_refguard_fixture 'See ${CLAUDE_PLUGIN_ROOT}/benchmark/baselines/hello-world-run1.json for the baseline.
')
    run_cmd bash "$REFERENCE_GUARD" "$root"
    expect_exit 0
  fi

t "BUG-43 control: the same declared-missing path in backtick (R2) form IS exempt"
  root=$(mk_refguard_fixture 'See `benchmark/baselines/hello-world-run1.json` for the baseline.
')
  run_cmd bash "$REFERENCE_GUARD" "$root"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-44  scripts/reference-guard.sh:162
#
# `path=${path%%[.,:;\`\)]}` is a bracket-expression suffix removal, which
# strips exactly ONE trailing character. The R1 grep charset
# (`[A-Za-z0-9._*/-]*`) includes '.', so a real reference immediately
# followed by an ellipsis in prose ("...see ${CLAUDE_PLUGIN_ROOT}/context/foo.md...")
# has all three dots captured as part of the match, and only one is
# stripped — leaving a path with two trailing dots that does not exist,
# even though the real file does.
# ---------------------------------------------------------------------------

t "BUG-44: a real path immediately followed by an ellipsis still resolves"
  if bug_gate "BUG-44"; then
    root=$(mk_refguard_fixture 'Read ${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md... then continue.
')
    run_cmd bash "$REFERENCE_GUARD" "$root"
    expect_exit 0
  fi

t "BUG-44 control: the same path followed by a single period resolves"
  root=$(mk_refguard_fixture 'Read ${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md.
')
  run_cmd bash "$REFERENCE_GUARD" "$root"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-45  scripts/lib/graph-validate.awk:186-193 (G11) and
#         scripts/lib/graph-parse.awk:88 (root cause: any `[a-z_]+:` field
#         line parses, with no whitelist of recognized keys)
#
# G11 only checks fields that ARE a key in `allow[]` against the node's kind
# — it never checks whether a field name is a recognized key at all. A
# typo'd field (`halt_on_fial` instead of `halt_on_fail`) parses fine, is
# never looked at by G11 since it's not in `allow[]`, and produces zero
# errors or warnings — silently doing nothing on a guard whose author
# believed they'd set a halt condition.
# ---------------------------------------------------------------------------

t "BUG-45: a misspelled field name on a real node passes the graph validator"
  if bug_gate "BUG-45"; then
    typo=$(mktemp "$TEST_TMP/graph-typo.XXXXXX.yaml")
    sed '/^    skip_when: header_already_printed_this_invocation$/a\    halt_on_fial: true' \
      "$BUGHUNT_ROOT/graph/workflow-graph.yaml" > "$typo"
    grep -q 'halt_on_fial' "$typo" || { echo "fixture no longer reproduces: shipped graph line moved"; }
    run_cmd bash "$GRAPH_VALIDATOR" "$typo"
    # Correct behaviour: an unrecognized field name should fail G11, the same
    # way a recognized field on the wrong kind already does (see control).
    # Red until fixed: today this PASSes instead.
    expect_exit 1
    expect_out "halt_on_fial"
  fi

t "BUG-45 control: a field on a kind that genuinely has no use for it (a KNOWN key) IS caught"
  wrongkind=$(mktemp "$TEST_TMP/graph-wrongkind.XXXXXX.yaml")
  sed 's/^    agent: reflection-agent$/    skip_when: refs_fresh/' \
    "$BUGHUNT_ROOT/graph/workflow-graph.yaml" > "$wrongkind"
  run_cmd bash "$GRAPH_VALIDATOR" "$wrongkind"
  expect_exit 1
  expect_out "has no meaning on a"

# ---------------------------------------------------------------------------
# BUG-46  scripts/lib/graph-validate.awk:258-269 (the loop-closure half of
#         G8, checked against the shipped graph's own G8 label)
#
# The "last node of a loop's body returns to the loop head" check only
# inspects `f[id,"next"]` and `f[id,"on_fail"]`. A fork node has neither (G2
# forbids `next` on a fork; only gates get `on_fail`) — a fork's outgoing
# edges live in `branches:`, which this check never consults. A loop whose
# body legitimately ends in a fork, with one branch looping back to the
# head and another exiting, is rejected even though it is a structurally
# valid closed loop.
# ---------------------------------------------------------------------------

mk_fork_loop_graph() { # <fork|gate> -> prints a minimal graph file closing the loop that way
  local out; out=$(mktemp "$TEST_TMP/graph-loop.XXXXXX.yaml")
  if [ "$1" = fork ]; then
    cat > "$out" <<'EOF'
version: 1
lanes: [spec]
entry_points: [spec.start-check]
nodes:
  - id: spec.start-check
    kind: guard
    does: checks a precondition before continuing on with the rest of the run
    halt_on_fail: true
    next: spec.loop-each

  - id: spec.loop-each
    kind: loop
    does: runs the body until the fork inside it decides to stop looping
    body: [spec.step, spec.check-fork]
    until: done
    budget: 5
    decided_by: observed
    next: spec.done-end

  - id: spec.step
    kind: work
    does: does one unit of real work each time through the loop body
    agent: some-agent
    next: spec.check-fork

  - id: spec.check-fork
    kind: fork
    does: decides whether to loop again or finish the work for good
    decided_by: observed
    branches:
      again: spec.loop-each
      finished: spec.done-end

  - id: spec.done-end
    kind: end
    does: finishes the whole flow cleanly with nothing left to do
EOF
  else
    cat > "$out" <<'EOF'
version: 1
lanes: [spec]
entry_points: [spec.start-check]
nodes:
  - id: spec.start-check
    kind: guard
    does: checks a precondition before continuing on with the rest of the run
    halt_on_fail: true
    next: spec.loop-each

  - id: spec.loop-each
    kind: loop
    does: runs the body until the gate inside it decides to stop looping
    body: [spec.step, spec.check-gate]
    until: done
    budget: 5
    decided_by: observed
    next: spec.done-end

  - id: spec.step
    kind: work
    does: does one unit of real work each time through the loop body
    agent: some-agent
    next: spec.check-gate

  - id: spec.check-gate
    kind: gate
    does: decides whether to loop again or finish the work for good
    decided_by: observed
    on_fail: spec.loop-each
    next: spec.done-end

  - id: spec.done-end
    kind: end
    does: finishes the whole flow cleanly with nothing left to do
EOF
  fi
  printf '%s' "$out"
}

t "BUG-46: a loop that closes back to its head through a fork branch validates"
  if bug_gate "BUG-46"; then
    run_cmd bash "$GRAPH_VALIDATOR" "$(mk_fork_loop_graph fork)"
    expect_exit 0
  fi

t "BUG-46 control: the identical shape closing through a gate's on_fail validates"
  run_cmd bash "$GRAPH_VALIDATOR" "$(mk_fork_loop_graph gate)"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-47  scripts/glossary-lint.sh:283-320
#
# The per-token loop computes `best` (the RENAME/AMBIGUOUS finding to
# report) while walking each constituent word of a multi-word identifier. If
# ANY constituent word is individually exempt (a Bounded Contexts term), the
# loop sets `exempt_word=1` and breaks, and the whole-token `continue`
# discards `best` — even when `best` was populated from a DIFFERENT,
# unrelated word earlier in the same identifier. `usrClient` (usr = known-bad
# variant of User, Client = an unrelated exempt Bounded Contexts term) stops
# being flagged the moment `Client` is declared exempt, even though nothing
# about `Client` excuses `usr`.
# ---------------------------------------------------------------------------

mk_glossary_exempt_fixture() { # <bounded-contexts-row-or-empty> -> prints glossary path
  local out; out=$(mktemp "$TEST_TMP/glossary.XXXXXX.md")
  cat > "$out" <<EOF
# C4 — Ubiquitous Language Glossary

## Generated By

- **Status**: COMPLETE

## Summary

| Metric | Value |
|--------|------:|
| Total raw terms observed | 4 |

## Canonical Terms

### Entities

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---|---|
| \`User\` | \`User\` (auth), \`Usr\` (billing) | 20 | [x](x) |

### Actions

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---|---|

## Ambiguities Requiring Review

_None._

## Bounded Contexts

| Surface form | Component | Definition | Distinct from |
|---|---|---|---|
$1

## Local Implementation Identifiers

| Identifier | Component | Definition |
|---|---|---|
EOF
  printf '%s' "$out"
}

t "BUG-47: 'usrClient' is still flagged RENAME once 'Client' is a Bounded Contexts term"
  if bug_gate "BUG-47"; then
    glossary=$(mk_glossary_exempt_fixture '| `Client` | `billing-service` | The billing-side term for a customer | `support-service` |')
    changed=$(mktemp "$TEST_TMP/changed.XXXXXX.py")
    printf 'usrClient = load_usr_client()\n' > "$changed"
    run_cmd bash "$GLOSSARY_LINT" "$glossary" "$changed"
    expect_exit 1
    expect_out "GLOSSARY LINT FINDINGS"
  fi

t "BUG-47 control: the identical identifier with no Bounded Contexts exemption IS flagged"
  glossary=$(mk_glossary_exempt_fixture '')
  changed=$(mktemp "$TEST_TMP/changed2.XXXXXX.py")
  printf 'usrClient = load_usr_client()\n' > "$changed"
  run_cmd bash "$GLOSSARY_LINT" "$glossary" "$changed"
  expect_exit 1
  expect_out "GLOSSARY LINT FINDINGS"

# ---------------------------------------------------------------------------
# BUG-48  scripts/lib/provenance-validate.awk — P6 (records the decider
#         class) and P3 (adjacency), root cause at line 79
#         (`gbranch[$3] = gbranch[$3] " " $5` keeps only the branch TARGET,
#         never the branch's own condition name `$4`) — FIXED, kept as a
#         regression test
#
# `succ(id)` unions every one of a fork's branch targets regardless of which
# branch was actually recorded as taken, so P3's "is `next` a legal edge"
# check passed as long as `next` was ANY of the fork's branches — nothing
# anywhere cross-checked that the recorded `input.result` (e.g. `level_1`)
# actually corresponded to the specific edge named in `next`. A ledger entry
# that claimed one branch's result while recording the OTHER branch's target
# as `next` — internally self-contradictory — passed cleanly. A new
# `gbranchtgt[id, condition]` lookup and a P12 check (run once `next` is
# already known to be A legal edge of the fork) now cross-check that the
# recorded result names the SPECIFIC branch `next` actually took.
# ---------------------------------------------------------------------------

PV_NODES='spec.intake, spec.complexity-fork, spec.plan, spec.plan-gate, spec.design-fork, build.phase-each, build.build, build.batch-each, build.batch-run, build.batch-gate, build.integration-fix-each, build.integration-run, build.integration-gate, build.review-gate, build.adversarial-run, build.adversarial-gate, build.phase-gate, verify.verify-gate, verify.e2e-fork, learn.reflect, learn.rules-extract, land.archive, land.pr, land.worktree-clean, land.done-end'

mk_branch_mismatch_ledger() { # -> prints path
  local out; out=$(mktemp "$TEST_TMP/prov-mismatch.XXXXXX.md")
  cat > "$out" <<EOF
# add-auth

## Workflow Provenance

\`\`\`yaml
itineraries:
  - version: 1
    status: active
    confirmed_by: marc
    confirmed_at: 2026-08-15T09:00:00Z
    nodes: [$PV_NODES]
    budgets:
      build.phase-each: 2
provenance:
  - node: spec.intake
    entered: 2026-08-15T09:00:00Z
    completed: 2026-08-15T09:01:00Z
    input: {class: state, result: created}
    next: spec.complexity-fork
  - node: spec.complexity-fork
    entered: 2026-08-15T09:01:00Z
    completed: 2026-08-15T09:02:00Z
    input: {class: observed, result: level_1}
    next: spec.plan
\`\`\`
EOF
  printf '%s' "$out"
}

t "BUG-48: a fork entry claiming 'level_1' but taking the 'level_2_plus' edge is caught"
  run_cmd bash "$PROVENANCE_VALIDATOR" "$(mk_branch_mismatch_ledger)"
  expect_exit 1
  expect_out "P12"

t "BUG-48 control: the same fork with its result and edge actually matching passes too"
  out=$(mktemp "$TEST_TMP/prov-match.XXXXXX.md")
  cat > "$out" <<EOF
# add-auth

## Workflow Provenance

\`\`\`yaml
itineraries:
  - version: 1
    status: active
    confirmed_by: marc
    confirmed_at: 2026-08-15T09:00:00Z
    nodes: [$PV_NODES]
    budgets:
      build.phase-each: 2
provenance:
  - node: spec.intake
    entered: 2026-08-15T09:00:00Z
    completed: 2026-08-15T09:01:00Z
    input: {class: state, result: created}
    next: spec.complexity-fork
  - node: spec.complexity-fork
    entered: 2026-08-15T09:01:00Z
    completed: 2026-08-15T09:02:00Z
    input: {class: observed, result: level_2_plus}
    next: spec.plan
\`\`\`
EOF
  run_cmd bash "$PROVENANCE_VALIDATOR" "$out"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-49  scripts/lib/position.awk (whole file) via scripts/workflow-position.sh
#
# Unlike provenance-validate.awk (which explicitly checks `!gseen || !lseen`
# and exits 2, "refusing to report a pass"), position.awk has no pattern
# rule for a `PARSE`/`ERRORS` record on either stream. A ledger line that
# fails to parse is simply invisible to it — not treated as empty, but
# silently dropped from the partial data it keeps building on. The script
# then confidently prints a "resume here" position from a ledger that
# provenance-validator.sh correctly refuses to certify at all.
# ---------------------------------------------------------------------------

mk_bad_ledger_task() { # -> prints path to a task file with a tab-indented garbage line mid-block
  local out; out=$(mktemp "$TEST_TMP/badledger.XXXXXX.md")
  {
    printf '# add-auth\n\n'
    printf '## Workflow Provenance\n\n```yaml\nprovenance:\n'
    printf '  - node: spec.intake\n'
    printf '    entered: 2026-08-15T09:00:00Z\n'
    printf '    completed: 2026-08-15T09:01:00Z\n'
    printf '    input: {class: state, result: created}\n'
    printf '    next: spec.complexity-fork\n'
    printf '\tgarbage_line_with_a_tab: this breaks the parser\n'
    printf '  - node: spec.complexity-fork\n'
    printf '    entered: 2026-08-15T09:01:00Z\n'
    printf '```\n'
  } > "$out"
  printf '%s' "$out"
}

t "BUG-49: workflow-position.sh reports a confident position from an unparseable ledger"
  if bug_gate "BUG-49"; then
    bad=$(mk_bad_ledger_task)
    run_cmd bash "$WORKFLOW_POSITION" "$bad"
    # Correct behaviour: exit 1 ("no answer available"), per the script's own
    # documented contract, matching provenance-validator's fail-closed refusal
    # of the identical ledger (see control). Red until fixed: today this exits
    # 0 with a confident "resume here" answer instead.
    expect_exit 1
  fi

t "BUG-49 control: provenance-validator.sh correctly refuses the identical unparseable ledger"
  bad2=$(mk_bad_ledger_task)
  run_cmd bash "$PROVENANCE_VALIDATOR" "$bad2"
  expect_exit 1
  expect_out "unrecognised line"

# ---------------------------------------------------------------------------
# BUG-50  scripts/structure-scan.sh:52 (validator) and :146 (arithmetic use)
#
# `--source-line-limit` is validated with `*[!0-9]*` (all-digits), which
# accepts a leading zero. `LIMIT` is later used unquoted inside a bash
# arithmetic context (`$(( (LIMIT * 9 + 4) / 5 ))`), and bash's arithmetic
# evaluator reads a leading-zero numeral as OCTAL. `--source-line-limit 050`
# silently measures the "huge" threshold against decimal 40, not the 50 the
# caller wrote, misclassifying a file the caller's real limit would not
# consider huge at all.
# ---------------------------------------------------------------------------

mk_line_count_repo() { # <n> -> prints repo path with one <n>-line source file
  local d n="$1"
  d=$(mktemp -d "$TEST_TMP/octal.XXXXXX")
  mkdir -p "$d/src"
  for i in $(seq "$n"); do echo "x = $i"; done > "$d/src/mid.py"
  {
    git -C "$d" init -q -b main
    git -C "$d" config user.email "test@example.invalid"
    git -C "$d" config user.name "Sparkle Test"
    git -C "$d" add -A
    git -C "$d" commit -qm baseline
  } >/dev/null 2>&1
  printf '%s' "$d"
}

t "BUG-50: '--source-line-limit 050' measures against 50, not octal 40"
  if bug_gate "BUG-50"; then
    repo=$(mk_line_count_repo 80)
    run_cmd bash "$STRUCTURE_SCAN" "$repo" --source-line-limit 050
    expect_out "HUGE_FILES=0"
  fi

t "BUG-50 control: '--source-line-limit 50' (no leading zero) measures correctly"
  repo=$(mk_line_count_repo 80)
  run_cmd bash "$STRUCTURE_SCAN" "$repo" --source-line-limit 50
  expect_out "HUGE_FILES=0"

# ---------------------------------------------------------------------------
# BUG-56  scripts/pr-body-guard.sh:194-200 (B3)
#
# B3's "breaking change carries a version bump" check scans every `*.json`
# file touched by the diff for any ADDED line containing the substring
# `"version"` — it never checks that `.claude-plugin/plugin.json`'s OWN
# `version` field changed, which is what CLAUDE.md's "Updating the Plugin"
# section actually requires. A PR that bumps an unrelated JSON file's own
# `"version"` key (a package-lock.json dependency, a fixture) satisfies B3
# without the plugin's real version stamp ever moving.
# ---------------------------------------------------------------------------

mk_b3_fixture() { # -> prints repo path, two commits: baseline, then a "breaking"
                  # change to app.py plus an unrelated package-lock.json version bump
  local d
  d=$(mktemp -d "$TEST_TMP/b3.XXXXXX")
  {
    git -C "$d" init -q -b main
    git -C "$d" config user.email "test@example.invalid"
    git -C "$d" config user.name "Sparkle Test"
    git -C "$d" config commit.gpgsign false
    mkdir -p "$d/.claude-plugin"
    printf '{"name":"demo","version":"1.0.0"}\n' > "$d/.claude-plugin/plugin.json"
    printf '{"dependencies":{"foo":{"version":"1.0.0"}}}\n' > "$d/package-lock.json"
    git -C "$d" add -A
    git -C "$d" commit -qm baseline
    printf 'def f(): pass\n' > "$d/app.py"
    printf '{"dependencies":{"foo":{"version":"1.0.1"}}}\n' > "$d/package-lock.json"
    git -C "$d" add -A
    git -C "$d" commit -qm "breaking change to app.py"
  } >/dev/null 2>&1
  printf '%s' "$d"
}

run_pr_guard_in() { # run_pr_guard_in <repo> <body-file> <base-ref> — sets STATUS/OUTPUT
  local repo="$1" body="$2" base="$3" out status
  out=$(cd "$repo" && bash "$PR_GUARD" "$body" "$base" 2>&1)
  status=$?
  OUTPUT="$out"; STATUS=$status
}

t "BUG-56: an unrelated package-lock.json version bump satisfies B3 without plugin.json moving"
  if bug_gate "BUG-56"; then
    repo=$(mk_b3_fixture)
    body=$(mktemp "$TEST_TMP/b3-body.XXXXXX.md")
    printf '## Intent\nreal intent\n\n## Story\n**Breaking**: existing callers of f() must update.\n\n## Verification\nran the suite\n' > "$body"
    plugin_diff=$(git -C "$repo" diff main~1...HEAD -- .claude-plugin/plugin.json)
    if [ -n "$plugin_diff" ]; then
      OUTPUT="fixture no longer reproduces: plugin.json itself changed: $plugin_diff"
      STATUS=1
    else
      run_pr_guard_in "$repo" "$body" main~1
    fi
    # The correct behaviour is B3 catching this — it names plugin.json specifically,
    # not any *.json's "version" key. Red until fixed: today it PASSes instead.
    expect_exit 1
    expect_out "B3"
  fi

t "BUG-56 control: a breaking change with NO version bump anywhere is still caught"
  repo=$(mk_b3_fixture)
  # Undo the package-lock.json bump so nothing in the diff carries a version bump.
  git -C "$repo" show HEAD~1:package-lock.json > "$repo/package-lock.json"
  git -C "$repo" -c user.email=test@example.invalid -c user.name=t commit -qam "revert the version bump"
  body=$(mktemp "$TEST_TMP/b3-body-control.XXXXXX.md")
  printf '## Intent\nreal intent\n\n## Story\n**Breaking**: existing callers of f() must update.\n\n## Verification\nran the suite\n' > "$body"
  run_pr_guard_in "$repo" "$body" main~2
  expect_exit 1
  expect_out "B3"
