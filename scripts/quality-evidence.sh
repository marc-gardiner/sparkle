#!/usr/bin/env bash
# One evidence line per quality dimension per phase (ROADMAP.md Phase 87, Wave 2 item 4;
# docs/quality-programme-design.md § Evidence lines).
#
# A phase's Trust Ledger block holds what the verifier and the adversarial guard returned (its
# test count, the guard's result). The standards agent's lens results are read from its report,
# kept on disk by hooks/dispatch-record.sh (below, docs/quality-programme-design.md § Lens values are read from the kept report), and documentation-accuracy, naming-glossary,
# readability-complexity, testability, licence-compliance, latency, diff-coverage, output-accuracy-evals and
# grounding are scripts this one runs or reads. It turns them into one line per dimension the
# project chose, so the trust package and
# the sparkle profile (Wave 3c) can read each dimension's reading without a model restating it:
#
#   dimension | mode | checker | measured | threshold | result
#
#   result is pass or fail (measured against threshold), pending (process-integrity, until
#   the phase gate fills it; a dimension whose cadence is `verify`, until /sparkle:verify's capture
#   fills it), `skipped — <reason>` (n/a, a step Scout dropped, or a dimension whose cadence is
#   not per-phase), or
#   `not covered — <reason>` (off, no reading recorded, no checker that reports per phase, or a
#   step the task file calls skipped that Scout's approved graph did not drop — BUG-270).
#   A lens's `pass` also needs the lens to have reached the agent (docs/quality-programme-design.md § The lenses are pasted): when the last standards
#   dispatch the hook logged since HEAD (the phase's base commit; this runs before the phase is
#   committed) did not carry the lens at its file's hash, the line reads
#   `not covered — lens not delivered to the agent`. A fail is kept: it is a finding either way.
#   Whether a lens applies at all is scripts/quality-lenses.sh's answer, not the agent's (docs/quality-programme-design.md § Lenses decide their own n/a):
#   it is run once, on the task file and the files changed since HEAD (tracked and untracked),
#   and a lens it lists as `skip` reads `skipped — <its reason>` when the report has no value
#   for it, or a pass, or no report could be read. A finding the agent raised under it is still
#   a fail.
#   A pass-or-blocking lens whose dimension is advise reads a whole number, its count of findings,
#   against the threshold like any count; `pass` or `blocking-<N>` there is not a reading (docs/quality-programme-design.md § The standards report is kept).
#   The lens dimensions are read from the standards report, not the ledger (docs/quality-programme-design.md § Lens values are read from the kept report): the report
#   hooks/dispatch-record.sh kept for the LAST build-standards-agent dispatch logged for the
#   task's slug since HEAD, found as scripts/commit-guard.sh's `report-agrees` check finds it (lens_last_standards and
#   lens_last_report over the dispatch log, then <git common dir>/sparkle-reports/<slug>/<id>.md),
#   and read only once scripts/standards-report-check.sh passes it, run as build's standards check runs it.
#   A dimension's value is its key on the report's `Lens results:` line (its id, `-` as `_`).
#   No dispatch, no kept report, a report the check fails or a check that cannot run reads
#   `not covered — <why>` (a lens the loader skips still reads `skipped — <its reason>`). A key
#   the report does not give reads `not covered`: `lens not delivered to the agent` when the
#   dispatch did not carry the lens. A value that is not a reading here is `not covered` too,
#   never a refusal: no field is left for a model to fix. A ledger that still carries the
#   copied fields is not refused; they are not read.
#   naming-glossary is read here, not from the ledger (docs/quality-programme-design.md § Naming-glossary is read from the script): this script runs
#   scripts/glossary-lint.sh itself over the same changed files (less .sparkle/ and deleted
#   ones), with the glossary read from the metadata branch (`metadata_branch:` in origin/HEAD's
#   .sparkle/sparkle-config.md, never the phase commit's own, which could steer the lint to a
#   glossary it wrote -- docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD; origin/<it> first). The reading is the RENAME count; AMBIGUOUS
#   never counts. Its one setting is its mode in the topology, like every dimension's (docs/quality-programme-design.md § One setting for naming): off
#   or n/a never runs the lint. No glossary on the branch, or no file to check, is
#   `skipped — <why>`; no metadata branch (origin/HEAD not set or naming none, with the fix in
#   the line), or a lint that could not run or contradicts itself, is `not covered — <why>`.
#   Never a refusal.
#   licence-compliance is read the same way (docs/quality-programme-design.md § Licence compliance, read from the SBOM): this script runs scripts/licence-scan.sh
#   over the task file's repo, and the reading is its violation count. Its `skipped — <why>`
#   (no dependency change) and `not covered — <why>` (no fresh SBOM, no usable allow-list, ...)
#   are copied as they are; an exit code that disagrees with its last line is `not covered`.
#   A full read's count line names the ecosystems it read (docs/quality-programme-design.md § A full licence read names its ecosystems), and the checker field carries
#   them: `scripts/licence-scan.sh — read: node, dotnet`. A count line without that list, or with
#   one that is not ids joined by `, `, is not a reading: `not covered`, never a pass.
#   readability-complexity is read here too, not from the ledger (docs/quality-programme-design.md § Structure readings per phase): this script runs
#   scripts/structure-scan.sh --per-file HEAD itself over the same files. The reading is its
#   COUNTED_FILES: the changed source files the phase took over the line or import limit, or
#   grew while already over. No changed source file is `skipped — <why>`; a scan that could not
#   run or whose exit code disagrees with its count is `not covered — <why>`. Never a refusal.
#   testability is read the same way: this script runs scripts/testability-scan.sh over the same
#   files. The reading is its UNTESTED_FILES: the changed source files no test file names (the
#   whole-word stem match scripts/scout-measure.sh uses for its tests column). No changed source
#   file is `skipped — <why>`; a scan that could not run or whose exit code disagrees with its
#   count is `not covered — <why>`. Never a refusal.
#   latency is read the same way (docs/quality-programme-design.md § Latency, read from a declared command): this script runs `scripts/latency-apdex.sh --read`,
#   which recomputes the Apdex score from the samples its own verifier run kept for HEAD (the
#   verifier ran it; no model copied the number). Its `skipped — <why>` and `not covered — <why>`
#   are copied as they are; the score is compared higher-is-better (ratio_compare), and a
#   dropped verifier step reads `skipped`, as for the other verifier readings. Latency's cadence is
#   `verify` (Phase 111), so by default it is not read here at all: the line is written `pending`
#   (below) and --verify fills it, from /sparkle:verify's browser run (Core Web Vitals, docs/quality-programme-design.md § Core Web Vitals, read from the browser walk)
#   and from the Apdex run verify makes against the running app (docs/quality-programme-design.md § Latency, read from a declared command). A project that sets its
#   cadence to per-phase gets this per-phase read as before.
#   output-accuracy-evals and grounding are read the same way as latency (docs/quality-programme-design.md § The eval runner): this script runs
#   `scripts/eval-run.sh --read <id>`, which recomputes the dimension's ratio from the case lines
#   its own verifier run kept for HEAD (all cases, or the cases tagged grounding, which
#   scripts/lib/eval-grounding.sh counts). Its skipped and not-covered lines are copied as they
#   are; the ratio is compared higher-is-better, and a dropped verifier step reads `skipped`.
#   diff-coverage is read the same way (docs/quality-programme-design.md § Diff coverage per phase): `scripts/diff-coverage.sh --kept` on the task
#   file's repo prints the reading the verifier's coverage run kept for this HEAD. A ratio is
#   compared higher-is-better; its skipped and not-covered lines are copied as they are; the
#   changed source files its report left out are named on one `quality_note:` line after
#   `quality_off_by_default:`. Scout dropping the verifier skips it.
#   documentation-accuracy is read the same way (docs/quality-programme-design.md § Documentation accuracy, read from the docs): this script runs scripts/doc-accuracy.sh
#   over the task file's repo, and the reading is its count of doc references the change leaves
#   unresolved. Its skipped and not-covered lines are copied as they are; an exit code that
#   disagrees with its count is `not covered`. The lens's value on the report is not the reading.
#   interoperability and api-compatibility are read the same way as licence-compliance (docs/quality-programme-design.md § API design conformance):
#   this script runs scripts/api-spec-lint.sh (Spectral's error count) or scripts/api-breaking.sh
#   (oasdiff's breaking-change count) itself; their skipped and not-covered lines are copied.
#
# When: each dimension's EFFECTIVE cadence (the file's, or the registry's, the seventh column of
# `scripts/quality-topology-check.sh --effective`) decides what is written, so a check a project
# moved off per-phase is not run per phase (ROADMAP.md Phase 111):
#   per-phase, per-pr, per-push        measured, as above (nothing stores a per-pr or per-push
#                                      reading elsewhere yet, and a skip would tell the profile
#                                      the dimension did not apply)
#   verify                             `pending`: filled by --verify at /sparkle:verify's capture
#   nightly, weekly, release           `skipped — runs <cadence>, not per phase`; the scheduled
#                                      run's own reading lives on the sparkle-readings branch
# A line still `pending` when the task closes is `not covered`, never a pass (--render).
#
# Which dimensions: every one .sparkle/quality.md names, plus every one whose registry default
# is not off (fourteen enforced and four advised by default), in registry order, read from
# `scripts/quality-topology-check.sh --effective`. The rest are counted on one line,
# `quality_off_by_default: <N>`. The measured value comes from THE TABLE below, a fixed map
# from dimension to the block field, report key or script that holds its reading. A dimension with a
# checker but no row reads "not covered — no per-phase reading is recorded for it yet" (Wave 2
# item 6 added a row for each standards-agent section it made a lens).
#
# Usage:
#   quality-evidence.sh [--quality <quality.md>] <task-file> <phase>
#       Build's Sparkle-files update: insert phase <phase>'s lines into its Trust Ledger block, just above
#       its phase_gate line. <phase> is `-` for a task that drops `spec`: it has no phases and
#       one Trust Ledger block, `- phase: -`, written by build's spec-dropped pass
#       (context/build-steps/spec-dropped.md). --quality is the project's quality.md (left out: the topology
#       check's own default, .sparkle/quality.md in the current directory, or the registry's
#       defaults when there is none).
#   quality-evidence.sh --reads
#       Print the dimensions THE TABLE has a row for, one per line, and exit 0.
#   quality-evidence.sh --guard-exit <0|1> <task-file> <phase|->
#       Fill process-integrity from scripts/commit-guard.sh's exit code: 0 is yes, 1 is no.
#       Build's phase gate runs it in the commit that records its verdict.
#   quality-evidence.sh --verify [--quality <quality.md>] <task-file> [<run-dir>]
#       /sparkle:verify's capture (context/verify/capture.md): fill every `pending` line of a
#       dimension that has a reading to take at verify (today latency; process-integrity, which
#       also reads pending, is filled by --guard-exit and is left alone) with one reading for the
#       task. Latency has two halves, and scripts/latency-apdex.sh --verify says which the task
#       owes (`surface: api|ui|api, ui|none`, from the files the task changed):
#         API half   the Apdex score of the run verify made against the running app, from that
#           script's record (--verify --read); its `not covered — <why>` copied as it is.
#         UI half    <run-dir> given (the run's .sparkle/e2e/artifacts/<run-id>/): scripts/web-vitals.sh's
#           share of the three Core Web Vitals good at p75, higher is better; its `not covered`
#           copied as it is. The run must be the one the task's verify report records (its
#           `**Run ID**:`): another task's run fills nothing. No <run-dir>, and the task changed a
#           UI file: `skipped — verify dropped: <reason>` when Scout's approved graph drops verify
#           (scripts/step-dropped.sh); `skipped — ...` when the report says `**Mode**: entry-point`
#           (no page to read); otherwise `not covered — ...` (a browser run's report, or none).
#       Both halves owed: the lower score is the reading (the task passes only if both do), and
#       a half owed and not read makes the line not covered. A dimension with no reading to take
#       stays `pending`. The result is compared against the line's own threshold, higher is
#       better. A line is filled once: with no pending line there is nothing to do.
#   quality-evidence.sh --render <task-file>
#       Print the trust package's Quality bullet and its Not covered lines from every phase's
#       evidence lines, checking each line first (the evidence-line checks). It transcribes; the grouping of
#       alike phases is the only thing it does to them, and the one fold: dimensions that did
#       not apply to the change, in every phase, become one line that still names them ("5 did
#       not apply to this change: ..."). A skip caused by a dropped step, one read on a
#       schedule, and test-effectiveness's skip keep their own line (did_not_apply).
#
# QE checks on --render (any one fails it; all are reported):
#   shape       a line has six ` | `-separated fields
#   id          the dimension is in taxonomy://QUALITY_DIMENSIONS
#   mode        enforce, advise, off or n/a
#   result      pass, fail, pending, `skipped — <reason>` or `not covered — <reason>`
#   once        a dimension appears once per phase
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = written / printed, 1 = FAIL (nothing is written), 2 = usage/error.

