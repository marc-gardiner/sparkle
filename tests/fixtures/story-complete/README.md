# Story Complete fixture universes

`plausible/` is a verbatim copy of `universes/plausible/` from the Story Complete repo
(`marc-gardiner/story-complete`, `main` at `cf0b9c9`, 2026-09-27). That repo licenses
`universes/` under Apache-2.0 — its reference universes are documentation (its
`docs/LICENSING.md`). Copied, not generated, so `scripts/spec-gate.sh`'s node count runs
against a real universe's directory layout rather than one written to suit it.

At that commit `nsm-validate --path plausible` reports `Overall: PASS`, exit 0. The shell
tests stub `nsm-validate` on `PATH` so CI needs no Story Complete install; the fixture is
what they validate. Don't edit it here — re-copy it if Story Complete's schema moves on.
