# Pull Request Conventions

How a pull request describes itself, in two layers:

- **§ 1 Universal** — derives from **git alone**. Works in any repository, with or without Sparkle. This is the layer `~/.claude/CLAUDE.md` points at.
- **§ 2 Sparkle-harnessed** — additional beats sourced from the memory bank, plus the title prefixes, labels, and CODEOWNERS routing that only mean something where Sparkle opened the PR.

§ 2 is **additive**. Where its source artifacts are absent, those beats do not render — they are never replaced by a placeholder.

**Enforced by** `scripts/pr-body-guard.sh` (see § 1.6).

---

# § 1 Universal

## 1.1 What a PR body is for

Two jobs, in this order:

1. **Earn trust.** The reviewer cannot re-derive the work; they can only decide whether to believe it. Trust comes from claims they can falsify and from disclosure of what is weak — not from confidence.
2. **Teach.** The PR is the highest-attention moment in the whole workflow: one artifact a human is guaranteed to read carefully, with context already loaded. What was learned getting here is worth more to them than a restatement of the diff.

An agent-authored PR has **no track record to draw on**. A colleague gets provisional trust from history; an agent gets none, so the body has to carry the evidence a reputation would otherwise carry. That is the load-bearing requirement, not a nicety.

## 1.2 The body

```markdown
**<Risk>** · <one-line consequence> · **<cost estimate>**

<Summary — 2-3 sentences, release-note register. What is different about how the
thing behaves or what it is now capable of, and why that matters, pitched at a
reader who was not in the room and has ten seconds. Not a restatement of the
diff. If it is genuinely internal plumbing, say so plainly rather than
manufacturing significance.>

## Start here
<Review order. Group logically — by commit where the history supports it, else
by layer. Never list every file. Each entry: what it is, how long, why it is
here. End with an explicit stop instruction for the part that needs no reading,
and say what makes it safe to skip.>

## Scrutinize
<1-3 places where being wrong actually costs something. `path/file.ts:120` or a
named function — not a file. Each says WHY: what breaks, who it reaches, what
it silently corrupts. This is the section that saves the most reviewer time;
omit it only when the change genuinely has no such place.>

## Decisions
<Up to 3 non-obvious choices. Each states the alternative and, critically, what
happens if the reviewer disagrees — "disagree ⇒ X moves back". A decision with
no stated consequence is a note, not a decision.>

## Proof
<A table. Each row is a claim and the exact command or artifact that settles it.
"Tests pass" is a claim; `bash tests/run.sh` → 99 passed is proof. Status column
uses ✅/❌ paired with a word.>

## Limits
<What this change does NOT prove. The largest untested claim goes first. This
section builds more trust than any other and is the one most often omitted.>

## Rollout & Security
<Conditional — renders only when the change is breaking, adds a migration,
changes config/env/flags, or touches scripts, hooks, permissions, auth, or
secret handling. Includes the rollback in one line.>

<details><summary><b>Story</b></summary>
<Chronological, oldest first — the order the work actually happened, matching
§ 1.5's "history and body tell the same story." One bullet per beat that
mattered: what prompted it, what got found along the way, where direction
changed and why, what got decided in the moment, what got explicitly deferred.
Each bullet opens with a glyph from § 1.6's beat vocabulary, paired with its
word. Skip beats that didn't happen — this is a record of what occurred, not a
checklist of phases to fill in. Collapsed because it is context, not decision
material: the reviewer's questions are already answered above; this is for
whoever wants to know how the answer was reached.>
</details>
```

## 1.3 Section rules

- **Omit an empty section entirely. Never write "None" or "N/A."** A conditional section carries information by its presence; one that always renders trains the reader to skip it, including on the PR where it matters.
- **`Start here`, `Proof` and `Limits` are mandatory.** The first two are how a reviewer spends their time; the third is how they calibrate trust.
- **`Scrutinize`, `Decisions` and `Rollout & Security` are conditional.**
- **Nothing is collapsed except `Story`.** Evidence and caveats behind a click undercut the trust they exist to build.
- **Checkboxes are the reviewer's, never the author's.** `- [ ] Tested manually` written by the author is unverifiable self-attestation that rots. If a box tracks progress, it belongs to whoever is doing the reviewing.

## 1.4 Bounds