set -uo pipefail

die() { printf 'quality-evidence: %s\n' "$1" >&2; exit 2; }
fail_now() { printf 'quality-evidence: FAIL — %s\n' "$1" >&2; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
# shellcheck source=lib/lens-block.sh
. "$SCRIPT_DIR/lib/lens-block.sh"
# shellcheck source=lib/metadata-branch.sh
. "$SCRIPT_DIR/lib/metadata-branch.sh"
# shellcheck source=lib/approved-graph.sh
. "$SCRIPT_DIR/lib/approved-graph.sh"
TAXONOMY="$SCRIPT_DIR/../context/canonical-taxonomy.md"

# THE TABLE's dimensions: the ids measure() below has a row for, the one list. measure() returns 1
# for any other id, so a dimension reads "not covered — no per-phase reading is recorded for it
# yet" exactly when it is not here. --reads prints it: scripts/quality-profile.sh uses it to tell
# a gap a re-run can close from one only new work can (bug hunt 2026-11-13, CR-460: accessibility
# has a checker and no row, and was labelled "re-run its checker").
READS="functional-correctness regression-safety observability code-security naming-glossary licence-compliance readability-complexity testability documentation-accuracy interoperability api-compatibility latency diff-coverage output-accuracy-evals grounding api-security llm-security functional-completeness resource-use fault-tolerance operability structure-drift code-smells test-effectiveness process-integrity"

ACTION=write QUALITY="" GEXIT="" TASK="" WHERE=""
USAGE="usage: quality-evidence.sh [--quality <quality.md>] <task-file> <phase|-> | --guard-exit <0|1> <task-file> <phase|-> | --verify [--quality <quality.md>] <task-file> [<run-dir>] | --render <task-file> | --reads"
[ $# -gt 0 ] || die "$USAGE"
if [ "$1" = --reads ]; then
  [ $# -eq 1 ] || die "--reads takes nothing else — $USAGE"
  # shellcheck disable=SC2086  # one id per word
  printf '%s\n' $READS
  exit 0
fi
while [ $# -gt 0 ]; do
  case "$1" in
    --quality) [ $# -ge 2 ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --guard-exit)
      [ $# -ge 2 ] && [[ "$2" =~ ^[01]$ ]] || die "--guard-exit takes 0 or 1 (scripts/commit-guard.sh's exit code)"
      ACTION=guard; GEXIT="$2"; shift 2 ;;
    --render) ACTION=render; shift ;;
    --verify) ACTION=verify; shift ;;
    -) [ -n "$TASK" ] || die "give the task file first — $USAGE"
       [ -z "$WHERE" ] || die "too many arguments — $USAGE"
       WHERE=-; shift ;;
    -*) die "unknown flag '$1' — the flags are --quality, --guard-exit, --verify and --render; there is no override" ;;
    *)
      if [ -z "$TASK" ]; then TASK="$1"
      elif [ -z "$WHERE" ]; then WHERE="$1"
      else die "too many arguments — $USAGE"; fi
      shift ;;
  esac
done
[ -n "$TASK" ] || die "$USAGE"
[ -f "$TASK" ] || die "task file not found: $TASK"
if [ "$ACTION" = verify ]; then
  [ "$WHERE" != - ] || die "--verify takes the task file and the run's run directory, not a phase"
  [ -z "$WHERE" ] || [ -d "$WHERE" ] || die "no run directory at '$WHERE'"
elif [ "$ACTION" = render ]; then
  [ -z "$WHERE" ] || die "--render takes the task file only: it reads every phase"
  [ -z "$QUALITY" ] || die "--render reads the lines already written; it takes no --quality"
else
  [ -n "$WHERE" ] || die "give a phase number, or - for a task that drops spec — $USAGE"
  [ "$WHERE" = - ] || [[ "$WHERE" =~ ^[0-9]+$ ]] || die "'$WHERE' is not a phase number or -"
  [ "$ACTION" = write ] || [ -z "$QUALITY" ] || die "--guard-exit fills a line already written; it takes no --quality"
fi

HEADER='quality:   # dimension | mode | checker | measured | threshold | result'
if [ "$WHERE" = - ]; then UNIT=task; PLACE="the task's Trust Ledger block (phase: -)"; else UNIT=phase; PLACE="phase $WHERE's Trust Ledger block"; fi

