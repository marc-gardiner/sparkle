# Quality Topology — propose `.sparkle/quality.md`, offer the CI it asks for, and show the first picture

Loaded by `context/ignite/ignite-flow.md § Quality Topology`, on every path (greenfield,
brownfield, refresh). ROADMAP.md Phase 87, Wave 2 item 3; decided in
`docs/quality-programme-design.md` § 4. § 4 below then offers the CI workflow the topology asks
for (Wave 3b item 1c, design record § 18), and § 5 shows the sparkle profile beside what the
project already covers outside Sparkle (Wave 3c, design record § 26).

`.sparkle/quality.md` says which quality dimensions the project enforces, only reports, turns
off, or marks `n/a — <reason>`. A dimension it does not list keeps the registry's default
(`${CLAUDE_PLUGIN_ROOT}/context/quality-registry.yaml`), so **a project with no `quality.md`
gets exactly what it always got**: fourteen enforced dimensions (api-security and llm-security
only on API and LLM work), three advised (readability-complexity, code-smells, naming-glossary), every other one
off. This step
only ever proposes. **Nothing is written until the human says yes.**

## 1. What there is to propose

Gather four things, from what the flow already has. The one new run is `llm-surface.sh`
below; do not otherwise re-scan the code.

**a. The surfaces.** Each is a fact with a file behind it, never a guess:

| Surface | Detected when |
|---|---|
| `ui` | a rendered UI: the E2E heuristic in `context/ignite/ignite-flow.md § Optional E2E Setup` (a `package.json`, `tsconfig.json` or `.html` file) **and** a UI component, page or template E1's SURFACES block names |
| `api` | the project serves an API: route or endpoint definitions, or an OpenAPI or GraphQL schema |
| `llm` | `bash ${CLAUDE_PLUGIN_ROOT}/scripts/llm-surface.sh <files>` exits 0 over the project's source files (Glob them by the extensions in `.sparkle/profile.md` § Layout's `New files` column) |
| `data-store` | a database client or ORM in the `ECOSYSTEM ===` manifests, or a migrations directory |
| `dependencies` | an `ECOSYSTEM ===` `manifest:` line names a file in the Manifest column of `${CLAUDE_PLUGIN_ROOT}/context/licence-sbom-tools.md`'s table (every manifest the probe lists except `tsconfig.json`), so an SBOM can be built |

**b. Quality targets the project's docs state.** The brownfield doc explorer (E2,
`context/ignite/brownfield-exploration.md § Step 2: Two explorers, in parallel`) returns a QUALITY
block: a response-time budget, an uptime target, a WCAG level, a privacy rule, one line each with the
doc it came from. E1's SURFACES block (a UI, an API it serves, a model call, a data store it owns)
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
proposed without asking when it is there (§ 2 step 1).

**d. What the project already covers**, from the probe's `QUALITY ===` section
(`templates/sparkle-probe.sh`, run once at discovery; do not run it again). Each
`covered: <dimension-id> <path>` line is a config file the project already has: a coverage
config (`diff-coverage`), a Dependabot or Renovate file (`supply-chain`), a linter's config
(`readability-complexity` and `code-smells`). A `surface: api <path>` line is an OpenAPI
document, and joins (a) as the `api` surface; it covers nothing, because Sparkle's own
`interoperability` and `api-compatibility` checkers read it (§ 3b below offers the ruleset
the first one needs).
`covered: (none)` means there is nothing here.

**A config file never counts as a reading.** It says a tool is set up, not what the tool
found: it never makes a spoke met, never writes an evidence line, and never changes a mode on
its own. It only stops the proposal offering a dimension the project already covers, and is
shown beside the profile in § 5.

## 2. Build the proposal

