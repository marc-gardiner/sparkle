# Quality Topology — propose `.sparkle/quality.md`, offer the CI it asks for, and show the first picture

Loaded by `context/ignite/ignite-flow.md § Quality Topology`, on every path (greenfield,
brownfield, refresh). Decided in
`docs/quality-programme-design.md § Where the topology lives`. `§ Offer the CI workflow` below then offers the CI workflow the topology asks
for (`docs/quality-programme-design.md § Ignite writes the CI`), and `§ Show the first picture` shows the sparkle profile beside what the
project already covers outside Sparkle (`docs/quality-programme-design.md § The baseline`).

`.sparkle/quality.md` says which quality dimensions the project enforces, only reports, turns
off, or marks `n/a — <reason>`. A dimension it does not list keeps the registry's default
(`${CLAUDE_PLUGIN_ROOT}/context/quality-registry.yaml`), so **a project with no `quality.md`
gets exactly what it always got**: fourteen enforced dimensions (api-security and llm-security
only on API and LLM work), four advised (readability-complexity, code-smells, naming-glossary, testability), every other one
off. This step
only ever proposes. **Nothing goes into `quality.md` until the human says yes.** The one other
write is the tracked item of the tracked-gaps step, which records what was asked and not answered.

## What there is to propose

Gather four things, from what the flow already has. The one new run is `llm-surface.sh`
below; do not otherwise re-scan the code.

**a. The surfaces.** Each is a fact with a file behind it, never a guess:

| Surface | Detected when |
|---|---|
| `ui` | a rendered UI: the E2E heuristic in `context/ignite/ignite-flow.md § Optional E2E Setup` (a `package.json`, `tsconfig.json` or `.html` file) **and** a UI component, page or template the code-facts explorer's SURFACES block names |
| `api` | the project serves an API: route or endpoint definitions, or an OpenAPI or GraphQL schema |
| `llm` | `bash ${CLAUDE_PLUGIN_ROOT}/scripts/llm-surface.sh <files>` exits 0 over the project's source files (Glob them by the extensions in `.sparkle/profile.md` § Layout's `New files` column) |
| `data-store` | a database client or ORM in the `ECOSYSTEM ===` manifests, or a migrations directory |
| `dependencies` | an `ECOSYSTEM ===` `manifest:` line names a file in the Manifest column of `${CLAUDE_PLUGIN_ROOT}/context/licence-sbom-tools.md`'s table (every manifest the probe lists except `tsconfig.json`), so an SBOM can be built |

**b. Quality targets the project's docs state.** The doc-digests explorer
(`context/ignite/brownfield-exploration.md § Two explorers, in parallel`) returns a QUALITY
block: a response-time budget, an uptime target, a WCAG level, a privacy rule, one line each with the
doc it came from. The code-facts explorer's SURFACES block (a UI, an API it serves, a model call, a data store it owns)
joins (a). On a re-run where neither explorer ran, take the surfaces from the probe and the
profile's Layout alone, and there are no stated targets. Read a target against this table; a target
with no row here is not proposed:

| Target is about | Dimension id |
|---|---|
| response time, latency | `latency` |
| users, data volume, growth | `capacity-scalability` |
| security, compliance | `code-security` |
| uptime, availability (RTO, RPO and backup lines go in the `recoverability` note) | `availability-slo` |
| privacy, data retention | `privacy` |
| accessibility | `accessibility` |
| languages, localisation | `internationalization` |
| browsers, platforms | `platform-support` |

**c. Commands the profile already records.** `.sparkle/profile.md` § Commands may already hold
Coverage (with its `Report:` line), Evals or Latency. A dimension that needs one of them is
proposed without asking when it is there (the sorted-checks step).

**d. What the project already covers**, from the probe's `QUALITY ===` section
(`templates/sparkle-probe.sh`, run once at discovery; do not run it again). Each
`covered: <dimension-id> <path>` line is a config file the project already has: a coverage
config (`diff-coverage`), a Dependabot or Renovate file (`supply-chain`), a linter's config
(`readability-complexity` and `code-smells`). A `surface: api <path>` line is an OpenAPI
document, and joins (a) as the `api` surface; it covers nothing, because Sparkle's own
`interoperability` and `api-compatibility` checkers read it (`§ Offer the API design ruleset` below offers the ruleset
the first one needs).
`covered: (none)` means there is nothing here.

