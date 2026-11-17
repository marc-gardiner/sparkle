#!/usr/bin/env bash
# Tests for scripts/standards-report-check.sh: does the standards agent's kept report agree with
# itself (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md § The standards report is kept and § The standards report check)?
#
# Each case is a repo laid out as hooks/dispatch-record.sh leaves it: a dispatch line in
# .git/sparkle-dispatches.log carrying `lenses=` (the lens blocks the prompt carried, at their
# files' hashes) and `report=<id>`, and the report at .git/sparkle-reports/<slug>/<id>.md. The
# modes come from the real loader, run in the repo, so a case changes a mode with a quality.md.
# One case is the report a live auto-mode standards dispatch returned on plugin 19.7.0
# (tests/fixtures/standards-report/step0-live-2026-11-06.md).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SRC="${SRC:-$REPO_ROOT/scripts/standards-report-check.sh}"
LIVE="$REPO_ROOT/tests/fixtures/standards-report/step0-live-2026-11-06.md"
# shellcheck source=../../scripts/lib/lens-block.sh
. "$REPO_ROOT/scripts/lib/lens-block.sh"

# The twelve lenses the live run's loader loaded: all but functional-completeness (no journey
# design) and documentation-accuracy (no API surface).
LENS12="resource-use fault-tolerance observability operability code-security api-security llm-security readability-complexity structure-drift code-smells naming-glossary process-integrity"

# lens_field <id>... -- the lenses= field the hook writes when those lens files were pasted unedited.
lens_field() {
  local id out=""
  for id in "$@"; do out="${out:+$out,}$id:$(lens_hash_file "$REPO_ROOT/context/lenses/$id.md"):ok"; done
  printf 'lenses=%s' "$out"
}

# lens_results [<key>=<value>|<key>=-]... -- the `Lens results:` line for LENS12 with nothing
# found (pass, or 0 for a lens that counts), each named key set to <value>, or dropped for `-`.
# A key not among LENS12 is appended.
lens_results() {
  local id k v out="" kv
  for id in $LENS12; do
    k="${id//-/_}"
    case "$id" in readability-complexity|code-smells|process-integrity|naming-glossary) v=0 ;; *) v=pass ;; esac
    for kv in "$@"; do case "$kv" in "$k="*) v="${kv#*=}" ;; esac; done
    [ "$v" = - ] || out="${out:+$out, }$k: $v"
  done
  for kv in "$@"; do
    k="${kv%%=*}"
    case " ${LENS12//-/_} " in *" $k "*) ;; *) out="${out:+$out, }$k: ${kv#*=}" ;; esac
  done
  printf -- '- Lens results: {%s}\n' "$out"
}

# mk_sr -- a repo whose phase (uncommitted, since HEAD) added hello.py. Sets R.
mk_sr() {
  R=$(mk_repo)
  printf 'def greet():\n    return "hi"\n' > "$R/hello.py"
}

