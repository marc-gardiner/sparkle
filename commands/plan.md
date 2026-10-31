---
description: Moved to /sparkle:spec. Prints a redirect and stops
argument-hint: <task-slug>
---

# SPARKLE-PLAN Command - Moved

`/sparkle:plan` was renamed `/sparkle:spec` in Sparkle 12.0.0 (ROADMAP.md Phase 101): the stages
are now `spec -> build -> verify -> close`, and each command is named for its stage. This stub
stays for one major version so a saved habit or an old link finds its way, then it is deleted.

**Do nothing else.** Do not run the entry lane, read any Sparkle file, or start the work. Print
exactly this and stop:

```
/sparkle:plan has moved to /sparkle:spec.

Run: /sparkle:spec $ARGUMENTS
```

If `$ARGUMENTS` is empty, print `Run: /sparkle:spec <task-slug>`.
