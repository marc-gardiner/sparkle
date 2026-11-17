### API design and breaking changes (report-only)

A project that turns `interoperability` or `api-compatibility` on has its OpenAPI documents
checked here. The verifier gets the quality file and the task file, and after build and lint
runs:

- `scripts/api-spec-lint.sh`: Spectral lints every OpenAPI document in the repository against
  the project's own `.spectral.yaml` (which `/sparkle:ignite` writes from
  `templates/spectral-template.yaml`). Its `api-lint:` line counts the errors.
- `scripts/api-breaking.sh`: oasdiff compares each OpenAPI document the phase changed with
  HEAD's. Its `api-break:` line counts the ERR-level breaking changes.

Each script decides everything itself: whether its dimension is on, whether the phase is API
work (`scripts/api-surface.sh`), which files are OpenAPI documents (by their root `openapi` or
`swagger` field, not their name), and the run. A missing tool, document or ruleset reads
`not covered — <why>`, never a pass. **Both are report-only**: neither changes the verdict nor
starts a fix loop. The Sparkle-files update's evidence lines run the same scripts again
(`scripts/quality-evidence.sh`), so the reading is the script's, not a copy. Show the human
both lines at the phase gate; a Spectral error or a breaking change in an enforced dimension reads
`fail` there.
