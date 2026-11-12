---
version: next
status: planned
priority: medium
created: 2026-11-12
success_criteria:
  - SC-1: Running hello.py with --shout prints the greeting in upper case
tasks:
  - slug: hello-world-greeting-arg
    goal: Add an optional --shout flag to hello.py that uppercases the greeting
    covers: [SC-1]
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
