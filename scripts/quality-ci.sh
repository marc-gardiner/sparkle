#!/usr/bin/env bash
# The CI a project's quality topology asks for: generated, then checked (ROADMAP.md Phase 87,
# Wave 3b item 1a; docs/quality-programme-design.md § 8 and § 17).
#
# It writes .github/workflows/sparkle-quality-per-pr.yml from the effective topology, which
# scripts/quality-topology-check.sh --effective gives (the project's .sparkle/quality.md over
# context/quality-registry.yaml's defaults). The file is generated, never a template a human
# fills in: regenerate it, never hand-edit it. It holds no check logic of its own.
#
# What the file holds:
#   - A header naming this script and the source, the sha256 of the effective topology
#     (topology-sha256), and the sha256 of every line after the header (body-sha256).
#   - One job, project-checks, on pull_request. It runs what /sparkle:build Step 7 runs: the
#     project's own setup, test, build and lint commands, given below. A category with no
#     command reads `n/a`, as the verifier marks it. So a project with no quality.md gets
#     one per-pr job running today's checks, and nothing else.
#   - When interoperability or api-compatibility is enforce or advise (ROADMAP.md Phase 91,
#     § 42), project-checks also runs the API checks Step 7 runs, from tools the project does
#     not need Sparkle for: Spectral over the OpenAPI documents with the project's .spectral.yaml
#     (api-spec-lint), and oasdiff's breaking changes against the base branch (api-breaking).
#     The documents and the ruleset are found when the file is written (QC10 re-checks them);
#     a dimension with no document or no ruleset gets an `n/a`-style "not covered" comment
#     instead of a step. advise adds `continue-on-error: true`: GitHub reports the step and the
#     job still passes (https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax).
#   - Every dimension whose effective mode is enforce or advise and whose effective cadence is
#     not per-phase, listed as "not covered" with each checker the registry names for it.
#     Sparkle cannot run a checker in CI yet: each script needs arguments from a task or a
#     phase, and an agent or a lens needs a model. Item 1b gives those dimensions their own
#     jobs and files. Until then the file says so, rather than running a check that is not real.
#   - A second job, sparkle-verdict (§ 34): does the project sparkle? It checks the project out
#     with full history, fails by name when the SPARKLE_TOKEN repository secret is not set,
#     checks Sparkle out a second time (marc-gardiner/sparkle, private) at the tag of the version
#     running this script, v<plugin.json version>, with that secret as its token, and runs
#     scripts/quality-ci-verdict.sh from there: the pull request's task file, then
#     scripts/quality-profile.sh --verdict over the metadata branch. The branch is read when the
#     file is generated, from .sparkle/sparkle-config.md in the working tree (ignite generates
#     before its init commit), and written into the step.
#
# Usage:
#   quality-ci.sh [--quality <quality.md>] [--out <dir>] [--setup <cmd>] [--test <cmd>]
#                 [--build <cmd>] [--lint <cmd>]
#       From the project root (it reads .sparkle/sparkle-config.md's metadata_branch). Write <dir>/sparkle-quality-per-pr.yml (default .github/workflows, from the current
#       directory). At least one of --test, --build, --lint is needed: a job with nothing to
#       run would be an empty check. /sparkle:build Step 7 takes them from standards.md § Test
#       Execution Strategy and technology.md § Development Commands. A quality.md that fails
#       its own check writes nothing.
#   quality-ci.sh --check [--quality <quality.md>] [--out <dir>]
#       The Tier 0 validator, over the files in <dir>.
#
# ERROR checks (--check; any one fails it, all are reported in one run):
#   QC1 files     sparkle-quality-per-pr.yml exists, and no other sparkle-quality-*.yml does
#                 (no dimension runs at another cadence until item 1b)
#   QC2 header    the file starts with the generated header, and carries topology-sha256 and
#                 body-sha256 lines
#   QC3 edited    the body still hashes to body-sha256: nobody edited it by hand
#   QC4 stale     topology-sha256 is the current effective topology's: it changed since
#   QC5 unknown   every checker the file names is one the registry lists
#   QC6 missing   every enforce or advise dimension at a CI cadence is in the file, with
#                 every checker the registry names for it
#   QC7 job       the project-checks job is there and runs at least one command
#   QC8 verdict   the sparkle-verdict job is there: a full-history checkout, the secret checked
#                 before it is used, Sparkle checked out from marc-gardiner/sparkle with the
#                 secret as its token, and the verdict run on the metadata branch that
#                 .sparkle/sparkle-config.md names today
#   QC9 pin       the job pins Sparkle at v<this Sparkle's version>: a file written by an older
#                 Sparkle runs that older Sparkle's verdict
#   QC10 api      the project-checks job lints and compares the OpenAPI documents in the working
#                 tree today, with the ruleset there today, as interoperability's and
#                 api-compatibility's modes ask (§ 42): a document added, moved or deleted since
#                 the file was written is caught here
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
# Where the verdict job gets Sparkle from (§ 34): this repository, at the tag of this version,
# read with this secret, into this folder of the runner's workspace.
SPARKLE_REPO="marc-gardiner/sparkle"
SECRET_NAME="SPARKLE_TOKEN"
PLUGIN_DIR=".sparkle-plugin"

