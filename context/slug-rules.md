# Slug Rules — Canonical Entity Identifiers

File slugs *are* the identifier for tasks and roadmap features (see `docs/parallelization-redesign-v0.4.md` §3). There are no numeric IDs in v2 — no ID-allocation step means no ID-collision races between parallel workers.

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

**User override**: any creation command accepts `--slug <value>`, e.g. `/sparkle:task "fix auth" --slug fix-auth-google-oauth`. Validate the override against the same charset (`[a-z0-9-]`) and length (≤ 60); reject with a corrected suggestion otherwise.

The slug is the display label everywhere — command output, PR titles, status displays. Never invent a numeric label.

---

## Collision Policy — Creation Time

Discovery (`${CLAUDE_PLUGIN_ROOT}/context/discovery.md`) runs before any creation, so existing in-flight slugs are known. If the derived slug matches an in-flight branch or an existing file under `metadata_branch:memory-bank/tasks/` (or `roadmap/`):

Offer three options:

- **(a) Resume** the existing branch — likely the same work. Show the existing branch's recent scope to help decide: `git log --oneline -10 <existing-branch>`
- **(b) Different slug** — present 2-3 suggestions derived from what distinguishes the new work from the existing branch's recent commits (e.g., `fix-auth-google-oauth` vs existing `fix-auth-session-expiry`)
- **(c) Abort**

## Collision Policy — Merge Time

If two parallel chore PRs created the same slug, the second PR's merge errors on file-already-exists. The user resolves by renaming. Do **not** auto-disambiguate (no `-2` suffixes) — a merge-time collision usually means genuine duplication of work, and that deserves a human look.

---

## Immutability

Slugs are immutable once set. Renaming would have to propagate through every cross-reference (branches, PR titles, creative/reflection/archive filenames, `linked_tasks` frontmatter) — not supported; revisit if demand emerges.
