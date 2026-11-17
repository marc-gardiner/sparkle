#!/usr/bin/env bash
# Pins the gates an unmodified project runs today (ROADMAP.md Phase 87, Wave 2 item 1).
#
# Wave 2 adds a quality registry, a per-project topology in .sparkle/quality.md, evidence
# lines, and moves the standards agent's sections into lenses. The promise is that a project
# with no quality.md sees no change. This file is how that promise is checked: every gate in
# tests/quality/default-gates.tsv must still exist and still be wired in where it runs. It
# must stay green through every later item in the wave.
#
# It checks behaviour, not wording: a dispatch literal, a `bash ${CLAUDE_PLUGIN_ROOT}/...`
# call, a hook registration in hooks/hooks.json, and what scripts/commit-guard.sh's `workers-dispatched` check actually
# refuses when run on a fixture. Prose around them can be rewritten freely.
#
# The first block proves each kind of check can fail (on throwaway trees), so a green run
# over the real repo means something. tests/mutants/default-gates.tsv breaks the real gates.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DATA="$REPO_ROOT/tests/quality/default-gates.tsv"

# The default topology, docs/quality-programme-design.md § The dimension list: the registry's default `enforce`
# set (context/quality-registry.yaml, Wave 2 item 2). tests/scripts/quality-registry-check.test.sh
# pins that set to the fourteen, and checks each one's checkers against this file's gates.
# ADVISED_DIMENSIONS is the default `advise` set. An advised dimension never blocks, so it needs
# no gate here; one whose gates an unmodified project still runs keeps its rows (naming-glossary,
# advised by default since docs/quality-programme-design.md § One setting for naming: its lens still loads and its lint still runs).
DEFAULT_DIMENSIONS=$(awk -f "$REPO_ROOT/scripts/lib/quality-registry-parse.awk" "$REPO_ROOT/context/quality-registry.yaml" |
  awk -F'\t' '$1 == "F" && $4 == "id" { id = $5 } $1 == "F" && $4 == "default_mode" && $5 == "enforce" { printf "%s ", id }')
ADVISED_DIMENSIONS=$(awk -f "$REPO_ROOT/scripts/lib/quality-registry-parse.awk" "$REPO_ROOT/context/quality-registry.yaml" |
  awk -F'\t' '$1 == "F" && $4 == "id" { id = $5 } $1 == "F" && $4 == "default_mode" && $5 == "advise" { printf "%s ", id }')

# rows -- the data rows of the list, comments and blank lines dropped, CR stripped.
rows() { tr -d '\r' < "$DATA" | grep -v '^#' | grep -v '^[[:space:]]*$'; }

# agent_id <gate> -- agents/build-tdd-agent.md -> build-tdd-agent
agent_id() { local b="${1##*/}"; printf '%s' "${b%.md}"; }