# --- locate: the block, its fields, and where the lines go -----------------------------
# Emits START/END (block lines), GATE <line> <indent>, HASQ, PI <line>,
# F <field> <value> and DROP <step> <reason>.
LOCATE_AWK='
function kv(line, key,   s) {
  if (!match(line, "[{ ,]" key ":[[:space:]]*[^,}]*")) return "\001"
  s = substr(line, RSTART + 1, RLENGTH - 1)
  sub("^" key ":[[:space:]]*", "", s)
  sub(/[[:space:]]+#.*$/, "", s)   # a trailing YAML comment, as update-sparkle-files.md draws one (BUG-150)
  sub(/[[:space:]]+$/, "", s)
  return s
}
function put(field, v) { if (v != "\001") print "F\t" field "\t" v }
function close_block(n) { if (inb) { print "END\t" n; inb = 0; done = 1 } }
{ sub(/\r$/, "") }
/^## / {
  close_block(NR - 1)
  sec = $0; sub(/^## +/, "", sec); sub(/[[:space:]]+$/, "", sec)
  next
}
sec == "Trust Ledger" && /^[[:space:]]*-[[:space:]]+phase:/ {
  close_block(NR - 1)
  v = $0; sub(/^[^:]*:[[:space:]]*/, "", v); sub(/[[:space:]]*(#.*)?$/, "", v)
  if (v == want && !done) { inb = 1; print "START\t" NR }
  next
}
inb && /^[[:space:]]*```/ { close_block(NR - 1); next }
!inb { next }
/^[[:space:]]*(-[[:space:]]+)?quality(_off_by_default)?:/ { print "HASQ"; next }
/^[[:space:]]*-[[:space:]]+[a-z0-9-]+[[:space:]]+\|/ {
  id = $0; sub(/^[[:space:]]*-[[:space:]]+/, "", id); sub(/[[:space:]]*\|.*$/, "", id)
  if (id == "process-integrity") print "PI\t" NR
  next
}
/^[[:space:]]*phase_gate:/ { ind = $0; sub(/[^[:space:]].*$/, "", ind); print "GATE\t" NR "\t" length(ind) }
/^[[:space:]]*(-[[:space:]]+)?(verifier|standards|adversarial):[[:space:]]*skipped[[:space:]]+—/ {
  st = $0; sub(/^[[:space:]]*(-[[:space:]]+)?/, "", st); sub(/:.*$/, "", st)
  r = $0; sub(/^[^—]*—[[:space:]]*/, "", r)
  print "DROP\t" st "\t" r
  next
}
/verifier:/ { put("verifier.tests", kv($0, "tests")); put("verifier.preexisting_failures", kv($0, "preexisting_failures")) }
# The lens fields on the standards line are not read: the lens values come from the kept report (docs/quality-programme-design.md § Lens values are read from the kept report).
/[{ ,]guard:/ { put("adversarial.guard", kv($0, "guard")) }
END { close_block(NR) }
'

START="" END_L="" GATE="" GATE_IND=0 HASQ=0 PI=""
declare -A F=() DROP=()
want="$WHERE"
while IFS=$'\t' read -r kind a b; do
  case "$kind" in
    START) START="$a" ;;
    END) END_L="$a" ;;
    GATE) GATE="$a"; GATE_IND="$b" ;;
    HASQ) HASQ=1 ;;
    PI) PI="$a" ;;
    F) F[$a]="$b" ;;
    DROP) DROP[$a]="$b" ;;
  esac
done < <( [ "$ACTION" = render ] || [ "$ACTION" = verify ] || awk -v want="$want" "$LOCATE_AWK" "$TASK")
: "$END_L"

# A `<step>: skipped — <why>` line is written by the build session, a model. It counts as a drop
# only where Scout's approved graph dropped that step (or `build`) with a reason, read as
# commit-guard's `workers-dispatched` check reads it (ag_excused, scripts/lib/approved-graph.sh). Any other skipped line
# is a step owed and not run: its dimensions read `not covered`, never `skipped`, and the
# model's reason is not copied. It used to be taken at its word, so `- standards: skipped — I
# would rather not` turned every enforced standards dimension into a skip the profile and the CI
# verdict pass over (bug hunt 2026-11-07, BUG-270). A `n/a` from quality.md is another path.
declare -A NODROP=()
if [ "${#DROP[@]}" -gt 0 ]; then
  qe_excused=" $(cd "$(dirname "$TASK")" 2>/dev/null && WT=$PWD REF=HEAD ag_excused "$(basename "$TASK" .md)" "$(tr -d '\r' < "$TASK")" | tr '\n' ' ') "
  for st in "${!DROP[@]}"; do
    case "$qe_excused" in *" $st "*|*" build "*) ;; *) NODROP[$st]=1; unset "DROP[$st]" ;; esac
  done
fi

need_block() {
  if [ -z "$START" ]; then
    if [ "$WHERE" = - ]; then fail_now "no Trust Ledger block with phase: - in $TASK — write it first (context/build-steps/spec-dropped.md)"; fi
    fail_now "no Trust Ledger block for phase $WHERE in $TASK — write it first (build's Sparkle-files update)"
  fi
}

# --- the table: dimension -> checker, step, field ---------------------------------------
# C (checker), M (measured), R (result); ERRS collects field values that are not a reading.
ERRS=()
skip_reason() { # <value> <default reason>
  local v="$1"
  if [[ "$v" == "n/a — "* ]]; then printf '%s' "${v#n/a — }"; else printf '%s' "$2"; fi
}
measure() { # <id> <threshold> <mode>; returns 1 when the table has no row for <id>
  local id="$1" thr="$2" mode="${3:-enforce}" step field v fails key want
  C="" M="-" R=""
  case " $READS " in *" $id "*) ;; *) return 1 ;; esac
  case "$id" in
    functional-correctness) C=agents/build-tdd-agent.md; step=verifier; field=verifier.tests ;;
    regression-safety) C=agents/build-verifier-agent.md; step=verifier; field=verifier.tests ;;
    observability|code-security) C="context/lenses/$id.md"; step=standards ;;
    naming-glossary) C=scripts/glossary-lint.sh; naming_reading; [ -n "$R" ] || compare "$thr"; return 0 ;;
    licence-compliance) C=scripts/licence-scan.sh; licence_reading; [ -n "$R" ] || compare "$thr"; return 0 ;;
    readability-complexity) C=scripts/structure-scan.sh; structure_reading; [ -n "$R" ] || compare "$thr"; return 0 ;;
    testability) C=scripts/testability-scan.sh; testability_reading; [ -n "$R" ] || compare "$thr"; return 0 ;;
    documentation-accuracy) C=scripts/doc-accuracy.sh; docs_reading; [ -n "$R" ] || compare "$thr"; return 0 ;;
    interoperability) C=scripts/api-spec-lint.sh; api_spec_reading; [ -n "$R" ] || compare "$thr"; return 0 ;;
    api-compatibility) C=scripts/api-breaking.sh; api_spec_reading; [ -n "$R" ] || compare "$thr"; return 0 ;;
    latency|diff-coverage|output-accuracy-evals|grounding)
      # All four are read from what the verifier run kept for HEAD (docs/quality-programme-design.md § Latency, read from a declared command; § Diff coverage per phase and § The eval runner).
      case "$id" in
        latency) C=scripts/latency-apdex.sh ;;
        diff-coverage) C=scripts/diff-coverage.sh ;;
        output-accuracy-evals) C=scripts/eval-run.sh ;;
        grounding) C=scripts/lib/eval-grounding.sh ;;
      esac
      if [ -n "${DROP[verifier]+x}" ]; then R="skipped — verifier dropped: ${DROP[verifier]}"; return 0; fi
      if [ -n "${NODROP[verifier]+x}" ]; then R="not covered — verifier was not run and Scout did not drop it"; return 0; fi
      case "$id" in
        latency) latency_reading ;;
        diff-coverage) coverage_reading ;;
        *) evals_reading "$id" ;;
      esac
      [ -n "$R" ] || ratio_compare "$thr"; return 0 ;;
    api-security|llm-security|functional-completeness|resource-use|fault-tolerance|operability|structure-drift|code-smells)
      C="context/lenses/$id.md"; step=standards ;;
    test-effectiveness) C=scripts/adversarial-guard.sh; step=adversarial; field=adversarial.guard ;;
    process-integrity) C=scripts/commit-guard.sh; R=pending; return 0 ;;
    *) return 1 ;;
  esac
  if [ -n "${DROP[$step]+x}" ]; then R="skipped — $step dropped: ${DROP[$step]}"; return 0; fi
  if [ -n "${NODROP[$step]+x}" ]; then R="not covered — $step was not run and Scout did not drop it"; return 0; fi
  if [ "$step" = standards ]; then
    # From the kept standards report, never the ledger (docs/quality-programme-design.md § Lens values are read from the kept report). A lens the loader skips was owed
    # nothing, so it reads skipped whatever became of the report.
    key="${id//-/_}"
    report_values
    if [ -n "$RPT_WHY" ]; then
      if loader_skips "$C"; then R="skipped — $LENS_WHY"; else R="not covered — $RPT_WHY"; fi
      return 0
    fi
    if [ -z "${RPT[$key]+x}" ]; then
      # The agent leaves out the result of a lens it was not handed (docs/quality-programme-design.md § Lenses decide their own n/a). A lens it was handed
      # has a key, or the check fails the report (the `keys` check), so the last reason is a backstop.
      if loader_skips "$C"; then R="skipped — $LENS_WHY"; return 0; fi
      if ! lens_given "$C"; then R="not covered — lens not delivered to the agent"
      else R="not covered — the standards report gives no $key"; fi
      return 0
    fi
    v="${RPT[$key]}"
  else
    if [ -z "${F[$field]+x}" ]; then R="not covered — no $field recorded for this $UNIT"; return 0; fi
    v="${F[$field]}"
  fi
  case "$id" in
    functional-correctness|regression-safety)
      local pre="${F[verifier.preexisting_failures]:-0}"
      if ! [[ "$v" =~ ^([0-9]+)/([0-9]+)$ ]]; then ERRS+=("verifier.tests is '$v' — expected <passing>/<total>"); return 0; fi
      local passing="${BASH_REMATCH[1]}" total="${BASH_REMATCH[2]}"
      [[ "$pre" =~ ^[0-9]+$ ]] || { ERRS+=("verifier.preexisting_failures is '$pre' — expected a whole number"); return 0; }
      if [ "$passing" -gt "$total" ]; then ERRS+=("verifier.tests is '$v' — more tests passing than ran"); return 0; fi
      fails=$(( total - passing - pre )); [ "$fails" -lt 0 ] && fails=0
      if [ "$id" = functional-correctness ]; then
        if [ "$fails" -eq 0 ]; then M=yes; else M=no; fi
      else M="$fails"; fi ;;
    observability|code-security|api-security|llm-security|functional-completeness|resource-use|fault-tolerance|operability|structure-drift)
      # The report passed scripts/standards-report-check.sh, which judged each value by its
      # lens's mode (docs/quality-programme-design.md § The standards report check): an enforce lens gives pass or blocking-<N>, an advise lens the number
      # of findings it raised (`pass` would hide them, docs/quality-programme-design.md § The standards report is kept), and only observability may give
      # n/a. A value that is not a reading here was judged by another mode than this one, from
      # another quality.md than --quality's: not covered, never a refusal, since no field is
      # left for a model to fix (docs/quality-programme-design.md § Lens values are read from the kept report).
      if [ "$id" = observability ] && [ "$v" = n/a ]; then R="skipped — the change touches no service code"; return 0; fi
      if [ "$mode" = advise ] && [[ "$v" =~ ^[0-9]+$ ]]; then M="$v"
      elif [ "$mode" != advise ] && [ "$v" = pass ]; then M=0
      elif [ "$mode" != advise ] && [[ "$v" =~ ^blocking-([0-9]+)$ ]]; then M="${BASH_REMATCH[1]}"
      else
        if [ "$mode" = advise ]; then want="the number of findings it raised"; else want="pass or blocking-<N>"; fi
        R="not covered — the standards report gives $key: $v, but $id is $mode here, where its lens reports $want"; return 0
      fi ;;
    code-smells)
      [[ "$v" =~ ^[0-9]+$ ]] || { R="not covered — the standards report gives $key: $v, not the number of findings its lens raised"; return 0; }
      M="$v" ;;
    test-effectiveness)
      case "$v" in
        pass) M=yes ;;
        fail) M=no ;;
        n/a|"n/a — "*) R="skipped — $(skip_reason "$v" "the adversarial step did not run")"; return 0 ;;
        *) ERRS+=("$field is '$v' — expected pass, fail or n/a"); return 0 ;;
      esac ;;
  esac
  compare "$thr"
  return 0
}

# compare <threshold> -- R from M. Counts are lower-is-better, yes/no must equal the threshold
# (the registry's direction).
compare() {
  local thr="$1"
  if [[ "$M" =~ ^[0-9]+$ ]] && [[ "$thr" =~ ^[0-9]+$ ]]; then
    if [ "$M" -le "$thr" ]; then R=pass; else R=fail; fi
  elif [ "$M" = "$thr" ]; then R=pass
  else R=fail; fi
}

# ratio_compare <threshold> -- R from M for a higher-is-better ratio (latency's Apdex score,
# diff-coverage's share of covered lines, the eval pass ratios):
# pass when the score, as reported to two decimals, is at least the threshold.
ratio_compare() {
  if awk -v m="$M" -v t="$1" 'BEGIN { exit !(m + 0 >= t + 0) }'; then R=pass; else R=fail; fi
}