**A config file never counts as a reading.** It says a tool is set up, not what the tool
found: it never makes a spoke met, never writes an evidence line, and never changes a mode on
its own. It also removes nothing from the proposal: a dependency bot is not a nightly
vulnerability count, and an overall coverage threshold is not diff coverage. The proposal shows
the file as a hint beside the dimension, and `§ Show the first picture` shows it beside the profile.

## Build the proposal

1. **What can be checked, sorted**, from the registry, by script
   (`docs/quality-programme-design.md § Licence compliance, read from the SBOM`):
   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh --propose <surface>[,<surface>...] --covered "<id>=<path>[,<id>=<path>...]" [--mode enforce] [--have <id>[,<id>...]] [--allow-list "<ids>"]
   ```
   It sorts every dimension that is off by default and fits the project (it applies to every
   project, or to a surface under `§ What there is to propose`) into three buckets:
   - **Ready**: it has a checker and a target and needs nothing from the project. It is printed
     ready to paste under `dimensions:`, as `advise` (reported, never blocks) with its pinned
     standard, under a comment saying why it fits. `--mode enforce` prints the same entries as
     `enforce`; `§ Ask, then write` asks which the human wants.
   - **Needs setup**: it has a checker and a target, but its reading needs something first. It is
     printed as a comment line, `<id> — needs <X> first — would catch: <what the dimension asks>`,
     and is not an entry. `<X>` is an allow-list, a coverage, eval or latency command, a Spectral
     ruleset, a `/sparkle:verify` browser run, or, for a nightly or weekly dimension
     (`supply-chain`, `tech-debt-freshness`, `flake-detection`), the scheduled CI workflow that
     runs it and records its reading, which `§ Offer the CI workflow` writes. When the human supplies the thing (the setup questions),
     run the command again with `--have <id>` (and `--allow-list` for licence-compliance) and it
     becomes an entry. A scheduled entry is always `advise`, even with `--mode enforce`: the check
     refuses `enforce` for it until its workflow exists and has recorded a reading.
   - **Cannot check yet**: no checker, or no target to measure against. It is one comment line
     with a count. Do not list them: that is Sparkle's own backlog, and the project cannot act on
     it.

   A dimension on by default is never proposed. `--covered` carries the `covered:` lines of `§ What there is to propose`, one
   `<id>=<path>` pair each, and is left out when the probe printed `covered: (none)`. A covered
   dimension stays in its bucket: the script names the config file beside it as a hint (your
   `jest.config.js` already measures coverage, so record its command as the Coverage command), and
   also lists the files as `covered outside Sparkle by <path>`. Use the output as it is; do not
   pick dimensions by reading the registry yourself. No surface detected: run it with
   `--propose ""`, because the dimensions that apply to every project still fit.

   **licence-compliance needs an allow-list**, so for the `dependencies` surface it is listed as
   needing one. Ask the human which licences the project accepts (SPDX ids, e.g. `MIT,
   Apache-2.0, BSD-3-Clause`), and any package to exempt with its reason
   (`; except <package> — <reason>`). Given an answer, pass it as `--allow-list "<ids>"`; the
   entry then carries it. No answer: it stays listed, and no entry is written (the `allow-list` check refuses an
   empty one).

   **latency has two halves**, and needs something first for an `api` or a `ui` surface. An API's reading
   runs the one command `.sparkle/profile.md` § Commands › `### Latency` declares, which prints
   one response time in ms per line. When an `api` surface was detected, ask the human for that
   command (when the profile has none) and write it there with the rest of the yes, then pass `--have latency`. No command: leave
   latency out of `quality.md`, because without one every API phase reads `not covered`. A UI's reading is its Core Web Vitals, measured by `/sparkle:verify`'s
   browser run (`docs/quality-programme-design.md § Core Web Vitals, read from the browser walk`), and needs no command: for a `ui`
   surface alone, keep latency when the project has a browser run (`/sparkle:verify` sets it up on its first one), or
   the human says it will (then pass `--have latency`). A task verified without a run reads `skipped`, never a pass.

   **output-accuracy-evals and grounding need the eval command**, and are listed for an `llm`
   surface only, each as needing it (`docs/quality-programme-design.md § The eval runner`). Their
   readings run the one command `.sparkle/profile.md` § Commands › `### Evals` declares, which
   prints one `pass|fail <case-id> [<tag>...]` line per case; a case tagged `grounding` counts for
   grounding too. Keep them in the proposal only when the profile already names a command, or
   the human gives one now (write it there with the rest of the yes), then pass `--have
   output-accuracy-evals,grounding`. No command: leave both out
   of `quality.md`, because without one every LLM phase reads `not covered`. Say that a
   run calls the project's model, so it costs model calls and needs the API key where the verifier and
   CI run.

   **diff-coverage needs a coverage command too.** It applies to every project, so it is listed as
   needing one; a coverage config the probe found is a hint, not an answer: record the command it
   runs. Its reading comes from the command and
   `Report:` path in `.sparkle/profile.md` § Commands › `### Coverage`, which runs the whole
   suite with coverage in the verifier. When the profile has none, ask the human for both and write them there with the yes, then
   pass `--have diff-coverage`. No command: leave diff-coverage out of `quality.md`, for the same reason as latency.

   **interoperability needs a Spectral ruleset.** Pass `--have interoperability` when the project
   root already has one, or the human says yes to the offer in `§ Offer the API design ruleset` to write it.