# check_row <root> <dimension> <gate> <how> <site> -- silent and 0 when the gate is in place;
# otherwise one plain line saying what is missing, and 1. `demanded` rows read $C6_SPEC and
# $C6_DROPPED, which c6_named fills for the root under test.
# An `invoked` gate may carry the call's arguments after its path (`scripts/x.sh . <slug> verify`):
# then the site must run it with exactly those, so a second call of the same script at the same
# site, for another purpose, does not stand in for it.
check_row() {
  local root="$1" dim="$2" gate="$3" how="$4" site="$5" event matcher cmds
  if [ ! -f "$root/${gate%% *}" ]; then
    echo "MISSING GATE [$dim]: ${gate%% *} does not exist"; return 1
  fi
  case "$how" in
    dispatched|invoked|referenced|loaded)
      if [ ! -f "$root/$site" ]; then
        echo "MISSING GATE [$dim]: $gate is wired in at $site, and $site does not exist"; return 1
      fi ;;
  esac
  case "$how" in
    dispatched)
      grep -qF "subagent_type: \"sparkle:$(agent_id "$gate")\"" "$root/$site" && return 0
      echo "MISSING GATE [$dim]: $site no longer dispatches $(agent_id "$gate") (no subagent_type: \"sparkle:$(agent_id "$gate")\")"; return 1 ;;
    invoked)
      grep -qF -e "bash \${CLAUDE_PLUGIN_ROOT}/$gate" -e "bash \"\${CLAUDE_PLUGIN_ROOT}/$gate" "$root/$site" && return 0
      echo "MISSING GATE [$dim]: $site no longer runs $gate (no 'bash \${CLAUDE_PLUGIN_ROOT}/$gate' line)"; return 1 ;;
    referenced)
      grep -qF "${gate##*/}" "$root/$site" && return 0
      echo "MISSING GATE [$dim]: $site no longer names ${gate##*/}"; return 1 ;;
    loaded)
      # The site runs the lens loader, and the loader, on a project with no quality.md, lists
      # the gate as a lens to read (Wave 2 item 6). Both halves, or the lens is not read. The
      # project's task has every surface a lens can need (an API, an LLM, a journey design,
      # docs/quality-programme-design.md § Lenses decide their own n/a), so a lens that loads only for some work is
      # checked where that work is.
      local proj listed
      if ! grep -qF -e "bash \${CLAUDE_PLUGIN_ROOT}/scripts/quality-lenses.sh" -e "bash \"\${CLAUDE_PLUGIN_ROOT}/scripts/quality-lenses.sh" "$root/$site"; then
        echo "MISSING GATE [$dim]: $site no longer runs scripts/quality-lenses.sh, so no lens is read there"; return 1
      fi
      proj=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
      mkdir -p "$proj/.sparkle/tasks" "$proj/.sparkle/design"
      printf '# Task: demo\n\nREST API: Yes\nLLM Integration: Yes\n' > "$proj/.sparkle/tasks/demo.md"
      printf '# Journey\n' > "$proj/.sparkle/design/demo-flow-user-journey.md"
      listed=$(cd "$proj" && bash "$root/scripts/quality-lenses.sh" --task .sparkle/tasks/demo.md 2>/dev/null | tr -d '\r')
      printf '%s\n' "$listed" | awk -F'\t' -v g="$gate" -v d="$dim" '$1 == "load" && $2 == g && $3 == d { f = 1 } END { exit !f }' && return 0
      echo "MISSING GATE [$dim]: scripts/quality-lenses.sh does not load $gate for $dim on a project with no quality.md"; return 1 ;;
    registered)
      event="${site%%:*}"; matcher="${site#*:}"
      if ! command -v jq >/dev/null 2>&1; then
        echo "cannot check [$dim] $gate: jq is needed to read hooks/hooks.json"; return 1
      fi
      cmds=$(jq -r --arg e "$event" --arg m "$matcher" \
        '.hooks[$e][]? | select(.matcher == $m) | .hooks[]?.command' "$root/hooks/hooks.json" 2>/dev/null | tr -d '\r')
      printf '%s\n' "$cmds" | grep -qxF "bash \${CLAUDE_PLUGIN_ROOT}/$gate" && return 0
      echo "MISSING GATE [$dim]: hooks/hooks.json no longer runs $gate on $event with matcher \"$matcher\""; return 1 ;;
    demanded)
      local named
      case "$site" in
        spec) named="$C6_SPEC" ;;
        spec-dropped) named="$C6_DROPPED" ;;
        *) echo "bad row [$dim] $gate: demanded needs a site of spec or spec-dropped, not '$site'"; return 1 ;;
      esac
      case " $named " in *" $(agent_id "$gate") "*) return 0 ;; esac
      echo "MISSING GATE [$dim]: commit-guard's workers-dispatched check no longer refuses a $site commit with no dispatch of $(agent_id "$gate") (it named: ${named:-nothing})"; return 1 ;;
    *)
      echo "bad row [$dim] $gate: unknown how '$how'"; return 1 ;;
  esac
}

# c6_named <root> <spec|spec-dropped> -- the workers <root>'s commit-guard's `workers-dispatched` check names as missing, one
# line each, sorted, for a fixture commit with an empty dispatch log and no quality.md.
c6_named() {
  local root="$1" mode="$2" repo
  repo=$(mk_repo)
  mkdir -p "$repo/.sparkle/tasks"
  if [ "$mode" = spec ]; then
    # A spec task: its task file has an Implementation Roadmap (what /sparkle:build works through).
    git -C "$repo" checkout -qb feat/demo
    printf '# t\n\n## Implementation Roadmap\n\n- [ ] Phase 1: greet\n' > "$repo/.sparkle/tasks/demo.md"
  else
    # A task that drops spec (no Implementation Roadmap) with no graph entry, so it owes every quality step.
    git -C "$repo" checkout -qb feat/demo
    printf -- '---\nslug: demo\nstatus: INITIALIZED\n---\n\n# t\n\n## Task Description\n\nGreet by name.\n' > "$repo/.sparkle/tasks/demo.md"
  fi
  git -C "$repo" add -A
  git -C "$repo" commit -qm "demo: implement"
  : > "$repo/.git/sparkle-dispatches.log"
  bash "$root/scripts/commit-guard.sh" "$repo" HEAD 2>&1 |
    sed -n 's/.*workers-dispatched: no dispatch of \([a-z0-9-]*\) is recorded for demo.*/\1/p' | sort -u
  printf '%s\n' "$repo" > "$TEST_TMP/c6-$mode.repo"
}