1. **What can be checked, recommended**, from the registry, by script
   (`docs/quality-programme-design.md` § 31):
   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh --propose <surface>[,<surface>...] --covered "<id>=<path>[,<id>=<path>...]" [--mode enforce] [--have <id>[,<id>...]] [--allow-list "<ids>"]
   ```
   It prints, ready to paste under `dimensions:`, every dimension that is off by default, has
   a checker, a target and a per-phase reading, fits the project, **and can be read on it now**, as
   `advise` (reported, never blocks) with its pinned standard, each
   under a comment saying why it fits: it applies to every project, or to a surface in § 1 a.
   `--mode enforce` prints the same entries as `enforce`; § 3 asks which the human wants.
   A dimension whose reading needs something the project must supply is not proposed: it is listed
   as `<id> — needs <X> first` (an allow-list, a coverage command, an eval command, a latency
   command or a browser walk, a Spectral ruleset). When the human supplies it (below), run the
   command again with `--have <id>` (and `--allow-list` for licence-compliance) and it becomes an
   entry. It lists as comments the ones that fit but that nothing measures against a target yet
   ("not yet checkable"). A dimension on by default is never proposed. `--covered` carries
   § 1 d's `covered:` lines, one `<id>=<path>` pair each, and is left out when the probe
   printed `covered: (none)`.
   A covered dimension is never proposed: the script lists it as
   `covered outside Sparkle by <path>` instead, and adds no entry for it. Use its output as it is; do not pick dimensions by reading
   the registry yourself. No surface detected: run it with `--propose ""`, because the
   dimensions that apply to every project are still recommended.

   **licence-compliance needs an allow-list**, so for the `dependencies` surface it is listed as
   needing one. Ask the human which licences the project accepts (SPDX ids, e.g. `MIT,
   Apache-2.0, BSD-3-Clause`), and any package to exempt with its reason
   (`; except <package> — <reason>`). Given an answer, pass it as `--allow-list "<ids>"`; the
   entry then carries it. No answer: it stays listed, and no entry is written (QT9 refuses an
   empty one).

   **latency has two halves**, and needs something first for an `api` or a `ui` surface. An API's reading
   runs the one command `.sparkle/profile.md` § Commands › `### Latency` declares, which prints
   one response time in ms per line. When an `api` surface was detected, ask the human for that
   command (when the profile has none) and write it there with the rest of the yes, then pass `--have latency`. No command: leave
   latency out of `quality.md`, because without one every API phase reads `not covered`. A UI's reading is its Core Web Vitals, measured by `/sparkle:verify`'s
   browser walk (`docs/quality-programme-design.md` § 69), and needs no command: for a `ui`
   surface alone, keep latency when the project has a browser walk (`/sparkle:verify` sets it up on its first one), or
   the human says it will (then pass `--have latency`). A task verified without a walk reads `skipped`, never a pass.

   **output-accuracy-evals and grounding need the eval command**, and are listed for an `llm`
   surface only, each as needing it (`docs/quality-programme-design.md` § 64). Their
   readings run the one command `.sparkle/profile.md` § Commands › `### Evals` declares, which
   prints one `pass|fail <case-id> [<tag>...]` line per case; a case tagged `grounding` counts for
   grounding too. Keep them in the proposal only when the profile already names a command, or
   the human gives one now (write it there with the rest of the yes), then pass `--have
   output-accuracy-evals,grounding`. No command: leave both out
   of `quality.md`, because without one every LLM phase reads `not covered`. Say that a
   run calls the project's model, so it costs model calls and needs the API key where Step 7 and
   CI run.

   **diff-coverage needs a coverage command too.** It applies to every project, so it is
   recommended unless the probe found a coverage config. Its reading comes from the command and
   `Report:` path in `.sparkle/profile.md` § Commands › `### Coverage`, which runs the whole
   suite with coverage at Step 7. When the profile has none, ask the human for both and write them there with the yes, then
   pass `--have diff-coverage`. No command: leave diff-coverage out of `quality.md`, for the same reason as latency.

   **interoperability needs a Spectral ruleset.** Pass `--have interoperability` when the project
   root already has one, or the human says yes to § 3b's offer to write it.
