#!/usr/bin/env bash
# The CI a project's quality topology asks for: generated, then checked (ROADMAP.md Phase 87,
# Wave 3b item 1a; docs/quality-programme-design.md § The CI generator and § The generated CI, first part).
#
# It writes .github/workflows/sparkle-quality-per-pr.yml from the effective topology, which
# scripts/quality-topology-check.sh --effective gives (the project's .sparkle/quality.md over
# context/quality-registry.yaml's defaults). The file is generated, never a template a human
# fills in: regenerate it, never hand-edit it. It holds no check logic of its own.
#
# What the file holds:
#   - A header naming this script and the source, the sha256 of the effective topology
#     (topology-sha256), and the sha256 of every line after the header (body-sha256).
#   - One job, project-checks, on pull_request. It runs what /sparkle:build's verifier runs: the
#     project's own test, build and lint commands, given below. A category with no command
#     reads `n/a`, as the verifier marks it. So a project with no quality.md gets one per-pr job
#     running today's checks, and nothing else. The commands are the ones .sparkle/profile.md
#     § Commands records in the working tree, read by lib/profile.sh: Full Suite is the tests,
#     Build the build, Lint then Type Check the lint (a category with none reads `n/a`). Before
#     them it runs the project's install, which the verifier never needs (the developer's machine is set
#     up): the Install block of the same section (docs/quality-programme-design.md § One recorded install). The scheduled file's
#     scripts/recorded-install.sh reads the same block when it runs, so the two install the same
#     thing; the `install` check fails the per-pr file once the block changes, and recorded-install.sh refuses to
#     run while they differ.
#   - When interoperability or api-compatibility is enforce or advise (ROADMAP.md Phase 91,
#     docs/quality-programme-design.md § API design conformance), project-checks also runs the API checks the verifier runs, from tools the project does
#     not need Sparkle for: Spectral over the OpenAPI documents with the project's .spectral.yaml
#     (api-spec-lint), and oasdiff's breaking changes against the base branch (api-breaking).
#     The documents and the ruleset are found when the file is written (the `api` check re-checks them);
#     a dimension with no document or no ruleset gets an `n/a`-style "not covered" comment
#     instead of a step. advise adds `continue-on-error: true`: GitHub reports the step and the
#     job still passes (https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax).
#   - Every dimension whose effective mode is enforce or advise and whose effective cadence is
#     not per-phase or verify (verify is /sparkle:verify's, on the running app, and its reading
#     lives in the task file: no workflow runs it), and that no scheduled file below runs, listed
#     as "not covered" with each
#     checker the registry names for it. Most checkers cannot run in CI: a script needs
#     arguments from a task or a phase, and an agent or a lens needs a model. The file says so,
#     rather than running a check that is not real.
#   - A second job, sparkle-verdict (docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step): does the project sparkle? It checks the project out
#     with full history, fails by name when the SPARKLE_TOKEN repository secret is not set,
#     checks Sparkle out a second time (marc-gardiner/sparkle, private) at the tag of the version
#     running this script, v<plugin.json version>, with that secret as its token, and runs
#     scripts/quality-ci-verdict.sh from there: the pull request's task file, then
#     scripts/quality-profile.sh --verdict over the metadata branch. The branch is read when the
#     file is generated, from .sparkle/sparkle-config.md in the working tree (ignite generates
#     before its init commit), and written into the step. The step passes --as-of, the UTC date
#     the runner reads when the step starts, so the profile judges scheduled readings against the
#     run's own date, never a clock inside a script (docs/quality-programme-design.md § Scheduled readings get a home).
#
# The scheduled files (Wave 3b item 1b, docs/quality-programme-design.md § Scheduled readings get a home). For each of nightly and weekly, when an enforce
# or advise dimension at that effective cadence has a script that reads it on a schedule (the
# table in scheduled_runner below; today scripts/dependency-audit.sh, for supply-chain and
# tech-debt-freshness, and scripts/flake-scan.sh, for flake-detection, docs/quality-programme-design.md § Flake detection, nightly),
# sparkle-quality-<cadence>.yml: on a cron schedule and by hand, two jobs. `readings` (contents:
# read, its project checkout keeps no credentials) checks the project out into project/, Sparkle
# at the same pin, runs each script (the ones that run the project's code, today flake-scan.sh,
# after scripts/recorded-install.sh) and uploads their output as an artifact. `record`
# (contents: write, issues: write) runs no project code: it downloads the artifact, runs
# scripts/readings-record.sh, which appends the run's readings to the sparkle-readings branch
# and pushes it, then scripts/scheduled-issues.sh, which opens one GitHub issue per failing
# dimension, comments on it while it fails and closes it when it passes (docs/quality-programme-design.md § A failed scheduled run opens an issue). The split keeps
# the write token out of reach of the project's install scripts and tests. Every action is
# pinned to a commit SHA (scripts/lib/pins.sh; the `pins` check). A scheduled file no dimension needs any
# more is removed when the script runs.
#
# The weekly mutation sweep (ROADMAP.md Phase 87 Wave 4, docs/quality-programme-design.md § The weekly mutation sweep). test-effectiveness is per-phase
# (build's adversarial check checks it), and its registry entry has one cadence, so no cadence decides this:
# when test-effectiveness is enforce or advise at its per-phase cadence and the project keeps
# the sweep's config, .sparkle/mutation.md in the working tree, the weekly file also runs
# scripts/mutation-sweep.sh on one suspect module (after scripts/recorded-install.sh, since it
# runs the tests), uploads its score report as a CI artifact (actions/upload-artifact,
# https://github.com/actions/upload-artifact), and records its line, which is always advise:
# never a standing gate. Add or remove the config and run this script again (the `files` check).
#
# The nightly eval run (ROADMAP.md Phase 111). output-accuracy-evals and grounding are per-phase:
# build's verifier runs the cases tagged `phase`. When either is enforce or advise at its per-phase
# cadence, the nightly file also runs scripts/eval-nightly.sh, the full set of cases (after
# scripts/recorded-install.sh, since the project's command runs its code), then records its
# lines with the dimension's own mode, and an issue opens when one fails. The profile still reads
# the per-phase line in the task file; the nightly reading is the full run's, kept on
# sparkle-readings. With a cadence override none is taken, as the sweep's.
#
# Usage:
#   quality-ci.sh [--quality <quality.md>] [--out <dir>]
#       From the project root (it reads .sparkle/sparkle-config.md's metadata_branch). Write <dir>/sparkle-quality-per-pr.yml (default .github/workflows, from the current
#       directory). At least one of Full Suite, Build, Lint and Type Check must be recorded in
#       .sparkle/profile.md § Commands: a job with nothing to run would be an empty check. None
#       of the commands is a flag: all are read from the profile (above). A quality.md that
#       fails its own check writes nothing.
#   quality-ci.sh --check [--quality <quality.md>] [--out <dir>]
#       The Tier 0 validator, over the files in <dir>.
#   quality-ci.sh --summary [--quality <quality.md>]
#       Writes nothing. Prints, one line each, what the files the first form writes would run
#       and what fails a pull request: each command of project-checks, the API steps, every
#       enforced dimension the verdict gates and the advised ones it only shows (each with the
#       registry's `asks:`), the dimensions not covered in CI, and what each scheduled file
#       reads. Ignite shows it before it asks to write the workflow, so the question names what
#       it would check. Exit 0, or 1 and 2 as the first form.
#
# ERROR checks (--check; any one fails it, all are reported in one run):
#   files         sparkle-quality-per-pr.yml exists, each scheduled file the topology asks for
#                 exists, and no other sparkle-quality-*.yml does
#   header        the file starts with the generated header, and carries topology-sha256 and
#                 body-sha256 lines
#   edited        the body still hashes to body-sha256: nobody edited it by hand
#   stale         topology-sha256 is the current effective topology's: it changed since
#   unknown       every checker the file names is one the registry lists
#   missing       every enforce or advise dimension at a CI cadence is in the file, with
#                 every checker the registry names for it
#   job           the project-checks job is there and runs at least one command
#   verdict       the sparkle-verdict job is there: a full-history checkout, the secret checked
#                 before it is used, Sparkle checked out from marc-gardiner/sparkle with the
#                 secret as its token, and the verdict run on the metadata branch that
#                 .sparkle/sparkle-config.md names today
#   pin           the job pins Sparkle at v<this Sparkle's version>: a file written by an older
#                 Sparkle runs that older Sparkle's verdict
#   api           the project-checks job lints and compares the OpenAPI documents in the working
#                 tree today, with the ruleset there today, as interoperability's and
#                 api-compatibility's modes ask (docs/quality-programme-design.md § API design conformance): a document added, moved or deleted since
#                 the file was written is caught here
#   scheduled     each scheduled file has the generated header (the `header` check), is unedited (the `edited` check) and
#                 current (the `stale` check), and its body is byte for byte what this Sparkle generates for
#                 this topology now: the same dimensions, scripts, schedule, permissions, record
#                 step, issue step and pin (a different pin is reported as the `pin` check). Nothing in it
#                 comes from the project's commands, so the whole body can be compared, not
#                 only its parts
#   install       the project-checks job's install step is the Install block .sparkle/profile.md
#                 records in the working tree today, or there is none and nothing is recorded:
#                 the scheduled file reads that block when it runs, so a stale per-pr file would
#                 install something else
#   pins          every `uses:` line in a generated file names its action by a full commit SHA,
#                 never a tag, which can be moved to other code after it was reviewed
#
# Both modes need the metadata branch and this Sparkle's version; without either they exit 2.
# Line endings: the file is written LF; a CRLF checkout is read with the CRs taken off.
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = PASS (or the file written), 1 = FAIL, 2 = usage/error.