Description length is among the strongest predictors of review latency, and the relationship is the wrong way round: longer bodies correlate with **slower** reviews ([Zhang et al., *Pull request latency explained*, Empirical Software Engineering 2022](https://link.springer.com/article/10.1007/s10664-022-10143-4) — `description_length` ranks top-5 by sum of squares with a positive coefficient). Bounds are therefore part of the format, not advice:

| Element | Bound |
|---|---|
| Header line | 1 line |
| Summary | 3 sentences |
| `Scrutinize` | 3 items |
| `Decisions` | 3 items |
| Whole body, uncollapsed | ~2,500 characters |

A change that cannot be described inside these bounds is usually **too large to review**, not too complex to summarise — see § 1.5.

## 1.5 Shape beats prose

No body format rescues an undifferentiated diff. Reviewers find defects far less reliably as change size grows, and mixing mechanical edits with judgment in one commit forces the reviewer to separate them by hand ([Google Engineering Practices — Small CLs](https://google.github.io/eng-practices/review/developer/small-cls.html): *"100 lines is usually a reasonable size for a CL, and 1000 lines is usually too large"*, and *"it's usually best to do refactorings in a separate CL from feature changes"*).

So, before writing the body:

- **Separate mechanical from judgment**, at least by commit. A scripted rename and the decisions it forced belong in different commits even when they ship in one PR. A symmetric stat line (`218 insertions(+), 218 deletions(-)`) lets the reviewer verify "nothing added or removed, only substituted" from the commit list alone.
- **Order commits as the work was actually done**, so the history and the body tell the same story.
- **Prefer several small PRs** where the work genuinely separates.

## 1.6 Emoji: mark state, never structure

Section headings stay plain text — they are what the guard parses and what people grep for. A glyph on every heading is wallpaper: once everything is marked, nothing is. Reserve emoji for state a word conveys more slowly, at most once or twice per PR, and **always paired with a word** so terminal, screen-reader and plain-text rendering all degrade to the same meaning.

| Glyph | Where | Why it earns its place |
|---|---|---|
| ✅ / ❌ | `Proof` status column | scanned, not read |
| ⚠️ | the header line | only when breaking or mutating |
| 🤖 | attribution footer | identity marker, once |

Emoji are double-width in fixed-width rendering, so they misalign table columns in `gh pr view` and terminal review. Keep them out of table cells other than a dedicated status column.

### 1.6.1 One bounded exception: `Story` beats

The "once or twice" cap and the table-column warning above both govern the **reviewer-facing** body — headings, table cells, the header line, the parts the guard reads and a reviewer scans under time pressure. `Story` (§ 1.2) is none of those: it is collapsed, opt-in reading, and its content is a bulleted narrative, not a table, so the misalignment concern doesn't apply there. A fixed, closed vocabulary marking *what kind of beat* a bullet is earns the same exemption the ✅/❌ status column already has — a reader learns five glyphs once, the same way they learn `feat:`/`fix:` once, and every glyph is still paired with its word:

| Glyph | Beat | Marks |
|---|---|---|
| 🎯 | **Goal** | what the work was actually asked to do, before any code |
| 🔍 | **Found** | something discovered mid-work — a constraint, an existing convention, a conflict |
| 🔀 | **Pivot** | direction changed once new information came in, and why |
| 💡 | **Decided** | a choice made in the moment with a real alternative |
| 📌 | **Deferred** | something explicitly punted, and where it's tracked |

Do not add a sixth glyph without retiring one — the vocabulary earns its keep by staying small enough to hold in working memory, the same discipline that keeps the top-level table at three rows. Do not reuse these five glyphs outside `Story`; their meaning is scoped to that section so it never has to compete with the header-line or `Proof`-column meanings above.

## 1.7 What is derived, and what a human writes

| Section | Source |
|---|---|
| Risk (`additive` / `mutating`) | `git diff --name-status`: any `R`/`D`, or `M` of a pre-existing file ⇒ mutating; only `A` ⇒ additive |
| Breaking | version bump, or `!`/`BREAKING CHANGE:` per [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) |
| `Start here` file groups | `git diff --name-only`, `git log` |
| Everything else | human judgment |

**Nothing derivable is typed by hand.** A retyped path list is a mirror of machine truth and drifts from it silently.

## 1.8 The guard

`scripts/pr-body-guard.sh <body-file> [base-ref]` checks the body against the repository:

- **Blocking** — the derived facts. Declared risk class disagrees with `git diff --name-status`; a breaking change with no version bump; a mandatory section missing; a `session_` URL present.
- **Warning** — the human judgment. Bounds exceeded; a section present but empty; `None`/`N/A` written where the section should have been omitted.

Blocking on derived facts is safe because they are not opinions. Warning on the human half is deliberate: a gate that fails a teammate's hand-written body on formatting is a gate that gets disabled. Inherits the no-override rule from `scripts/commit-guard.sh` — no skip flags.

## 1.9 No session link

A plain attribution footer is fine (`🤖 Generated by Claude Code`). Never append a `claude.ai/code/session_...` URL: it is account-gated, so it is a dead link for every reviewer but the person who ran the session, and it competes with the repository's own docs and history as the record of *why*. The guard blocks it.

---

# § 2 Sparkle-harnessed projects

Everything in § 1 applies. Sparkle adds source artifacts, so beats that a plain git repository cannot fill become derivable.

## 2.1 Additional beats

| Section | Added by Sparkle | Source |
|---|---|---|
| **`Where it deviated`** | **new section** — where the work departed from the approved plan, and why. Placed directly after `Start here`. | `tasks/<slug>.md` plan vs execution state; the auto-build deviation ledger |
| `Scrutinize` | names the CODEOWNER for each item | `.github/CODEOWNERS` |
| `Decisions` | links the decision document | `creative/<slug>-*.md` |
| `Proof` | phase-gate verdicts, `commit-guard.sh` results, UAT report status | build execution state |
| `Story` | links the roadmap feature | `roadmap/<feat-slug>.md` |

**`Where it deviated` is the highest-value beat Sparkle can add**, and it is mandatory once the artifacts exist — including when nothing deviated, which is stated explicitly rather than omitted. A reviewer's real question is never "what does this do" (the diff says that); it is *"where did this stop matching the plan, and did anyone notice?"* State it, or the reviewer has to reconstruct it from the diff.

**`Story` and `Where it deviated` are not the same beat, and don't merge them.** `Where it deviated` is one specific derived-or-reported fact — plan versus execution — placed where a reviewer looks for it first, directly after `Start here`. `Story` is the fuller, freeform narrative — why the work was undertaken, what was found, where it pivoted, what got decided and deferred along the way — collapsed because it's context a reviewer opts into, not a fact they need to calibrate trust.

Until the provenance ledger lands (`ROADMAP.md` — workflow graph I), this beat is written by the agent and the guard can only check that it is present and non-empty. Once provenance exists it becomes derived, and a body claiming three phases where the task file records four is a blocking failure.

## 2.2 Title prefixes

| Category | Prefix | Opened by |
|---|---|---|
| Feature/task work | `[sparkle:feature]` | `/sparkle:archive` |
| Rolling admin operations | `[sparkle:chore-admin]` | `/sparkle:roadmap` and other admin writers |
| Learning consolidation | `[sparkle:learning]` | `/sparkle:archive` |
| Memory Bank initialization | `[sparkle:init]` | `/sparkle:init` |
| Structural migration | `[sparkle:migration]` | `/sparkle:doctor --normalize` |

Format: `<prefix> <slug or short description>`.

**The prefix names the opening command.** A PR opened by hand — including on Sparkle's own repository — must not claim one; use a Conventional Commits prefix matching the lead commit (`refactor:`, `feat:`, `fix:`) instead.

## 2.3 The rolling admin PR is the one exception to § 1.2

`chore/sparkle-admin`'s body is an append-only batch log of small, individually-minor admin operations. There is no single coherent intent to state, and forcing one would restate "batch of admin operations" every time. It keeps its existing shape: no Summary beat, no `Scrutinize`. If a specific entry is itself significant, say so inline in that entry.

The body is **regenerated on every push** — the operation list is append-only, newest last, so the description always reflects the full pending change set. Never rewrite or reorder prior entries, matching the branch's append-only commit policy (`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Rolling).

## 2.4 Labels

Every sparkle PR carries exactly one `sparkle:*` category label so teams can route review and filter the queue by label, not just title prefix.

| Label | Color (hex) | Description | Applied by |
|---|---|---|---|
| `sparkle:feature` | `0e8a16` (green) | Feature/task work | `/sparkle:archive` |
| `sparkle:chore-admin` | `1d76db` (blue) | Rolling admin operations | `/sparkle:roadmap` + admin writers |
| `sparkle:learning-consolidation` | `5319e7` (purple) | Learned-rule consolidation | `/sparkle:archive` |
| `sparkle:init` | `c5def5` (light blue) | Memory Bank initialization | `/sparkle:init` |
| `sparkle:migration` | `d93f0b` (orange) | Structural migration | `/sparkle:doctor --normalize` |

### Label provisioning (idempotent)

GitHub silently drops `gh pr create --label <x>` when the label does not already exist — the PR still opens, but the label never attaches, so label-based routing breaks invisibly. **Always ensure the label exists before attaching it.**

```bash
# Provision one label (safe to run repeatedly). $1=name $2=hex $3=desc
ensure_label() { gh label create "$1" --color "$2" --description "$3" 2>/dev/null || true; }
```

Provision the **single category label** a command is about to attach, immediately before `gh pr create --label`. `/sparkle:init` and `/sparkle:doctor --normalize` provision the whole set up front (see check C9). GitLab/Bitbucket: `glab label create` / `bb` — provision where the CLI supports it, skip silently otherwise. If provisioning is impossible, degrade gracefully: the title prefix still conveys the category.

The full set, for batch provisioning:

```bash
ensure_label "sparkle:feature"                0e8a16 "Sparkle: feature/task work"
ensure_label "sparkle:chore-admin"            1d76db "Sparkle: rolling admin operations"
ensure_label "sparkle:learning-consolidation" 5319e7 "Sparkle: learned-rule consolidation"
ensure_label "sparkle:init"                   c5def5 "Sparkle: Memory Bank initialization"
ensure_label "sparkle:migration"              d93f0b "Sparkle: structural migration"
```

## 2.5 CODEOWNERS routing

If `.github/CODEOWNERS` declares owners for `memory-bank/` paths, the provider auto-requests review from them — sparkle does not assign reviewers itself. `/sparkle:init` offers to write a starter entry:

```
# Memory Bank — review all sparkle state changes
memory-bank/ @your-team/sparkle-reviewers
```

Where owners are declared, `Scrutinize` names the owner alongside each item so a multi-reviewer team knows who is being asked to look at what.