2. **Entries for the stated targets** (§ 1 b). **First, ask for what each one needs.** A target is
   read only once its dimension has what its reading runs on, and step 1's output already says which
   dimensions lack it: its `<id> — needs <X> first` lines (the latency command for a `latency` target,
   a coverage command and its `Report:` path, an allow-list). Take every stated target whose id is on
   that list and ask once, one `AskUserQuestion` for all of them. Each question names the target, the
   doc it came from and the one thing it needs, with three answers:
   - `Give it now`: the human types it (the command, the `Report:` path, the allow-list). Write it
     where § 2 step 1 says (profile.md § Commands, or `--allow-list`), then run step 1 again with
     `--have <id>`; the dimension is now proposed, so the entry below takes the mode of § 3.
   - `Point me at it`: a path in the repository that holds it (a script, a Makefile target, a report
     path). Read it, write the command or path it names the same way, and run step 1 again.
   - `Skip`: the entry stays `off` with the doc's line as its note, and the question in § 3 says so.

   Nobody to ask (a non-interactive run): skip every one. A stated target whose id is not on the list
   needs nothing and is asked about nowhere. Then, one per dimension id, and where the
   surface step already proposed that id, add to its entry rather than writing a second one:
   - `mode`: the mode the human chose in § 3 when the surface step proposed it, otherwise `off`
     (it has a target, and nothing checks it yet; the check refuses `enforce` with no checker).
   - `standard`: only when the doc names one with its version (`WCAG 2.2 AA`,
     `OWASP ASVS 5.0.0 L1`); otherwise leave it out, and the registry's stands. `latency`'s
     standard names its Apdex target as `T=<whole number>ms` (`"Apdex T=500ms"`), or the check
     refuses it (QT10); a target response time the doc states in seconds is written in ms.
   - `threshold`: only when the doc states a number in the registry's unit for that id
     (`availability-slo` is a ratio: 99.9% is `"0.999"`). Anything else stays in the note.
   - The doc's line, word for word, under `## Notes` as `### <dimension-id>`, with a line
     `Stated in <doc path>, found by /sparkle:ignite on <YYYY-MM-DD>.`
3. **When `.sparkle/quality.md` already exists**, keep every entry it has. Propose only ids it
   does not list. Run the check on it first and show its result.

Nothing to propose (no recommendation and no stated quality target) → go straight to § 4,
silently, and § 5 after it. No file is the right state: the defaults apply. A covered list alone is not a
proposal: it adds no entry, so it waits for § 5.

## 3. Ask, then write

Show the whole `quality.md` that would be written (the `advise` entries from § 2, with the
"needs X first" list under it). Then ask once:

```
Write .sparkle/quality.md?
  advise  — report each dimension on every task, never block a pull request (recommended)
  enforce — the same dimensions, and a pull request fails when one is below target
  [advise/enforce/N/edit]
```

**Each answer's label says the mode it writes**, and the question says what is in the file, so the
human never reads `advise` and gets `off`. Entries from step 1 are `advise` or `enforce`; an entry from a
stated target that nothing can read yet (step 2 above, skipped or unanswered) is `off`. When the file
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

`advise` is the recommended answer when step 1 proposed entries: the human can raise one dimension to
`enforce` later, once the project's numbers show it can meet the target. Re-run the proposal with `--mode enforce` for
the `enforce` answer, and show it again before writing.

- **N** → write nothing, change nothing, and go on to § 3b.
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
     gave), run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh`; its P7 holds each to its
     shape (Evals and Latency one command line, Coverage a `Report:` line). Never go on with a
     profile that fails.
  5. Go on to § 3b, then § 4: the topology just changed, so the ruleset and the CI it asks for
     may have too.

## 3b. Offer the API design ruleset, then write it on yes

Run this only when the effective topology turns `interoperability` on (enforce or advise:
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh --effective` lists it) and the
project root has no Spectral ruleset (`.spectral.yaml`, `.spectral.yml`, `.spectral.json` or
`.spectral.js`). Otherwise go straight to § 4.

`scripts/api-spec-lint.sh` lints the project's OpenAPI documents with Spectral against the
project's own ruleset, and reads `not covered` without one (`docs/quality-programme-design.md`
§ 45). Sparkle's template carries `spectral:oas` and the API design rules
(`context/api-rest-requirements.md` § API design rules). Show its rule list, then ask once:

```
Write .spectral.yaml (Spectral's OpenAPI rules plus Sparkle's ten API design rules; the project owns it after this)? [y/N]
```

- **y** → Read `${CLAUDE_PLUGIN_ROOT}/templates/spectral-template.yaml` and Write it, unchanged,
  to `.spectral.yaml` at the project root. Add it to the init summary; it joins the init commit.
  Tell the human the lint needs Spectral where Step 7 runs: `npm install --save-dev
  @stoplight/spectral-cli@6.17.0` (or on PATH); the generated CI fetches it itself.
- **N** → write nothing. Add to the final summary: `interoperability is on and there is no
  .spectral.yaml, so every API phase reads it as not covered`.

Then go on to § 4.

## 4. Offer the CI workflow, then write it on yes