set -uo pipefail

die() { printf 'quality-ci: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
FILE_NAME="sparkle-quality-per-pr.yml"
MARKER="# Generated by Sparkle's scripts/quality-ci.sh. Do not edit this file by hand."
# Where the verdict job gets Sparkle from (docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step): this repository, at the tag of this version,
# read with this secret, into this folder of the runner's workspace.
SPARKLE_REPO="marc-gardiner/sparkle"
SECRET_NAME="SPARKLE_TOKEN"
PLUGIN_DIR=".sparkle-plugin"

# shellcheck source=lib/api-spec.sh
. "$SCRIPT_DIR/lib/api-spec.sh"
# shellcheck source=lib/pins.sh
. "$SCRIPT_DIR/lib/pins.sh"
# shellcheck source=lib/metadata-branch.sh
. "$SCRIPT_DIR/lib/metadata-branch.sh"
# shellcheck source=lib/profile.sh
. "$SCRIPT_DIR/lib/profile.sh"

# metadata_branch -- the project's metadata branch: `metadata_branch:` in the working tree's
# .sparkle/sparkle-config.md, read by lib/metadata-branch.sh's mb_config_key, when it is a
# plain branch name. The working tree, not HEAD: /sparkle:ignite generates the file before its
# init commit, and the generator reads quality.md from the working tree too. Exits 1 when there
# is none. The one place this script reads the branch.
metadata_branch() {
  local mb
  [ -f .sparkle/sparkle-config.md ] || return 1
  mb=$(mb_config_key metadata_branch < .sparkle/sparkle-config.md)
  case "$mb" in ""|-*|*[!A-Za-z0-9._/-]*) return 1 ;; esac
  printf '%s\n' "$mb"
}

# sha256 <stdin> -- the hex digest, from whichever tool this host has (as glossary-hash.sh).
if command -v sha256sum >/dev/null 2>&1; then
  sha256() { sha256sum | cut -d' ' -f1; }
elif command -v shasum >/dev/null 2>&1; then
  sha256() { shasum -a 256 | cut -d' ' -f1; }
elif command -v openssl >/dev/null 2>&1; then
  sha256() { openssl dgst -sha256 -r | cut -d' ' -f1; }
else
  die "no sha256 tool found (tried sha256sum, shasum, openssl)"
fi

CHECK=0 SUMMARY=0 QUALITY="" OUT=".github/workflows"
while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1; shift ;;
    --summary) SUMMARY=1; shift ;;
    --quality|--out)
      [ $# -ge 2 ] && [ -n "$2" ] || die "$1 takes a path"
      if [ "$1" = --quality ]; then QUALITY="$2"; else OUT="$2"; fi
      shift 2 ;;
    -*) die "unknown flag '$1' — this script takes --check, --summary, --quality and --out, and has no override flags (the commands are read from .sparkle/profile.md)" ;;
    *) die "unexpected argument '$1'" ;;
  esac
done
[ -z "$QUALITY" ] || [ -f "$QUALITY" ] || die "not found: $QUALITY"
[ "$CHECK$SUMMARY" != 11 ] || die "--check and --summary are two different questions; ask one"