# shellcheck source=lib/api-spec.sh
. "$SCRIPT_DIR/lib/api-spec.sh"
# shellcheck source=lib/metadata-branch.sh
. "$SCRIPT_DIR/lib/metadata-branch.sh"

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

CHECK=0 QUALITY="" OUT=".github/workflows"
declare -A CMD
CMDS=0
while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1; shift ;;
    --quality|--out)
      [ $# -ge 2 ] && [ -n "$2" ] || die "$1 takes a path"
      if [ "$1" = --quality ]; then QUALITY="$2"; else OUT="$2"; fi
      shift 2 ;;
    --setup|--test|--build|--lint)
      k="${1#--}"
      [ $# -ge 2 ] && [ -n "$2" ] || die "$1 takes a command"
      [ -z "${CMD[$k]+x}" ] || die "$1 given twice — give each command once (a multi-line command is one argument)"
      CMD[$k]="$2"; CMDS=$((CMDS + 1)); shift 2 ;;
    -*) die "unknown flag '$1' — this script takes --check, --quality, --out and the four commands, and has no override flags" ;;
    *) die "unexpected argument '$1'" ;;
  esac
done
[ "$CHECK" = 0 ] || [ "$CMDS" = 0 ] || die "--check reads the files; it takes no commands"
if [ "$CHECK" = 0 ] && [ -z "${CMD[test]+x}${CMD[build]+x}${CMD[lint]+x}" ]; then
  die "give at least one of --test, --build, --lint: the job runs the project's own checks, and with none it would check nothing"
fi
[ -z "$QUALITY" ] || [ -f "$QUALITY" ] || die "not found: $QUALITY"

# The pin: v<this Sparkle's version>, from its own plugin.json.
VERSION=$(tr -d '\r' < "$SCRIPT_DIR/../.claude-plugin/plugin.json" 2>/dev/null \
  | sed -n 's/^[[:space:]]*"version":[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] \
  || die "cannot read this Sparkle's version from .claude-plugin/plugin.json (read '$VERSION'), so there is no release tag to pin"
PIN="v$VERSION"
MB=$(metadata_branch) \
  || die "no metadata_branch in .sparkle/sparkle-config.md (or not a plain branch name) — the verdict job reads that branch; run from the project root"

# --- the effective topology ------------------------------------------------------

eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1); rc=$?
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

# CI dimensions: enforce or advise, at any cadence but per-phase. ALL_CHK: every checker path
# the registry lists, for QC5.
CI_ID=() CI_MODE=() CI_CAD=() CI_CHK=()
declare -A ALL_CHK
while IFS=$'\t' read -r id mode _ _ chk _ cad; do
  [ -n "$id" ] || continue
  if [ "$chk" != - ]; then
    IFS=',' read -ra cs <<< "$chk"
    for c in "${cs[@]}"; do ALL_CHK[$c]=1; done
  fi
  case "$mode" in enforce|advise) ;; *) continue ;; esac
  [ "$cad" = per-phase ] && continue
  CI_ID+=("$id") CI_MODE+=("$mode") CI_CAD+=("$cad") CI_CHK+=("$chk")
done <<< "$eff"

# --- generate --------------------------------------------------------------------

# step <flag> <name> -- a run step named <name> for the command given as --<flag>, or an n/a
# comment when none was given. The names are the verifier's categories (tests, build, lint).
step() {
  if [ -n "${CMD[$1]+x}" ]; then
    printf '      - name: %s\n        run: |\n' "$2"
    printf '%s\n' "${CMD[$1]}" | sed 's/\r$//; s/^/          /'
  elif [ "$1" != setup ]; then
    printf '      # %s: n/a — no command given\n' "$2"
  fi
}