# pinned_demands <spec|spec-dropped> -- the workers the list says commit-guard's `workers-dispatched` check demands, sorted.
pinned_demands() {
  rows | awk -F'\t' -v m="$1" '$3 == "demanded" && $4 == m { print $2 }' |
    while IFS= read -r g; do agent_id "$g"; echo; done | sort -u
}

# ---------------------------------------------------------------------------
# Each kind of check fails when its gate is gone (throwaway trees, not the repo)
# ---------------------------------------------------------------------------

mk_tree() {
  local d
  d=$(mktemp -d "$TEST_TMP/tree.XXXXXX")
  mkdir -p "$d/agents" "$d/scripts" "$d/hooks" "$d/context"
  printf 'agent\n' > "$d/agents/demo-agent.md"
  printf '#!/usr/bin/env bash\n' > "$d/scripts/demo-guard.sh"
  printf '#!/usr/bin/env bash\n' > "$d/hooks/demo-hook.sh"
  printf '%s' "$d"
}

t "control: a gate file that is gone fails, naming it"
  T=$(mk_tree)
  printf 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/gone.sh\n' > "$T/context/site.md"
  run_cmd check_row "$T" code-security scripts/gone.sh invoked context/site.md
  expect_exit 1
  expect_out "scripts/gone.sh does not exist"

t "control: dispatched fails when the site has no subagent_type literal for the agent"
  T=$(mk_tree)
  printf 'The tests-first step dispatches demo-agent, the agent that does the work.\n- subagent_type: "sparkle:other-agent"\n' > "$T/context/site.md"
  run_cmd check_row "$T" functional-correctness agents/demo-agent.md dispatched context/site.md
  expect_exit 1
  expect_out "no longer dispatches demo-agent"

t "control: dispatched passes on the literal"
  T=$(mk_tree)
  printf -- '- subagent_type: "sparkle:demo-agent"  # comment\n' > "$T/context/site.md"
  run_cmd check_row "$T" functional-correctness agents/demo-agent.md dispatched context/site.md
  expect_exit 0

t "control: invoked fails on a mention in prose, with no bash call"
  T=$(mk_tree)
  printf 'Run `scripts/demo-guard.sh` over the log, as the adversarial check says.\n' > "$T/context/site.md"
  run_cmd check_row "$T" process-integrity scripts/demo-guard.sh invoked context/site.md
  expect_exit 1
  expect_out "no longer runs scripts/demo-guard.sh"

t "control: invoked passes on either quoting of the call"
  T=$(mk_tree)
  printf 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/demo-guard.sh" "$f"\n' > "$T/context/site.md"
  run_cmd check_row "$T" process-integrity scripts/demo-guard.sh invoked context/site.md
  expect_exit 0

t "control: invoked with arguments fails when the site runs the script only with others"
  T=$(mk_tree)
  printf 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/demo-guard.sh . <slug> spec\n' > "$T/context/site.md"
  run_cmd check_row "$T" process-integrity 'scripts/demo-guard.sh . <slug> verify' invoked context/site.md
  expect_exit 1
  expect_out "no longer runs scripts/demo-guard.sh . <slug> verify"

t "control: invoked with arguments passes on the call with those arguments"
  T=$(mk_tree)
  printf 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/demo-guard.sh . <slug> spec\nbash ${CLAUDE_PLUGIN_ROOT}/scripts/demo-guard.sh . <slug> verify <branch>\n' > "$T/context/site.md"
  run_cmd check_row "$T" process-integrity 'scripts/demo-guard.sh . <slug> verify' invoked context/site.md
  expect_exit 0

t "control: a site file that is gone fails, naming it"
  T=$(mk_tree)
  run_cmd check_row "$T" process-integrity scripts/demo-guard.sh invoked context/nowhere.md
  expect_exit 1
  expect_out "context/nowhere.md does not exist"

t "control: referenced fails when the site no longer names the file"
  T=$(mk_tree)
  printf 'nothing here\n' > "$T/context/site.md"
  run_cmd check_row "$T" observability scripts/demo-guard.sh referenced context/site.md
  expect_exit 1
  expect_out "no longer names demo-guard.sh"