# The pin: v<this Sparkle's version>, from its own plugin.json.
VERSION=$(tr -d '\r' < "$SCRIPT_DIR/../.claude-plugin/plugin.json" 2>/dev/null \
  | sed -n 's/^[[:space:]]*"version":[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] \
  || die "cannot read this Sparkle's version from .claude-plugin/plugin.json (read '$VERSION'), so there is no release tag to pin"
PIN="v$VERSION"
MB=$(metadata_branch) \
  || die "no metadata_branch in .sparkle/sparkle-config.md (or not a plain branch name) — the verdict job reads that branch; run from the project root"
# The project's commands (docs/quality-programme-design.md § One recorded install), from .sparkle/profile.md in the working tree, as quality.md and
# the metadata branch are: the install, and the three categories the verifier names. A category
# with no command stays unset and reads n/a.
INSTALL_CMD=$(profile_command .sparkle/profile.md Install)
declare -A CMD
CMD_SUITE=$(profile_command .sparkle/profile.md "Full Suite")
CMD_BUILD=$(profile_command .sparkle/profile.md Build)
CMD_LINT=$(profile_command .sparkle/profile.md Lint; profile_command .sparkle/profile.md "Type Check")
NCMD=0
[ -z "$CMD_SUITE" ] || { CMD[test]="$CMD_SUITE"; NCMD=$((NCMD + 1)); }
[ -z "$CMD_BUILD" ] || { CMD[build]="$CMD_BUILD"; NCMD=$((NCMD + 1)); }
[ -z "$CMD_LINT" ] || { CMD[lint]="$CMD_LINT"; NCMD=$((NCMD + 1)); }
if [ "$CHECK" = 0 ] && [ "$NCMD" = 0 ]; then
  die "no Full Suite, Build, Lint or Type Check command in .sparkle/profile.md § Commands: the job runs the project's own checks, and with none it would check nothing"
fi

# --- the effective topology ------------------------------------------------------

# --ci-rows: every rule but the `scheduled` check, which asks for the scheduled files this script writes (docs/quality-programme-design.md § Scheduled readings get a home).
eff=$(bash "$TOPO" --ci-rows ${QUALITY:+"$QUALITY"} 2>&1); rc=$?
if [ "$rc" = 2 ]; then die "scripts/quality-topology-check.sh could not run: $eff"; fi
if [ "$rc" != 0 ]; then
  printf '%s\n' "$eff"
  printf '\nquality-ci: the topology fails its own check; fix it first (nothing written)\n'
  exit 1
fi
TOPO_HASH=$(printf '%s\n' "$eff" | sha256)
SOURCE="the registry defaults (no .sparkle/quality.md)"
if [ -n "$QUALITY" ]; then SOURCE="$QUALITY"
elif [ -f .sparkle/quality.md ]; then SOURCE=".sparkle/quality.md"
fi

# --- scheduled readings (Wave 3b item 1b, docs/quality-programme-design.md § Scheduled readings get a home) ------------------------------------
# Kept in this one section, apart from the per-pr file's code: the per-pr file only stops
# listing a dimension a scheduled file runs (sched_take, in the loop below).

READINGS_RECORD="scripts/readings-record.sh"
SCHEDULED_ISSUES="scripts/scheduled-issues.sh"
SWEEP="scripts/mutation-sweep.sh"
SWEEP_CONFIG=".sparkle/mutation.md"
EVAL_NIGHTLY="scripts/eval-nightly.sh"
SCHED_CADENCES=(nightly weekly)

# scheduled_runner <id> -- the script that reads <id> on a schedule, or nothing. The one table
# of what can run unattended: a script that needs no task and no phase. A dimension it does not
# name stays "not covered" in the per-pr file. flake-scan.sh reads the Full Suite command from
# the checkout's own .sparkle/profile.md when it runs, so nothing in the scheduled file comes
# from the project's commands and the `scheduled` check can still compare the whole body (docs/quality-programme-design.md § Flake detection, nightly).
scheduled_runner() {
  case "$1" in
    supply-chain|tech-debt-freshness) printf 'scripts/dependency-audit.sh\n' ;;
    flake-detection) printf 'scripts/flake-scan.sh\n' ;;
  esac
}

# runner_setup <script> -- the steps a runner needs before its script runs (none for most).
# dependency-audit.sh needs OSV-Scanner 2; the module path's /v2 pins the major version, which
# the script checks again.
runner_setup() {
  case "$1" in
    scripts/dependency-audit.sh)
      printf '      - uses: %s\n        with:\n          go-version: stable\n' "$PIN_SETUP_GO"
      printf '      - name: Install OSV-Scanner v2\n        run: go install %s\n' "$OSV_SCANNER_MOD" ;;
  esac
}

# runner_path <script> -- a line the run step needs first, or nothing.
# shellcheck disable=SC2016  # written into the workflow, expanded on the runner
runner_path() {
  case "$1" in
    scripts/dependency-audit.sh) printf '          export PATH="$(go env GOPATH)/bin:$PATH"\n' ;;
  esac
}

# runner_args <script> -- arguments the run step passes the script before the project, or
# nothing. dependency-audit.sh's debt trend counts 30 days back from the run's UTC date (docs/quality-programme-design.md § The tech-debt trend, nightly);
# flake-scan.sh reads the install step's result (docs/quality-programme-design.md § One recorded install); mutation-sweep.sh reads it too, counts
# its window back from the run's UTC date, installs its pinned tool and writes its report (docs/quality-programme-design.md § The weekly mutation sweep).
# shellcheck disable=SC2016  # written into the workflow, expanded on the runner
runner_args() {
  case "$1" in
    scripts/dependency-audit.sh) printf ' --as-of "$(date -u +%%Y-%%m-%%d)"' ;;
    scripts/flake-scan.sh|scripts/eval-nightly.sh) printf ' --install ../recorded-install.out' ;;
    scripts/mutation-sweep.sh) printf ' --as-of "$(date -u +%%Y-%%m-%%d)" --install ../recorded-install.out --install-tool --report ../mutation-sweep' ;;
  esac
}

# runner_after <script> -- steps after the script's run step (none for most). The sweep's score
# report is uploaded as a CI artifact, never committed (docs/quality-programme-design.md § The weekly mutation sweep): even when the sweep read not
# covered, but not on a cancel, as the issue step.
# shellcheck disable=SC2016  # written into the workflow, expanded on the runner
runner_after() {
  case "$1" in
    scripts/mutation-sweep.sh)
      printf '      - name: mutation report\n        if: ${{ !cancelled() }}\n        uses: %s\n        with:\n          name: mutation-sweep-report\n          path: mutation-sweep\n          if-no-files-found: warn\n' "$PIN_UPLOAD_ARTIFACT" ;;
  esac
}

# runner_installs <script> -- 0 when the script runs the project's own code, so the project's
# install must run first (docs/quality-programme-design.md § One recorded install): flake-scan.sh runs the test suite, and mutation-sweep.sh runs
# it once per mutant. dependency-audit.sh reads lockfiles and tracked files, and runs before the
# install, so its reading is the same whether or not flake detection is on.
runner_installs() { case "$1" in scripts/flake-scan.sh|scripts/mutation-sweep.sh|scripts/eval-nightly.sh) return 0 ;; esac; return 1; }

# sched_runner_of <id> -- the script a scheduled file runs for <id>: the sweep for
# test-effectiveness (sweep_take), the full eval run for the two eval dimensions (eval_take),
# else scheduled_runner's.
sched_runner_of() {
  case "$1" in
    test-effectiveness) printf '%s\n' "$SWEEP" ;;
    output-accuracy-evals|grounding) printf '%s\n' "$EVAL_NIGHTLY" ;;
    *) scheduled_runner "$1" ;;
  esac
}

# sched_cron <cadence> -- the schedule, in UTC (the schedule event's default), off the hour.
sched_cron() { case "$1" in nightly) printf '17 3 * * *' ;; weekly) printf '17 3 * * 1' ;; esac; }

# SC_IDS[<cadence>]: the dimensions a scheduled file runs, space-separated, in registry order;
# SC_RUNS[<cadence>]: one line per dimension, `<id> (<mode>, <cadence>) with <script>`.
declare -A SC_IDS=() SC_RUNS=()

# sched_take <id> <mode> <cadence> -- 0, and the dimension noted, when a scheduled file runs it.
sched_take() {
  local r
  case "$3" in nightly|weekly) ;; *) return 1 ;; esac
  r=$(scheduled_runner "$1"); [ -n "$r" ] || return 1
  SC_IDS[$3]="${SC_IDS[$3]:+${SC_IDS[$3]} }$1"
  SC_RUNS[$3]="${SC_RUNS[$3]:+${SC_RUNS[$3]}$'\n'}$1 ($2, $3) with $r"
  return 0
}