body() {
  printf '#\n# Dimensions set to run in CI that this file does not run yet: Sparkle cannot run their\n'
  printf '# checkers in CI until ROADMAP.md Phase 87, Wave 3b item 1b, so each reads "not covered".\n'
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
# The first job runs what /sparkle:build Step 7 runs: the project's own test, build and lint
# commands, so a pull request is held to the checks each phase already passed.
#
# The second, sparkle-verdict, asks whether the project sparkles: every dimension it enforces at
# target and fresh (Sparkle's docs/quality-programme-design.md §§ 25 and 34). It runs Sparkle's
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
    name: Project checks (what /sparkle:build Step 7 runs)
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
EOF
  step setup setup; step test tests; step build build; step lint lint
  api_steps
  verdict_job
}

# api_steps -- the API steps for project-checks (§ 42), from the modes in the effective topology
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
      printf '      - uses: actions/setup-go@v7\n        with:\n          go-version: stable\n'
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

# verdict_job -- the sparkle-verdict job (§ 34).
verdict_job() {
  cat <<EOF

  sparkle-verdict:
    name: Sparkle verdict (does the project sparkle?)
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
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
        uses: actions/checkout@v4
        with:
          repository: $SPARKLE_REPO
          ref: $PIN
          path: $PLUGIN_DIR
          token: \${{ secrets.$SECRET_NAME }}
          persist-credentials: false
      - name: verdict
        env:
          BASE_REF: \${{ github.base_ref }}
        run: bash $PLUGIN_DIR/scripts/quality-ci-verdict.sh --ref $MB --base "\$BASE_REF"
EOF
}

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
  exit 0
fi

# --- check -----------------------------------------------------------------------

FAILS=()
fail() { FAILS+=("$1"); }
F="$OUT/$FILE_NAME"

# QC1: files
for g in "$OUT"/sparkle-quality-*.yml; do
  [ -e "$g" ] || continue
  [ "$(basename "$g")" = "$FILE_NAME" ] \
    || fail "QC1 files     $g: no dimension runs at that cadence in CI yet — delete it and run scripts/quality-ci.sh again"
done
if [ ! -f "$F" ]; then
  fail "QC1 files     $F not found — run scripts/quality-ci.sh with the project's commands to generate it"