2. **Ask about what needs setup, then enter the stated targets** (the stated targets of `§ What there is to propose`).
   **First, ask for what each one needs.** A dimension is read only once it has what its reading
   runs on, and the sorted-checks step's output already says which lack it: its `<id> — needs <X> first` lines (the latency command, a coverage
   command and its `Report:` path, an allow-list, a ruleset, a browser run, a scheduled workflow).
   Ask about every one of those lines, not only the ones a stated target names, at most four to an
   `AskUserQuestion`. Skip a line whose bullet in `.sparkle/roadmap/quality-gaps.md` carries a
   `dismissed:` line: the human already said no. Each question names the dimension, what it would
   catch, the doc it came from when a stated target names it, and the one thing it needs, with
   these answers:
   - `Give it now`: the human types it (the command, the `Report:` path, the allow-list). Write it
     where the sorted-checks step says (profile.md § Commands, or `--allow-list`), then run it again with
     `--have <id>`; the dimension is now proposed, so the entry below takes the mode of `§ Ask, then write`.
   - `Point me at it`: a path in the repository that holds it (a script, a Makefile target, a report
     path). Read it, write the command or path it names the same way, and run the sorted-checks step again.
   - `Add it`: only for a need that is not typed, a browser run or a scheduled workflow. The
     human says yes; run the sorted-checks step again with `--have <id>`. For a scheduled dimension `§ Offer the CI workflow` then offers
     the workflow that reads it.
   - `Skip`: the dimension stays off, and the tracked-gaps step tracks it. A stated target's entry stays `off`
     with the doc's line as its note, and the question in `§ Ask, then write` says so.

   Nobody to ask (a non-interactive run): skip every one. A stated target whose id is not on the list
   needs nothing and is asked about nowhere. Then, one per dimension id, and where the
   surface step already proposed that id, add to its entry rather than writing a second one:
   - `mode`: the mode the human chose in `§ Ask, then write` when the surface step proposed it, otherwise `off`
     (it has a target, and nothing checks it yet; the check refuses `enforce` with no checker).
   - `standard`: only when the doc names one with its version (`WCAG 2.2 AA`,
     `OWASP ASVS 5.0.0 L1`); otherwise leave it out, and the registry's stands. `latency`'s
     standard names its Apdex target as `T=<whole number>ms` (`"Apdex T=500ms"`), or the check
     refuses it (the `apdex-target` check); a target response time the doc states in seconds is written in ms.
   - `threshold`: only when the doc states a number in the registry's unit for that id
     (`availability-slo` is a ratio: 99.9% is `"0.999"`). Anything else stays in the note.
   - The doc's line, word for word, under `## Notes` as `### <dimension-id>`, with a line
     `Stated in <doc path>, found by /sparkle:ignite on <YYYY-MM-DD>.`