# sweep_take <id> <mode> <cadence> -- notes test-effectiveness in the weekly file when it is at
# its registry cadence, per-phase, and the sweep's config exists (docs/quality-programme-design.md § The weekly mutation sweep). The loop calls it for
# enforce and advise only. Its per-phase check is unchanged; with a cadence override the profile
# would read the sweep's line as the dimension's reading, so none is taken.
sweep_take() {
  [ "$1" = test-effectiveness ] && [ "$3" = per-phase ] && [ -f "$SWEEP_CONFIG" ] || return 0
  SC_IDS[weekly]="${SC_IDS[weekly]:+${SC_IDS[weekly]} }$1"
  SC_RUNS[weekly]="${SC_RUNS[weekly]:+${SC_RUNS[weekly]}$'\n'}$1 ($2, per-phase; swept weekly, its line advise) with $SWEEP"
}

# eval_take <id> <mode> <cadence> -- notes output-accuracy-evals or grounding in the nightly file
# when it is at its registry cadence, per-phase. Build runs its cases tagged `phase` each phase;
# the nightly run reads all of them (scripts/eval-nightly.sh). The loop calls it for enforce and
# advise only. With a cadence override the profile would read the nightly line as the
# dimension's reading, so none is taken.
eval_take() {
  case "$1" in output-accuracy-evals|grounding) ;; *) return 0 ;; esac
  [ "$3" = per-phase ] || return 0
  SC_IDS[nightly]="${SC_IDS[nightly]:+${SC_IDS[nightly]} }$1"
  SC_RUNS[nightly]="${SC_RUNS[nightly]:+${SC_RUNS[nightly]}$'\n'}$1 ($2, per-phase; the full set run nightly) with $EVAL_NIGHTLY"
}

# sched_body <cadence> -- the scheduled file's body, below the header.
sched_body() {
  local cad="$1" l id r out froms="" runners=() installed='' outs=''
  printf '#\n# The %s readings (Sparkle'"'"'s docs/quality-programme-design.md § Scheduled readings get a home). Each run measures\n' "$cad"
  printf '# the dimensions below with the script named, then %s appends one\n' "$READINGS_RECORD"
  printf '# reading per dimension to the sparkle-readings branch, where scripts/quality-profile.sh\n'
  printf '# reads it. A reading older than the registry'"'"'s stale_after limit for %s counts as\n' "$cad"
  printf '# hollow, so a missed run shows. The run is two jobs, so the token that can write never sits\n'
  printf '# beside project code. The readings job runs the project'"'"'s own install and tests with\n'
  printf '# contents: read, its checkout keeps no credentials, and it hands the checkers'"'"' output on as\n'
  printf '# an artifact. The record job runs no project code: it pushes the one sparkle-readings branch,\n'
  printf '# never a protected one (contents: write), then opens, updates or closes one issue per failing\n'
  printf '# dimension (docs/quality-programme-design.md § A failed scheduled run opens an issue; issues: write), and asks for nothing else. Both jobs need the %s\n' "$SECRET_NAME"
  printf '# repository secret, as the per-pr file'"'"'s sparkle-verdict job does.\n'
  while IFS= read -r l; do printf '#   runs: %s\n' "$l"; done <<< "${SC_RUNS[$cad]}"
  cat <<EOF

name: Sparkle quality ($cad)

on:
  schedule:
    - cron: '$(sched_cron "$cad")'
  workflow_dispatch:

permissions:
  contents: read

jobs:
  readings:
    name: $cad readings
    runs-on: ubuntu-latest
    steps:
EOF
  # The readings job's project checkout keeps no credentials: project code runs in this job.
  printf '      - uses: %s\n        with:\n          path: project\n          persist-credentials: %s\n' "$PIN_CHECKOUT" false
  sched_secret_check
  sched_sparkle_checkout
  for id in ${SC_IDS[$cad]}; do
    r=$(sched_runner_of "$id")
    case " ${runners[*]-} " in *" $r "*) ;; *) runners+=("$r") ;; esac
  done
  for r in "${runners[@]}"; do
    out="../$(basename "$r" .sh).out"
    froms+=" --from $out"
    outs+="            $(basename "$r" .sh).out"$'\n'
    if [ -z "$installed" ] && runner_installs "$r"; then
      installed=1
      printf '      - name: scripts/recorded-install.sh\n        working-directory: project\n        run: |\n'
      printf '          bash ../%s/scripts/recorded-install.sh . > ../recorded-install.out || true\n          cat ../recorded-install.out\n' "$PLUGIN_DIR"
    fi
    runner_setup "$r"
    printf '      - name: %s\n        working-directory: project\n        run: |\n' "$r"
    runner_path "$r"
    printf '          bash ../%s/%s%s . > %s || true\n          cat %s\n' "$PLUGIN_DIR" "$r" "$(runner_args "$r")" "$out" "$out"
    runner_after "$r"
  done
  printf '      - name: hand the readings on\n        uses: %s\n        with:\n          name: scheduled-readings\n          path: |\n%s          if-no-files-found: error\n' \
    "$PIN_UPLOAD_ARTIFACT" "$outs"
  cat <<EOF

  record:
    name: record the $cad readings on sparkle-readings
    needs: readings
    runs-on: ubuntu-latest
    permissions:
      contents: write
      issues: write
    steps:
      - uses: $PIN_CHECKOUT
        with:
          path: project
EOF
  sched_secret_check
  sched_sparkle_checkout
  printf '      - name: take the readings\n        uses: %s\n        with:\n          name: scheduled-readings\n          path: .\n' "$PIN_DOWNLOAD_ARTIFACT"
  # shellcheck disable=SC2016  # written into the workflow, expanded on the runner
  printf '      - name: record\n        working-directory: project\n        env:\n          RUN_ID: ${{ github.run_id }}\n'
  # shellcheck disable=SC2016  # written into the workflow, expanded on the runner
  printf '        run: bash ../%s/%s --date "$(date -u +%%Y-%%m-%%d)" --run "$RUN_ID"%s %s\n' \
    "$PLUGIN_DIR" "$READINGS_RECORD" "$froms" "${SC_IDS[$cad]}"
  # The issue step (docs/quality-programme-design.md § A failed scheduled run opens an issue): after the record step, and even when it failed, but not on a cancel.
  # shellcheck disable=SC2016  # written into the workflow, expanded on the runner
  printf '      - name: issues\n        if: ${{ !cancelled() }}\n        working-directory: project\n        env:\n          GH_TOKEN: ${{ github.token }}\n          GH_REPO: ${{ github.repository }}\n          RUN_ID: ${{ github.run_id }}\n          RUN_URL: ${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }}\n'
  # shellcheck disable=SC2016  # written into the workflow, expanded on the runner
  printf '        run: bash ../%s/%s --cadence %s --date "$(date -u +%%Y-%%m-%%d)" --run "$RUN_ID" --url "$RUN_URL"%s %s\n' \
    "$PLUGIN_DIR" "$SCHEDULED_ISSUES" "$cad" "$froms" "${SC_IDS[$cad]}"
}

# sched_secret_check -- the step that stops a run early, with the fix, when the Sparkle secret is
# not set. Written into both scheduled jobs.
sched_secret_check() {
  cat <<EOF
      - name: Check the $SECRET_NAME secret
        env:
          $SECRET_NAME: \${{ secrets.$SECRET_NAME }}
        run: |
          if [ -z "\$$SECRET_NAME" ]; then
            echo "The $SECRET_NAME repository secret is not set, so Sparkle cannot be checked out. Set it to a fine-grained personal access token with read-only Contents access to $SPARKLE_REPO (gh secret set $SECRET_NAME)." >&2
            exit 1
          fi
EOF
}