# latency_reading -- latency's reading, from scripts/latency-apdex.sh --read (docs/quality-programme-design.md § Latency, read from a declared command), over the
# task file's repo with the same --quality. Sets M to the Apdex score and leaves R empty, or sets
# R to its `skipped — …` / `not covered — …`. An exit code that disagrees with its line is
# `not covered`.
latency_reading() {
  local out rc last v
  phase_files
  if [ -z "$PHASE_ROOT" ]; then R="not covered — the task file is not in a git repository"; return 0; fi
  out=$(bash "$SCRIPT_DIR/latency-apdex.sh" --read ${QUALITY:+--quality "$QUALITY"} --task "$TASK" "$PHASE_ROOT" 2>&1 < /dev/null); rc=$?
  last=$(printf '%s\n' "$out" | tr -d '\r' | grep . | tail -n 1)
  case "$rc:$last" in
    "0:latency: skipped — "?*) R="skipped — ${last#latency: skipped — }"; return 0 ;;
    "0:latency: pending — "?*) R=pending; return 0 ;;
    "1:latency: not covered — "?*) R="not covered — ${last#latency: not covered — }"; return 0 ;;
  esac
  v=$(printf '%s\n' "$last" | sed -n 's/^latency: \([01]\.[0-9][0-9]\) \[.*$/\1/p')
  if [ "$rc" -ne 0 ] || [ -z "$v" ]; then
    R="not covered — scripts/latency-apdex.sh could not run (exit $rc): ${last:-no output}"; return 0
  fi
  M="$v"
}

# evals_reading <output-accuracy-evals|grounding> -- the dimension's reading, from
# scripts/eval-run.sh --read (docs/quality-programme-design.md § The eval runner), over the task file's repo with the same --quality. Sets M to
# the ratio and leaves R empty, or sets R to its `skipped — …` / `not covered — …`. An exit code
# that disagrees with its line is `not covered`.
evals_reading() {
  local out rc last v
  phase_files
  if [ -z "$PHASE_ROOT" ]; then R="not covered — the task file is not in a git repository"; return 0; fi
  out=$(bash "$SCRIPT_DIR/eval-run.sh" --read "$1" ${QUALITY:+--quality "$QUALITY"} --task "$TASK" "$PHASE_ROOT" 2>&1 < /dev/null); rc=$?
  last=$(printf '%s\n' "$out" | tr -d '\r' | grep . | tail -n 1)
  case "$rc:$last" in
    "0:evals: skipped — "?*) R="skipped — ${last#evals: skipped — }"; return 0 ;;
    "1:evals: not covered — "?*) R="not covered — ${last#evals: not covered — }"; return 0 ;;
  esac
  v=$(printf '%s\n' "$last" | sed -n 's/^evals: \([01]\.[0-9][0-9][0-9][0-9]\) — .*$/\1/p')
  if [ "$rc" -ne 0 ] || [ -z "$v" ]; then
    R="not covered — scripts/eval-run.sh could not run (exit $rc): ${last:-no output}"; return 0
  fi
  M="$v"
}

# naming_reading -- naming-glossary's reading, from scripts/glossary-lint.sh run here (docs/quality-programme-design.md § Naming-glossary is read from the script).
# Sets M to the RENAME count and leaves R empty, or sets R to `skipped — …` / `not covered — …`.
# The agent's own naming findings are never counted: its prose judgment stays in its report.
# Scout dropping the standards step does not skip it: nothing here depends on the agent.
naming_reading() {
  local dir mb id glos out rc n f last
  local -a lint=()
  dir=$(cd "$(dirname "$TASK")" && pwd)
  if ! mb=$(mb_name "$dir"); then
    R="not covered — no glossary was read: $(mb_why "$dir")"; return 0
  fi
  if ! id=$(mb_commit "$dir" "$mb"); then
    R="not covered — metadata branch '$mb' not found, so no glossary was read"; return 0
  fi
  glos=$(mktemp "${TMPDIR:-/tmp}/qe-glossary.XXXXXX") || die "cannot make a temp file"
  if ! git -C "$dir" show "$id:.sparkle/c4/c4-glossary.md" > "$glos" 2>/dev/null; then
    rm -f "$glos"; R="skipped — no glossary built: $mb has no .sparkle/c4/c4-glossary.md"; return 0
  fi
  phase_kept
  for f in "${PHASE_KEPT[@]+"${PHASE_KEPT[@]}"}"; do lint+=("$PHASE_ROOT/$f"); done
  if [ "${#lint[@]}" -eq 0 ]; then
    rm -f "$glos"; R="skipped — no changed file to check (.sparkle/ files are not linted)"; return 0
  fi
  out=$(bash "$SCRIPT_DIR/glossary-lint.sh" "$glos" "${lint[@]}" 2>&1 < /dev/null); rc=$?
  rm -f "$glos"
  out=$(printf '%s\n' "$out" | tr -d '\r')
  n=$(printf '%s\n' "$out" | sed -n 's/^  RENAME (known non-canonical variant): *\([0-9][0-9]*\)$/\1/p' | head -n 1)
  if [ "$rc" -gt 1 ] || [ -z "$n" ]; then
    last=$(printf '%s\n' "$out" | grep . | tail -n 1)
    R="not covered — scripts/glossary-lint.sh could not run (exit $rc): ${last:-no output}"; return 0
  fi
  if { [ "$rc" -eq 0 ] && [ "$n" -ne 0 ]; } || { [ "$rc" -eq 1 ] && [ "$n" -eq 0 ]; }; then
    R="not covered — scripts/glossary-lint.sh exit $rc disagrees with its RENAME count $n"; return 0
  fi
  M="$n"
}

# licence_reading -- licence-compliance's reading, from scripts/licence-scan.sh run here (docs/quality-programme-design.md § Licence compliance, read from the SBOM),
# over the task file's repo with the same --quality. Sets M to its violation count and C to the
# checker with the ecosystems the scan read (docs/quality-programme-design.md § A full licence read names its ecosystems), and leaves R empty, or sets R to its
# `skipped — …` / `not covered — …`. Like naming-glossary, nothing here is copied from the
# ledger, and a dropped step does not skip it: the scan reads the SBOM file.
# The full-read count line, in its one form: the ecosystem ids in the table's order, `, ` between.
LIC_COUNT_RE='^licence: ([0-9]+) violation\(s\) among [0-9]+ component\(s\) — read: ([[:alnum:]._-]+(, [[:alnum:]._-]+)*)$'
licence_reading() {
  local out rc last n="" ecos=""
  phase_files
  if [ -z "$PHASE_ROOT" ]; then R="not covered — the task file is not in a git repository"; return 0; fi
  out=$(bash "$SCRIPT_DIR/licence-scan.sh" ${QUALITY:+--quality "$QUALITY"} "$PHASE_ROOT" 2>&1 < /dev/null); rc=$?
  last=$(printf '%s\n' "$out" | tr -d '\r' | grep . | tail -n 1)
  case "$rc:$last" in
    "0:licence: skipped — "?*) R="skipped — ${last#licence: skipped — }"; return 0 ;;
    "2:licence: not covered — "?*) R="not covered — ${last#licence: not covered — }"; return 0 ;;
  esac
  [[ "$last" =~ $LIC_COUNT_RE ]] && n="${BASH_REMATCH[1]}" ecos="${BASH_REMATCH[2]}"
  if [ -z "$n" ] || [ "$rc" -gt 1 ] || { [ "$rc" -eq 0 ] && [ "$n" -ne 0 ]; } || { [ "$rc" -eq 1 ] && [ "$n" -eq 0 ]; }; then
    R="not covered — scripts/licence-scan.sh could not run (exit $rc): ${last:-no output}"; return 0
  fi
  M="$n" C="scripts/licence-scan.sh — read: $ecos"
}

# api_spec_reading -- interoperability's or api-compatibility's reading (docs/quality-programme-design.md § API design conformance): $C
# (scripts/api-spec-lint.sh or scripts/api-breaking.sh) run here over the task file's repo with
# the same --quality, as licence_reading runs its scan. Sets M to its error or breaking-change
# count and leaves R empty, or sets R to its `skipped — …` / `not covered — …`. An exit code
# that disagrees with its last line is `not covered`. A dropped step does not skip it.
api_spec_reading() {
  local out rc last n
  phase_files
  if [ -z "$PHASE_ROOT" ]; then R="not covered — the task file is not in a git repository"; return 0; fi
  out=$(bash "$SCRIPT_DIR/../$C" ${QUALITY:+--quality "$QUALITY"} --task "$TASK" "$PHASE_ROOT" 2>&1 < /dev/null); rc=$?
  last=$(printf '%s\n' "$out" | tr -d '\r' | grep . | tail -n 1)
  case "$rc:$last" in
    "0:api-lint: skipped — "?*|"0:api-break: skipped — "?*) R="skipped — ${last#*: skipped — }"; return 0 ;;
    "3:api-lint: not covered — "?*|"3:api-break: not covered — "?*) R="not covered — ${last#*: not covered — }"; return 0 ;;
  esac
  n=""
  [[ "$last" =~ ^api-(lint|break):\ ([0-9]+)\ (error|breaking\ change)\(s\), ]] && n="${BASH_REMATCH[2]}"
  if [ -z "$n" ] || [ "$rc" -gt 1 ] || { [ "$rc" -eq 0 ] && [ "$n" -ne 0 ]; } || { [ "$rc" -eq 1 ] && [ "$n" -eq 0 ]; }; then
    R="not covered — $C could not run (exit $rc): ${last:-no output}"; return 0
  fi
  M="$n"
}

# structure_reading -- readability-complexity's reading, from scripts/structure-scan.sh run here
# (docs/quality-programme-design.md § Structure readings per phase). Sets M to its COUNTED_FILES over the phase's files (phase_kept), measured at HEAD and
# on disk, and leaves R empty, or sets R to `skipped — …` / `not covered — …`. The standards
# agent's own readability count is never read: its findings stay in its report. Like the naming
# reading, Scout dropping the standards step does not skip it.
structure_reading() {
  local out src cnt nf last
  phase_kept
  out=$(bash "$SCRIPT_DIR/structure-scan.sh" "$PHASE_ROOT" --per-file HEAD -- "${PHASE_KEPT[@]+"${PHASE_KEPT[@]}"}" 2>&1 < /dev/null); src=$?
  out=$(printf '%s\n' "$out" | tr -d '\r')
  cnt=$(printf '%s\n' "$out" | sed -n 's/^COUNTED_FILES=\([0-9][0-9]*\)$/\1/p' | head -n 1)
  nf=$(printf '%s\n' "$out" | sed -n 's/^FILES_MEASURED=\([0-9][0-9]*\)$/\1/p' | head -n 1)
  if [ "$src" -gt 1 ] || [ -z "$cnt" ] || [ -z "$nf" ]; then
    last=$(printf '%s\n' "$out" | grep . | tail -n 1)
    R="not covered — scripts/structure-scan.sh could not run (exit $src): ${last:-no output}"; return 0
  fi
  if { [ "$src" -eq 0 ] && [ "$cnt" -ne 0 ]; } || { [ "$src" -eq 1 ] && [ "$cnt" -eq 0 ]; }; then
    R="not covered — scripts/structure-scan.sh exit $src disagrees with its count $cnt"; return 0
  fi
  if [ "$nf" -eq 0 ]; then
    R="skipped — no changed source file to measure (tests, docs and .sparkle/ files are not measured)"; return 0
  fi
  M="$cnt"
}

