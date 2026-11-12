---
version: next
status: planned
priority: medium
created: 2026-11-12
success_criteria:
  - SC-1: Running hello.py with --shout prints the greeting in upper case
  - SC-2: Running hello.py with --times N prints the greeting N times, one per line
tasks:
  - slug: hello-world-greeting-arg
    type: feat
    goal: Add an optional --shout flag to hello.py that uppercases the greeting, and an optional --times N flag that prints it N times
    covers: [SC-1, SC-2]
    blocked_by: []
    steps: [spec, build, tests-first, verifier, standards, adversarial, verify, close]
    dropped: []
    model: sonnet
    effort: medium
    est_context_tokens: 20000
    files: [hello.py, test_hello.py]
    measured_tokens: 153
    dependents: 6
    covering_tests: 1
    design_questions: 0
---

# Shouted greeting

A one-task feature for the benchmark harness. This is Scout's graph, already approved: the task
keeps every step, `spec` included, so `/sparkle:spec hello-world-greeting-arg` has a task to
specify. The task is small on purpose; what keeps `spec` is the approved graph, not the size.

**Plan it in exactly two phases**, so the benchmark exercises a multi-phase build. Phase 1 delivers
SC-1, the `--shout` flag. Phase 2 delivers SC-2, the `--times N` flag. Each phase is built and
approved on its own, ships its own tests, and leaves `hello.py` working. The last phase delivers
the whole entry-to-success flow: `python hello.py Ada --shout --times 2`.