# sched_sparkle_checkout -- the Sparkle checkout, as the verdict job's (docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step). Written with
# printf, not in a heredoc, so its lines are not the per-pr body's word for word (tests/mutants
# rows edit those).
# shellcheck disable=SC2016  # written into the workflow, expanded on the runner
sched_sparkle_checkout() {
  printf '      - name: Sparkle at %s\n        uses: %s\n        with:\n          repository: %s\n          ref: %s\n          path: %s\n          token: ${{ secrets.%s }}\n          persist-credentials: %s\n' \
    "$PIN" "$PIN_CHECKOUT" "$SPARKLE_REPO" "$PIN" "$PLUGIN_DIR" "$SECRET_NAME" false
}

# sched_write <dir> -- writes each scheduled file the topology asks for, and removes one it no
# longer asks for (a generated file, never one a human wrote: the `files` check already refuses any other
# sparkle-quality-*.yml). Prints one line per file.
sched_write() {
  local cad f tmp bh n
  for cad in "${SCHED_CADENCES[@]}"; do
    f="$1/sparkle-quality-$cad.yml"
    if [ -z "${SC_IDS[$cad]:-}" ]; then
      if [ -f "$f" ]; then rm -f "$f" && printf 'removed %s (no dimension runs %s any more)\n' "$f" "$cad"; fi
      continue
    fi
    tmp=$(mktemp) || die "cannot make a temp file"
    sched_body "$cad" > "$tmp"
    bh=$(sha256 < "$tmp")
    {
      printf '%s\n' "$MARKER"
      printf '# Change the topology and run the script again (ROADMAP.md Phase 87, Wave 3b).\n'
      printf '# source: %s, over %s\n' "$SOURCE" context/quality-registry.yaml
      printf '# topology-sha256: %s\n' "$TOPO_HASH"
      printf '# body-sha256: %s\n' "$bh"
      cat "$tmp"
    } > "$f"
    rm -f "$tmp"
    n=$(printf '%s\n' "${SC_IDS[$cad]}" | wc -w | tr -d ' ')
    printf 'wrote %s (%s reading(s) a run, recorded on sparkle-readings; needs the %s repository secret)\n' "$f" "$n" "$SECRET_NAME"
  done
}

# unpinned_actions -- reads a workflow on stdin, prints each `uses:` line whose action is not
# pinned to a full 40-character commit SHA (the `pins` check). A tag can be moved after it was reviewed.
unpinned_actions() {
  grep -E '^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]' | grep -vE 'uses:[[:space:]]+[^@[:space:]]+@[0-9a-f]{40}([[:space:]]|$)' || true
}

# sched_check <dir> -- the `files` check's scheduled half, then the `header`, `edited`, `stale`, `pin` and `scheduled` checks for each scheduled
# file. Adds to FAILS.
sched_check() {
  local cad f text first th bline bh got want pin at
  for cad in "${SCHED_CADENCES[@]}"; do
    f="$1/sparkle-quality-$cad.yml"
    if [ -z "${SC_IDS[$cad]:-}" ]; then
      [ ! -f "$f" ] || fail "files     $f: no enforce or advise dimension runs $cad with a script Sparkle can schedule — run scripts/quality-ci.sh again, which removes it"
      continue
    fi
    if [ ! -f "$f" ]; then
      fail "files     $f not found: ${SC_IDS[$cad]// /, } run(s) $cad, and nothing would record the reading — run scripts/quality-ci.sh to generate it"
      continue
    fi
    text=$(tr -d '\r' < "$f")
    first=$(printf '%s\n' "$text" | head -1)
    th=$(printf '%s\n' "$text" | sed -n 's/^# topology-sha256: //p' | head -1)
    bline=$(printf '%s\n' "$text" | grep -n '^# body-sha256: ' | head -1 | cut -d: -f1)
    if [ -z "$th" ] || [ -z "$bline" ] || [ "$first" != "$MARKER" ]; then
      fail "header    $f does not start with the generated header (the marker line, topology-sha256 and body-sha256) — run scripts/quality-ci.sh again"
      continue
    fi
    bh=$(printf '%s\n' "$text" | sed -n "${bline}s/^# body-sha256: //p")
    got=$(printf '%s\n' "$text" | sed -n "$((bline + 1)),\$p")
    [ "$(printf '%s\n' "$got" | sha256)" = "$bh" ] \
      || fail "edited    $f was edited by hand: its body no longer matches body-sha256 — change the topology and run scripts/quality-ci.sh again"
    [ "$th" = "$TOPO_HASH" ] \
      || fail "stale     the topology changed since $f was written (topology-sha256 $th, now $TOPO_HASH) — run scripts/quality-ci.sh again"
    bad=$(printf '%s\n' "$got" | unpinned_actions | head -n 1 | sed 's/^[[:space:]]*//')
    [ -z "$bad" ] || fail "pins      $f has an action that is not pinned to a commit SHA ($bad) — run scripts/quality-ci.sh again"
    want=$(sched_body "$cad")
    [ "$got" != "$want" ] || continue
    pin=$(printf '%s\n' "$got" | sed -n 's/^          ref: //p' | head -1)
    if [ -n "$pin" ] && [ "$pin" != "$PIN" ]; then
      fail "pin       $f runs Sparkle $pin, and this Sparkle is $PIN — run scripts/quality-ci.sh again"
    else
      at=$(diff <(printf '%s\n' "$got") <(printf '%s\n' "$want") | sed -n '1s/^\([0-9]*\).*/\1/p')
      fail "scheduled $f is not what this Sparkle generates for this topology (its body differs at line ${at:-?}) — run scripts/quality-ci.sh again"
    fi
  done
}

# CI dimensions: enforce or advise, at any cadence but per-phase and verify, that no scheduled
# file runs.
# ALL_CHK: every checker path the registry lists, for the `unknown` check.
CI_ID=() CI_MODE=() CI_CAD=() CI_CHK=()
declare -A ALL_CHK
while IFS=$'\t' read -r id mode _ _ chk _ cad; do
  [ -n "$id" ] || continue
  if [ "$chk" != - ]; then
    IFS=',' read -ra cs <<< "$chk"
    for c in "${cs[@]}"; do ALL_CHK[$c]=1; done
  fi
  case "$mode" in enforce|advise) ;; *) continue ;; esac
  sweep_take "$id" "$mode" "$cad"
  eval_take "$id" "$mode" "$cad"
  # per-phase is build's and verify is /sparkle:verify's: their readings live in the task file.
  case "$cad" in per-phase|verify) continue ;; esac
  sched_take "$id" "$mode" "$cad" && continue
  CI_ID+=("$id") CI_MODE+=("$mode") CI_CAD+=("$cad") CI_CHK+=("$chk")
done <<< "$eff"

# --- generate --------------------------------------------------------------------