# testability_reading -- testability's reading, from scripts/testability-scan.sh run here over the
# same files structure_reading measures. Sets M to its UNTESTED_FILES: the phase's changed source
# files that no test names. Leaves R empty, or sets R to `skipped — …` / `not covered — …`. Like
# the structure reading, Scout dropping the standards step does not skip it: no model is read.
testability_reading() {
  local out rc untested measured last
  phase_kept
  if [ -z "$PHASE_ROOT" ]; then R="not covered — the task file is not in a git repository"; return 0; fi
  out=$(bash "$SCRIPT_DIR/testability-scan.sh" "$PHASE_ROOT" -- "${PHASE_KEPT[@]+"${PHASE_KEPT[@]}"}" 2>&1 < /dev/null); rc=$?
  out=$(printf '%s\n' "$out" | tr -d '\r')
  untested=$(printf '%s\n' "$out" | sed -n 's/^UNTESTED_FILES=\([0-9][0-9]*\)$/\1/p' | head -n 1)
  measured=$(printf '%s\n' "$out" | sed -n 's/^FILES_MEASURED=\([0-9][0-9]*\)$/\1/p' | head -n 1)
  if [ "$rc" -gt 1 ] || [ -z "$untested" ] || [ -z "$measured" ]; then
    last=$(printf '%s\n' "$out" | grep . | tail -n 1)
    R="not covered — scripts/testability-scan.sh could not run (exit $rc): ${last:-no output}"; return 0
  fi
  if { [ "$rc" -eq 0 ] && [ "$untested" -ne 0 ]; } || { [ "$rc" -eq 1 ] && [ "$untested" -eq 0 ]; }; then
    R="not covered — scripts/testability-scan.sh exit $rc disagrees with its count $untested"; return 0
  fi
  if [ "$measured" -eq 0 ]; then
    R="skipped — no changed source file to measure (tests, docs and .sparkle/ files are not measured)"; return 0
  fi
  M="$untested"
}

# docs_reading -- documentation-accuracy's reading, from scripts/doc-accuracy.sh run here over the
# task file's repo (docs/quality-programme-design.md § Documentation accuracy, read from the docs): its count of doc references this change leaves unresolved. Sets M and
# leaves R empty, or sets R to its `skipped — …` / `not covered — …`. The lens's own value on the
# standards report is not read: its findings stay in the report. Like the naming reading, Scout
# dropping the standards step does not skip it.
docs_reading() {
  local out rc last n
  phase_files
  if [ -z "$PHASE_ROOT" ]; then R="not covered — the task file is not in a git repository"; return 0; fi
  out=$(bash "$SCRIPT_DIR/doc-accuracy.sh" "$PHASE_ROOT" 2>&1 < /dev/null); rc=$?
  last=$(printf '%s\n' "$out" | tr -d '\r' | grep . | tail -n 1)
  case "$rc:$last" in
    "0:docs: skipped — "?*) R="skipped — ${last#docs: skipped — }"; return 0 ;;
    "2:docs: not covered — "?*) R="not covered — ${last#docs: not covered — }"; return 0 ;;
  esac
  n=$(printf '%s\n' "$last" | sed -n 's/^docs: \([0-9][0-9]*\) unresolved reference(s) in [0-9][0-9]* doc(s)$/\1/p')
  if [ -z "$n" ] || [ "$rc" -ge 2 ] || { [ "$rc" -eq 0 ] && [ "$n" -ne 0 ]; } || { [ "$rc" -eq 1 ] && [ "$n" -eq 0 ]; }; then
    R="not covered — scripts/doc-accuracy.sh could not run (exit $rc): ${last:-no output}"; return 0
  fi
  M="$n"
}

# phase_kept -- PHASE_KEPT: phase_files less .sparkle/ and files deleted since HEAD, relative to
# PHASE_ROOT. What the naming and structure readings measure (docs/quality-programme-design.md § Naming-glossary is read from the script and § Structure readings per phase). `.sparkle/` holds the
# task file and, after a /sparkle:c4 rerun, the glossary, which lists every variant by design.
PHASE_KEPT=() PHASE_KEPT_READ=0
phase_kept() {
  local f
  [ "$PHASE_KEPT_READ" = 0 ] || return 0
  PHASE_KEPT_READ=1
  phase_files
  for f in "${PHASE_REL[@]+"${PHASE_REL[@]}"}"; do
    case "$f" in .sparkle/*) continue ;; esac
    [ -f "$PHASE_ROOT/$f" ] && PHASE_KEPT+=("$f")
  done
}

# coverage_reading -- diff-coverage's reading, from what scripts/diff-coverage.sh --run kept in
# the verifier for this HEAD (docs/quality-programme-design.md § Diff coverage per phase). Sets M to the ratio and leaves R empty, or sets R to `skipped — …` /
# `not covered — …`. DC_NOTE names the changed source files the report left out.
DC_NOTE=""
coverage_reading() {
  local dir root out rc last
  dir=$(cd "$(dirname "$TASK")" && pwd)
  if ! root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null); then
    R="not covered — the task file is in no git repository, so no coverage run was read"; return 0
  fi
  out=$(bash "$SCRIPT_DIR/diff-coverage.sh" --kept "$root" 2>&1 < /dev/null); rc=$?
  out=$(printf '%s\n' "$out" | tr -d '\r')
  last=$(printf '%s\n' "$out" | grep . | tail -n 1)
  DC_NOTE=$(printf '%s\n' "$out" | sed -n 's/^not in report: //p; s/^ambiguous in report: \(.*\)$/\1 (matches two report files)/p' \
    | awk '{ printf "%s%s", (NR > 1 ? ", " : ""), $0 }')
  case "$last" in
    "coverage: skipped — "?*|"coverage: not covered — "?*) R="${last#coverage: }" ;;
    "coverage: "[0-9]*)
      M="${last#coverage: }"; M="${M%% *}"
      if ! [[ "$M" =~ ^[0-9]+(\.[0-9]+)?$ ]] || [ "$rc" -ne 0 ]; then
        M=-; R="not covered — scripts/diff-coverage.sh exit $rc disagrees with its reading: $last"
      fi ;;
    *) R="not covered — scripts/diff-coverage.sh gave no reading (exit $rc): ${last:-no output}" ;;
  esac
}

# phase_files -- PHASE_ROOT (the task file's repo) and PHASE_REL (every file changed since HEAD
# in it, tracked or untracked, relative to PHASE_ROOT): what the phase commit will hold. Read once.
PHASE_ROOT="" PHASE_READ=0
PHASE_REL=()
phase_files() {
  local dir f
  [ "$PHASE_READ" = 0 ] || return 0
  PHASE_READ=1
  dir=$(cd "$(dirname "$TASK")" && pwd)
  PHASE_ROOT=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || { PHASE_ROOT=""; return 0; }
  # NUL-separated, as commit-guard's `lenses-delivered` check reads them: with git's default core.quotePath a
  # non-ASCII name comes back quoted and octal-escaped, and names no file (BUG-153).
  while IFS= read -r -d '' f; do
    [ -n "$f" ] && PHASE_REL+=("$f")
  done < <({ git -C "$PHASE_ROOT" diff -z --name-only HEAD 2>/dev/null
             git -C "$PHASE_ROOT" ls-files -z --others --exclude-standard 2>/dev/null; } | sort -zu)
}

# dispatch_log -- LOG_COMMON (the task file's repo's git common dir, empty outside a repo),
# LOG_SINCE (HEAD's committer time: the phase began there) and LOG_SLUG (the task file's name).
# What lens_given and report_values read the hook's dispatch log with, as commit-guard's `lenses-delivered` and `report-agrees` checks read it.
LOG_COMMON="" LOG_SINCE=0 LOG_SLUG="" LOG_READ=0
dispatch_log() {
  local dir
  [ "$LOG_READ" = 0 ] || return 0
  LOG_READ=1
  dir=$(cd "$(dirname "$TASK")" && pwd)
  LOG_SLUG=$(basename "$TASK" .md)
  LOG_COMMON=$(git -C "$dir" rev-parse --git-common-dir 2>/dev/null) || { LOG_COMMON=""; return 0; }
  case "$LOG_COMMON" in /*|[A-Za-z]:*) ;; *) LOG_COMMON="$dir/$LOG_COMMON" ;; esac
  LOG_SINCE=$(git -C "$dir" log -1 --format=%ct HEAD 2>/dev/null) || LOG_SINCE=0
  [ -n "$LOG_SINCE" ] || LOG_SINCE=0
}

# report_values -- RPT[<key>]=<value> from the `Lens results:` line of the standards report the
# hook kept for the LAST build-standards-agent dispatch logged for this task since HEAD (docs/quality-programme-design.md § Lens values are read from the kept report),
# found as commit-guard's `report-agrees` check finds it: lens_last_standards, lens_last_report, then
# <git common dir>/sparkle-reports/<slug>/<id>.md. Read only after
# scripts/standards-report-check.sh <repo> <slug> passes it, as build's standards check runs it, so the
# line agrees with the report's findings (docs/quality-programme-design.md § The standards report check). Otherwise RPT_WHY says why nothing was read.
# Read once.
declare -A RPT=()
RPT_READ=0 RPT_WHY=""
report_values() {
  local log id file out rc rules line body e k v
  [ "$RPT_READ" = 0 ] || return 0
  RPT_READ=1
  dispatch_log; phase_files
  if [ -z "$LOG_COMMON" ] || [ -z "$PHASE_ROOT" ]; then
    RPT_WHY="no standards report: the task file is in no git repository"; return 0
  fi
  log="$LOG_COMMON/sparkle-dispatches.log"
  if ! lens_last_standards "$log" "$LOG_SLUG" "$LOG_SINCE" >/dev/null; then
    RPT_WHY="no standards report: no build-standards-agent dispatch is logged for this $UNIT since HEAD"; return 0
  fi
  id=$(lens_last_report "$log" "$LOG_SLUG" "$LOG_SINCE")
  if [ -z "$id" ]; then
    RPT_WHY="no standards report: the last standards dispatch kept none (hooks/dispatch-record.sh files it when the agent finishes)"; return 0
  fi
  file="$LOG_COMMON/sparkle-reports/$LOG_SLUG/$id.md"
  case "$id" in *[!A-Za-z0-9_-]*) file="" ;; esac
  if [ -z "$file" ] || [ ! -s "$file" ]; then
    RPT_WHY="no standards report: the one kept for the last standards dispatch is missing or empty"; return 0
  fi
  out=$(bash "$SCRIPT_DIR/standards-report-check.sh" "$PHASE_ROOT" "$LOG_SLUG" 2>&1 < /dev/null); rc=$?
  out=$(printf '%s\n' "$out" | tr -d '\r')
  case "$rc" in
    0) ;;
    1) rules=$(printf '%s\n' "$out" | sed -n 's/^  - \([a-z][a-z-]*\):.*$/\1/p' | awk '!seen[$0]++ { printf "%s%s", (n++ ? ", " : ""), $0 }')
       RPT_WHY="the standards report fails scripts/standards-report-check.sh (${rules:-no rule named})"; return 0 ;;
    *) RPT_WHY="scripts/standards-report-check.sh could not run (exit $rc): $(printf '%s\n' "$out" | grep . | tail -n 1 | cut -c1-160)"; return 0 ;;
  esac
  # The check passed, so there is one such line, shaped {key: value, ...} (the `parse` check).
  line=$(tr -d '\r' < "$file" | grep -E '^[[:space:]]*([-*][[:space:]]*)?(\*\*)?Lens results:' | head -n 1)
  body=$(printf '%s' "$line" | sed -e 's/^.*Lens results:\(\*\*\)\{0,1\}[[:space:]]*{//' -e 's/}[[:space:]]*$//')
  while IFS= read -r e; do
    e="${e#"${e%%[![:space:]]*}"}"; e="${e%"${e##*[![:space:]]}"}"
    [ -n "$e" ] || continue
    k="${e%%:*}"; v="${e#*:}"; v="${v#"${v%%[![:space:]]*}"}"
    RPT[$k]="$v"
  done < <(printf '%s\n' "$body" | tr ',' '\n')
}

# lens_given <checkers> -- 0 when none of <checkers> is a lens, or the last standards dispatch
# logged for this task since HEAD carried that lens at its file's hash (docs/quality-programme-design.md § The lenses are pasted). The record is
# read once: the log is <git common dir>/sparkle-dispatches.log of the task file's repo, the
# slug is the task file's name.
LENS_REC="" LENS_REC_READ=0
lens_given() {
  local p lens="" id
  for p in ${1//,/ }; do [[ "$p" == context/lenses/* ]] && { lens="$p"; break; }; done
  [ -n "$lens" ] || return 0
  if [ "$LENS_REC_READ" = 0 ]; then
    LENS_REC_READ=1
    dispatch_log
    if [ -n "$LOG_COMMON" ]; then
      LENS_REC=$(lens_last_standards "$LOG_COMMON/sparkle-dispatches.log" "$LOG_SLUG" "$LOG_SINCE") || LENS_REC=""
    fi
  fi
  id="${lens##*/}"; id="${id%.md}"
  case ",$LENS_REC," in *",$id:$(lens_hash_file "$SCRIPT_DIR/../$lens"):"*) return 0 ;; esac
  return 1
}

