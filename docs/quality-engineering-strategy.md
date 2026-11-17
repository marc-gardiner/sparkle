# Quality Engineering Strategy

**Status**: Decided 2026-08-08 (Marc); this text brought up to date 2026-11-10, checked against Sparkle 20.0.0. The decision stands. What changed is that the "what still runs" list and the open gap below now match the code, because the quality programme (`ROADMAP.md` Phase 87) built most of what this strategy said it needed.
**The decision**: Sparkle carries a TDD mandate, and a human who is actually looking, instead of a script that classifies files and blocks a commit over test presence. *"We will not be helping it differentiate file types, we will trust it, and we will watch it to sustain that trust."*
**Where the details live**: which testing techniques are in, and who owns each, is [`docs/quality-programme-design.md`](quality-programme-design.md) § Each testing technique, in or out. How each reading is recorded and judged is the rest of that record. The history of the removed check is in `ROADMAP.md` § Dropped ("The test-presence check and its dependents").
**Related**: [`docs/guiding-principles.md`](guiding-principles.md) § Agent-Security Posture, the human-in-the-loop cadence principle, is the standing principle this strategy is an instance of.

---

## The bet

A script that guesses from file names whether a test was written is cheap, and it fails in one way: it can't see what it wasn't told to look for, and every project uses a different mix of languages. Sparkle tried extending its file lists twice and each fix opened a new question with no clean answer. So the control moved from *a script judging a diff* to *a mandate the build agent follows, plus checks that run the work and attack it, plus a human who reads the evidence*. That trade can fail differently than a missed file extension can. The rest of this page is what keeps that failure rare.

## What holds quality now

Nothing here classifies files. Each item runs, reads or attacks the actual work.

| What | Where | What it proves |
|---|---|---|
| **TDD mandate** | `agents/build-tdd-agent.md` | A failing test came before the code (RED, then GREEN). |
| **Integration run** | `agents/build-verifier-agent.md`, the verifier | The affected tests, build and lint pass each phase. The full suite runs once, at `/sparkle:verify` (in build's last phase when the task drops verify). |
| **Standards check** | `agents/build-standards-agent.md`, the standards check | The diff meets the project's rules and the lenses the project chose. |
| **Adversarial check** | `agents/build-adversarial-verifier-agent.md`, the adversarial check, `scripts/adversarial-guard.sh` | The tests catch something. It mutates the diff and writes edge-case tests that must fail on a broken copy; a real defect blocks, a survived mutant goes to the Trust Ledger. |
| **Commit guard** | `scripts/commit-guard.sh` | `clean-tree` the tree is clean, `reported-present` every file a worker reported is in the commit, `no-session-link` no session link in the message, `workers-dispatched` each quality step's agent ran, `lenses-delivered` the standards agent was sent every lens, `report-agrees` its report agrees with itself, `rules-delivered` it was sent every selected agent rule. It proves the steps ran, not that the tests are good, and there is deliberately no check that they are. |
| **Evidence lines** | `scripts/quality-evidence.sh` | One line per quality dimension per phase: what was measured, against what target, with what result, or "not covered". |
| **Opt-in readings** | `diff-coverage` (`scripts/diff-coverage.sh`), `flake-detection` (nightly), the weekly mutation sweep (`scripts/mutation-sweep.sh`) | Coverage of the lines the phase wrote, flaky suites, and the mutation score of the module with the most recent fixes. |

`test-effectiveness` and `process-integrity` are enforced by default, so an unmodified project gets the adversarial check and the commit guard. The rest are the project's choice (`.sparkle/quality.md`).

## The human's part

Trust earned in a session where someone is present is not evidence it holds unattended (the agent-security lens, the human-in-the-loop cadence principle). For this decision to be sound rather than hopeful:

- **Read the evidence, not only the green build.** A green suite says the tests that exist pass. It says nothing about whether the right ones exist. The trust package shows the evidence lines and the surviving mutants.
- **Weight attention by risk.** A one-line config change and a new payment handler are not the same review (the agent-security lens, the principle that severity sets urgency).
- **Treat a build that seems to work but has thin tests as a finding.** With no file-classifying script, a person's doubt is the check.

## The gap that is still open

Nothing yet notices that trust is drifting, for example commits with far fewer test changes than production changes. `scripts/outcome-git.sh` (19.24.0) now says whether a closed task was later reverted or had its files fixed again, and `/sparkle:go`'s plan view shows it. Nothing ranks rules or phases on that yet; the open items are in `ROADMAP.md` Phase 22. Until they land, `/sparkle:reflect` is the low-cost look: do shipped phases correlate with thin tests more than they used to?

## What this does not do

- It does not bring back file-type classification anywhere in the build. If someone proposes a smarter version of the old check, read `ROADMAP.md` § Dropped first: the question was examined, not overlooked.
- It does not lower the bar on the verifier, standards or adversarial agents. They read, run and attack the work, and stay as strict as before.
- It is separate from the work-item type split (End-User Feature vs NFR Infrastructure). That says what kind of work a task is. This says how tests on that work are checked.

## If trust stops holding

Capability ships as broadly as it has been shown reliable, and defaults to less until there is evidence (the agent-security lens: scope matches evidence). If review finds a real pattern of shipped, untested production code, do not quietly bring a script back. Name the pattern, take it to Marc, and decide on purpose whether a narrower check earns its way in, the way this decision was made.
