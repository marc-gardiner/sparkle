# shellcheck shell=bash
# The versions the generated CI workflows pin (scripts/quality-ci.sh) and the OSV-Scanner
# install hint (scripts/dependency-audit.sh). Sourced, not run.
#
# A GitHub Action is pinned by its full commit SHA, with the release tag as a trailing comment:
# a tag can be moved to other code after you reviewed it, a commit SHA cannot
# (https://docs.github.com/en/actions/reference/security/secure-use#using-third-party-actions).
# Each SHA below is the commit its release tag points at, read with
# `gh api repos/actions/<name>/git/ref/tags/<tag>` and checked against
# `gh api repos/actions/<name>/tags` (2026-11-12). To move one, resolve the new tag the same way.
#   actions/checkout          v4.4.0
#   actions/setup-go          v7.0.0
#   actions/upload-artifact   v7.0.2
#   actions/download-artifact v7.0.0
#
# OSV-Scanner, the tool supply-chain's dependency-audit.sh runs, is pinned like Spectral and
# oasdiff in lib/api-spec.sh (https://github.com/google/osv-scanner/releases).

# shellcheck disable=SC2034  # read by the scripts that source this file
PIN_CHECKOUT="actions/checkout@11d5960a326750d5838078e36cf38b85af677262 # v4.4.0"
# shellcheck disable=SC2034
PIN_SETUP_GO="actions/setup-go@b7ad1dad31e06c5925ef5d2fc7ad053ef454303e # v7.0.0"
# shellcheck disable=SC2034
PIN_UPLOAD_ARTIFACT="actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2"
# shellcheck disable=SC2034
PIN_DOWNLOAD_ARTIFACT="actions/download-artifact@37930b1c2abaa49bbe596cd826c3c89aef350131 # v7.0.0"
# shellcheck disable=SC2034
OSV_SCANNER_MOD="github.com/google/osv-scanner/v2/cmd/osv-scanner@v2.7.0"