# loader_skips <lens path> -- 0 when scripts/quality-lenses.sh lists the lens as `skip` for this
# task (docs/quality-programme-design.md § Lenses decide their own n/a); LENS_WHY is then its reason, and otherwise the reason it loads. The loader runs
# once, from the current directory like the topology check above, with the same --quality, the
# task file, and every file changed since HEAD in the task file's repo, tracked or untracked
# (phase_files), as the phase commit that scripts/commit-guard.sh's `lenses-delivered` check checks will hold them.
LENS_LIST="" LENS_LIST_READ=0 LENS_WHY=""
loader_skips() {
  local f out rc kind path why
  local -a files=()
  if [ "$LENS_LIST_READ" = 0 ]; then
    LENS_LIST_READ=1
    phase_files
    for f in "${PHASE_REL[@]+"${PHASE_REL[@]}"}"; do
      [ -n "$f" ] && files+=("$PHASE_ROOT/$f")
    done
    out=$(bash "$SCRIPT_DIR/quality-lenses.sh" ${QUALITY:+--quality "$QUALITY"} --task "$TASK" "${files[@]}" 2>&1 < /dev/null); rc=$?
    [ "$rc" -eq 0 ] || die "scripts/quality-lenses.sh could not list this $UNIT's lenses (exit $rc): $(printf '%s\n' "$out" | tail -n 1)"
    LENS_LIST=$(printf '%s\n' "$out" | tr -d '\r')
  fi
  LENS_WHY=""
  while IFS=$'\t' read -r kind path _ _ why; do
    [ "$path" = "$1" ] || continue
    LENS_WHY="${why// | / / }"
    [ "$kind" = skip ] && return 0
    return 1
  done <<< "$LENS_LIST"
  return 1
}

# insert <line> <0 before | 1 after> <file of lines>
insert_at() {
  local tmp; tmp=$(mktemp "${TMPDIR:-/tmp}/qe.XXXXXX") || die "cannot make a temp file"
  awk -v at="$1" -v after="$2" -v ins="$3" '
    function emit(   l) { while ((getline l < ins) > 0) print l; close(ins) }
    NR == at && after == 0 { emit() }
    { print }
    NR == at && after == 1 { emit() }
  ' "$TASK" > "$tmp" && cat "$tmp" > "$TASK"
  rm -f "$tmp"
}

# split_line <text after "- "> -> D_ID D_MODE D_CHK D_M D_THR D_R; returns 1 on fewer than six fields
split_line() {
  local rest="$1"
  local -a f=()
  for _ in 1 2 3 4 5; do
    [[ "$rest" == *" | "* ]] || return 1
    f+=("${rest%% | *}"); rest="${rest#* | }"
  done
  D_ID="${f[0]}" D_MODE="${f[1]}" D_CHK="${f[2]}" D_M="${f[3]}" D_THR="${f[4]}" D_R="$rest"
  return 0
}

