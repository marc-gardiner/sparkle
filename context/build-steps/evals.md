### Evals (report-only)

A project that turns `output-accuracy-evals` or `grounding` on (enforce or advise in
`quality.md`) has its eval suite read here (`docs/quality-programme-design.md` § The AI-specific family, design pass and § The eval runner).
The verifier gets the quality file and the task file, and after build
and lint runs `scripts/eval-run.sh --tag phase`, which decides everything: whether either dimension is on,
whether the phase is LLM work (`scripts/llm-surface.sh`), the command (`profile.md` §
Commands § Evals), and the run itself, from the checkout root with stdin closed and
a 600-second timeout. The command prints one `pass|fail <case-id> [<tag>...] [<key>=<value>...]`
line per case. `--tag phase` counts only the cases tagged `phase`: those are the cases a phase runs, and
the untagged ones run nightly (the nightly job runs the full set, with no `--tag`). A project with no
case tagged `phase` has every case counted, and the `evals:` line says so. The script keeps the lines
and the tag, for HEAD, in `<git common dir>/sparkle-reports/<slug>/evals.txt`, and the verifier returns
its `evals:` line: the share of counted cases that passed, and of those tagged `grounding` within them. **It is report-only**: it
never changes the verdict and starts no fix loop. The Sparkle-files update's evidence lines recompute each ratio
from that record (`scripts/quality-evidence.sh`); a malformed line, no lines, no command, the
timeout, or a non-zero exit with no lines is `not covered — <why>` there, never a pass. The run
calls the project's model, so it needs the project's API key where the verifier runs. Show the human
the line at the phase gate.
