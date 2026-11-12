# Network calls

Sparkle's own scripts and hooks make a small set of outbound calls. This page lists every one:
what makes it, when, what it sends, and where. It covers Sparkle's files only. It does not
cover what Claude Code itself sends to Anthropic, or what your project's own tests and install
scripts do.

Nothing in Sparkle sends your source code to a third party. Several calls send package names,
so a private project's dependency list can leave your machine. Those are marked below.

## Your own git remote and GitHub

| What | When | What it sends | Where |
|---|---|---|---|
| `git fetch origin --prune`, `git ls-remote` | Every command's preflight; `/sparkle:ignite`'s probe; the scheduled `record` step | Nothing but the git protocol request | Your `origin` remote |
| `git push` | `/sparkle:close` (your task branch); the scheduled `record` step (the `sparkle-readings` branch) | The commits you are pushing | Your `origin` remote |
| `gh pr create`, `gh pr edit`, `gh pr list`, `gh pr view` | `/sparkle:close` | Branch name, PR title, body and labels | GitHub, through your `gh` login |
| `gh pr checks`, `gh run view --log-failed`, `gh run list` | The plan view (`scout-ready.sh`); CI repair (`ci-repair-gate.sh`) | A PR number or branch name. It only reads. | GitHub, through your `gh` login |
| `gh issue list`, `create`, `comment`, `close` | The scheduled `record` job, through `scheduled-issues.sh` | A dimension name, its reading line, the run link | Your repository's issues, using the workflow's own token |
| `gh auth status` | `/sparkle:ignite`'s probe | Nothing. It reports whether you are logged in. | Local `gh` state |

## Package registries and vulnerability data

These calls happen in a scheduled workflow (supply-chain and tech-debt-freshness), or when you
run the same script by hand.

| What | When | What it sends | Where |
|---|---|---|---|
| `osv-scanner scan source` (`scripts/dependency-audit.sh`) | Nightly workflow when supply-chain is on | Dependency information from your lockfiles. OSV-Scanner's [offline mode](https://google.github.io/osv-scanner/usage/offline-mode/) is the one that "will not ... send any project or dependency information anywhere", so the default online mode does. | OSV.dev, run by Google |
| `curl https://api.deps.dev/v3/systems/<npm or nuget>/packages/<name>` (`scripts/lib/deps-dev.sh`) | Nightly workflow when tech-debt-freshness is on | Package names, one request each, no versions. [deps.dev API](https://docs.deps.dev/api/v3/) | deps.dev, run by Google |
| `npx --yes @cyclonedx/cdxgen@12.9.1` with `FETCH_LICENSE=true` | `/sparkle:build`'s verifier, for a Bun project with licence-compliance on (`context/licence-sbom-tools.md`) | Package names, to look up each licence ([cdxgen README](https://github.com/cdxgen/cdxgen#resolving-licenses)) | The package registry |
| The SBOM tools in `context/licence-sbom-tools.md` (`npm sbom`, `cyclonedx-py`, the .NET tool and others) | `/sparkle:build`'s verifier, when licence-compliance is on and a dependency file changed | Whatever that tool sends. It is installed by you or by the step, then runs on your machine. | Each tool's own registry |

## Tools fetched at run time

Each is pinned to an exact version. Sparkle does not fetch anything unpinned.

| What | When | What it sends | Where |
|---|---|---|---|
| `go install` of OSV-Scanner, oasdiff | The generated CI workflows | A request for the pinned module version | The Go module proxy |
| `npx --yes --package=@stoplight/spectral-cli@6.17.0` | The generated per-PR workflow, when interoperability is on | A request for the pinned package | The npm registry |
| `npm install` of StrykerJS, `dotnet tool install dotnet-stryker`, `pip install mutmut` (`scripts/mutation-sweep.sh`) | The weekly mutation sweep, when `.sparkle/mutation.md` exists | A request for the pinned package | npm, NuGet or PyPI |
| `actions/checkout`, `setup-go`, `upload-artifact`, `download-artifact`, pinned by commit SHA | The generated workflows | Standard GitHub Actions traffic | GitHub |
| A second checkout of `marc-gardiner/sparkle` at the release tag, using your `SPARKLE_TOKEN` secret | The generated workflows | The token, to GitHub only | GitHub |

## Agents

| What | When | What it sends | Where |
|---|---|---|---|
| `WebSearch` and `WebFetch` by the research lane agents (`agents/research-lane-agent.md`) | `/sparkle:spec`'s research stage | Search text built from your research question, and the pages it opens | The web, through Claude Code's tools or the connector you chose |
| The browser walker | `/sparkle:verify`'s browser mode | Page requests to your own running app | The app URL you gave, in your Chrome |

## What makes no network call

- The hooks in `hooks/` read their input from Claude Code and run git locally.
  `hooks/secrets-scan-guard.sh` reads only the lines you are committing, and sends nothing.
- The session-end hook and its Python helpers write local files, and only when
  `SPARKLE_SESSION_LOGS=1`.
- The axe-core scanner is bundled in `vendor/`, so it is not fetched at run time.

## Turning calls off

- Set `supply-chain`, `tech-debt-freshness` or `licence-compliance` to `off` in
  `.sparkle/quality.md`, then run `scripts/quality-ci.sh` again. The scheduled workflow stops
  making the registry and vulnerability calls.
- Leave `.sparkle/mutation.md` out, and the weekly sweep installs nothing.
- Skip the optional CI at `/sparkle:ignite`, and no workflow, token or issue call exists.