# ======================================================================================
case "$ACTION" in
write)
  need_block
  [ "$HASQ" = 0 ] || fail_now "$PLACE already has evidence lines — the ledger is append-only; they are written once, at the Sparkle-files update"
  [ -n "$GATE" ] || fail_now "$PLACE has no phase_gate line — the lines go just above it (the block shape build's Sparkle-files update writes)"

  eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1); rc=$?
  if [ "$rc" -ne 0 ]; then
    printf '%s\n' "$eff"
    [ "$rc" -eq 1 ] && fail_now "the project's quality.md fails scripts/quality-topology-check.sh — fix it first"
    die "scripts/quality-topology-check.sh could not run (exit $rc)"
  fi

  LINES=() OFF=0
  while IFS=$'\t' read -r id mode src thr chk _ cad _; do
    [ -n "$id" ] || continue
    base="$mode"; reason=""
    if [[ "$mode" == n/a* ]]; then base=n/a; reason="${mode#n/a — }"; fi
    if [ "$src" != named ] && [ "$base" = off ]; then OFF=$((OFF + 1)); continue; fi
    first="${chk%%,*}"; [ "$chk" = - ] && first=none
    case "$base" in
      off) LINES+=("$id | off | $first | - | $thr | not covered — off in quality.md") ;;
      n/a) LINES+=("$id | n/a | $first | - | - | skipped — $reason") ;;
      *)
        # The effective cadence decides whether this is the time to read it (Phase 111). Only a
        # cadence whose reading is kept somewhere else is skipped here: nightly, weekly and release
        # readings live on the sparkle-readings branch, and the profile reads them there. Nothing
        # stores a per-pr or per-push reading yet, so those are read here, as per-phase ones are: a
        # `skipped` line would tell the profile the dimension did not apply.
        case "${cad:-per-phase}" in
          verify) C="$first" M=- R=pending ;;
          nightly|weekly|release) C="$first" M=- R="skipped — runs $cad, not per phase" ;;
          *)
            if ! measure "$id" "$thr" "$base"; then
              C="$first" M=- R="not covered — no per-phase reading is recorded for it yet"
            fi ;;
        esac
        if [ "$R" = pass ] && [[ "$C" == context/lenses/* ]] && loader_skips "$C"; then M=- R="skipped — $LENS_WHY"
        elif [ "$R" = pass ] && ! lens_given "$C"; then M=- R="not covered — lens not delivered to the agent"; fi
        LINES+=("$id | $base | $C | $M | $thr | $R") ;;
    esac
  done <<< "$eff"

  if [ "${#ERRS[@]}" -gt 0 ]; then
    for e in "${ERRS[@]}"; do printf 'FAIL  %s\n' "$e"; done
    fail_now "$PLACE holds a field that is not a reading (above); fix the field, then run this again. Nothing was written"
  fi

  # The changed source files diff-coverage's report did not list: left out of its reading and
  # named here, beside the lines, where the human reads the block (docs/quality-programme-design.md § Diff coverage per phase).
  NOTE=""
  [ -z "$DC_NOTE" ] || NOTE="quality_note: diff-coverage — not in the coverage report, so not counted: $DC_NOTE"
  ins=$(mktemp "${TMPDIR:-/tmp}/qe-ins.XXXXXX") || die "cannot make a temp file"
  ind=$(printf '%*s' "$GATE_IND" '')
  { printf '%s%s\n' "$ind" "$HEADER"
    for l in "${LINES[@]}"; do printf '%s  - %s\n' "$ind" "$l"; done
    printf '%squality_off_by_default: %s\n' "$ind" "$OFF"
    [ -z "$NOTE" ] || printf '%s%s\n' "$ind" "$NOTE"; } > "$ins"
  insert_at "$GATE" 0 "$ins"
  rm -f "$ins"
  printf 'quality-evidence: %s line(s) written to %s (%s other dimension(s) off by default)\n' "${#LINES[@]}" "$PLACE" "$OFF"
  exit 0
  ;;

guard)
  need_block
  [ "$HASQ" = 1 ] || fail_now "$PLACE has no evidence lines — write them first: quality-evidence.sh <task-file> <phase|->"
  if [ -z "$PI" ]; then
    printf 'quality-evidence: process-integrity is not listed in %s — nothing to fill\n' "$PLACE"; exit 0
  fi
  raw=$(sed -n "${PI}p" "$TASK" | tr -d '\r')
  prefix="${raw%%process-integrity | *}"
  split_line "${raw#"$prefix"}" || fail_now "the process-integrity line in $PLACE is not six fields: '$raw'"
  case "$D_MODE" in
    off|n/a) printf 'quality-evidence: process-integrity is %s in %s — nothing to fill\n' "$D_MODE" "$PLACE"; exit 0 ;;
  esac
  [ "$D_R" = pending ] || fail_now "process-integrity in $PLACE is not pending (it reads '$D_R') — it is filled once"
  if [ "$GEXIT" = 0 ]; then M=yes; else M=no; fi
  if [ "$M" = "$D_THR" ]; then R=pass; else R=fail; fi
  ins=$(mktemp "${TMPDIR:-/tmp}/qe-ins.XXXXXX") || die "cannot make a temp file"
  printf '%s%s | %s | %s | %s | %s | %s\n' "$prefix" "$D_ID" "$D_MODE" "$D_CHK" "$M" "$D_THR" "$R" > "$ins"
  tmp=$(mktemp "${TMPDIR:-/tmp}/qe.XXXXXX") || die "cannot make a temp file"
  awk -v at="$PI" -v ins="$ins" 'NR == at { getline l < ins; print l; next } { print }' "$TASK" > "$tmp" && cat "$tmp" > "$TASK"
  rm -f "$tmp" "$ins"
  printf 'quality-evidence: process-integrity in %s filled: %s (scripts/commit-guard.sh exit %s)\n' "$PLACE" "$R" "$GEXIT"
  exit 0
  ;;

verify)
  # Every `pending` line of a dimension that has a reading to take at verify, in any Trust Ledger
  # block: a phase's, or the task's. Latency is the one today. process-integrity also reads
  # pending, and is filled by --guard-exit at the phase gate, so it is not listed here and not touched.
  VERIFY_READERS=" latency "
  AT=() DIMS=()
  while IFS=$'\t' read -r n id; do
    [ -n "$n" ] || continue
    AT+=("$n"$'\t'"$id"); case " ${DIMS[*]-} " in *" $id "*) ;; *) DIMS+=("$id") ;; esac
  done < <(awk -v ok="$VERIFY_READERS" '
    { sub(/\r$/, "") }
    /^## / { sec = $0; sub(/^## +/, "", sec); sub(/[[:space:]]+$/, "", sec); next }
    sec != "Trust Ledger" { next }
    /^[[:space:]]*-[[:space:]]+[a-z0-9-]+[[:space:]]+\|.*\|[[:space:]]*pending[[:space:]]*$/ {
      id = $0; sub(/^[[:space:]]*-[[:space:]]+/, "", id); sub(/[[:space:]]+\|.*$/, "", id)
      if (index(ok, " " id " ")) print NR "\t" id
    }
  ' "$TASK")
  if [ "${#AT[@]}" -eq 0 ]; then
    printf 'quality-evidence: no pending line of a dimension read at verify in %s — nothing to fill\n' "$TASK"; exit 0
  fi
  slug=$(basename "$TASK" .md)
  root=$(git -C "$(cd "$(dirname "$TASK")" && pwd)" rev-parse --show-toplevel 2>/dev/null) || root=""
  rep="$root/.sparkle/e2e/e2e-$slug.md"

  # A run's run directory is read only when it is this task's run: the verify report the task's
  # verify wrote names its run (templates/e2e-report-template.md, **Run ID**), and a directory
  # from another task's run, or an earlier one, is refused. Nothing is written.
  if [ -n "$WHERE" ]; then
    [ -n "$root" ] || fail_now "the task file is not in a git repository, so the run directory cannot be tied to its verify report"
    rid=""
    [ -f "$rep" ] && rid=$(tr -d '\r' < "$rep" | sed -n 's/^\*\*Run ID\*\*:[[:space:]]*\([^[:space:]]*\).*$/\1/p' | head -n 1)
    [ -n "$rid" ] || fail_now "the verify report (.sparkle/e2e/e2e-$slug.md) is missing or records no Run ID, so '$WHERE' cannot be tied to this task's run"
    [ "$rid" = "$(basename "${WHERE%/}")" ] \
      || fail_now "'$WHERE' is not the run this task's verify report records (Run ID $rid): another task's run, or an earlier run, fills nothing"
  fi

  # vitals_half -- the UI half: sets VM (the share of Core Web Vitals good), VNC (not covered, why)
  # or VSK (skipped, why). With a run directory, scripts/web-vitals.sh reads the run's own files,
  # so the number is computed by a script here too, and copied by no model.
  vitals_half() {
    local out rc last v
    VM="" VNC="" VSK=""
    if [ -n "$WHERE" ]; then
      out=$(bash "$SCRIPT_DIR/web-vitals.sh" "$WHERE" 2>&1 < /dev/null); rc=$?
      last=$(printf '%s\n' "$out" | tr -d '\r' | grep . | tail -n 1)
      case "$rc:$last" in
        "1:web-vitals: not covered — "?*) VNC="${last#web-vitals: not covered — }" ;;
        *)
          v=$(printf '%s\n' "$last" | sed -n 's/^web-vitals: \([01]\.[0-9][0-9]\) — .*$/\1/p')
          if [ "$rc" -ne 0 ] || [ -z "$v" ]; then VNC="scripts/web-vitals.sh could not run (exit $rc): ${last:-no output}"
          else VM="$v"; fi ;;
      esac
    elif [ -z "$root" ]; then VNC="the task file is not in a git repository"
    elif why=$(bash "$SCRIPT_DIR/step-dropped.sh" "$root" "$slug" verify 2>/dev/null < /dev/null); then
      VSK="verify dropped: $(printf '%s' "$why" | tr -d '\r' | head -n 1)"
    else
      # Which mode ran is the verify report's **Mode** line (templates/e2e-report-template.md): only
      # an entry-point run is a skip. A browser run owes a reading, so leaving its directory out,
      # or a report that says neither, is not covered.
      local vmode=""
      [ -f "$rep" ] && vmode=$(tr -d '\r' < "$rep" | sed -n 's/^\*\*Mode\*\*:[[:space:]]*\([a-z-]*\)[[:space:]]*$/\1/p' | head -n 1)
      case "$vmode" in
        entry-point) VSK="/sparkle:verify ran the entry point, not a browser run: no page to read Core Web Vitals from" ;;
        browser) VNC="the verify report (.sparkle/e2e/e2e-$slug.md) is a browser run, but no run directory was given" ;;
        *) VNC="no verify report (.sparkle/e2e/e2e-$slug.md) says which mode ran, and no run directory was given" ;;
      esac
    fi
  }

  # verify_latency -- sets C, M and R for latency (R empty when M is a reading). Two halves:
  # the Apdex score of the run verify made (scripts/latency-apdex.sh --verify --read) for a task
  # that changed an API, and the Core Web Vitals of the run for one that changed a UI file. A
  # task that owes both is read by the lower of the two; a half it owes and has not got makes the
  # line not covered, and a half it does not owe is not looked for (a run's reading is still used
  # when there is one).
  verify_latency() {
    local out rc last surf api=0 ui=0 am="" anc="" ask="" nc="" chk="" why
    C=scripts/latency-apdex.sh M=- R=""
    if [ -z "$root" ]; then R="not covered — the task file is not in a git repository"; return 0; fi
    out=$(bash "$SCRIPT_DIR/latency-apdex.sh" --verify --read ${QUALITY:+--quality "$QUALITY"} --task "$TASK" "$root" 2>&1 < /dev/null); rc=$?
    out=$(printf '%s\n' "$out" | tr -d '\r')
    last=$(printf '%s\n' "$out" | grep . | tail -n 1)
    surf=$(printf '%s\n' "$out" | sed -n 's/^surface: //p' | head -n 1)
    case "$surf" in
      api) api=1 ;;
      ui) ui=1 ;;
      "api, ui") api=1 ui=1 ;;
      none) ;;
      *)
        # No surface line: it stopped before it could tell (latency is off, no base to diff).
        # A line is pending only because latency was on when build wrote it, so "off" here means
        # this run read another quality.md (run from outside the task's checkout, or none given):
        # that is a reading not taken, never a skip.
        case "$rc:$last" in
          "0:latency: skipped — latency is "?*) R="not covered — build wrote this line pending, but ${last#latency: skipped — } here: run this from the task's checkout, or pass --quality" ;;
          "0:latency: skipped — "?*) R="skipped — ${last#latency: skipped — }" ;;
          "1:latency: not covered — "?*) R="not covered — ${last#latency: not covered — }" ;;
          *) R="not covered — scripts/latency-apdex.sh could not run (exit $rc): ${last:-no output}" ;;
        esac
        return 0 ;;
    esac
    if [ "$api" = 1 ]; then
      case "$rc:$last" in
        "1:latency: not covered — "?*) anc="${last#latency: not covered — }" ;;
        *)
          am=$(printf '%s\n' "$last" | sed -n 's/^latency: \([01]\.[0-9][0-9]\) \[.*$/\1/p')
          if [ "$rc" -ne 0 ] || [ -z "$am" ]; then anc="scripts/latency-apdex.sh could not run (exit $rc): ${last:-no output}"; am=""; fi ;;
      esac
      # No run on record because Scout's approved graph dropped verify: a skip with its reason, as
      # for the UI half. A task whose verify was not dropped and left no run is still not covered.
      if [[ "$anc" == "no latency run is recorded"* ]] \
         && why=$(bash "$SCRIPT_DIR/step-dropped.sh" "$root" "$slug" verify 2>/dev/null < /dev/null); then
        ask="verify dropped: $(printf '%s' "$why" | tr -d '\r' | head -n 1)"; anc=""
      fi
    elif [ "$ui" = 0 ]; then
      ask="${last#latency: skipped — }"
    fi
    vitals_half
    [ "$ui" = 1 ] || VNC=""   # a run's failure is nobody's debt when the task changed no UI file
    [ "$api" = 0 ] || chk="scripts/latency-apdex.sh"
    if [ "$ui" = 1 ] || [ -n "$VM" ]; then chk="${chk:+$chk, }scripts/web-vitals.sh"; fi
    [ -z "$chk" ] || C="$chk"
    [ "$ui" = 1 ] || [ -n "$VM" ] || VSK=""
    nc="$anc"; [ -z "$VNC" ] || nc="${nc:+$nc; }$VNC"
    if [ -n "$nc" ]; then R="not covered — $nc"
    elif [ -n "$am" ] || [ -n "$VM" ]; then
      M=$(awk -v a="$am" -v b="$VM" 'BEGIN { if (a == "") print b; else if (b == "") print a; else print ((a + 0 <= b + 0) ? a : b) }')
    else R="skipped — ${VSK:-$ask}"; fi
  }

  # The lines, dimension by dimension.
  ins=$(mktemp "${TMPDIR:-/tmp}/qe-ins.XXXXXX") || die "cannot make a temp file"
  : > "$ins"
  for dim in "${DIMS[@]}"; do
    case "$dim" in latency) verify_latency ;; esac
    cnt=0 filled=""
    for ent in "${AT[@]}"; do
      n="${ent%%$'\t'*}"; id="${ent#*$'\t'}"
      [ "$id" = "$dim" ] || continue
      raw=$(sed -n "${n}p" "$TASK" | tr -d '\r')
      prefix="${raw%%"$dim | "*}"
      split_line "${raw#"$prefix"}" || { rm -f "$ins"; fail_now "the $dim line at line $n of $TASK is not six fields: '$raw'"; }
      r="$R"
      if [ -z "$r" ]; then
        # Higher is better: Apdex and the share of Core Web Vitals good are both ratios.
        if awk -v m="$M" -v t="$D_THR" 'BEGIN { exit (m + 0 < t + 0) }'; then r=pass; else r=fail; fi
      fi
      printf '%s\t%s%s | %s | %s | %s | %s | %s\n' "$n" "$prefix" "$D_ID" "$D_MODE" "$C" "$M" "$D_THR" "$r" >> "$ins"
      filled="$r"; cnt=$((cnt + 1))
    done
    printf 'quality-evidence: %s pending %s line(s) filled: %s (%s)\n' "$cnt" "$dim" "$filled" "$C"
  done
  tmp=$(mktemp "${TMPDIR:-/tmp}/qe.XXXXXX") || die "cannot make a temp file"
  awk -v ins="$ins" 'BEGIN { while ((getline l < ins) > 0) { i = index(l, "\t"); rep[substr(l, 1, i - 1) + 0] = substr(l, i + 1) } }
    (NR in rep) { print rep[NR]; next } { print }' "$TASK" > "$tmp" && cat "$tmp" > "$TASK"
  rm -f "$tmp" "$ins"
  exit 0
  ;;
esac

# ======================================================================================
# --render
# shellcheck source=lib/taxonomy-sets.sh
. "$SCRIPT_DIR/lib/taxonomy-sets.sh"
taxonomy_load_quality "$TAXONOMY" "quality-evidence" || exit 2

# The evidence-line reader is shared with scripts/quality-profile.sh (docs/quality-programme-design.md § The sparkle profile, first part).
RENDER_AWK="$SCRIPT_DIR/lib/evidence-lines.awk"

FAILS=()
declare -A SEEN=() STR=() MODE_L=() CHK_L=() NC=() NC_PH=()
IDS=() PHASES=() NCKEYS=()
OFFN="" ACTIVE=0
where_of() { if [ "$1" = - ]; then printf 'the task'; else printf 'phase %s' "$1"; fi; }
while IFS=$'\t' read -r kind ph rest; do
  case "$kind" in
    O) OFFN="$rest"; continue ;;
    Q) ;;
    *) continue ;;
  esac
  w=$(where_of "$ph")
  if ! split_line "$rest"; then
    FAILS+=("shape     $w: '$rest' — expected six fields: dimension | mode | checker | measured | threshold | result"); continue
  fi
  ok=1
  taxonomy_in_list "$D_ID" QUALITY_IDS || { FAILS+=("id        $w: unknown dimension '$D_ID' — the ids are taxonomy://QUALITY_DIMENSIONS"); ok=0; }
  case "$D_MODE" in enforce|advise|off|n/a) ;; *) FAILS+=("mode      $w: $D_ID: unknown mode '$D_MODE' — expected enforce, advise, off or n/a"); ok=0 ;; esac
  case "$D_R" in
    pass|fail|pending) ;;
    "skipped — "?*|"not covered — "?*) ;;
    *) FAILS+=("result    $w: $D_ID: result '$D_R' — expected pass, fail, pending, 'skipped — <reason>' or 'not covered — <reason>'"); ok=0 ;;
  esac
  if [ -n "${SEEN[$ph:$D_ID]+x}" ]; then FAILS+=("once      $w: $D_ID appears twice"); ok=0; fi
  SEEN[$ph:$D_ID]=1
  [ "$ok" = 1 ] || continue

  [ -n "${STR[$D_ID]+x}" ] || { IDS+=("$D_ID"); STR[$D_ID]=""; }
  case " ${PHASES[*]-} " in *" $ph "*) ;; *) PHASES+=("$ph") ;; esac
  MODE_L[$D_ID]="$D_MODE"; CHK_L[$D_ID]="$D_CHK"
  case "$D_MODE" in enforce|advise) ACTIVE=1 ;; esac
  case "$D_R" in
    pass|fail) s="$D_M vs $D_THR: $D_R" ;;
    *) s="$D_R" ;;
  esac
  STR[$D_ID]+="${ph}"$'\x1f'"${s}"$'\x1e'
  reason=""
  case "$D_R" in
    "not covered — "*) reason="${D_R#not covered — }" ;;
    pending)
      # process-integrity waits for the commit guard (the phase gate); any other pending line is a
      # verify-cadence dimension, owed by /sparkle:verify's capture (quality-evidence.sh --verify).
      if [ "$D_ID" = process-integrity ]; then reason="still pending: never filled from the commit guard"
      else reason="still pending: never filled at /sparkle:verify"; fi ;;
  esac
  if [ -n "$reason" ]; then
    k="$D_ID"$'\x1f'"$reason"
    [ -n "${NC[$k]+x}" ] || { NCKEYS+=("$k"); NC[$k]=1; NC_PH[$k]=""; }
    [ "$ph" = - ] || NC_PH[$k]+="${NC_PH[$k]:+, }phase $ph"
  fi
done < <(awk -f "$RENDER_AWK" "$TASK")

if [ "${#FAILS[@]}" -gt 0 ]; then
  for m in "${FAILS[@]}"; do printf 'FAIL  %s\n' "$m"; done
  printf '\nVERDICT: FAIL (%s problem(s)) in %s\n' "${#FAILS[@]}" "$TASK"
  exit 1
fi

printf 'QUALITY BULLET\n'
if [ "${#IDS[@]}" -eq 0 ]; then
  printf -- '- **Quality** — no evidence lines in this task file.\n'
  printf 'NOT COVERED\n'
  printf -- '- No quality dimension was checked for this task: the task file has no evidence lines (scripts/quality-evidence.sh did not run, or the task predates it).\n'
  exit 0
fi

# did_not_apply <dimension> <result> -- success when the result is a skip because the dimension
# did not apply to this change, so the bullet may fold it into one line that still names it. A skip
# with another cause keeps its own line: a step Scout dropped (`<step> dropped: <why>`), a
# dimension read on a schedule (`runs <cadence>, not per phase`), and test-effectiveness, whose
# only skip is the adversarial step saying it did not run. A result this does not recognise stays
# a line.
did_not_apply() {
  case "$2" in
    "skipped — runs "*|*" dropped: "*) return 1 ;;
    "skipped — "?*) ;;
    *) return 1 ;;
  esac
  [ "$1" != test-effectiveness ]
}

np="${#PHASES[@]}"
if [ "$np" -eq 1 ] && [ "${PHASES[0]}" = - ]; then scope="a task that drops spec"; else scope="$np phase(s)"; fi
printf -- '- **Quality** — %s dimension(s), %s, from each phase'"'"'s evidence lines (`scripts/quality-evidence.sh`):\n' "${#IDS[@]}" "$scope"
MISSING=() FOLD=()
for id in "${IDS[@]}"; do
  case "${MODE_L[$id]}" in advise) label="advise, does not block" ;; *) label="${MODE_L[$id]}" ;; esac
  IFS=$'\x1e' read -ra parts <<< "${STR[$id]}"
  first="" same=1 joined="" nparts=0 allna=1
  for p in "${parts[@]}"; do
    [ -n "$p" ] || continue
    nparts=$((nparts + 1))
    pph="${p%%$'\x1f'*}" ps="${p#*$'\x1f'}"
    did_not_apply "$id" "$ps" || allna=0
    if [ -z "$first" ]; then first="$ps"; elif [ "$ps" != "$first" ]; then same=0; fi
    joined+="${joined:+; }$(where_of "$pph"): $ps"
  done
  # "every phase" only when the dimension has a line in every phase of the task, not just in
  # every phase it appears in; a phase with lines but none for it is Not covered (BUG-159).
  if [ "$same" = 1 ] && [ "$nparts" -eq "$np" ]; then
    out="$first"; [ "$np" -gt 1 ] && out+=", every phase"
  else out="$joined"; fi
  # A dimension that did not apply in every phase folds into one line below. One that applied
  # in any phase, or has no line in some phase, keeps its own line.
  if [ "$allna" = 1 ] && [ "$nparts" -eq "$np" ]; then FOLD+=("\`$id\`"); continue; fi
  miss=""
  for ph in "${PHASES[@]}"; do
    [ -n "${SEEN[$ph:$id]+x}" ] || miss+="${miss:+, }$(where_of "$ph")"
  done
  [ -z "$miss" ] || MISSING+=("- \`$id\` — no evidence line in $miss.")
  printf '  - `%s` (%s) — %s — %s\n' "$id" "$label" "${CHK_L[$id]}" "$out"
done

if [ "${#FOLD[@]}" -gt 0 ]; then
  fold_list=""
  for f in "${FOLD[@]}"; do fold_list+="${fold_list:+, }$f"; done
  printf '  - %s did not apply to this change: %s\n' "${#FOLD[@]}" "$fold_list"
fi

printf 'NOT COVERED\n'
[ "$ACTIVE" = 1 ] || printf -- '- No quality dimension was checked for this task: every dimension listed is off or n/a in quality.md.\n'
for k in "${NCKEYS[@]+"${NCKEYS[@]}"}"; do
  [ -n "$k" ] || continue
  id="${k%%$'\x1f'*}" reason="${k#*$'\x1f'}"
  if [ -n "${NC_PH[$k]}" ]; then printf -- '- `%s` — %s (%s).\n' "$id" "$reason" "${NC_PH[$k]}"
  else printf -- '- `%s` — %s.\n' "$id" "$reason"; fi
done
for m in "${MISSING[@]+"${MISSING[@]}"}"; do printf '%s\n' "$m"; done
if [[ "$OFFN" =~ ^[0-9]+$ ]] && [ "$OFFN" -gt 0 ]; then
  printf -- '- %s other dimensions — off by default, not named in quality.md.\n' "$OFFN"
fi
exit 0