3. **When `.sparkle/quality.md` already exists**, keep every entry it has. Propose only ids it
   does not list. Run the check on it first and show its result.

4. **Track what is not set up.** Every `needs setup` line still on the sorted-checks step's last run, because the
   human skipped it or nobody was there to ask, becomes a bullet in one tracked item,
   `.sparkle/roadmap/quality-gaps.md`, in the shape of `profile-gaps.md`
   (`context/ignite/brownfield-exploration.md § Gaps become one tracked item`): no `tasks:`
   graph, because Scout splits an item only when a human schedules it. Write it with the Write
   tool; it joins the init commit.

   ```markdown
   ---
   version: next
   status: proposed
   priority: low
   created: <today>
   ---

   # Set up the quality checks that need something first

   ## Why it matters
   - `<dimension id>` — needs <X>; would catch: <the line's would-catch text>
   ```

   One bullet per dimension, copied from the line the sorted-checks step printed. `/sparkle:roadmap view` already
   shows a `proposed` item as unassessed. A re-run of ignite closes a bullet by getting the thing:
   when the sorted-checks step no longer prints the line (the human gave it, or `--have <id>` moved it to an
   entry), the bullet goes. A human closes one by writing a line `dismissed: <reason>` under it;
   the next ignite does not ask about that dimension again and does not add its bullet a second
   time. The file goes (`git rm`) when no bullet is left. Nothing to track (no `needs setup` line):
   write no file, and remove one an earlier run left.

Nothing to propose (no ready entry and no stated quality target) → write the item of the tracked-gaps step when
it has bullets, then go straight to `§ Offer the CI workflow`, silently, and `§ Show the first picture` after it. No file is the right state:
the defaults apply. A covered list alone is not a proposal: it adds no entry, so it waits for `§ Show the first picture`.

## Ask, then write

Show the whole `quality.md` that would be written (the `advise` entries from `§ Build the proposal`, with the
"needs X first" list under it, and say it is tracked in `.sparkle/roadmap/quality-gaps.md`). Then ask once:

```
Write .sparkle/quality.md?
  advise  — report each dimension on every task, never block a pull request (recommended)
  enforce — the same dimensions, and a pull request fails when one is below target
  [advise/enforce/N/edit]
```

**Each answer's label says the mode it writes**, and the question says what is in the file, so the
human never reads `advise` and gets `off`. Entries from the sorted-checks step are `advise` or `enforce`; an entry from a
stated target that nothing can read yet (the setup questions above, skipped or unanswered) is `off`. When the file
holds stated targets at `off` only, do not offer `advise` or `enforce`. Name each target and what it
still needs, and ask:

```
Write .sparkle/quality.md? It records <each target, with its doc> as off, as a note: nothing is
checked until <what each needs>.
  off — record the targets as notes, check nothing (recommended)
  [off/N/edit]
```

When the file holds both kinds, the `advise` label names the entries it writes at `advise` and says the
others stay `off`.

`advise` is the recommended answer when the sorted-checks step proposed entries: the human can raise one dimension to
`enforce` later, once the project's numbers show it can meet the target. Re-run the proposal with `--mode enforce` for
the `enforce` answer, and show it again before writing.