# step <category> <name> -- a run step named <name> for the command read for <category>, or an
# n/a comment when none was recorded. The names are the verifier's categories (tests, build, lint).
step() {
  if [ -n "${CMD[$1]+x}" ]; then
    printf '      - name: %s\n        run: |\n' "$2"
    printf '%s\n' "${CMD[$1]}" | sed 's/\r$//; s/^/          /'
  else
    printf '      # %s: n/a — no command recorded in .sparkle/profile.md § Commands\n' "$2"
  fi
}

# install_step -- the install step (docs/quality-programme-design.md § One recorded install), from the Install block profile.md records, or a
# comment saying none is. lib/profile.sh's perpr_install_lines reads it back.
install_step() {
  if [ -n "$INSTALL_CMD" ]; then
    printf '      - name: install\n        run: |\n'
    printf '%s\n' "$INSTALL_CMD" | sed 's/^/          /'
  else
    printf '      # install: none — .sparkle/profile.md § Commands records no Install command\n'
  fi
}

body() {
  printf '#\n# Dimensions set to run in CI that no generated file runs: Sparkle has no script that runs\n'
  printf '# their checkers in CI, so each reads "not covered". A nightly or weekly one it can run is\n'
  printf '# in sparkle-quality-<cadence>.yml instead.\n'
  if [ "${#CI_ID[@]}" = 0 ]; then
    printf '#   none — every enforce and advise dimension runs per phase, in the build session\n'
  fi
  local i c
  for ((i = 0; i < ${#CI_ID[@]}; i++)); do
    if [ "${CI_CHK[i]}" = - ]; then
      printf '#   not covered: %s (%s, %s) — nothing checks it yet\n' "${CI_ID[i]}" "${CI_MODE[i]}" "${CI_CAD[i]}"
      continue
    fi
    printf '#   not covered: %s (%s, %s)\n' "${CI_ID[i]}" "${CI_MODE[i]}" "${CI_CAD[i]}"
    IFS=',' read -ra cs <<< "${CI_CHK[i]}"
    for c in "${cs[@]}"; do printf '#     checker: %s\n' "$c"; done
  done
  cat <<'EOF'
#
# The first job runs what /sparkle:build's verifier runs: the project's own test, build and lint
# commands, so a pull request is held to the checks each phase already passed. It installs
# first, with the Install command .sparkle/profile.md records (docs/quality-programme-design.md § One recorded install).
#
# The second, sparkle-verdict, asks whether the project sparkles: every dimension it enforces at
# target and fresh (Sparkle's docs/quality-programme-design.md § The sparkle verdict and § Sparkle on the CI runner, and the verdict step). It runs Sparkle's
# own scripts from a second checkout of marc-gardiner/sparkle, a private repository, pinned at
# the release that wrote this file. That checkout needs the SPARKLE_TOKEN repository secret: a
# fine-grained personal access token with read-only Contents access to marc-gardiner/sparkle
# (gh secret set SPARKLE_TOKEN). Without it the job fails and says so.

name: Sparkle quality (per-pr)

on:
  pull_request:

permissions:
  contents: read

jobs:
  project-checks:
    name: Project checks (what the /sparkle:build verifier runs)
    runs-on: ubuntu-latest
    steps:
EOF
  printf '      - uses: %s\n' "$PIN_CHECKOUT"
  install_step; step test tests; step build build; step lint lint
  api_steps
  verdict_job
}

# api_steps -- the API steps for project-checks (docs/quality-programme-design.md § API design conformance), from the modes in the effective topology
# and the OpenAPI documents and Spectral ruleset in the working tree. Prints nothing when both
# dimensions are off or n/a.
#   Spectral: npx's second form, `npx --package=<pkg>@<version> -- <cmd> [args]`
#   (https://docs.npmjs.com/cli/v10/commands/npx); ubuntu-latest carries Node.js and npm.
#   oasdiff: `breaking <ref>:<path> <path> --fail-on ERR` exits 1 on an ERR-level change
#   (https://github.com/oasdiff/oasdiff/blob/main/docs/BREAKING-CHANGES.md, docs/GIT-REVISION.md),
#   built by go install from actions/setup-go (https://github.com/actions/setup-go). The base
#   branch is fetched by name, one commit deep, so origin/<base> exists in a shallow checkout.
api_steps() {
  local lm bm docs=() d rs list="" why=""
  lm=$(printf '%s\n' "$eff" | awk -F'\t' '$1 == "interoperability" { print $2 }')
  bm=$(printf '%s\n' "$eff" | awk -F'\t' '$1 == "api-compatibility" { print $2 }')
  case "$lm$bm" in *enforce*|*advise*) ;; *) return 0 ;; esac
  while IFS= read -r d; do [ -n "$d" ] && docs+=("$d"); done < <(api_spec_docs .)
  for d in "${docs[@]+"${docs[@]}"}"; do
    case "$d" in *"'"*|*'$'*|*'`'*) why="$d has a quote, \$ or backtick in its name, which this file will not put in a shell line"; break ;; esac
    list="$list './$d'"
  done
  [ "${#docs[@]}" -gt 0 ] || why="no OpenAPI document in the repository"
  case "$lm" in
    enforce|advise)
      if [ -n "$why" ]; then printf '      # api-spec-lint: not covered — %s\n' "$why"
      elif ! rs=$(api_spec_ruleset .); then
        printf '      # api-spec-lint: not covered — no Spectral ruleset (.spectral.yaml) at the project root\n'
      else
        printf '      - name: api-spec-lint\n'
        [ "$lm" = enforce ] || printf '        continue-on-error: true\n'
        printf '        run: |\n          npx --yes --package=%s -- spectral lint --ruleset %s --fail-severity error%s\n' \
          "$API_SPEC_SPECTRAL_PKG" "$rs" "$list"
      fi ;;
  esac
  case "$bm" in
    enforce|advise)
      if [ -n "$why" ]; then printf '      # api-breaking: not covered — %s\n' "$why"; return 0; fi
      printf '      - uses: %s\n        with:\n          go-version: stable\n' "$PIN_SETUP_GO"
      printf '      - name: api-breaking\n'
      [ "$bm" = enforce ] || printf '        continue-on-error: true\n'
      # shellcheck disable=SC2016  # the $ lines are the step's shell, not this one's
      printf '%s\n' \
        '        env:' \
        '          BASE_REF: ${{ github.base_ref }}' \
        '        run: |' \
        "          go install $API_SPEC_OASDIFF_MOD" \
        '          bin=$(go env GOBIN); bin=${bin:-$(go env GOPATH)/bin}' \
        '          git fetch --no-tags --depth=1 origin "+refs/heads/$BASE_REF:refs/remotes/origin/$BASE_REF"' \
        '          rc=0' \
        "          for f in$list; do" \
        '            if [ ! -f "$f" ]; then echo "$f was deleted: every operation it described is gone" >&2; rc=1; continue; fi' \
        '            git cat-file -e "origin/$BASE_REF:${f#./}" 2>/dev/null || continue' \
        '            "$bin/oasdiff" breaking "origin/$BASE_REF:${f#./}" "$f" --fail-on ERR || rc=1' \
        '          done' \
        '          exit "$rc"' ;;
  esac
}