t "control: loaded fails when the site does not run the lens loader"
  T=$(mk_tree)
  printf 'Read the lenses yourself.\n' > "$T/context/site.md"
  run_cmd check_row "$T" observability scripts/demo-guard.sh loaded context/site.md
  expect_exit 1
  expect_out "no longer runs scripts/quality-lenses.sh"

t "control: loaded fails when the loader does not list the lens, and passes when it does"
  T=$(mk_tree)
  printf 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-lenses.sh\n' > "$T/context/site.md"
  printf '#!/usr/bin/env bash\nprintf "skip\\tscripts/demo-guard.sh\\tobservability\\toff\\tx\\n"\n' > "$T/scripts/quality-lenses.sh"
  run_cmd check_row "$T" observability scripts/demo-guard.sh loaded context/site.md
  expect_exit 1
  expect_out "does not load scripts/demo-guard.sh for observability"
  printf '#!/usr/bin/env bash\nprintf "load\\tscripts/demo-guard.sh\\tobservability\\tenforce\\tx\\n"\n' > "$T/scripts/quality-lenses.sh"
  run_cmd check_row "$T" observability scripts/demo-guard.sh loaded context/site.md
  expect_exit 0

t "control: registered fails when the hook sits under another matcher"
  T=$(mk_tree)
  printf '{"hooks":{"PostToolUse":[{"matcher":"Task","hooks":[{"type":"command","command":"bash ${CLAUDE_PLUGIN_ROOT}/hooks/demo-hook.sh"}]}]}}\n' > "$T/hooks/hooks.json"
  run_cmd check_row "$T" process-integrity hooks/demo-hook.sh registered 'PostToolUse:Task|Agent'
  expect_exit 1
  expect_out "no longer runs hooks/demo-hook.sh on PostToolUse"

t "control: registered passes on the exact event, matcher and command"
  T=$(mk_tree)
  printf '{"hooks":{"PostToolUse":[{"matcher":"Task|Agent","hooks":[{"type":"command","command":"bash ${CLAUDE_PLUGIN_ROOT}/hooks/demo-hook.sh"}]}]}}\n' > "$T/hooks/hooks.json"
  run_cmd check_row "$T" process-integrity hooks/demo-hook.sh registered 'PostToolUse:Task|Agent'
  expect_exit 0

t "control: demanded fails when workers-dispatched does not name the agent"
  T=$(mk_tree)
  C6_SPEC="other-agent"
  run_cmd check_row "$T" functional-correctness agents/demo-agent.md demanded spec
  expect_exit 1
  expect_out "no longer refuses a spec commit with no dispatch of demo-agent"

t "control: an unknown how is a bad row, not a pass"
  T=$(mk_tree)
  run_cmd check_row "$T" process-integrity scripts/demo-guard.sh mentioned context/site.md
  expect_exit 1
  expect_out "unknown how"

# ---------------------------------------------------------------------------
# The list itself
# ---------------------------------------------------------------------------

t "list: every row has five TAB-separated fields"
  bad=$(rows | awk -F'\t' 'NF != 5 { print "  line: " $0 }')
  if [ -z "$bad" ]; then _ok; else _no "rows without exactly 5 fields" "$bad"; fi

t "list: the registry's default enforce set was read"
  if [ -n "${DEFAULT_DIMENSIONS// /}" ]; then _ok
  else _no "no default_mode: enforce entry read from context/quality-registry.yaml"; fi

t "list: every row's dimension is one of the default dimensions, enforced or advised"
  bad=""
  while IFS=$'\t' read -r dim _; do
    case " $DEFAULT_DIMENSIONS $ADVISED_DIMENSIONS " in *" $dim "*) ;; *) bad="$bad $dim" ;; esac
  done < <(rows)
  if [ -z "$bad" ]; then _ok; else _no "not a default dimension:$bad"; fi

t "list: each of the fourteen dimensions enforced by default has at least one gate"
  bad=""
  for d in $DEFAULT_DIMENSIONS; do
    rows | awk -F'\t' -v d="$d" '$1 == d { f = 1 } END { exit !f }' || bad="$bad $d"
  done
  if [ -z "$bad" ]; then _ok; else _no "no gate pinned for:$bad"; fi

t "list: a gate belongs to one dimension only"
  bad=$(rows | awk -F'\t' '{ if (($2 in d) && d[$2] != $1) print "  " $2 ": " d[$2] " and " $1; d[$2] = $1 }')
  if [ -z "$bad" ]; then _ok; else _no "a gate is claimed by two dimensions" "$bad"; fi

