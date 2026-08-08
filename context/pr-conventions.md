# PR Conventions — Sparkle-Opened Pull Requests

Every PR sparkle opens follows these conventions (spec §9) so reviewers can triage by prefix/label and the review queue stays legible. Used by `/sparkle:archive`, `/sparkle:roadmap` (rolling admin PR), `/sparkle:init`, and `/sparkle:doctor --normalize`.

---

## Title Prefixes

| Category | Prefix | Opened by |
|---|---|---|
| Feature/task work | `[sparkle:feature]` | `/sparkle:archive` |
| Rolling admin operations | `[sparkle:chore-admin]` | `/sparkle:roadmap` (and other admin writers) |
| Learning consolidation (when split out) | `[sparkle:learning]` | `/sparkle:archive` |
| Memory Bank initialization | `[sparkle:init]` | `/sparkle:init` |
| Structural migration | `[sparkle:migration]` | `/sparkle:doctor --normalize` |

Title format: `<prefix> <slug or short description>` — e.g., `[sparkle:feature] fix-auth-null-pointer`.

---

## Auto-Generated Body

Every sparkle PR that represents a coherent unit of work (`/sparkle:archive`, `/sparkle:init`, `/sparkle:doctor --normalize`) leads with a release-note framing, then the mechanical detail. The rolling admin PR (`/sparkle:roadmap` and other admin writers) is the one exception — see below.

```markdown
## What this changes
<1-3 sentences, plain language, written the way a release note reads — what is
different about how the product/system behaves or what it's now capable of, and
why that matters to whoever reads it. This is the "so what," pitched at a reader
who wasn't in the room and only has ten seconds. It is NOT a restatement of
Summary — no file names, no function names, no mechanism. If the change is purely
internal plumbing with no product-level effect (a refactor, a dependency bump),
say so plainly rather than manufacturing significance: "No product-level change —
internal refactor of X for Y reason.">

## Summary
<what changed, 1-5 bullets — the mechanical detail "What this changes" deliberately
left out>

## Scope
<paths touched, grouped: memory-bank/tasks/, memory-bank/roadmap/, src/..., tests/...>

## Risk class
<additive | mutating>

## Related
<task/feature slugs involved; linked journeys/specs>

## CI
<placeholder line for CI status — e.g., "CI: pending">
```

**The rolling admin PR keeps its existing shape — no "What this changes" section.** Its body is an append-only batch log of small, individually-minor admin operations (see § below); there is no single coherent intent to state as a release note, and forcing one would just restate "batch of admin operations" every time. If a specific entry in that batch is itself product-significant, say so inline in that entry rather than promoting it to the top-level section.

- **Risk class**: *additive* = new files/sections only (new feature, new task, new rule). *mutating* = renames, moves, deletions, or edits of existing entries (feature moved between versions, learning consolidation that retires rules, migration renames).
- **Mutating changes** additionally get a callout at the top of the body:
  ```
  > **REVIEW: mutating change** — <one line on what is being mutated and why>
  ```
  Additive changes never get the callout.

---

## Labels

Every sparkle PR carries exactly one `sparkle:*` category label so teams can route review and filter the queue by label (not just title prefix). The label set:

| Label | Color (hex) | Description | Applied by |
|---|---|---|---|
| `sparkle:feature` | `0e8a16` (green) | Feature/task work | `/sparkle:archive` |
| `sparkle:chore-admin` | `1d76db` (blue) | Rolling admin operations | `/sparkle:roadmap` + admin writers |
| `sparkle:learning-consolidation` | `5319e7` (purple) | Learned-rule consolidation | `/sparkle:archive` |
| `sparkle:init` | `c5def5` (light blue) | Memory Bank initialization | `/sparkle:init` |
| `sparkle:migration` | `d93f0b` (orange) | Structural migration | `/sparkle:doctor --normalize` |

### Label provisioning (idempotent)

GitHub silently drops `gh pr create --label <x>` when the label does not already exist — the PR still opens, but the label never attaches, so label-based routing/automation breaks invisibly. **Always ensure the label exists before attaching it.** `gh label create` is idempotent-by-construction here: `2>/dev/null || true` swallows the "already exists" error.

```bash
# Provision one label (safe to run repeatedly). $1=name $2=hex $3=desc
ensure_label() { gh label create "$1" --color "$2" --description "$3" 2>/dev/null || true; }
```

Provision the **single category label** a command is about to attach, immediately before `gh pr create --label`. `/sparkle:init` and `/sparkle:doctor --normalize` provision the **whole set** up front (see those commands and check C9). GitLab/Bitbucket: `glab label create` / `bb` — provision when the CLI supports it; skip silently otherwise. If label provisioning is genuinely impossible (CLI can't manage labels), degrade gracefully — the title prefix still conveys the category.

The full set, for batch provisioning:

```bash
ensure_label "sparkle:feature"                0e8a16 "Sparkle: feature/task work"
ensure_label "sparkle:chore-admin"            1d76db "Sparkle: rolling admin operations"
ensure_label "sparkle:learning-consolidation" 5319e7 "Sparkle: learned-rule consolidation"
ensure_label "sparkle:init"                   c5def5 "Sparkle: Memory Bank initialization"
ensure_label "sparkle:migration"              d93f0b "Sparkle: structural migration"
```

---

## CODEOWNERS Routing

If `.github/CODEOWNERS` declares owners for `memory-bank/` paths, the provider auto-requests review from them — sparkle does not need to assign reviewers itself. `/sparkle:init` offers to write a starter entry:

```
# Memory Bank — review all sparkle state changes
memory-bank/ @your-team/sparkle-reviewers
```

---

## Rolling Admin PR Description Maintenance

The `chore/sparkle-admin` PR's body is **regenerated on every push**: the Summary section is the append-only list of admin operations since branch creation (newest last), so the PR description always reflects the full pending change set. Never rewrite or reorder prior entries — append only, matching the branch's append-only commit policy (`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` §Rolling).