# put_reads <repo> [<id>] [<file>...] -- the list the hook files beside a report (<id>.reads): the
# absolute path of each given file, or of every file the repo holds, one per line (the `reads` check).
put_reads() {
  local repo="$1" id="${2:-agent1}" top f out
  top=$(git -C "$repo" rev-parse --show-toplevel)
  out="$repo/.git/sparkle-reports/demo/$id.reads"
  mkdir -p "$repo/.git/sparkle-reports/demo"
  if [ $# -gt 2 ]; then
    shift 2
    : > "$out"
    for f in "$@"; do printf '%s/%s\n' "$top" "$f" >> "$out"; done
  else
    git -C "$repo" ls-files --cached --others --exclude-standard | while IFS= read -r f; do
      printf '%s/%s\n' "$top" "$f"
    done > "$out"
  fi
}

# put_report <repo> <body-file> [<epoch>] [<lenses field>] [<id>] -- keep the report as the hook
# does and log its dispatch for slug demo.
put_report() {
  local id="${5:-agent1}"
  mkdir -p "$1/.git/sparkle-reports/demo"
  cp "$2" "$1/.git/sparkle-reports/demo/$id.md"
  put_reads "$1" "$id"
  # shellcheck disable=SC2046,SC2086  # one lens id per word
  printf '%s\tbuild-standards-agent\tdemo\tsess\t%s\treport=%s\n' "${3:-$(date +%s)}" "${4:-$(lens_field $LENS12)}" "$id" \
    >> "$1/.git/sparkle-dispatches.log"
}

# report <findings> <lens results line> -- a report body in the agent's shape, into $TEST_TMP/r.md.
report() {
  { printf 'STANDARDS CHECK: PASS\n\nSummary:\n- Files Reviewed: 1\n\n%s\n\nSTANDARDS AGENT COMPLETE: PASS\n\nStandards Summary:\n%s\n' "$1" "$2"; } > "$TEST_TMP/r.md"
}

run_sr() { run_cmd bash "$SRC" "$@"; }

# quality <repo> <id> <mode> -- a quality.md setting one dimension's mode.
quality() {
  mkdir -p "$1/.sparkle"
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: %s\n    mode: %s\n```\n' "$2" "$3" > "$1/.sparkle/quality.md"
}

# ---------------------------------------------------------------------------
# The live report (live auto-mode probe, 2026-11-06, plugin 19.7.0)
# ---------------------------------------------------------------------------

t "the live 19.7.0 report fails on structure_drift's value, and on nothing else"
  mk_sr
  put_report "$R" "$LIVE"
  run_sr "$R" demo
  expect_exit 1
  expect_out "parse: structure_drift is \`blocking-0 -> pass (1 Major finding)\`, not pass, blocking-<N>, a count or n/a"
  expect_no_out "- heading:"
  expect_no_out "- tag:"
  expect_no_out "- keys:"
  expect_no_out "- count:"
  expect_no_out "Major Changes"

t "the live report with structure_drift written as pass passes -- the free-text summary is not read"
  mk_sr
  sed 's/structure_drift: blocking-0 -> pass (1 Major finding)/structure_drift: pass/' "$LIVE" > "$TEST_TMP/live-fixed.md"
  grep -q 'Major Changes: 1' "$TEST_TMP/live-fixed.md" && grep -c '^### Major' "$TEST_TMP/live-fixed.md" | grep -qx 2 && _ok || _no "fixture" "the live summary says 1 Major and there are 2 Major headings"
  put_report "$R" "$TEST_TMP/live-fixed.md"
  run_sr "$R" demo
  expect_exit 0
  expect_out "VERDICT: PASS"

# ---------------------------------------------------------------------------
# A clean report, and the enforce rule (the `enforce` check)
# ---------------------------------------------------------------------------

t "a report with no findings and a value for every lens passes"
  mk_sr
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0
  expect_out "standards-report-check: demo report agent1"

t "enforce: an enforce lens reading pass with a Blocker under it fails"
  mk_sr
  report '### Blocker · code-security · hello.py:2 — eval on input' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "enforce: code_security is pass, and 1 Blocker(s) carry the code-security tag"

t "enforce control: the same Blocker read as blocking-1 passes"
  mk_sr
  report '### Blocker · code-security · hello.py:2 — eval on input' "$(lens_results code_security=blocking-1)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

t "enforce: blocking-<N> must equal the lens's Blockers"
  mk_sr
  report '### Blocker · code-security · hello.py:2 — eval on input' "$(lens_results code_security=blocking-2)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "enforce: code_security is blocking-2, and 1 Blocker(s) carry the code-security tag"

t "enforce: a Major under an enforce lens leaves it pass"
  mk_sr
  report '### Major · fault-tolerance · hello.py:1-2 — no error path' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

t "enforce: an enforce lens may not answer with a count, or n/a"
  mk_sr
  report "" "$(lens_results operability=0 code_security=n/a)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "enforce: operability is \`0\`; an enforce lens gives pass or blocking-<N>, here pass"
  expect_out "enforce: code_security is \`n/a\`"

# ---------------------------------------------------------------------------
# The advise rule (the `advise` check) -- the small-cli case
# ---------------------------------------------------------------------------

t "advise: the small-cli case -- an advise lens reading pass over a Major fails"
  mk_sr
  quality "$R" structure-drift advise
  report '### Major · structure-drift · hello.py:1 — placed after the main block' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "advise: structure_drift is \`pass\`; an advise lens gives the number of findings carrying its tag, here 1"

t "advise: an advise lens's count must equal its findings, of any severity"
  mk_sr
  quality "$R" structure-drift advise
  report '### Major · structure-drift · hello.py:1 — a
### Minor · structure-drift · hello.py:2 — b' "$(lens_results structure_drift=1)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "advise: structure_drift is 1, and 2 finding(s) carry the structure-drift tag"

t "advise control: the right count passes"
  mk_sr
  quality "$R" structure-drift advise
  report '### Major · structure-drift · hello.py:1 — a
### Minor · structure-drift · hello.py:2 — b' "$(lens_results structure_drift=2)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

t "advise: an advise lens has no Blocker"
  mk_sr
  quality "$R" structure-drift advise
  report '### Blocker · structure-drift · hello.py:1 — a' "$(lens_results structure_drift=1)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "advise: lens structure-drift is advise, and 1 Blocker(s) carry its tag"

# ---------------------------------------------------------------------------
# The lenses that count in either mode, and the two n/a's (the `count` check)
# ---------------------------------------------------------------------------

t "count: a counting lens's number must equal its findings"
  mk_sr
  report '### Minor · code-smells · hello.py:1 — a
### Minor · code-smells · hello.py:2 — b' "$(lens_results code_smells=1)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "count: code_smells is 1, and 2 finding(s) carry the code-smells tag"

t "count: process-integrity counts even under enforce -- pass is refused"
  mk_sr
  report "" "$(lens_results process_integrity=pass)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "count: process_integrity is \`pass\`; process-integrity gives the number of findings carrying its tag in either mode, here 0"

t "count: observability may be n/a, but not over a finding of its own"
  mk_sr
  report "" "$(lens_results observability=n/a)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0
  mk_sr
  report '### Major · observability · hello.py:1 — no logger' "$(lens_results observability=n/a)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "count: observability is n/a, but 1 finding(s) carry the observability tag"

# ---------------------------------------------------------------------------
# Tags (the `tag` check) and keys (the `keys` check)
# ---------------------------------------------------------------------------

t "tag: a finding under a lens the dispatch did not carry fails"
  mk_sr
  report '### Major · documentation-accuracy · hello.py:1 — undocumented' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "tag: line 6 files a Major under documentation-accuracy, a lens the dispatch did not carry"

t "tag control: agent-rules and other are tags too"
  mk_sr
  report '### Major · agent-rules · hello.py:1 — breaks R-12
### Blocker · other · hello.py:2 — off by one' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

t "keys: a carried lens with no key fails"
  mk_sr
  report "" "$(lens_results operability=-)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "keys: lens operability was carried, and \`Lens results:\` gives no operability"

t "keys: a key for a lens the dispatch did not carry fails"
  mk_sr
  report "" "$(lens_results functional_completeness=pass)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "keys: \`Lens results:\` gives functional_completeness, which names no lens the dispatch carried"

# A dispatch that carried no lens block logs an empty `lenses=` field, so the check's lens list
# is an empty file. The check used to tell its two inputs apart by FNR == NR, which an empty
# first file makes true for the report's own lines: the report was read as lens lines and the
# check said it had no `Lens results:` line. It is judged against what was carried, which is
# nothing: `{}` passes, and a key or a lens tag fails as for any lens not carried (docs/quality-programme-design.md § Lens values are read from the kept report).
# Whether no lens was right is commit-guard's `lenses-delivered` question, not this check's.
t "a dispatch that carried no lens: a report reading Lens results: {} passes"
  mk_sr
  report "" "- Lens results: {}"
  put_report "$R" "$TEST_TMP/r.md" "" "lenses="
  run_sr "$R" demo
  expect_exit 0
  expect_out "VERDICT: PASS"
  expect_no_out "- parse:"

t "a dispatch that carried no lens: a lens key fails the keys check and a lens tag fails the tag check, the report is still read"
  mk_sr
  report '### Major · code-security · hello.py:2 — eval on input' "- Lens results: {code_security: pass}"
  put_report "$R" "$TEST_TMP/r.md" "" "lenses="
  run_sr "$R" demo
  expect_exit 1
  expect_out "keys: \`Lens results:\` gives code_security, which names no lens the dispatch carried"
  expect_out "tag: line 6 files a Major under code-security, a lens the dispatch did not carry"
  expect_no_out "- parse:"

# ---------------------------------------------------------------------------
# Parsing (the `parse` check) and headings (the `heading` check)
# ---------------------------------------------------------------------------

t "parse: no Lens results line fails closed"
  mk_sr
  report "" "- Blocker Issues: 0"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "parse: the report has no \`Lens results:\` line"

t "parse: two Lens results lines fail"
  mk_sr
  report "$(lens_results)" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "parse: the report has 2 \`Lens results:\` lines"

t "parse: a key given twice, a line with no braces, and blocking-0 each fail"
  mk_sr
  report "" "- Lens results: {code_security: pass, code_security: pass}"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "parse: \`Lens results:\` gives code_security twice"
  mk_sr
  report "" "- Lens results: code_security: pass"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "parse: the \`Lens results:\` line is not {key: value, ...}"
  mk_sr
  report "" "$(lens_results code_security=blocking-0)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "parse: code_security is \`blocking-0\`"

t "heading: a finding heading off the strict shape fails"
  mk_sr
  report '### Major: code-smells hello.py:1 - long function' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "heading: line 6 starts like a finding but is not"
  mk_sr
  report '### **Minor** · code-smells · hello.py:1 — bold' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "heading: line 6"
  mk_sr
  report '### Major · code-smells · hello.py line 1 — space in the location' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "- heading:"

t "heading control: a ### heading that does not start with a severity word is not a finding"
  mk_sr
  report '### Majority of the change
### Security Review' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

# ---------------------------------------------------------------------------
# Readable, or it fails closed (the `readable` check)
# ---------------------------------------------------------------------------

t "readable: no standards dispatch in the phase fails closed"
  mk_sr
  run_sr "$R" demo
  expect_exit 1
  expect_out "readable: no build-standards-agent dispatch is logged for demo in this phase"

t "readable: a dispatch logged before the phase began does not count"
  mk_sr
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md" 1
  run_sr "$R" demo
  expect_exit 1
  expect_out "readable: no build-standards-agent dispatch is logged for demo in this phase"

t "readable: a dispatch that kept no report fails closed"
  mk_sr
  # shellcheck disable=SC2086  # one lens id per word
  printf '%s\tbuild-standards-agent\tdemo\tsess\t%s\n' "$(date +%s)" "$(lens_field $LENS12)" >> "$R/.git/sparkle-dispatches.log"
  run_sr "$R" demo
  expect_exit 1
  expect_out "readable: the last standards dispatch for demo kept no report"

# A background standards dispatch (B6-1), through the real hook: the launch carries the lens
# blocks, the agent hands its report back, then SubagentStop says it finished. The report is
# filed and the line written then, with no hand edit (the Phase 15 run filed it by hand).
# bg_standards <repo> <agentId> <report file> [finish] -- launch and hand back; finish too when
# the fourth argument is `finish`.
bg_standards() {
  local id prompt
  prompt="$TEST_TMP/bg-prompt.txt"
  { printf 'slug: demo\n\nCheck it.\n\n'
    for id in $LENS12; do lens_print_block "$id" "$REPO_ROOT/context/lenses/$id.md"; done; } > "$prompt"
  (cd "$1" && jq -cn --rawfile p "$prompt" --arg id "$2" \
    '{hook_event_name:"PostToolUse", tool_name:"Agent", tool_input:{subagent_type:"sparkle:build-standards-agent", prompt:$p, run_in_background:true},
      tool_response:{isAsync:true, status:"async_launched", agentId:$id}}' | bash "$REPO_ROOT/hooks/dispatch-record.sh")
  (cd "$1" && jq -cn --rawfile m "$3" --arg id "$2" \
    '{hook_event_name:"PostToolUse", tool_name:"SubagentHandback", agent_id:$id, agent_type:"sparkle:build-standards-agent",
      tool_input:{message:$m}, tool_response:{success:true}}' | bash "$REPO_ROOT/hooks/dispatch-record.sh")
  if [ "${4:-}" = finish-bare ]; then
    # A stop whose payload carries no transcript path: nothing shows what the agent opened.
    (cd "$1" && jq -cn --arg id "$2" \
      '{hook_event_name:"SubagentStop", stop_hook_active:false, agent_id:$id, agent_type:"sparkle:build-standards-agent"}' \
      | bash "$REPO_ROOT/hooks/dispatch-record.sh")
    return 0
  fi
  [ "${4:-}" = finish ] || return 0
  # The agent's own transcript: a Read of every file the repo holds, each answered (the `reads` check).
  local tdir="$TEST_TMP/sess/subagents" top f n=0
  mkdir -p "$tdir"; : > "$tdir/agent-$2.jsonl"
  top=$(git -C "$1" rev-parse --show-toplevel)
  while IFS= read -r f; do
    n=$((n + 1))
    jq -cn --arg id "r$n" --arg p "$top/$f" '{type:"assistant", message:{content:[{type:"tool_use", id:$id, name:"Read", input:{file_path:$p}}]}}' >> "$tdir/agent-$2.jsonl"
    jq -cn --arg id "r$n" '{type:"user", message:{content:[{type:"tool_result", tool_use_id:$id, content:"x"}]}}' >> "$tdir/agent-$2.jsonl"
  done < <(git -C "$1" ls-files --cached --others --exclude-standard)
  (cd "$1" && jq -cn --arg id "$2" --arg tp "$tdir/agent-$2.jsonl" \
    '{hook_event_name:"SubagentStop", stop_hook_active:false, agent_id:$id, agent_type:"sparkle:build-standards-agent", agent_transcript_path:$tp}' \
    | bash "$REPO_ROOT/hooks/dispatch-record.sh")
}

t "readable background: a standards dispatch that finished has its report filed and passes, with no hand edit"
  mk_sr
  report "" "$(lens_results)"
  bg_standards "$R" abg1 "$TEST_TMP/r.md" finish
  run_sr "$R" demo
  expect_exit 0
  expect_out "standards-report-check: demo report abg1"

t "reads background: the same finished dispatch with no transcript path in its stop fails closed (twin)"
  mk_sr
  report "" "$(lens_results)"
  bg_standards "$R" abg1 "$TEST_TMP/r.md" finish-bare
  run_sr "$R" demo
  expect_exit 1
  expect_out "reads: nothing is on record of which files the standards agent opened"

t "readable background: the same dispatch launched and not finished fails, named as launched (twin)"
  mk_sr
  report "" "$(lens_results)"
  bg_standards "$R" abg1 "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "readable: a build-standards-agent dispatch was launched for demo (agent abg1) but its finish is not on record"

t "readable: a report that is gone, or empty, fails closed"
  mk_sr
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  : > "$R/.git/sparkle-reports/demo/agent1.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "readable: the report the hook kept for the last standards dispatch is missing or empty"

t "readable: a carried lens the topology now turns off has no mode, and fails closed"
  mk_sr
  quality "$R" operability off
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "readable: lens operability was carried, but scripts/quality-lenses.sh gives it mode \`off\`"

t "the last standards dispatch is the one judged"
  mk_sr
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md" "" "" good
  report "" "$(lens_results operability=-)"
  put_report "$R" "$TEST_TMP/r.md" "" "" bad
  run_sr "$R" demo
  expect_exit 1
  expect_out "standards-report-check: demo report bad"
  mk_sr
  report "" "$(lens_results operability=-)"
  put_report "$R" "$TEST_TMP/r.md" "" "" bad
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md" "" "" good
  run_sr "$R" demo
  expect_exit 0

t "with a ref, the phase is that commit: a dispatch after its parent counts"
  R=$(mk_repo)
  printf 'x = 1\n' > "$R/hello.py"; git -C "$R" add -A; git -C "$R" commit -qm phase
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo HEAD
  expect_exit 0
  # and one before the parent does not
  R2=$(mk_repo)
  printf 'x = 1\n' > "$R2/hello.py"; git -C "$R2" add -A; git -C "$R2" commit -qm phase
  put_report "$R2" "$TEST_TMP/r.md" 1
  run_sr "$R2" demo HEAD
  expect_exit 1
  expect_out "readable: no build-standards-agent dispatch"
  # and the phase starts at the parent, not at the commit itself: a dispatch made before the
  # commit was made (here, a commit stamped 100s from now) still counts
  R3=$(mk_repo)
  printf 'x = 1\n' > "$R3/hello.py"; git -C "$R3" add -A
  GIT_COMMITTER_DATE="@$(( $(date +%s) + 100 )) +0000" git -C "$R3" commit -qm phase
  put_report "$R3" "$TEST_TMP/r.md"
  run_sr "$R3" demo HEAD
  expect_exit 0

# ---------------------------------------------------------------------------
# naming-glossary against the lint (the `naming` check, docs/quality-programme-design.md § Naming-glossary is read from the script's known gap)
# ---------------------------------------------------------------------------

GLOSS='# C4 — Ubiquitous Language Glossary

## Canonical Terms

### Entities

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---:|---|
| `Customer` | `Customer` (billing), `Patron` (support) | 9 | [x](x) |
'

# mk_gsr [<config line on meta>] -- mk_sr with a metadata branch `meta` holding the glossary;
# the phase adds shop.py, which uses the known variant Patron (one RENAME). NOGLOSS=1: no glossary.
mk_gsr() {
  local b
  R=$(mk_repo)
  b=$(git -C "$R" symbolic-ref --short HEAD)
  mkdir -p "$R/.sparkle"
  printf '# Config\n\n```yaml\nmetadata_branch: meta\n```\n' > "$R/.sparkle/sparkle-config.md"
  git -C "$R" add -A; git -C "$R" commit -qm config
  set_origin_head "$R" "$b"   # the name is read from origin/HEAD's config (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD)
  git -C "$R" checkout -qb meta
  printf '# Config\n\n## Glossary\n\n%s\n' "${1:-- **pr_target**: main}" > "$R/.sparkle/sparkle-config.md"
  if [ "${NOGLOSS:-0}" != 1 ]; then mkdir -p "$R/.sparkle/c4"; printf '%s' "$GLOSS" > "$R/.sparkle/c4/c4-glossary.md"; fi
  git -C "$R" add -A; git -C "$R" commit -qm meta
  git -C "$R" checkout -q "$b"
  printf 'p = Patron()\n' > "$R/shop.py"
}

t "naming: a RENAME the lint finds and the report does not carry fails -- the agent skipped the glossary check"
  mk_gsr
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "naming: scripts/glossary-lint.sh finds 1 RENAME(s) in this phase's files, and 0 finding(s) carry the naming-glossary tag"

t "naming: naming_glossary n/a is refused when the metadata branch has a glossary"
  mk_gsr
  report "" "$(lens_results naming_glossary=n/a)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "naming: naming_glossary is n/a, but meta has a glossary"

t "naming control: the RENAME filed under naming-glossary and counted passes"
  mk_gsr
  report '### Minor · naming-glossary · shop.py:1 — rename Patron to Customer' "$(lens_results naming_glossary=1)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

t "naming control: .sparkle/ files are not linted (the glossary lists every variant)"
  mk_gsr
  printf 'c = Customer()\n' > "$R/shop.py"
  printf 'Patron is the old word.\n' > "$R/.sparkle/notes.md"
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

t "naming control: no glossary on the branch lets n/a stand"
  NOGLOSS=1 mk_gsr
  report "" "$(lens_results naming_glossary=n/a)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

t "naming: a glossary_enforcement: off left in the config is not read -- n/a over a glossary still fails (docs/quality-programme-design.md § One setting for naming)"
  mk_gsr "- **glossary_enforcement**: off"
  report "" "$(lens_results naming_glossary=n/a)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "naming: naming_glossary is n/a, but meta has a glossary"

# ---------------------------------------------------------------------------
# Usage (exit 2) -- and no override
# ---------------------------------------------------------------------------

t "usage: too few arguments, a flag, or a bad slug exit 2"
  mk_sr
  run_sr "$R"
  expect_exit 2
  run_sr "$R" demo --skip
  expect_exit 2
  run_sr "$R" 'Demo Slug'
  expect_exit 2

# --- bug hunt 2026-11-07 ----------------------------------------------------------
#
# BUG-274  scripts/standards-report-check.sh CHECK_AWK (which lines are findings)
#
# The check counted a line as a finding only when it started with exactly `### ` and
# its first word was Blocker, Major or Minor. Any other finding-shaped line was
# skipped without a word: `#### Blocker · code-security · …` (the categorize step of the agent's
# own file drew the severities as `#### Blocker` headings), or
# `### Critical · code-security · …`. So a report that filed a Blocker that way and
# wrote `code_security: pass` agreed with itself as far as the `enforce` check could see, and
# commit-guard's `report-agrees` check passed. Such a heading now goes through the `heading` check and fails it.
# Red against the script as it stood (a gated repro in tests/bug-hunt/).
# ---------------------------------------------------------------------------

t "BUG-274 control: '### Blocker · code-security' with code_security: pass fails the enforce check"
  mk_sr
  report '### Blocker · code-security · hello.py:2 — eval() on request input' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "- enforce:"

t "BUG-274: '#### Blocker · code-security' with code_security: pass does not pass"
  mk_sr
  report '#### Blocker · code-security · hello.py:2 — eval() on request input' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "heading: line 6"

t "BUG-274: '### Critical · code-security' with code_security: pass does not pass"
  mk_sr
  report '### Critical · code-security · hello.py:2 — eval() on request input' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "heading: line 6"

t "BUG-274: a heading at any depth naming a carried lens as its tag is a finding"
  mk_sr
  report '## Note · code-security · hello.py:2 — eval() on request input' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "- heading:"

t "BUG-274 control: other headings, with or without a ' · ', are still not findings"
  mk_sr
  report '## High-level summary
#### Medium-term follow-ups
## Files · reviewed · hello.py — one' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

# A bolded severity word, with no lens tag to give it away: only stripping the `**` finds the
# severity. Without the strip the first word reads as empty, and the heading is skipped.
t "BUG-274: '#### **Blocker** — …' (bold severity, no ' · ') does not pass"
  mk_sr
  report '#### **Blocker** — eval() on request input in hello.py:2' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "heading: line 6"

t "BUG-274: '### **Critical** · <not a tag> · …' (bold severity, unknown tag) does not pass"
  mk_sr
  report '### **Critical** · injection · hello.py:2 — eval() on request input' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "heading: line 6"

t "BUG-274 control: a bolded heading that is not a severity is still not a finding"
  mk_sr
  report '#### **Summary** — one file reviewed
### **Notes** · scope · hello.py — one' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

# BUG-344 (bug hunt 2026-11-13): the first word was cut at the first byte that is not a letter,
# after only `*`, `_` and spaces were taken off the front. A numbered or emoji-led Blocker heading
# gave an empty word, was skipped as "not a finding", and passed beside code_security: pass.
t "BUG-344: '### 1. Blocker: …' beside code_security: pass does not pass"
  mk_sr
  report '### 1. Blocker: eval() on request input in hello.py:2' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "heading: line 6"

t "BUG-344: '### 🔴 Blocker — …' beside code_security: pass does not pass"
  mk_sr
  report '### 🔴 Blocker — eval() on request input in hello.py:2' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "heading: line 6"

t "BUG-344 control: a numbered heading that is not a severity is still not a finding"
  mk_sr
  report '## 1. Files reviewed
### 2) Notes on hello.py' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0

t "BUG-274: every severity heading in agents/build-standards-agent.md has the strict finding shape"
  # The agent copies its file's examples. A heading there that the check would read as a
  # finding must pass the `heading` check, or the agent is taught a shape the check refuses. The one
  # placeholder line (`### <Severity> · ...`) is the shape itself.
  OUTPUT=$(LC_ALL=C awk '
    /^#(#|##|###|####|#####) / {
      w = $0; sub(/^#+ /, "", w); sub(/^[^A-Za-z]+/, "", w); sub(/[^A-Za-z].*$/, "", w); w = tolower(w)
      if (w != "blocker" && w != "major" && w != "minor" && !(index($0, " · ") && (w == "critical" || w == "high" || w == "medium" || w == "low"))) next
      if ($0 !~ /^### (Blocker|Major|Minor) · [a-z0-9-]+ · [^ ]+ — .+$/) print "not strict: " $0
    }' "$REPO_ROOT/agents/build-standards-agent.md")
  STATUS=0
  expect_no_out "not strict"

# ---------------------------------------------------------------------------
# CR-1  scripts/standards-report-check.sh (the lens modes come from the base's quality.md)
#
# The modes each carried lens is judged by came from scripts/quality-lenses.sh over the
# WORKING TREE's .sparkle/quality.md, as commit-guard's `lenses-delivered` check's lens list did. They now come from
# origin/HEAD's quality.md (mb_base_quality), as commit-guard's `lenses-delivered` check's do; with no origin remote, the working
# tree's, as before ('the `readable` check: a carried lens the topology now turns off ...' above).
# ---------------------------------------------------------------------------

t "CR-1: a working-tree quality.md that turns a carried lens off does not change its mode when origin/HEAD is set"
  mk_sr
  set_origin_head "$R" "$(git -C "$R" symbolic-ref --short HEAD)"
  quality "$R" code-security off
  report '### Blocker · code-security · hello.py:2 — eval() on request input' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  # origin/HEAD has no quality.md, so code-security is enforce: the Blocker against `pass` is the `enforce` check.
  expect_exit 1
  expect_out "enforce: code_security is pass, and 1 Blocker(s) carry the code-security tag"
  expect_no_out "mode \`off\`"

t "CR-1: origin/HEAD's own quality.md sets the modes"
  mk_sr
  quality "$R" code-security advise
  git -C "$R" add .sparkle/quality.md && git -C "$R" commit -qm "advise on the base"
  set_origin_head "$R" "$(git -C "$R" symbolic-ref --short HEAD)"
  quality "$R" code-security enforce
  report '### Major · code-security · hello.py:2 — eval() on request input' "$(lens_results code_security=1)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  # advise on origin/HEAD: the count 1 is right. Read as the working tree's enforce, 1 is not pass or blocking-<N>.
  expect_exit 0

t "CR-1: an origin remote with no origin/HEAD fails the readable check closed, with the fix"
  mk_sr
  git -C "$R" remote add origin "$TEST_TMP/no-such-remote"
  report '' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 1
  expect_out "readable: origin/HEAD is not set, so the quality rules cannot be read from the default branch"

# ---------------------------------------------------------------------------
# The failure log: scripts/sparkle-findings.sh reads what a failing run records
# ---------------------------------------------------------------------------

t "a failing run appends its rule ids to the check-failure log, under the slug it was given"
  mk_sr
  put_report "$R" "$LIVE"
  run_sr "$R" demo
  expect_exit 1
  run_cmd cat "$R/.git/sparkle-check-failures.log"
  expect_out "standards-report-check	demo	parse"

t "a passing run writes no check-failure log"
  mk_sr
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_sr "$R" demo
  expect_exit 0
  [ ! -e "$R/.git/sparkle-check-failures.log" ] && _ok || _no "log" "a pass wrote sparkle-check-failures.log"

# ---------------------------------------------------------------------------
# the `reads` check: the standards agent opened the files it judged (the hook lists them from the agent's own
# transcript when it stops; put_reads writes the same list)
# ---------------------------------------------------------------------------

# mk_sr10 -- mk_sr plus a second changed file, other.py, and a clean report for the lot. Sets R.
mk_sr10() {
  mk_sr
  printf 'x = 1\n' > "$R/other.py"
  report "" "$(lens_results)"
}

t "reads: a changed file the agent never opened fails, naming it and the count"
  mk_sr10
  put_report "$R" "$TEST_TMP/r.md"
  put_reads "$R" agent1 other.py
  run_sr "$R" demo
  expect_exit 1
  expect_out "reads: the standards agent opened 1 of this phase's 2 files"
  expect_out "not opened: hello.py."

t "reads control: every changed file opened passes"
  mk_sr10
  put_report "$R" "$TEST_TMP/r.md"
  put_reads "$R" agent1 hello.py other.py
  run_sr "$R" demo
  expect_exit 0
  expect_out "VERDICT: PASS"

t "reads: a list with nothing in it fails when a file is changed"
  mk_sr10
  put_report "$R" "$TEST_TMP/r.md"
  : > "$R/.git/sparkle-reports/demo/agent1.reads"
  run_sr "$R" demo
  expect_exit 1
  expect_out "reads: the standards agent opened 0 of this phase's 2 files"

t "reads: no list on record fails closed, and says why"
  mk_sr10
  put_report "$R" "$TEST_TMP/r.md"
  rm -f "$R/.git/sparkle-reports/demo/agent1.reads"
  run_sr "$R" demo
  expect_exit 1
  expect_out "reads: nothing is on record of which files the standards agent opened"

t "reads twin: with no file to judge there is nothing to have opened, so no list is needed"
  R=$(mk_repo)
  report "" "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  rm -f "$R/.git/sparkle-reports/demo/agent1.reads"
  run_sr "$R" demo
  expect_exit 0

t "reads: a file outside the diff opened does not stand in for one inside it"
  mk_sr10
  put_report "$R" "$TEST_TMP/r.md"
  printf '%s/hello.py\n%s/other.py\n' "$TEST_TMP/elsewhere" "$TEST_TMP/elsewhere" > "$R/.git/sparkle-reports/demo/agent1.reads"
  run_sr "$R" demo
  expect_exit 1
  expect_out "reads: the standards agent opened 0 of this phase's 2 files"

t "reads: a relative path is not an opened file (the Read tool takes an absolute one)"
  mk_sr10
  put_report "$R" "$TEST_TMP/r.md"
  printf 'hello.py\nother.py\n' > "$R/.git/sparkle-reports/demo/agent1.reads"
  run_sr "$R" demo
  expect_exit 1
  expect_out "reads:"

t "reads: extra files opened beside the changed ones are fine"
  mk_sr10
  put_report "$R" "$TEST_TMP/r.md"
  put_reads "$R" agent1 hello.py other.py .baseline
  run_sr "$R" demo
  expect_exit 0

# mk_sr10_gone -- mk_sr10 in a repo whose phase also deleted gone.py, a committed file.
mk_sr10_gone() {
  R=$(mk_repo)
  commit_files "$R" gone.py
  rm "$R/gone.py"
  printf 'def greet():\n    return "hi"\n' > "$R/hello.py"
  printf 'x = 1\n' > "$R/other.py"
  report "" "$(lens_results)"
}

t "reads twin: a file the phase deleted needs no opening"
  mk_sr10_gone
  put_report "$R" "$TEST_TMP/r.md"
  put_reads "$R" agent1 hello.py other.py
  run_sr "$R" demo
  expect_exit 0

t "reads twin: a deleted file is left out of the count while a live unopened one still fails"
  mk_sr10_gone
  put_report "$R" "$TEST_TMP/r.md"
  put_reads "$R" agent1 other.py
  run_sr "$R" demo
  expect_exit 1
  expect_out "opened 1 of this phase's 2 files"
  expect_out "not opened: hello.py."

t "reads twin: a binary file needs no opening"
  mk_sr10
  printf 'PK\000\001\002binary' > "$R/blob.bin"
  put_report "$R" "$TEST_TMP/r.md"
  put_reads "$R" agent1 hello.py other.py
  run_sr "$R" demo
  expect_exit 0

t "reads twin: a text file with a high byte but no NUL is not binary, and is checked"
  mk_sr10
  printf 'caf\303\251\n' > "$R/utf8.txt"
  put_report "$R" "$TEST_TMP/r.md"
  put_reads "$R" agent1 hello.py other.py
  run_sr "$R" demo
  expect_exit 1
  expect_out "not opened: utf8.txt."

t "reads twin: files under .sparkle/ need no opening, and any other unopened file still fails"
  mk_sr10
  mkdir -p "$R/.sparkle"
  printf 'state\n' > "$R/.sparkle/note.md"
  put_report "$R" "$TEST_TMP/r.md"
  put_reads "$R" agent1 hello.py other.py
  run_sr "$R" demo
  expect_exit 0
  put_reads "$R" agent1 hello.py
  run_sr "$R" demo
  expect_exit 1
  expect_out "not opened: other.py."

t "reads: with a <ref>, the files of that phase commit are the ones judged"
  mk_sr10
  git -C "$R" add -A
  git -C "$R" commit -qm phase
  put_report "$R" "$TEST_TMP/r.md"
  put_reads "$R" agent1 other.py
  run_sr "$R" demo HEAD
  expect_exit 1
  expect_out "not opened: hello.py."
  put_reads "$R" agent1 hello.py other.py
  run_sr "$R" demo HEAD
  expect_exit 0

t "reads: a failing run logs the rule name in the check-failure log"
  mk_sr10
  put_report "$R" "$TEST_TMP/r.md"
  put_reads "$R" agent1 other.py
  run_sr "$R" demo
  expect_exit 1
  run_cmd cat "$R/.git/sparkle-check-failures.log"
  expect_out "standards-report-check	demo	reads"

t "reads: a path is one path whether it is spelled C:\\x, C:/x or /c/x"
  run_cmd bash -c '. "$1"; printf "%s\n" "C:\\Users\\m\\a.py" "C:/Users/m/a.py" "/c/Users/m/a.py" "c:/Users/m/a.py" | reads_norm_path | sort -u' _ "$REPO_ROOT/scripts/lib/lens-block.sh"
  expect_exit 0
  [ "$OUTPUT" = "c:/Users/m/a.py" ] && _ok || _no "spellings" "the four spellings did not collapse to one: $OUTPUT"
