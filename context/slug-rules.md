# Slug Rules — Canonical Entity Identifiers

File slugs *are* the identifier for tasks and roadmap features. There are no numeric IDs in v2 — no ID-allocation step means no ID-collision races between parallel workers.

---

## Generation

Derive the slug from the human-supplied title at creation time:

1. Lowercase the title
2. Strip punctuation (everything except letters, digits, spaces, hyphens)
3. Replace spaces with hyphens
4. Collapse repeated hyphens
5. Trim leading/trailing hyphens
6. Truncate to ≤ 60 characters, cutting at the last word boundary that fits

Worked examples:

| Title | Slug |
|---|---|
| `Fix auth NULL pointer!` | `fix-auth-null-pointer` |
| `Add  --  newsletter   distribution` | `add-newsletter-distribution` |
| `Implement cross-region replication for the analytics warehouse pipeline` (72 chars) | `implement-cross-region-replication-for-the-analytics` |

**User override**: any creation command accepts `--slug <value>`, e.g. `/sparkle:build "fix auth" --slug fix-auth-google-oauth`. Validate the override against the same charset (`[a-z0-9-]`) and length (≤ 60); reject with a corrected suggestion otherwise.

The slug is the display label everywhere — command output, PR titles, status displays. Never invent a numeric label.

**Reserved slugs**: `sparkle-admin`, `sparkle-init` and `sparkle-learning`. A task's branch is
`<type>/<slug>`, and `chore` is a type, so a `chore` task with one of these slugs would land on one
of Sparkle's own branches (`chore/sparkle-admin`, `chore/sparkle-init`, `chore/sparkle-learning`). `scripts/scout-graph-check.sh` G4 refuses them;
suggest another slug.

---

## Collision Policy — Creation Time

Discovery (`${CLAUDE_PLUGIN_ROOT}/context/discovery.md`) runs before any creation, so existing in-flight slugs are known. If the derived slug matches an in-flight branch or an existing file under `metadata_branch:.sparkle/tasks/` (or `roadmap/`):

Offer three options:

- **(a) Resume** the existing branch — likely the same work. Show the existing branch's recent scope to help decide: `git log --oneline -10 <existing-branch>`
- **(b) Different slug** — present 2-3 suggestions derived from what distinguishes the new work from the existing branch's recent commits (e.g., `fix-auth-google-oauth` vs existing `fix-auth-session-expiry`)
- **(c) Abort**

## Collision Policy — Merge Time

If two parallel chore PRs created the same slug, the second PR's merge errors on file-already-exists. The user resolves by renaming. Do **not** auto-disambiguate (no `-2` suffixes) — a merge-time collision usually means genuine duplication of work, and that deserves a human look.

---

## Journey and design files

A design file is named `.sparkle/design/<slug>-<feature>-<type>.md` (`context/spec/design-options.md`); a journey design is the one whose `<type>` is `user-journey`. Slugs can extend one another (Scout splits `auth` and `auth-api`), so the name alone is ambiguous: `auth-api-checkout-user-journey.md` could be task `auth`'s `api-checkout` journey or task `auth-api`'s `checkout` journey.

**A design file belongs to the longest task slug that prefixes its name.** To find task `<slug>`'s files, glob `.sparkle/design/<slug>-*.md` (a journey: `.sparkle/design/<slug>-*-user-journey.md`), then drop every match that also starts with `<longer>-`, where `<longer>` is another task's slug that starts with `<slug>-` (a file `.sparkle/tasks/<longer>.md`, or another entry in the same Scout graph). With `.sparkle/tasks/auth-api.md` present, `auth-api-checkout-user-journey.md` is task `auth-api`'s, and the lookup for `auth` skips it; with tasks `login` and `login-form` in one graph, `login-form-sso-architecture.md` is login-form's design, never login's.

Two scripts apply the rule: `scripts/quality-lenses.sh` when it decides whether the functional-completeness lens loads (a journey design), and `scripts/scout-ready.sh` when it decides whether a task is still at spec.

---

## Immutability

Slugs are immutable once set. Renaming would have to propagate through every cross-reference (branches, PR titles, design/reflection/completed filenames, `slug:` and `blocked_by` entries in a feature's Scout graph) — not supported; revisit if demand emerges.