- **N** → write nothing, change nothing, and go on to `§ Offer the API design ruleset`.
- **edit** → take the human's changes, show the result again, ask again.
- **advise** or **enforce** →
  1. Write `.sparkle/quality.md` from `${CLAUDE_PLUGIN_ROOT}/templates/quality-template.md`
     (Read and Write tools), with the entries under `dimensions:` and the notes under
     `## Notes`; on an existing file, add the new entries and notes to it.
  2. Check it:
     ```bash
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh .sparkle/quality.md
     ```
     Exit 1 → show each `FAIL` line, correct those entries with the human, and run it again.
     Never go on with a file that fails.
  3. Add `.sparkle/quality.md` to the init summary. It joins the init commit
     (`context/ignite/ignite-flow.md § Commit Init Writes (Branch Routing)`), and so does any command
     the human gave for the profile's `## Commands` (Latency, Evals or Coverage).
  4. When a command was written into `.sparkle/profile.md` (a Latency, Evals or Coverage the human
     gave), run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh`; its `commands` check holds each to its
     shape (Evals and Latency one command line, Coverage a `Report:` line). Never go on with a
     profile that fails.
  5. Go on to `§ Offer the API design ruleset`, then `§ Offer the CI workflow`: the topology just changed, so the ruleset and the CI it asks for
     may have too.

## Offer the API design ruleset, then write it on yes

Run this only when the effective topology turns `interoperability` on (enforce or advise:
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh --effective` lists it) and the
project root has no Spectral ruleset (`.spectral.yaml`, `.spectral.yml`, `.spectral.json` or
`.spectral.js`). Otherwise go straight to `§ Offer the CI workflow`.

`scripts/api-spec-lint.sh` lints the project's OpenAPI documents with Spectral against the
project's own ruleset, and reads `not covered` without one (`docs/quality-programme-design.md § API design conformance`). Sparkle's template carries `spectral:oas` and the API design rules
(`context/api-rest-requirements.md` § API design rules). Show its rule list, then ask once:

```
Write .spectral.yaml (Spectral's OpenAPI rules plus Sparkle's ten API design rules; the project owns it after this)? [y/N]
```

- **y** → Read `${CLAUDE_PLUGIN_ROOT}/templates/spectral-template.yaml` and Write it, unchanged,
  to `.spectral.yaml` at the project root. Add it to the init summary; it joins the init commit.
  Tell the human the lint needs Spectral where the verifier runs: `npm install --save-dev
  @stoplight/spectral-cli@6.17.0` (or on PATH); the generated CI fetches it itself.
- **N** → write nothing. Add to the final summary: `interoperability is on and there is no
  .spectral.yaml, so every API phase reads it as not covered`.

Then go on to `§ Offer the CI workflow`.

## Offer the CI workflow, then write it on yes

This runs every time this file runs, whatever the answer to `§ Ask, then write` was: at setup, and right after it
changes `quality.md`. `scripts/quality-ci.sh` writes the GitHub Actions workflow the topology
asks for into `.github/workflows/` (`sparkle-quality-per-pr.yml`, and `sparkle-quality-nightly.yml`
or `-weekly.yml` when a scheduled dimension it can run is on), starting with
the commands the verifier of `/sparkle:build` runs, so a pull request is held to the checks each phase
passed, and adding the sparkle verdict (`scripts/quality-profile.sh --verdict`) on the metadata
branch named in `.sparkle/sparkle-config.md`. Like `§ Ask, then write`, it only proposes: **nothing is written until the human says yes.**

Run `§ Offer the API design ruleset` first if this run has not been through it: the API steps the workflow writes need the
ruleset it offers.

**a. The commands.** `scripts/quality-ci.sh` reads them itself, from `.sparkle/profile.md`
§ Commands in the working tree (`scripts/lib/profile.sh`, `profile_command`), so it takes no flag for
them. They are the commands the verifier of `/sparkle:build` runs: Full Suite is the tests, Build the build, and
Lint then Type Check the lint, one per line. A category with no command reads `n/a`; a `None: <reason>`
line is the project saying it has none. Ignite's brownfield explorer recorded them at setup; this step
does not find them again.

