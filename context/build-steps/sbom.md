### The SBOM (licence-compliance only, report-only)

A project that turns licence-compliance on (enforce or advise in `quality.md`), with its cadence
`per-phase` (the verifier runs only a check whose effective cadence is `per-phase`), has its
dependencies' licences read against its allow-list when you update Sparkle's files, from the CycloneDX SBOMs this step
builds, one per folder that holds an ecosystem's manifest (`docs/quality-programme-design.md` § Licence compliance, read from the SBOM and § A change is judged by the base's quality rules).
The verifier gets the quality file `integration-verification.md` § The optional checks
names. It runs
`scripts/licence-scan.sh --needs-sbom`, which says whether SBOMs are needed (the dimension is on
and the phase changed a manifest or lockfile) and lists each one and where it goes: one per
folder of each ecosystem (`node.cdx.json` for the repo root, `node/e2e.cdx.json` for `e2e/`), one
per project for .NET, every one rebuilt and not only the one that changed;
only then does it build them, with the tools `${CLAUDE_PLUGIN_ROOT}/context/licence-sbom-tools.md`'s
table names. It returns an `sbom:` line. **It is report-only**: it never changes the verdict
and starts no fix loop. When it reads `not generated — <why>`, the Sparkle-files update's evidence line reads `not covered`, never a pass, naming
each ecosystem and folder not read; show the human the why at the phase gate.