This runs every time this file runs, whatever § 3's answer was: at setup, and right after § 3
changes `quality.md`. `scripts/quality-ci.sh` writes the GitHub Actions workflow the topology
asks for into `.github/workflows/` (`sparkle-quality-per-pr.yml`, and `sparkle-quality-nightly.yml`
or `-weekly.yml` when a scheduled dimension it can run is on), starting with
the commands `/sparkle:build` Step 7 runs, so a pull request is held to the checks each phase
passed, and adding the sparkle verdict (`scripts/quality-profile.sh --verdict`) on the metadata
branch named in `.sparkle/sparkle-config.md`. Like § 3, it only proposes: **nothing is written until the human says yes.**

Run § 3b first if this run has not been through it: the API steps the workflow writes need the
ruleset it offers.

**a. The commands.** `scripts/quality-ci.sh` reads them itself, from `.sparkle/profile.md`
§ Commands in the working tree (`scripts/lib/profile.sh`, `profile_command`), so it takes no flag for
them. They are the commands `/sparkle:build` Step 7 runs: Full Suite is the tests, Build the build, and
Lint then Type Check the lint, one per line. A category with no command reads `n/a`; a `None: <reason>`
line is the project saying it has none. Ignite's brownfield explorer recorded them at setup; this step
does not find them again.

**The install is recorded in the profile too** (design record § 53). What a fresh runner needs before
those, which Step 7 never runs because the developer's machine already has it, is the `### Install`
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
ask in e. A `QC3 edited` line means someone changed the file by hand; say that a yes replaces
their edit.

**d2. When the project's own CI already runs every one of those commands, do not offer it.** Run this
only when the per-pr workflow is not on disk yet and the preview holds that one file alone (a nightly
or weekly file is something the project's CI does not run, so it keeps the offer). Take the commands
`scripts/quality-ci.sh` would run: each line of `## Commands` › Full Suite, Build, Lint and Type
Check, leaving out an `n/a` or `None:` category. For each, ask the parity script whether any workflow
runs it, giving that one command as the only one Step 7 ran:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/ci-parity.sh --ran "<one command>"
```

Its last line is `ci: <N> of <M> workflow command(s) not run by Step 7`. The project's CI runs the
command when `<N>` is less than `<M>` (at least one `run:` line matched it exactly, after spaces are
collapsed). `ci: n/a — ...` means there is no workflow to compare, so go on to e as usual. When every command is
run by some workflow, write nothing and ask nothing: the file would only repeat the project's CI and
add the `sparkle-verdict` job. Add to the final summary, in one line:
`CI workflow: not offered — your CI already runs <the commands>; it would add only the sparkle-verdict job.`
When a command is not found (CI runs it written another way, or not at all), go on to e as usual:
a wrong "not found" costs one question, and a fuzzy match could hide a real gap.

**e. Ask.** With no workflow yet, show every file in the preview in full. Then, every time
before the question, show what its `sparkle-verdict` job needs, because the job fails every pull
request until the human does it (design record § 34):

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
needs a classic token instead (design record § 34). When the preview has a nightly or weekly
file, also say what it does: on its schedule it runs that dimension's checker and pushes the
reading to the `sparkle-readings` branch, which it creates on its first run (`contents: write`;
design record § 46). That branch must not be protected. It also opens a GitHub issue for each
enforced dimension that fails or cannot be read, comments on it while it keeps failing, and
closes it when the dimension passes (`issues: write`; § 54). Then ask once:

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

## 5. Show the first picture, beside what the project already covers

This runs last, every time this file runs, whatever the answers above were (ROADMAP.md Phase
87 Wave 3c, the baseline; design record § 26). It draws the project's first sparkle profile, so
a brownfield project sees where it stands before its first task, and puts § 1 d's covered list
next to it.

**a. The profile.** From the project root:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-profile.sh --ref <metadata_branch> --as-of "$(date -u +%Y-%m-%d)"
```

`--as-of` is today's UTC date, which a nightly or weekly reading is judged against (design record
§ 46). Show its text table as it prints it; do not summarise or recompute it. On a first ignite every
chosen dimension is hollow, because no task has measured it yet: say that in one line under it.
Exit 2 (no commit yet, or not a git repository, so there is no `<metadata_branch>` to read) or
exit 1 → show its lines in place of the table, and go on to b.

**b. The covered list**, under the profile, from § 1 d's `covered:` lines, one line per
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
  2. Check it, as in § 3:
     ```bash
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh .sparkle/quality.md
     ```
     It must pass; on exit 1 show the `FAIL` lines and correct them with the human.
  3. Add `.sparkle/quality.md` to the init summary; it joins the init commit
     (`context/ignite/ignite-flow.md § Commit Init Writes (Branch Routing)`).