# ---------------------------------------------------------------------------
# commit-guard's `workers-dispatched` check: what it demands of a project with no quality.md, exactly
# ---------------------------------------------------------------------------

C6_SPEC=$(c6_named "$REPO_ROOT" spec | tr '\n' ' ')
C6_DROPPED=$(c6_named "$REPO_ROOT" spec-dropped | tr '\n' ' ')

for mode in spec spec-dropped; do
  if [ "$mode" = spec ]; then named="$C6_SPEC"; else named="$C6_DROPPED"; fi
  pinned=$(pinned_demands "$mode" | tr '\n' ' ')

  t "workers-dispatched ($mode): demands exactly the workers the list pins, no more and no fewer"
    if [ "$named" = "$pinned" ]; then _ok
    else _no "commit-guard's workers-dispatched check on a $mode commit named [${named% }], the list pins [${pinned% }]"; fi

  t "workers-dispatched ($mode): passes once every pinned worker has a dispatch on record"
    repo=$(cat "$TEST_TMP/c6-$mode.repo" 2>/dev/null)
    # A standards dispatch also carries every lens, unedited, as the hook records a normal
    # run's (commit-guard's `lenses-delivered` check, docs/quality-programme-design.md § The lenses are pasted).
    lenses=$(. "$REPO_ROOT/scripts/lib/lens-block.sh"
      for f in "$REPO_ROOT"/context/lenses/*.md; do i="${f##*/}"; printf '%s:%s:ok,' "${i%.md}" "$(lens_hash_file "$f")"; done)
    # ...and the hook keeps its report, which agrees with itself (commit-guard's `report-agrees` check, docs/quality-programme-design.md § The standards report check): nothing
    # found, so pass, or 0 for a lens that counts (the two advise-by-default lenses count).
    results=$(for f in "$REPO_ROOT"/context/lenses/*.md; do i="${f##*/}"; i="${i%.md}"
      case "$i" in readability-complexity|code-smells|process-integrity|naming-glossary) v=0 ;; *) v=pass ;; esac
      printf '%s: %s, ' "${i//-/_}" "$v"; done)
    mkdir -p "$repo/.git/sparkle-reports/demo"
    printf -- '- Lens results: {%s}\n' "${results%, }" > "$repo/.git/sparkle-reports/demo/dg.md"
    # ...and the list of files the agent opened, every file the repo holds (standards-report-check's `reads` check).
    git -C "$repo" ls-files --cached --others --exclude-standard | sed "s#^#$(git -C "$repo" rev-parse --show-toplevel)/#" \
      > "$repo/.git/sparkle-reports/demo/dg.reads"
    for w in $pinned; do
      if [ "$w" = build-standards-agent ]; then
        printf '%s\t%s\t%s\t\tlenses=%s\treport=dg\trules=none\n' "$(date +%s)" "$w" demo "${lenses%,}" >> "$repo/.git/sparkle-dispatches.log"
      elif [ "$w" = build-tdd-agent ]; then
        # The standards and TDD dispatches carry the empty rules block: no agent rules (commit-guard's `rules-delivered` check).
        printf '%s\t%s\t%s\t\trules=none\n' "$(date +%s)" "$w" demo >> "$repo/.git/sparkle-dispatches.log"
        # ...and the TDD agent's tests failed, then passed on the commit's code, as
        # hooks/test-run-record.sh logs them (commit-guard's `tests-proven` check).
        h=$(. "$REPO_ROOT/scripts/lib/code-hash.sh"; code_hash_tree "$repo" HEAD)
        printf '%s\tbuild-tdd-agent\tdemo\tfail\t%s\tnpm test\n%s\tmain\tdemo\tpass\t%s\tnpm test\n' \
          "$(date +%s)" "$h" "$(date +%s)" "$h" >> "$repo/.git/sparkle-test-runs.log"
      else
        printf '%s\t%s\t%s\n' "$(date +%s)" "$w" demo >> "$repo/.git/sparkle-dispatches.log"
      fi
    done
    run_cmd bash "$REPO_ROOT/scripts/commit-guard.sh" "$repo" HEAD
    expect_exit 0
done

# ---------------------------------------------------------------------------
# Every pinned gate, against the real repo
# ---------------------------------------------------------------------------

while IFS=$'\t' read -r dim gate how site _point; do
  t "[$dim] $gate $how at $site"
    if reason=$(check_row "$REPO_ROOT" "$dim" "$gate" "$how" "$site"); then _ok; else _no "$reason"; fi
done < <(rows)