# verdict_job -- the sparkle-verdict job (docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step).
verdict_job() {
  cat <<EOF

  sparkle-verdict:
    name: Sparkle verdict (does the project sparkle?)
    runs-on: ubuntu-latest
    steps:
      - uses: $PIN_CHECKOUT
        with:
          fetch-depth: 0
      - name: Check the $SECRET_NAME secret
        env:
          $SECRET_NAME: \${{ secrets.$SECRET_NAME }}
        run: |
          if [ -z "\$$SECRET_NAME" ]; then
            echo "The $SECRET_NAME repository secret is not set, so Sparkle cannot be checked out. Set it to a fine-grained personal access token with read-only Contents access to $SPARKLE_REPO (gh secret set $SECRET_NAME). A pull request from a fork gets no secrets." >&2
            exit 1
          fi
      - name: Sparkle at $PIN
        uses: $PIN_CHECKOUT
        with:
          repository: $SPARKLE_REPO
          ref: $PIN
          path: $PLUGIN_DIR
          token: \${{ secrets.$SECRET_NAME }}
          persist-credentials: false
      - name: verdict
        env:
          BASE_REF: \${{ github.base_ref }}
        run: bash $PLUGIN_DIR/scripts/quality-ci-verdict.sh --ref $MB --base "\$BASE_REF" --as-of "\$(date -u +%Y-%m-%d)"
EOF
}

# --- summary ---------------------------------------------------------------------

# ASKS[<id>]: the registry's `asks:` for <id>, what the dimension checks, in one line. Filled
# once, by summary.
declare -A ASKS=()
load_asks() {
  local id q
  while IFS=$'\t' read -r id q; do ASKS[$id]=$q; done < <(
    awk -f "$SCRIPT_DIR/lib/quality-registry-parse.awk" "$SCRIPT_DIR/../context/quality-registry.yaml" \
      | awk -F'\t' '$1 == "F" && $4 == "id" { cur = $5 } $1 == "F" && $4 == "asks" { print cur "\t" $5 }')
}

# summary_cmd <label> <category> <what fails> -- one line for a command the job runs, or n/a.
summary_cmd() {
  if [ -n "${CMD[$2]+x}" ]; then
    printf '  %-7s %s — %s\n' "$1" "$(printf '%s\n' "${CMD[$2]}" | sed 's/\r$//' | paste -sd ';' - | sed 's/;/; /g')" "$3"
  else
    printf '  %-7s n/a — no command recorded in .sparkle/profile.md § Commands\n' "$1"
  fi
}

# summary -- what the generated files run and what fails a pull request, in plain lines, from
# the same values body() and sched_body() write. Ignite shows it before the CI question.
summary() {
  local id mode cad chk n=0 l api cad2
  load_asks
  printf 'sparkle-quality-per-pr.yml runs on every pull request. Each line is one check; a pull request fails when one fails.\n'
  printf 'Job project-checks, what the /sparkle:build verifier runs:\n'
  if [ -n "$INSTALL_CMD" ]; then
    printf '  %-7s %s — fails when the install fails\n' install "$(printf '%s\n' "$INSTALL_CMD" | paste -sd ';' - | sed 's/;/; /g')"
  else
    printf '  %-7s none recorded\n' install
  fi
  summary_cmd tests test "fails when a test fails"
  summary_cmd build build "fails when the build fails"
  summary_cmd lint lint "fails on a lint or type error"
  api=$(api_steps)
  if printf '%s\n' "$api" | grep -q 'name: api-spec-lint'; then
    l="fails on a rule the project's Spectral ruleset marks error"
    printf '%s\n' "$api" | grep -A1 'name: api-spec-lint' | grep -q continue-on-error && l="reported, never fails (advise)"
    printf '  api-spec-lint  the OpenAPI documents against .spectral.yaml — %s\n' "$l"
  fi
  if printf '%s\n' "$api" | grep -q 'name: api-breaking'; then
    l="fails on a breaking change"
    printf '%s\n' "$api" | grep -A1 'name: api-breaking' | grep -q continue-on-error && l="reported, never fails (advise)"
    printf '  api-breaking   each OpenAPI document against the base branch — %s\n' "$l"
  fi
  printf '%s\n' "$api" | sed -n 's/^ *# \(api-[a-z-]*: not covered — .*\)$/  \1/p'
  printf 'Job sparkle-verdict: fails unless every enforced dimension has a fresh reading at its target:\n'
  while IFS=$'\t' read -r id mode _ _ chk _ cad; do
    [ "$mode" = enforce ] || continue
    n=$((n + 1))
    printf '  %s (%s) — %s\n' "$id" "$cad" "${ASKS[$id]:-}"
  done <<< "$eff"
  [ "$n" -gt 0 ] || printf '  none enforced — the job passes\n'
  n=0
  while IFS=$'\t' read -r id mode _ _ chk _ cad; do
    [ "$mode" = advise ] || continue
    [ "$n" -gt 0 ] || printf 'Advised, shown in the verdict, never fail a pull request:\n'
    n=$((n + 1))
    printf '  %s (%s) — %s\n' "$id" "$cad" "${ASKS[$id]:-}"
  done <<< "$eff"
  if [ "${#CI_ID[@]}" -gt 0 ]; then
    printf 'Not covered in CI (Sparkle has no script that runs them there): %s\n' "${CI_ID[*]}"
  fi
  for cad2 in "${SCHED_CADENCES[@]}"; do
    [ -n "${SC_IDS[$cad2]:-}" ] || continue
    printf 'sparkle-quality-%s.yml, on its schedule, records the reading the verdict reads, and opens an issue while one fails:\n' "$cad2"
    while IFS= read -r l; do
      [ -n "$l" ] || continue
      id=${l%% *}
      printf '  %s — %s\n' "$l" "${ASKS[$id]:-}"
    done <<< "${SC_RUNS[$cad2]}"
  done
}

if [ "$SUMMARY" = 1 ]; then
  summary
  exit 0
fi

if [ "$CHECK" = 0 ]; then
  tmp=$(mktemp) || die "cannot make a temp file"
  body > "$tmp"
  BODY_HASH=$(sha256 < "$tmp")
  mkdir -p "$OUT" || die "cannot create $OUT"
  {
    printf '%s\n' "$MARKER"
    printf '# Change the topology and run the script again (ROADMAP.md Phase 87, Wave 3b).\n'
    printf '# source: %s, over context/quality-registry.yaml\n' "$SOURCE"
    printf '# topology-sha256: %s\n' "$TOPO_HASH"
    printf '# body-sha256: %s\n' "$BODY_HASH"
    cat "$tmp"
  } > "$OUT/$FILE_NAME"
  rm -f "$tmp"
  printf 'wrote %s (project-checks; sparkle-verdict, running Sparkle %s, needs the %s repository secret; %s dimension(s) not covered in CI yet)\n' \
    "$OUT/$FILE_NAME" "$PIN" "$SECRET_NAME" "${#CI_ID[@]}"
  sched_write "$OUT"
  exit 0
fi

# --- check -----------------------------------------------------------------------

FAILS=()
fail() { FAILS+=("$1"); }
F="$OUT/$FILE_NAME"

# files
for g in "$OUT"/sparkle-quality-*.yml; do
  [ -e "$g" ] || continue
  case "$(basename "$g")" in "$FILE_NAME"|sparkle-quality-nightly.yml|sparkle-quality-weekly.yml) continue ;; esac
  fail "files     $g: Sparkle generates no file for that cadence — delete it and run scripts/quality-ci.sh again"