**The install is recorded in the profile too** (`docs/quality-programme-design.md § One recorded install`). What a fresh runner needs before
those, which the verifier never runs because the developer's machine already has it, is the `### Install`
block of `.sparkle/profile.md` § Commands (`templates/profile-template.md` lays it out). The script
writes that block into the per-pr file's install step, and the nightly file's
`scripts/recorded-install.sh` reads the same block when it runs, so both install the same thing. When
the profile has no `### Install` and the lockfile implies one (`npm ci` for a `package-lock.json`,
`bun install --frozen-lockfile` for a `bun.lock` or `bun.lockb`, `pip install -e .` for a
`pyproject.toml`; nothing for .NET, whose `dotnet test` restores its own packages), propose that
command: write it into the profile (the heading and block, in the format's place in `## Commands`)
before the preview in c, say in e that you did, and on a no in e put the profile back as it was.
Nothing needs installing: leave the profile alone, and the per-pr file says `install: none`.

**b. No test, build or lint command.** When `## Commands` has no Full Suite, Build, Lint or Type
Check command, do not run the script: it refuses, because a job with nothing to run would check
nothing. Tell the human, put the same line in the final summary, and go on with setup:

```
No test, build or lint command is recorded, so no CI workflow was written. Record them in
.sparkle/profile.md (Commands), then run /sparkle:ignite again.
```

**c. Preview.** Generate into a temporary folder, so nothing lands in `.github/workflows/` yet:

```bash
P=$(mktemp -d)
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-ci.sh --out "$P"
```

Exit 1 means the topology fails its own check, and exit 2 that the script could not run (or that it
found no command to run): show its lines, write nothing, say so in the final summary, and go on with
setup.

**d. When the workflow already exists**, check it before asking anything:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-ci.sh --check
for f in "$P"/*; do diff --strip-trailing-cr ".github/workflows/${f##*/}" "$f"; done
```

The check passes and no file differs from its preview → it is current: no question, and the
final summary says `current`. Otherwise show the check's `FAIL` lines and the differences, and
ask in e. An `edited` line means someone changed the file by hand; say that a yes replaces
their edit.

**d2. When the project's own CI already runs every one of those commands, do not offer it.** Run this
only when the per-pr workflow is not on disk yet and the preview holds that one file alone (a nightly
or weekly file is something the project's CI does not run, so it keeps the offer). Take the commands
`scripts/quality-ci.sh` would run: each line of `## Commands` › Full Suite, Build, Lint and Type
Check, leaving out an `n/a` or `None:` category. For each, ask the parity script whether any workflow
runs it, giving that one command as the only one the verifier ran:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/ci-parity.sh --ran "<one command>"
```

Its last line is `ci: <N> of <M> workflow command(s) not run by the verifier`. The project's CI runs the
command when `<N>` is less than `<M>` (at least one `run:` line matched it exactly, after spaces are
collapsed). `ci: n/a — ...` means there is no workflow to compare, so go on to e as usual. When every command is
run by some workflow, write nothing and ask nothing: the file would only repeat the project's CI and
add the `sparkle-verdict` job. Add to the final summary, in one line:
`CI workflow: not offered — your CI already runs <the commands>; it would add only the sparkle-verdict job.`
When a command is not found (CI runs it written another way, or not at all), go on to e as usual:
a wrong "not found" costs one question, and a fuzzy match could hide a real gap.

**e. Ask.** With no workflow yet, show every file in the preview in full. Then, every time
before the question, show what the files check, so the human can answer from what they know of
the project. The script prints it; show its lines as they are, and do not write your own:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-ci.sh --summary
```

It names each command the per-pr job runs and what fails it, every dimension the
`sparkle-verdict` job gates with the question that dimension asks, the advised ones it only shows,
what no file covers, and what each nightly or weekly file reads. Then show what the
`sparkle-verdict` job needs, because the job fails every pull request until the human does it
(`docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step`):

```
The sparkle-verdict job checks Sparkle out from its private repository, pinned at
v<this Sparkle's version>, so it needs a repository secret named SPARKLE_TOKEN. Create a
fine-grained personal access token with read-only Contents access to marc-gardiner/sparkle,
then, from this project:
  gh secret set SPARKLE_TOKEN
Without it the job fails with a message naming the secret.
```