else
  text=$(tr -d '\r' < "$F")
  first=$(printf '%s\n' "$text" | head -1)
  th=$(printf '%s\n' "$text" | sed -n 's/^# topology-sha256: //p' | head -1)
  bline=$(printf '%s\n' "$text" | grep -n '^# body-sha256: ' | head -1 | cut -d: -f1)

  # QC2: header
  if [ "$first" != "$MARKER" ] || [ -z "$th" ] || [ -z "$bline" ]; then
    fail "QC2 header    $F does not start with the generated header (the marker line, topology-sha256 and body-sha256) — run scripts/quality-ci.sh again"
  else
    bh=$(printf '%s\n' "$text" | sed -n "${bline}s/^# body-sha256: //p")
    # QC3: edited
    [ "$(printf '%s\n' "$text" | sed -n "$((bline + 1)),\$p" | sha256)" = "$bh" ] \
      || fail "QC3 edited    $F was edited by hand: its body no longer matches body-sha256 — change the topology or the commands and run scripts/quality-ci.sh again"
    # QC4: stale
    [ "$th" = "$TOPO_HASH" ] \
      || fail "QC4 stale     the topology changed since $F was written (topology-sha256 $th, now $TOPO_HASH) — run scripts/quality-ci.sh again"
  fi

  # QC5: unknown checker
  declare -A NAMED
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    NAMED[$c]=1
    [ -n "${ALL_CHK[$c]+x}" ] \
      || fail "QC5 unknown   $F names checker '$c', which context/quality-registry.yaml does not list"
  done < <(printf '%s\n' "$text" | sed -n 's/^#[[:space:]]*checker: //p')

  # QC6: missing dimension or checker
  for ((i = 0; i < ${#CI_ID[@]}; i++)); do
    id="${CI_ID[i]}"
    if ! printf '%s\n' "$text" | grep -q "^#   not covered: $id ("; then
      fail "QC6 missing   $id is ${CI_MODE[i]} at ${CI_CAD[i]}, and $F does not list it"
      continue
    fi
    [ "${CI_CHK[i]}" = - ] && continue
    IFS=',' read -ra cs <<< "${CI_CHK[i]}"
    for c in "${cs[@]}"; do
      [ -n "${NAMED[$c]+x}" ] || fail "QC6 missing   $id's checker $c is not named in $F"
    done
  done

  # QC7: the project-checks job runs something
  runs=$(printf '%s\n' "$text" | awk '
    /^  project-checks:$/ { j = 1; seen = 1; next }
    j && /^  [^ ]/ { j = 0 }
    j && /^      - name: (tests|build|lint)$/ { n++ }
    END { if (!seen) print "none"; else print n + 0 }')
  if [ "$runs" = none ]; then
    fail "QC7 job       $F has no project-checks job — run scripts/quality-ci.sh again"
  elif [ "$runs" = 0 ]; then
    fail "QC7 job       $F's project-checks job runs no test, build or lint command"
  fi

  # QC10: the API steps, as they would be written today (§ 42).
  exp=$(api_steps)
  if [ -n "$exp" ] && [[ "$text" != *"$exp"* ]]; then
    fail "QC10 api      $F does not run the API checks the topology and the working tree ask for today (an OpenAPI document or the Spectral ruleset was added, moved or deleted since it was written) — run scripts/quality-ci.sh again"
  fi

  # QC8: the verdict job, as this Sparkle writes it. QC9: its pin.
  vjob=$(printf '%s\n' "$text" | awk '$0 == "  sparkle-verdict:" { on = 1; next } on && /^  [^ ]/ { exit } on')
  if [ -z "$vjob" ]; then
    fail "QC8 verdict   $F has no sparkle-verdict job (it was written before Sparkle ran the verdict in CI) — run scripts/quality-ci.sh again"
  else
    has() { printf '%s\n' "$vjob" | grep -qxF -- "$1"; }
    has "          fetch-depth: 0" \
      || fail "QC8 verdict   the sparkle-verdict job does not check the project out with fetch-depth: 0, so the metadata branch and its history are not there — run scripts/quality-ci.sh again"
    has "          $SECRET_NAME: \${{ secrets.$SECRET_NAME }}" \
      || fail "QC8 verdict   the sparkle-verdict job does not check that the $SECRET_NAME secret is set before it is used — run scripts/quality-ci.sh again"
    has "          repository: $SPARKLE_REPO" \
      || fail "QC8 verdict   the sparkle-verdict job does not check Sparkle out from repository: $SPARKLE_REPO — run scripts/quality-ci.sh again"
    has "          token: \${{ secrets.$SECRET_NAME }}" \
      || fail "QC8 verdict   the sparkle-verdict job does not check Sparkle out with token: \${{ secrets.$SECRET_NAME }} — run scripts/quality-ci.sh again"
    printf '%s\n' "$vjob" | grep -qF -- "        run: bash $PLUGIN_DIR/scripts/quality-ci-verdict.sh --ref $MB --base " \
      || fail "QC8 verdict   the sparkle-verdict job does not run quality-ci-verdict.sh --ref $MB, the metadata branch .sparkle/sparkle-config.md names — run scripts/quality-ci.sh again"
    got=$(printf '%s\n' "$vjob" | sed -n 's/^          ref: //p' | head -1)
    if [ -z "$got" ]; then
      fail "QC9 pin       the sparkle-verdict job pins no Sparkle version (no ref: line) — run scripts/quality-ci.sh again"
    elif [ "$got" != "$PIN" ]; then
      fail "QC9 pin       $F runs Sparkle $got, and this Sparkle is $PIN — run scripts/quality-ci.sh again, so pull requests are judged by the Sparkle you run"
    fi
  fi
fi

if [ "${#FAILS[@]}" -gt 0 ]; then
  for m in "${FAILS[@]}"; do printf 'FAIL  %s\n' "$m"; done
  printf '\nVERDICT: FAIL (%s problem(s))\n' "${#FAILS[@]}"
  exit 1
fi
printf 'ok    %s: generated, unedited, current, Sparkle pinned at %s, %s dimension(s) not covered in CI yet\n' "$F" "$PIN" "${#CI_ID[@]}"
printf '\nVERDICT: PASS\n'
exit 0