done
if [ ! -f "$F" ]; then
  fail "files     $F not found — run scripts/quality-ci.sh with the project's commands to generate it"
else
  text=$(tr -d '\r' < "$F")
  first=$(printf '%s\n' "$text" | head -1)
  th=$(printf '%s\n' "$text" | sed -n 's/^# topology-sha256: //p' | head -1)
  bline=$(printf '%s\n' "$text" | grep -n '^# body-sha256: ' | head -1 | cut -d: -f1)

  # header
  if [ "$first" != "$MARKER" ] || [ -z "$th" ] || [ -z "$bline" ]; then
    fail "header    $F does not start with the generated header (the marker line, topology-sha256 and body-sha256) — run scripts/quality-ci.sh again"
  else
    bh=$(printf '%s\n' "$text" | sed -n "${bline}s/^# body-sha256: //p")
    # edited
    [ "$(printf '%s\n' "$text" | sed -n "$((bline + 1)),\$p" | sha256)" = "$bh" ] \
      || fail "edited    $F was edited by hand: its body no longer matches body-sha256 — change the topology or the commands and run scripts/quality-ci.sh again"
    # stale
    [ "$th" = "$TOPO_HASH" ] \
      || fail "stale     the topology changed since $F was written (topology-sha256 $th, now $TOPO_HASH) — run scripts/quality-ci.sh again"
  fi

  # pins: every action pinned to a commit SHA
  bad=$(printf '%s\n' "$text" | unpinned_actions | head -n 1 | sed 's/^[[:space:]]*//')
  [ -z "$bad" ] || fail "pins      $F has an action that is not pinned to a commit SHA ($bad) — run scripts/quality-ci.sh again"

  # unknown checker
  declare -A NAMED
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    NAMED[$c]=1
    [ -n "${ALL_CHK[$c]+x}" ] \
      || fail "unknown   $F names checker '$c', which context/quality-registry.yaml does not list"
  done < <(printf '%s\n' "$text" | sed -n 's/^#[[:space:]]*checker: //p')

  # missing dimension or checker
  for ((i = 0; i < ${#CI_ID[@]}; i++)); do
    id="${CI_ID[i]}"
    if ! printf '%s\n' "$text" | grep -q "^#   not covered: $id ("; then
      fail "missing   $id is ${CI_MODE[i]} at ${CI_CAD[i]}, and $F does not list it"
      continue
    fi
    [ "${CI_CHK[i]}" = - ] && continue
    IFS=',' read -ra cs <<< "${CI_CHK[i]}"
    for c in "${cs[@]}"; do
      [ -n "${NAMED[$c]+x}" ] || fail "missing   $id's checker $c is not named in $F"
    done
  done

  # job: the project-checks job runs something
  runs=$(printf '%s\n' "$text" | awk '
    /^  project-checks:$/ { j = 1; seen = 1; next }
    j && /^  [^ ]/ { j = 0 }
    j && /^      - name: (tests|build|lint)$/ { n++ }
    END { if (!seen) print "none"; else print n + 0 }')
  if [ "$runs" = none ]; then
    fail "job       $F has no project-checks job — run scripts/quality-ci.sh again"
  elif [ "$runs" = 0 ]; then
    fail "job       $F's project-checks job runs no test, build or lint command"
  fi

  # install: the install step is the Install block profile.md records today (docs/quality-programme-design.md § One recorded install).
  [ "$(printf '%s\n' "$text" | perpr_install_lines)" = "$INSTALL_CMD" ] \
    || fail "install  $F does not install what .sparkle/profile.md § Commands' Install block records today, and the scheduled file installs that — run scripts/quality-ci.sh again"

  # api: the API steps, as they would be written today (docs/quality-programme-design.md § API design conformance).
  exp=$(api_steps)
  if [ -n "$exp" ] && [[ "$text" != *"$exp"* ]]; then
    fail "api      $F does not run the API checks the topology and the working tree ask for today (an OpenAPI document or the Spectral ruleset was added, moved or deleted since it was written) — run scripts/quality-ci.sh again"
  fi

  # verdict: the verdict job, as this Sparkle writes it. pin: its pin.
  vjob=$(printf '%s\n' "$text" | awk '$0 == "  sparkle-verdict:" { on = 1; next } on && /^  [^ ]/ { exit } on')
  if [ -z "$vjob" ]; then
    fail "verdict   $F has no sparkle-verdict job (it was written before Sparkle ran the verdict in CI) — run scripts/quality-ci.sh again"
  else
    has() { printf '%s\n' "$vjob" | grep -qxF -- "$1"; }
    has "          fetch-depth: 0" \
      || fail "verdict   the sparkle-verdict job does not check the project out with fetch-depth: 0, so the metadata branch and its history are not there — run scripts/quality-ci.sh again"
    has "          $SECRET_NAME: \${{ secrets.$SECRET_NAME }}" \
      || fail "verdict   the sparkle-verdict job does not check that the $SECRET_NAME secret is set before it is used — run scripts/quality-ci.sh again"
    has "          repository: $SPARKLE_REPO" \
      || fail "verdict   the sparkle-verdict job does not check Sparkle out from repository: $SPARKLE_REPO — run scripts/quality-ci.sh again"
    has "          token: \${{ secrets.$SECRET_NAME }}" \
      || fail "verdict   the sparkle-verdict job does not check Sparkle out with token: \${{ secrets.$SECRET_NAME }} — run scripts/quality-ci.sh again"
    printf '%s\n' "$vjob" | grep -qF -- "        run: bash $PLUGIN_DIR/scripts/quality-ci-verdict.sh --ref $MB --base " \
      || fail "verdict   the sparkle-verdict job does not run quality-ci-verdict.sh --ref $MB, the metadata branch .sparkle/sparkle-config.md names — run scripts/quality-ci.sh again"
    # shellcheck disable=SC2016  # the workflow's own text, matched literally
    printf '%s\n' "$vjob" | grep -qF -- ' --as-of "$(date -u +%Y-%m-%d)"' \
      || fail "verdict   the sparkle-verdict job does not pass --as-of with the run's UTC date, so the profile has no date to judge scheduled readings against — run scripts/quality-ci.sh again"
    got=$(printf '%s\n' "$vjob" | sed -n 's/^          ref: //p' | head -1)
    if [ -z "$got" ]; then
      fail "pin       the sparkle-verdict job pins no Sparkle version (no ref: line) — run scripts/quality-ci.sh again"
    elif [ "$got" != "$PIN" ]; then
      fail "pin       $F runs Sparkle $got, and this Sparkle is $PIN — run scripts/quality-ci.sh again, so pull requests are judged by the Sparkle you run"
    fi
  fi
fi
sched_check "$OUT"

if [ "${#FAILS[@]}" -gt 0 ]; then
  for m in "${FAILS[@]}"; do printf 'FAIL  %s\n' "$m"; done
  printf '\nVERDICT: FAIL (%s problem(s))\n' "${#FAILS[@]}"
  exit 1
fi
printf 'ok    %s: generated, unedited, current, Sparkle pinned at %s, %s dimension(s) not covered in CI yet\n' "$F" "$PIN" "${#CI_ID[@]}"
printf '\nVERDICT: PASS\n'
exit 0