The token needs read-only **Contents** access to `marc-gardiner/sparkle` and nothing else. A
collaborator on that repository who does not own it cannot scope a fine-grained token to it, and
needs a classic token instead (`docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step`). When the preview has a nightly or weekly
file, also say what it does: on its schedule it runs that dimension's checker and pushes the
reading to the `sparkle-readings` branch, which it creates on its first run (`contents: write`;
`docs/quality-programme-design.md § Scheduled readings get a home`). That branch must not be protected. It also opens a GitHub issue for each
enforced dimension that fails or cannot be read, comments on it while it keeps failing, and
closes it when the dimension passes (`issues: write`; `docs/quality-programme-design.md § A failed scheduled run opens an issue`). Then ask once:

```
Write the CI workflow (.github/workflows/<each file in the preview>)? [y/N/edit]
```

- **N** → write nothing. Add to the final summary: `CI workflow not written — run
  /sparkle:ignite again to be asked again.`
- **edit** → take the human's changes to the commands (they go into `.sparkle/profile.md` § Commands; the workflow file itself is generated, and
  `--check` fails a hand edit), run c again, show the result, and ask again.
- **y** →
  1. Run the same command without `--out`, so it writes into `.github/workflows/`, then
     `quality-ci.sh --check`. It must pass; on exit 1 show the `FAIL` lines and stop.
  2. Add the workflow to the final summary, with `set the SPARKLE_TOKEN repository secret
     before the first pull request` unless the human said it is already set. It is a `.github/` write:
     `context/ignite/ignite-flow.md § Commit Init Writes (Branch Routing)` says where it is
     committed.

## Show the first picture, beside what the project already covers

This runs last, every time this file runs, whatever the answers above were (the baseline; `docs/quality-programme-design.md § The baseline`). It draws the project's first sparkle profile, so
a brownfield project sees where it stands before its first task, and puts the covered list of `§ What there is to propose`
next to it.

**a. The profile.** From the project root:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-profile.sh --ref <metadata_branch> --as-of "$(date -u +%Y-%m-%d)"
```

`--as-of` is today's UTC date, which a nightly or weekly reading is judged against (`docs/quality-programme-design.md § Scheduled readings get a home`). Show its text table as it prints it; do not summarise or recompute it. On a first ignite every
chosen dimension is hollow, because no task has measured it yet: say that in one line under it.
Exit 2 (no commit yet, or not a git repository, so there is no `<metadata_branch>` to read) or
exit 1 → show its lines in place of the table, and go on to b.

**b. The covered list**, under the profile, from the `covered:` lines of `§ What there is to propose`, one line per
dimension:

```
Covered outside Sparkle (config files, not readings):
  <dimension-id> — <path>[, <path>...]
```

The profile above is drawn from readings only. **A config file never counts as a reading**:
the list sits beside the picture, never in it. It makes no spoke met, writes no evidence line,
and changes no mode. No `covered:` line (the probe printed `covered: (none)`) → show the
profile alone, ask nothing, and the step is done.

**c. Ask once**, only when the list has a line:

```
Copy this list into .sparkle/quality.md's Notes? [y/N]
```

- **N** → write nothing; the list is shown, not kept.
- **y** →
  1. Under `## Notes`, one `### <dimension-id>` heading per covered dimension (add to a heading
     already there rather than writing a second), with the line
     `Covered outside Sparkle by <path>[, <path>...]. Found by /sparkle:ignite on <YYYY-MM-DD>; a config file is not a reading.`
     No `quality.md` yet → write it from `${CLAUDE_PLUGIN_ROOT}/templates/quality-template.md`
     with an empty `dimensions:` list, so every dimension keeps its default, and these notes.
     Nothing goes under `dimensions:`: a note changes no mode.
  2. Check it, as in `§ Ask, then write`:
     ```bash
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh .sparkle/quality.md
     ```
     It must pass; on exit 1 show the `FAIL` lines and correct them with the human.
  3. Add `.sparkle/quality.md` to the init summary; it joins the init commit
     (`context/ignite/ignite-flow.md § Commit Init Writes (Branch Routing)`).
