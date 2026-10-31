---
description: Moved to /sparkle:close. Prints a redirect and stops
argument-hint: <slug> [--offline]
---

# SPARKLE-SHIP Command - Moved

`/sparkle:ship` was renamed `/sparkle:close` in Sparkle 12.0.0 (ROADMAP.md Phase 101): the stages
are now `spec -> build -> verify -> close`, and each command is named for its stage. The command
writes the close-out document and opens the PR; it never merges, so `close` is the honest name.
This stub stays for one major version so a saved habit or an old link finds its way, then it is
deleted.

**Do nothing else.** Do not run the entry lane, read any Sparkle file, or start the work. Print
exactly this and stop:

```
/sparkle:ship has moved to /sparkle:close.

Run: /sparkle:close $ARGUMENTS
```

If `$ARGUMENTS` is empty, print `Run: /sparkle:close <slug>`.
