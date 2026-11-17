#!/usr/bin/env bash
# Tests for scripts/scout-ready.sh (ROADMAP.md Phase 89 — which task in Scout's graph is next).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

GUARD="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/scout-ready.sh"

entry() { # entry <slug> <blocked_by> <build|spec> — the entry word: build drops spec, spec keeps it
  local dropped='[]'
  [ "$3" = build ] && dropped='[spec: tiny]'
  printf '  - slug: %s\n    goal: g\n    covers: []\n    blocked_by: %s\n    dropped: %s\n' "$1" "$2" "$dropped"
}

# mk_graph_repo — a repo whose feature file chains a -> (b, c) -> d.
mk_graph_repo() {
  local r
  r=$(mk_repo)
  mkdir -p "$r/.sparkle/roadmap" "$r/.sparkle/completed"
  {
    printf -- '---\nversion: next\ntasks:\n'
    entry a-task '[]' build
    entry b-task '[a-task]' spec
    entry c-task '[a-task]' build
    entry d-task '[b-task, c-task]' spec
    printf -- 'created: 2026-10-29\n---\n'
  } > "$r/.sparkle/roadmap/feat.md"
  git -C "$r" add -A && git -C "$r" commit -qm "graph"
  printf '%s' "$r"
}

close_out() { # close_out <repo> <slug> — what /sparkle:close leaves behind
  printf 'done\n' > "$1/.sparkle/completed/$2-closeout.md"
  git -C "$1" add -A && git -C "$1" commit -qm "close $2"
}

r=$(mk_graph_repo)
F="$r/.sparkle/roadmap/feat.md"

t "R1: with nothing done, only the unblocked task is ready"
run_guard --root "$r" "$F"
expect_exit 0
expect_out "a-task	ready	build	-"
t "R1: b-task waits on a-task"
expect_out "b-task	blocked	spec	a-task"
t "R1: next is a-task"
expect_out "next	a-task"

t "R2: a close-out document on the ref marks a task done and frees its dependents"
close_out "$r" a-task
run_guard --root "$r" "$F"
expect_out "a-task	done"
expect_out "b-task	ready"
expect_out "c-task	ready"
t "R2: next is the first ready task in file order"
expect_out "next	b-task"
t "R2: d-task still names both tasks it waits on"
expect_out "d-task	blocked	spec	b-task,c-task"

t "R3: another task's close-out that starts with this slug does not mark it done"
# A task 'c-task' and some other task 'c-task-extra': the second one closing out
# must not count for the first.
printf 'x\n' > "$r/.sparkle/completed/c-task-extra-closeout.md"
git -C "$r" add -A && git -C "$r" commit -qm "noise"
run_guard --root "$r" "$F"
expect_out "c-task	ready"

t "R4: --ref reads completed state from that ref, not the working tree"
git -C "$r" branch -q before-b HEAD
close_out "$r" b-task
close_out "$r" c-task
run_guard --root "$r" --ref before-b "$F"
expect_out "d-task	blocked	spec	b-task,c-task"
t "R4: at HEAD, d-task is ready"
run_guard --root "$r" "$F"
expect_out "d-task	ready"
expect_out "next	d-task"

t "R5: all done prints next -"
close_out "$r" d-task
run_guard --root "$r" "$F"
expect_out "next	-"

t "U1: a bad ref is a usage error"
run_guard --root "$r" --ref no-such-branch "$F"
expect_exit 2

t "U2: a file with no tasks is a usage error"
printf -- '---\nversion: next\n---\n' > "$r/empty.md"
run_guard --root "$r" "$r/empty.md"
expect_exit 2

t "U3: --base with no ref is a usage error"
run_guard --root "$r" "$F" --base
expect_exit 2

# --- the plan view: in progress, its owner, and the step it is at (Phase 97) ---

# on_branch <repo> <branch> <path> <content> — commits <content> at <path> on
# <branch>, cutting the branch from the current one if it does not exist yet, then
# goes back. GIT_AUTHOR_* in the caller's environment sets who wrote the commit.
on_branch() {
  local repo="$1" b="$2" p="$3" c="$4" cur
  cur=$(git -C "$repo" rev-parse --abbrev-ref HEAD)
  if git -C "$repo" rev-parse --verify --quiet "refs/heads/$b" >/dev/null; then
    git -C "$repo" checkout -q "$b"
  else
    git -C "$repo" checkout -q -b "$b"
  fi
  mkdir -p "$repo/$(dirname "$p")"
  printf '%s\n' "$c" > "$repo/$p"
  git -C "$repo" add -A && git -C "$repo" commit -qm "on $b"
  git -C "$repo" checkout -q "$cur"
}

# spec_task <phases> [trust-yaml] [design] — a spec task file's text.
spec_task() {
  printf '# b-task\n\n## Implementation Roadmap\n\n### Phases\n%s\n\n' "$1"
  printf '## Design Decisions\n\n%s\n\n' "${3:-}"
  printf '## Trust Ledger\n\n```yaml\n%s\n```\n' "${2:-}"
}

block() { # block <phase> <verdict>
  printf -- '- phase: %s\n  verifier: {tests: 3/3, build: pass, lint: pass}\n  phase_gate: {verdict: %s}\n' "$1" "$2"
}

TASKF=.sparkle/tasks/b-task.md
TWO='- [ ] Phase 1: parse
- [ ] Phase 2: render'

r=$(mk_graph_repo)
F="$r/.sparkle/roadmap/feat.md"

t "P1: a task with a branch is in progress, not ready, and is not next"
on_branch "$r" feat/a-task .sparkle/tasks/a-task.md "# a-task"
run_guard --root "$r" "$F"
expect_exit 0
expect_out "a-task	in-progress	build	-	feat/a-task	"
expect_no_out "a-task	ready"
expect_out "next	-"

t "P1: rows that are not in progress carry - in the new columns"
expect_out "b-task	blocked	spec	a-task	-	-	-"

t "P2: the owner is the author of the branch's own latest commit"
GIT_AUTHOR_NAME="Sarah Dev" GIT_AUTHOR_EMAIL=sarah@example.com \
  on_branch "$r" feat/a-task src/a.txt "change"
run_guard --root "$r" "$F"
expect_out "feat/a-task	Sarah Dev	"

t "P3: a leftover team: map in the config changes nothing; the git author name is shown"
printf -- '# config\n\n```yaml\nteam:\n  # <git-email>: <friendly first name>\n  sarah@example.com: Sarah\n```\n' > "$r/.sparkle/sparkle-config.md"
git -C "$r" add -A && git -C "$r" commit -qm "config"
run_guard --root "$r" "$F"
expect_out "feat/a-task	Sarah Dev	"

t "P4: with --base, a branch with no commits of its own falls back to the tip author, and says so"
git -C "$r" branch -q feat/b-task
run_guard --root "$r" --base HEAD "$F"
expect_out "b-task	in-progress	spec	a-task	feat/b-task	Sparkle Test (no branch commits yet)	spec"
t "P4b: without --base the base is the ref itself, so no note is printed (twin of P4)"
run_guard --root "$r" "$F"
expect_out "b-task	in-progress	spec	a-task	feat/b-task	Sparkle Test	spec"
expect_no_out "no branch commits yet"

t "P5: a branch that exists only on the remote counts"
on_branch "$r" feat/c-task .sparkle/tasks/c-task.md "# c-task"
git -C "$r" update-ref refs/remotes/origin/feat/c-task feat/c-task
git -C "$r" branch -q -D feat/c-task
run_guard --root "$r" "$F"
expect_out "c-task	in-progress	build	a-task	origin/feat/c-task	"

t "P6: a done task stays done while its branch lingers"
close_out "$r" a-task
run_guard --root "$r" "$F"
expect_out "a-task	done	build	-	-	-	-"

t "D1: a done task's close-out with no usage lines (written before them) shows - for model and tokens"
expect_out "a-task	done	build	-	-	-	-	-	-"

t "D2: a done task shows the close-out's models and tokens used, as two appended columns"
printf '# Close-out\r\n\r\n## Metadata\r\n- Task: c-task\r\n- Models: claude-opus-5-5, claude-haiku-5-5\r\n- Tokens used: 5482 (uncached input 1120, cache read 4000, cache write 300, output 62)\r\n' \
  > "$r/.sparkle/completed/c-task-closeout.md"
git -C "$r" add -A && git -C "$r" commit -qm "close c-task"
run_guard --root "$r" "$F"
expect_out "c-task	done	build	-	-	-	-	claude-opus-5-5, claude-haiku-5-5	5482"

t "D3: unknown tokens in a close-out show as -"
printf -- '- Models: unknown\n- Tokens used: unknown\n' > "$r/.sparkle/completed/a-task-closeout.md"
git -C "$r" add -A && git -C "$r" commit -qm "a-task unknown"
run_guard --root "$r" "$F"
expect_out "a-task	done	build	-	-	-	-	-	-"

t "D4: rows that are not done carry - in the model and tokens columns"
expect_out "b-task	in-progress	spec	-	feat/b-task	Sparkle Test	spec	-	-"
expect_out "d-task	blocked	spec	b-task	-	-	-	-	-"

# --- the step column, a task that keeps spec ---

r=$(mk_graph_repo)
F="$r/.sparkle/roadmap/feat.md"

# /sparkle:go runs `/sparkle:<the step's first word>`, so every word step_of can print must be a
# command that exists. The spec step was printed as `plan` long after /sparkle:plan was gone, and
# /sparkle:go then offered a command that did not exist (2026-11-10).
t "S0: every step word the plan view prints is a command in commands/"
words=$(awk '/^step_of\(\)/,/^}/' "$GUARD" | grep -oE "printf '[a-z]+" | sed "s/printf '//" | sort -u)
OUTPUT="words:"
for w in $words; do
  OUTPUT="$OUTPUT $w"
  [ -f "$(dirname "$GUARD")/../commands/$w.md" ] || OUTPUT="$OUTPUT missing:$w"
done
expect_out "words: build close spec verify"
expect_no_out "missing:"

t "S1: a spec task's branch with no task file is at spec"
on_branch "$r" feat/b-task src/scratch.txt "x"
run_guard --root "$r" "$F"
expect_out "feat/b-task	Sparkle Test	spec"

t "S2: a task file whose phases are still the template's is at spec"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task '- [ ] Phase 1: [phase name]')"
run_guard --root "$r" "$F"
expect_out "	spec"

t "S3: an open design with no design document is at spec (the spec command resumes at the options stage)"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task "$TWO" '' '- [ ] Architecture design → pending')"
run_guard --root "$r" "$F"
expect_out "Sparkle Test	spec	"

t "S3: the template's design placeholder is not an open design"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task "$TWO" '' '- [ ] [Architecture | User Journey | UI/UX | Algorithm] design → pending')"
run_guard --root "$r" "$F"
expect_out "	build phase 1/2"

t "S3: another task's design document whose name contains this slug does not count"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task "$TWO" '' '- [ ] Architecture design → pending')"
on_branch "$r" feat/b-task .sparkle/design/sub-b-task-notes.md "# not b-task's"
run_guard --root "$r" "$F"
expect_out "Sparkle Test	spec	"

t "S4: once the design document is on the branch, the task is at its first phase"
on_branch "$r" feat/b-task .sparkle/design/b-task-architecture.md "# design"
run_guard --root "$r" "$F"
expect_out "	build phase 1/2"

t "S5: a built phase still pending its gate is at that gate"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task '- [x] Phase 1: parse
- [ ] Phase 2: render' "$(block 1 pending)")"
run_guard --root "$r" "$F"
expect_out "	build gate 1"

t "S6: a built phase with changes requested says so"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task '- [x] Phase 1: parse
- [ ] Phase 2: render' "$(block 1 changes-requested)")"
run_guard --root "$r" "$F"
expect_out "	build changes-requested 1"

t "S7: a built phase with no Trust Ledger block is named as missing its evidence"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task '- [x] Phase 1: parse
- [ ] Phase 2: render')"
run_guard --root "$r" "$F"
expect_out "	build missing-evidence 1"

t "S8: with phase 1 approved, the task is at phase 2"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task '- [x] Phase 1: parse
- [ ] Phase 2: render' "$(block 1 approved)")"
run_guard --root "$r" "$F"
expect_out "	build phase 2/2"

t "S9: every phase built and approved, with no capture, is at verify"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task '- [x] Phase 1: parse
- [x] Phase 2: render' "$(block 1 approved; block 2 approved)")"
run_guard --root "$r" "$F"
expect_out "	verify"

t "S10a: a reflection alone does not stand in for the capture"
on_branch "$r" feat/b-task .sparkle/reflection/b-task-reflection.md "# reflection"
run_guard --root "$r" "$F"
expect_out "	verify"

t "S10: with the capture on the branch, the task is at close"
on_branch "$r" feat/b-task .sparkle/reflection/b-task-capture.md "# capture"
run_guard --root "$r" "$F"
expect_out "	close"

# --- the step column, a task that drops spec ---

t "F1: a task that dropped spec with no change outside .sparkle/ is at build"
on_branch "$r" feat/a-task .sparkle/tasks/a-task.md "# a-task"
run_guard --root "$r" "$F"
expect_out "feat/a-task	Sparkle Test	build"

t "F2: once a commit changes code, the task that dropped spec is at verify"
on_branch "$r" feat/a-task src/a.txt "change"
run_guard --root "$r" "$F"
expect_out "feat/a-task	Sparkle Test	verify"

t "F3: with its capture on the branch, the task that dropped spec is at close"
on_branch "$r" feat/a-task .sparkle/reflection/a-task-capture.md "# capture"
run_guard --root "$r" "$F"
expect_out "feat/a-task	Sparkle Test	close"

t "B1: --base sets the line a branch's own commits are counted from"
# The code commit is on devline, not on the task branch, so against devline the
# task that dropped spec has changed nothing yet; against the default base it has.
r=$(mk_graph_repo)
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" devline src/other.txt "theirs"
git -C "$r" branch -q feat/a-task devline
on_branch "$r" feat/a-task .sparkle/tasks/a-task.md "# a-task"
run_guard --root "$r" --base devline "$F"
expect_out "feat/a-task	Sparkle Test	build"
run_guard --root "$r" "$F"
t "B1: without --base, the base is --ref, and devline's commit counts as the branch's"
expect_out "feat/a-task	Sparkle Test	verify"

# --- the step list (ROADMAP.md Phase 100): dropped steps ---

# entry_d <slug> <blocked_by> <dropped> — an entry that carries a dropped list.
entry_d() {
  printf '  - slug: %s\n    goal: g\n    covers: []\n    blocked_by: %s\n    dropped: %s\n' "$1" "$2" "$3"
}

# row <slug> — the output line for that task.
row() { printf '%s\n' "$OUTPUT" | grep "^$1	"; }

# expect_row <slug> <exact line> — the task's whole line, not a substring of it.
expect_row() {
  local got
  got=$(row "$1")
  if [ "$got" = "$2" ]; then _ok; else _no "expected row: $2"; printf '        got: %s\n' "$got"; fi
}

# mk_dropped_repo <entry>... — a repo whose feature file holds just those entries.
mk_dropped_repo() {
  local rr
  rr=$(mk_repo)
  mkdir -p "$rr/.sparkle/roadmap" "$rr/.sparkle/completed"
  { printf -- '---\nversion: next\ntasks:\n'; printf '%s\n' "$@"; printf -- 'created: 2026-10-31\n---\n'; } > "$rr/.sparkle/roadmap/feat.md"
  git -C "$rr" add -A && git -C "$rr" commit -qm "graph"
  printf '%s' "$rr"
}

t "X1: a ready task lists the steps it drops as a last column, names only"
r=$(mk_dropped_repo "$(entry_d a-task '[]' '[spec: tiny, one file; verify: nothing a user sees]')")
F="$r/.sparkle/roadmap/feat.md"
run_guard --root "$r" "$F"
expect_exit 0
expect_row a-task "a-task	ready	build	-	-	-	-	-	-	spec,verify	-	-"

t "X2: a task that drops nothing shows - in the dropped column"
r=$(mk_dropped_repo "$(entry_d a-task '[]' '[]')")
F="$r/.sparkle/roadmap/feat.md"
run_guard --root "$r" "$F"
expect_row a-task "a-task	ready	spec	-	-	-	-	-	-	-	-	-"

t "X3: a graph written before the step list (no dropped field) still reads: entry spec, - in the column"
r=$(mk_graph_repo)
F="$r/.sparkle/roadmap/feat.md"
grep -v '^    dropped:' "$F" > "$F.tmp" && mv "$F.tmp" "$F"
run_guard --root "$r" "$F"
expect_exit 0
expect_row a-task "a-task	ready	spec	-	-	-	-	-	-	-	-	-"

t "X4: blocked and done rows carry the dropped column too"
r=$(mk_dropped_repo "$(entry_d a-task '[]' '[spec: tiny]')" "$(entry_d b-task '[a-task]' '[spec: tiny; verify: nothing a user sees]')")
F="$r/.sparkle/roadmap/feat.md"
run_guard --root "$r" "$F"
expect_row b-task "b-task	blocked	build	a-task	-	-	-	-	-	spec,verify	-	-"
close_out "$r" a-task
run_guard --root "$r" "$F"
expect_row a-task "a-task	done	build	-	-	-	-	-	-	spec	-	-"

t "X5: a task that dropped both spec and verify is at close once its code is committed, with no capture"
r=$(mk_dropped_repo "$(entry_d a-task '[]' '[spec: tiny; verify: nothing a user sees]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" feat/a-task .sparkle/tasks/a-task.md "# a-task"
on_branch "$r" feat/a-task src/a.txt "change"
run_guard --root "$r" "$F"
expect_out "feat/a-task	Sparkle Test	close"

t "X5: the same task keeping verify is still at verify"
r=$(mk_dropped_repo "$(entry_d a-task '[]' '[spec: tiny]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" feat/a-task .sparkle/tasks/a-task.md "# a-task"
on_branch "$r" feat/a-task src/a.txt "change"
run_guard --root "$r" "$F"
expect_out "feat/a-task	Sparkle Test	verify"

t "X6: a task that dropped both spec and verify but has not changed code is still at build"
r=$(mk_dropped_repo "$(entry_d a-task '[]' '[spec: tiny; verify: nothing a user sees]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" feat/a-task .sparkle/tasks/a-task.md "# a-task"
run_guard --root "$r" "$F"
expect_out "feat/a-task	Sparkle Test	build"

t "X7: a spec task with an open design and no design document is at spec"
r=$(mk_dropped_repo "$(entry_d b-task '[]' '[]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task "$TWO" '' '- [ ] Architecture design → pending')"
run_guard --root "$r" "$F"
expect_out "Sparkle Test	spec	"

t "X8: a spec task that dropped verify is at close once every phase is built and approved, with no capture"
r=$(mk_dropped_repo "$(entry_d b-task '[]' '[verify: nothing a user sees]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task '- [x] Phase 1: parse' "$(block 1 approved)")"
run_guard --root "$r" "$F"
expect_out "	close"

# --- the words are command names (v20: spec, build, verify, close) --------------------------

t "W1: a task that drops spec starts at build: entry build, and step build while no code is committed"
r=$(mk_dropped_repo "$(entry_d a-task '[]' '[spec: tiny]')")
F="$r/.sparkle/roadmap/feat.md"
run_guard --root "$r" "$F"
expect_row a-task "a-task	ready	build	-	-	-	-	-	-	spec	-	-"
on_branch "$r" feat/a-task .sparkle/tasks/a-task.md "# a-task"
run_guard --root "$r" "$F"
expect_out "a-task	in-progress	build	-	feat/a-task	Sparkle Test	build	"

t "W2: only scripts/lib/task-branch.sh's prefixes make a task's branch: task/, wip/ and the old feature/ are not found"
r=$(mk_dropped_repo "$(entry_d a-task '[]' '[spec: tiny]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" task/a-task src/a.txt "change"
git -C "$r" branch -q wip/a-task task/a-task
git -C "$r" branch -q feature/a-task task/a-task
run_guard --root "$r" "$F"
expect_exit 0
expect_row a-task "a-task	ready	build	-	-	-	-	-	-	spec	-	-"
expect_no_out "in-progress"
t "W2: the same names on remote-tracking refs are not found either"
git -C "$r" update-ref refs/remotes/origin/task/a-task task/a-task
git -C "$r" update-ref refs/remotes/origin/feature/a-task task/a-task
run_guard --root "$r" "$F"
expect_row a-task "a-task	ready	build	-	-	-	-	-	-	spec	-	-"
t "W2 control: fix/<slug> on the same repo is found, local"
git -C "$r" branch -q fix/a-task task/a-task
run_guard --root "$r" "$F"
expect_out "a-task	in-progress	build	-	fix/a-task	"
t "W2 control: and docs/<slug> only on origin is found as origin/docs/<slug>"
git -C "$r" branch -q -D fix/a-task
git -C "$r" update-ref refs/remotes/origin/docs/a-task task/a-task
run_guard --root "$r" "$F"
expect_out "a-task	in-progress	build	-	origin/docs/a-task	"
t "W2: one slug on two types' branches is exit 2, naming both: never a silent pick"
git -C "$r" branch -q feat/a-task task/a-task
run_guard --root "$r" "$F"
expect_exit 2
expect_out "task a-task is on more than one branch (feat/a-task origin/docs/a-task)"
t "W2 control: Sparkle's branch sparkle/admin is not task admin's"
r=$(mk_dropped_repo "$(entry_d admin '[]' '[spec: tiny]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" sparkle/admin src/a.txt "change"
run_guard --root "$r" "$F"
expect_exit 0
expect_no_out "in-progress"

t "W3: a design-question task (keeps spec and close, drops build and verify) in progress is at spec"
r=$(mk_dropped_repo "$(entry_d q-task '[]' '[build: a decision, no code; verify: a decision, no code]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" feat/q-task .sparkle/tasks/q-task.md "# q-task"
run_guard --root "$r" "$F"
expect_out "q-task	in-progress	spec	-	feat/q-task	Sparkle Test	spec	-	-	build,verify	"
t "W3: once its design document is on the branch it is at close, never build or verify"
on_branch "$r" feat/q-task .sparkle/design/q-task-options.md "# options"
run_guard --root "$r" "$F"
expect_out "q-task	in-progress	spec	-	feat/q-task	Sparkle Test	close	"
t "W3 control: a design document that belongs to a longer slug (q-task-more-*) does not finish it"
r=$(mk_dropped_repo "$(entry_d q-task '[]' '[build: a decision, no code; verify: a decision, no code]')" "$(entry_d q-task-more '[]' '[]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" feat/q-task .sparkle/design/q-task-more-options.md "# not q-task's"
run_guard --root "$r" "$F"
expect_out "q-task	in-progress	spec	-	feat/q-task	Sparkle Test	spec	"

t "W4: a design question that keeps verify is at verify once its document is there, then close with a capture"
r=$(mk_dropped_repo "$(entry_d q-task '[]' '[build: a decision, no code]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" feat/q-task .sparkle/design/q-task-options.md "# options"
run_guard --root "$r" "$F"
expect_out "Sparkle Test	verify	"
on_branch "$r" feat/q-task .sparkle/reflection/q-task-capture.md "# capture"
run_guard --root "$r" "$F"
expect_out "Sparkle Test	close	"

t "W5: no row ever prints design, task or plan as its entry or its step word"
r=$(mk_dropped_repo "$(entry_d a-task '[]' '[spec: tiny]')" \
  "$(entry_d b-task '[]' '[]')" \
  "$(entry_d c-task '[]' '[]')" \
  "$(entry_d q-task '[]' '[build: a decision, no code; verify: a decision, no code]')" \
  "$(entry_d s-task '[]' '[spec: tiny; verify: nothing a user sees]')")
F="$r/.sparkle/roadmap/feat.md"
on_branch "$r" feat/a-task .sparkle/tasks/a-task.md "# a-task"
on_branch "$r" feat/b-task "$TASKF" "$(spec_task "$TWO" '' '- [ ] Architecture design → pending')"
git -C "$r" branch -q feat/c-task
on_branch "$r" feat/q-task .sparkle/tasks/q-task.md "# q-task"
on_branch "$r" feat/s-task src/s.txt "change"
run_guard --root "$r" "$F"
expect_exit 0
bad=$(printf '%s\n' "$OUTPUT" | awk -F'\t' '$1 != "next" { e = $3; st = $7; sub(/ .*/, "", st); if ((e != "spec" && e != "build") || (st != "-" && st != "spec" && st != "build" && st != "verify" && st != "close")) print $1 ": entry " e ", step " st }')
OUTPUT="${bad:-every entry and step is spec, build, verify, close}"
expect_out "every entry and step is spec, build, verify, close"

# --- bug hunt 2026-11-06 (area C) ---------------------------------------------------------
# BUG-203: the design rule asked whether .sparkle/design/ held a file whose name STARTS with
# "<slug>-", so task `login`'s open design was closed by task `login-form`'s design document
# once it was merged into login's branch. Ruling (shared with area B's BUG-154): the longest
# task slug that prefixes a design file's name owns it.

mk_design_repo() {
  local r
  r=$(mk_repo design)
  mkdir -p "$r/.sparkle/roadmap"
  {
    printf -- '---\nversion: next\ntasks:\n'
    printf '  - slug: login\n    goal: g\n    covers: []\n    blocked_by: []\n    dropped: []\n'
    printf '  - slug: login-form\n    goal: g\n    covers: []\n    blocked_by: []\n    dropped: []\n'
    printf -- '---\n'
  } > "$r/.sparkle/roadmap/feat.md"
  git -C "$r" add -A && git -C "$r" commit -qm "graph"
  git -C "$r" checkout -q -b feat/login
  mkdir -p "$r/.sparkle/tasks" "$r/.sparkle/design"
  printf '# login\n\n## Implementation Roadmap\n\n### Phases\n- [ ] Phase 1: parse\n- [ ] Phase 2: render\n\n## Design Decisions\n\n- [ ] Architecture design → pending\n\n## Trust Ledger\n\n' \
    > "$r/.sparkle/tasks/login.md"
  git -C "$r" add -A && git -C "$r" commit -qm "login task"
  git -C "$r" checkout -q -
  printf '%s' "$r"
}

# design_doc <repo> <file-name> -- commits .sparkle/design/<file-name> on feat/login.
design_doc() {
  git -C "$1" checkout -q feat/login
  printf '# design\n' > "$1/.sparkle/design/$2"
  git -C "$1" add -A && git -C "$1" commit -qm "design $2"
  git -C "$1" checkout -q -
}

t "BUG-203: another task's design document (login-form-*) does not close login's design"
  r=$(mk_design_repo)
  design_doc "$r" login-form-sso-architecture.md
  run_guard --root "$r" "$r/.sparkle/roadmap/feat.md"
  expect_exit 0
  expect_out "login	in-progress	spec	-	feat/login	"
  expect_out "feat/login	Sparkle Test	spec	"
  expect_no_out "build phase"

t "BUG-203 control: login's own design document moves it to its first phase"
  r=$(mk_design_repo)
  design_doc "$r" login-sso-architecture.md
  run_guard --root "$r" "$r/.sparkle/roadmap/feat.md"
  expect_exit 0
  expect_out "	build phase 1/2	"

t "BUG-203 control: a name that only looks like the longer slug (login-forms-*) is login's"
  r=$(mk_design_repo)
  design_doc "$r" login-forms-architecture.md
  run_guard --root "$r" "$r/.sparkle/roadmap/feat.md"
  expect_out "	build phase 1/2	"

t "BUG-203 control: with no design document, login is at spec"
  r=$(mk_design_repo)
  run_guard --root "$r" "$r/.sparkle/roadmap/feat.md"
  expect_out "feat/login	Sparkle Test	spec	"
  expect_no_out "build phase"

# BUG-201, the plan view's side: scout-graph-check.sh unquotes list items, so a quoted
# blocked_by entry passes its G6; the plan view must read it as the same slug.
t "BUG-201: a quoted blocked_by entry names the task it quotes"
  r=$(mk_repo)
  mkdir -p "$r/.sparkle/roadmap" "$r/.sparkle/completed"
  { printf -- '---\nversion: next\ntasks:\n'
    entry a-task '[]' build
    entry b-task '["a-task"]' spec
    printf -- '---\n'; } > "$r/.sparkle/roadmap/feat.md"
  git -C "$r" add -A && git -C "$r" commit -qm "graph"
  run_guard --root "$r" "$r/.sparkle/roadmap/feat.md"
  expect_out "b-task	blocked	spec	a-task	"
  close_out "$r" a-task
  run_guard --root "$r" "$r/.sparkle/roadmap/feat.md"
  expect_out "b-task	ready	"

# --- the PR's checks, on an in-progress row (ROADMAP.md Phase 93) -------------------------
# Nothing here reaches GitHub. `gh` is a stub first on PATH: it logs its arguments to GH_LOG.
# Asked `pr view` (finding the branch's PR), it prints GH_VIEW_OUT (what the real call's --jq
# gives: the PR's number when it is open, else its state; default 42), GH_VIEW_ERR on stderr,
# and exits GH_VIEW_RC (default 0). Asked anything else (`pr checks <number>`), it prints
# GH_OUT (the rows the real --jq gives: "<bucket><tab><name>") and GH_ERR, and exits GH_RC.

GH_STUB=$(mktemp -d "$TEST_TMP/ghstub.XXXXXX")
GH_LOG="$TEST_TMP/gh.log"
cat > "$GH_STUB/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GH_LOG"
if [ "$1 $2" = "pr view" ]; then
  [ -z "${GH_VIEW_OUT-42}" ] || printf '%s\n' "${GH_VIEW_OUT-42}"
  [ -z "${GH_VIEW_ERR:-}" ] || printf '%s\n' "$GH_VIEW_ERR" >&2
  exit "${GH_VIEW_RC:-0}"
fi
[ -z "${GH_OUT:-}" ] || printf '%s\n' "$GH_OUT"
[ -z "${GH_ERR:-}" ] || printf '%s\n' "$GH_ERR" >&2
exit "${GH_RC:-0}"
STUB
chmod +x "$GH_STUB/gh"

# NO_GH — a PATH holding only wrappers for the tools scout-ready.sh runs, so no `gh` is on
# it on any machine (on Linux runners gh sits in /usr/bin beside bash and git).
NO_GH=$(mktemp -d "$TEST_TMP/nogh.XXXXXX")
BASH_BIN=$(command -v bash)
for tool in git awk sed grep tr cut dirname cat; do
  printf '#!%s\nexec "%s" "$@"\n' "$BASH_BIN" "$(command -v "$tool")" > "$NO_GH/$tool"
  chmod +x "$NO_GH/$tool"
done

# run_gh <out> <err> <rc> <guard args>... — runs the plan view with --checks and the stub gh.
run_gh() {
  local o="$1" e="$2" c="$3"; shift 3
  : > "$GH_LOG"
  OUTPUT=$(GH_LOG="$GH_LOG" GH_OUT="$o" GH_ERR="$e" GH_RC="$c" PATH="$GH_STUB:$PATH" bash "$GUARD" --checks "$@" 2>&1)
  STATUS=$?
}

# expect_checks <slug> <value> — the row's eleventh column, exactly.
expect_checks() {
  local got
  got=$(row "$1" | awk -F'\t' '{ print $11 }')
  if [ "$got" = "$2" ]; then _ok; else _no "expected checks: $2"; printf '        got: %s\n' "$got"; fi
}

# expect_gh_calls <n> — how many times the stub ran.
expect_gh_calls() {
  local got
  got=$(grep -c . "$GH_LOG" 2>/dev/null)
  if [ "${got:-0}" = "$1" ]; then _ok; else _no "expected $1 gh call(s), got ${got:-0}"; fi
}

# mk_pr_repo — a graph repo with a remote and feat/a-task in progress.
mk_pr_repo() {
  local rr
  rr=$(mk_graph_repo)
  git -C "$rr" remote add origin https://example.invalid/sparkle-test.git
  on_branch "$rr" feat/a-task src/a.txt "change"
  printf '%s' "$rr"
}

TAB=$'\t'
r=$(mk_pr_repo)
F="$r/.sparkle/roadmap/feat.md"

t "K1: every check passed (one skipped) reads passing, as the row's last column"
run_gh "pass${TAB}tests
pass${TAB}lint
skipping${TAB}deploy" "" 0 --root "$r" "$F"
expect_exit 0
expect_checks a-task "passing"
expect_out "a-task	in-progress	build	-	feat/a-task	Sparkle Test	verify	-	-	spec	passing"
t "K1: gh found the branch's PR, then read that PR's checks by number"
expect_gh_calls 2
expect_out_log=$(sed -n 1p "$GH_LOG")
# The whole --jq program: the stub does not run it, so only the text says a closed or merged
# PR gives its state and never its number.
case "$expect_out_log" in 'pr view feat/a-task --json number,state --jq if .state == "OPEN" then .number else .state end') _ok ;; *) _no "gh args: $expect_out_log" ;; esac
expect_out_log=$(sed -n 2p "$GH_LOG")
case "$expect_out_log" in "pr checks 42 --json name,bucket --jq "*) _ok ;; *) _no "gh args: $expect_out_log" ;; esac

t "K1 control: a check that was only skipped is not a pass"
run_gh "skipping${TAB}deploy" "" 0 --root "$r" "$F"
expect_checks a-task "unknown — every check was skipped"
expect_no_out "passing"

t "K2: failed checks are named, a cancelled one marked, in gh's order"
run_gh "fail${TAB}lint
pass${TAB}build
pending${TAB}e2e
cancel${TAB}deploy
fail${TAB}tests
fail${TAB}lint" "" 1 --root "$r" "$F"
expect_checks a-task "failing: lint, deploy (cancelled), tests"

t "K2 control: a cancelled check alone is failing, never passing"
run_gh "pass${TAB}build
cancel${TAB}deploy" "" 1 --root "$r" "$F"
expect_checks a-task "failing: deploy (cancelled)"

t "K3: a check still running, none failed, reads pending"
run_gh "pass${TAB}build
pending${TAB}tests" "" 8 --root "$r" "$F"
expect_checks a-task "pending"

t "K3 control: the same rows with every check passed read passing"
run_gh "pass${TAB}build
pass${TAB}tests" "" 0 --root "$r" "$F"
expect_checks a-task "passing"

t "K4: no PR for the branch shows -, not unknown"
GH_VIEW_OUT="" GH_VIEW_ERR='no pull requests found for branch "feat/a-task"' GH_VIEW_RC=1 \
  run_gh "pass${TAB}build" "" 0 --root "$r" "$F"
expect_checks a-task "-"
expect_no_out "unknown"
expect_gh_calls 1

t "K4b: a branch whose PR is merged shows -, and its old checks are never read"
GH_VIEW_OUT=MERGED run_gh "fail${TAB}tests" "" 1 --root "$r" "$F"
expect_checks a-task "-"
expect_no_out "failing"
expect_gh_calls 1

t "K4b: a closed PR is the same"
GH_VIEW_OUT=CLOSED run_gh "pass${TAB}build" "" 0 --root "$r" "$F"
expect_checks a-task "-"
expect_no_out "passing"

t "K4b control: an open PR's checks are read, by its number"
GH_VIEW_OUT=7 run_gh "fail${TAB}tests" "" 1 --root "$r" "$F"
expect_checks a-task "failing: tests"
if grep -q '^pr checks 7 ' "$GH_LOG"; then _ok; else _no "checks not read by number: $(cat "$GH_LOG")"; fi

t "K4 control: a repository with no remote shows - and never asks gh"
r2=$(mk_graph_repo)
on_branch "$r2" feat/a-task src/a.txt "change"
run_gh "pass${TAB}build" "" 0 --root "$r2" "$r2/.sparkle/roadmap/feat.md"
expect_checks a-task "-"
expect_gh_calls 0

t "K5: no gh on PATH reads unknown, and the plan view still answers"
OUTPUT=$(PATH="$NO_GH" "$BASH_BIN" "$GUARD" --checks --root "$r" "$F" 2>&1); STATUS=$?
expect_exit 0
expect_checks a-task "unknown — gh not found"
expect_out "next	-"

t "K5 control: with the stub gh on PATH the same repo is read"
run_gh "pass${TAB}build" "" 0 --root "$r" "$F"
expect_checks a-task "passing"

t "K6: a gh failure reads unknown with gh's first line, never passing"
run_gh "" "error connecting to api.github.com
check your internet connection" 1 --root "$r" "$F"
expect_checks a-task "unknown — gh failed (exit 1): error connecting to api.github.com"

t "K6b: the PR lookup failing reads unknown too, and the checks are not asked"
GH_VIEW_OUT="" GH_VIEW_ERR="error connecting to api.github.com" GH_VIEW_RC=1 \
  run_gh "pass${TAB}build" "" 0 --root "$r" "$F"
expect_checks a-task "unknown — gh failed (exit 1): error connecting to api.github.com"
expect_gh_calls 1

t "K6 control: gh's exit 4 reads not logged in"
run_gh "" "To get started with GitHub CLI, please run:  gh auth login" 4 --root "$r" "$F"
expect_checks a-task "unknown — gh not logged in"

t "K7: gh succeeding with nothing to say is not passing"
run_gh "" "" 0 --root "$r" "$F"
expect_checks a-task "unknown — no checks reported"
run_gh "" "no checks reported on the 'feat/a-task' branch" 1 --root "$r" "$F"
expect_checks a-task "unknown — no checks reported"

t "K8: a bucket this script does not know is unknown, not passing"
run_gh "pass${TAB}build
neutral${TAB}lint" "" 0 --root "$r" "$F"
expect_checks a-task "unknown — gh gave a bucket this script does not know: neutral"

t "K8 control: a known bucket's failure still wins over an unknown one"
run_gh "neutral${TAB}lint
fail${TAB}tests" "" 1 --root "$r" "$F"
expect_checks a-task "failing: tests"

t "K9: a branch only on origin is asked about by its own name, without origin/"
on_branch "$r" feat/c-task .sparkle/tasks/c-task.md "# c-task"
git -C "$r" update-ref refs/remotes/origin/feat/c-task feat/c-task
git -C "$r" branch -q -D feat/c-task
run_gh "pass${TAB}build" "" 0 --root "$r" "$F"
expect_checks c-task "passing"
if grep -q '^pr view feat/c-task ' "$GH_LOG"; then _ok; else _no "gh not asked about feat/c-task: $(cat "$GH_LOG")"; fi

t "K9 control: rows not in progress carry - and gh is asked only about in-progress ones"
expect_checks b-task "-"
expect_checks d-task "-"
expect_gh_calls 4

t "K10: without --checks gh is never asked and the column is -"
: > "$GH_LOG"
OUTPUT=$(GH_LOG="$GH_LOG" GH_OUT="pass${TAB}build" PATH="$GH_STUB:$PATH" bash "$GUARD" --root "$r" "$F" 2>&1); STATUS=$?
expect_exit 0
expect_checks a-task "-"
expect_gh_calls 0

t "K10 control: the same run with --checks asks gh"
run_gh "pass${TAB}build" "" 0 --root "$r" "$F"
expect_checks a-task "passing"

# --- what git recorded after a task merged, with --outcomes (ROADMAP.md Phase 22) ---------
# The column is scripts/outcome-git.sh's result and detail; tests/scripts/outcome-git.test.sh
# holds the rules behind each value. Commits are dated, so the window is never the clock's.

# at <date> <git args>... -- a git command whose commit is dated noon UTC on <date>.
at() {
  local d="$1"; shift
  GIT_AUTHOR_DATE="${d}T12:00:00Z" GIT_COMMITTER_DATE="${d}T12:00:00Z" git "$@"
}

# mk_outcome_repo -- a graph of a-task, then b-task blocked by it; nothing closed yet.
mk_outcome_repo() {
  local rr
  rr=$(mk_repo)
  mkdir -p "$rr/.sparkle/roadmap"
  {
    printf -- '---\nversion: next\ntasks:\n'
    entry a-task '[]' build
    entry b-task '[a-task]' build
    printf -- 'created: 2026-09-01\n---\n'
  } > "$rr/.sparkle/roadmap/feat.md"
  git -C "$rr" add -A
  at 2026-09-01 -C "$rr" commit -qm "graph"
  printf '%s' "$rr"
}

# land <repo> <slug> <date> -- the task's code and close-out on land/<slug>, merged --no-ff on
# <date> into the branch the repo is on (what a merged pull request leaves).
land() {
  local rr="$1" home
  home=$(git -C "$rr" symbolic-ref --short HEAD)
  git -C "$rr" checkout -q -b "land/$2"
  mkdir -p "$rr/src" "$rr/.sparkle/completed"
  printf 'code\n' > "$rr/src/$2.txt"
  printf 'done\n' > "$rr/.sparkle/completed/$2-closeout.md"
  git -C "$rr" add -A
  at "$3" -C "$rr" commit -qm "feat: $2"
  git -C "$rr" checkout -q "$home"
  at "$3" -C "$rr" merge -q --no-ff --no-edit "land/$2"
}

# outcome_col <slug> -- the row's twelfth column.
outcome_col() { row "$1" | awk -F'\t' '{ print $12 }'; }

# expect_outcome <slug> <value> -- the column, exactly.
expect_outcome() {
  local got
  got=$(outcome_col "$1")
  if [ "$got" = "$2" ]; then _ok; else _no "expected outcome: $2"; printf '        got: %s\n' "$got"; fi
}

# expect_outcome_starts <slug> <prefix> -- the column starts with <prefix> (the detail names
# commit ids, which differ per run).
expect_outcome_starts() {
  local got
  got=$(outcome_col "$1")
  case "$got" in "$2"*) _ok ;; *) _no "expected outcome starting: $2"; printf '        got: %s\n' "$got" ;; esac
}

o=$(mk_outcome_repo)
FO="$o/.sparkle/roadmap/feat.md"
land "$o" a-task 2026-10-01

t "O1: without --outcomes the outcome column is - on every row, a done one included"
run_guard --root "$o" "$FO"
expect_exit 0
expect_out "a-task	done	"
expect_outcome a-task "-"
expect_outcome b-task "-"

t "O2: --outcomes without --as-of is refused: the script never reads the clock"
run_guard --root "$o" --outcomes "$FO"
expect_exit 2
expect_out "--outcomes needs --as-of"

t "O2: --as-of without --outcomes is refused"
run_guard --root "$o" --as-of 2026-11-01 "$FO"
expect_exit 2
expect_out "--as-of is read only with --outcomes"

t "O3: an --as-of that is not a real date is a usage error"
run_guard --root "$o" --outcomes --as-of 2026-13-01 "$FO"
expect_exit 2

t "O4: clean, once the window has closed with no revert and no fix commit"
run_guard --root "$o" --outcomes --as-of 2026-11-01 "$FO"
expect_exit 0
expect_outcome_starts a-task "clean — no revert and no fix commit on its 1 file(s) 2026-10-01..2026-10-15"
expect_outcome b-task "-"

t "O5: open, not clean, while the window has not closed by --as-of"
run_guard --root "$o" --outcomes --as-of 2026-10-05 "$FO"
expect_outcome a-task "open — nothing by 2026-10-05; window closes 2026-10-15"

t "O6: not-closed for a done row whose close-out landed after --as-of"
run_guard --root "$o" --outcomes --as-of 2026-09-20 "$FO"
expect_out "a-task	done	"
expect_outcome a-task "not-closed — landed 2026-10-01, after --as-of 2026-09-20"

t "O7 control: a fix commit on another file leaves the row clean"
mkdir -p "$o/src" && printf 'x\n' > "$o/src/other.txt"
git -C "$o" add -A
at 2026-10-03 -C "$o" commit -qm "fix: other"
run_guard --root "$o" --outcomes --as-of 2026-11-01 "$FO"
expect_outcome_starts a-task "clean — "

t "O7: refixed, naming the commit and the task's file"
printf 'fixed\n' >> "$o/src/a-task.txt"
git -C "$o" add -A
at 2026-10-04 -C "$o" commit -qm "fix: a-task off by one"
fx=$(git -C "$o" rev-parse HEAD)
run_guard --root "$o" --outcomes --as-of 2026-11-01 "$FO"
expect_outcome a-task "refixed — ${fx:0:12} on 2026-10-04 \"fix: a-task off by one\" touches src/a-task.txt"

t "O8: unknown when the close-out landed in a commit with none of the task's code"
mkdir -p "$o/.sparkle/completed" && printf 'done\n' > "$o/.sparkle/completed/b-task-closeout.md"
git -C "$o" add -A
at 2026-10-06 -C "$o" commit -qm "close b-task"
run_guard --root "$o" --outcomes --as-of 2026-11-01 "$FO"
expect_out "b-task	done	"
expect_outcome_starts b-task "unknown — the commit that landed its close-out changes nothing outside .sparkle/"

t "O9: reverted: the revert deleted the close-out, so the row is ready again, and says why"
o2=$(mk_outcome_repo)
FO2="$o2/.sparkle/roadmap/feat.md"
land "$o2" a-task 2026-10-01
at 2026-10-04 -C "$o2" revert --no-edit -m 1 HEAD >/dev/null
rv=$(git -C "$o2" rev-parse HEAD)
run_guard --root "$o2" --outcomes --as-of 2026-11-01 "$FO2"
expect_exit 0
expect_out "a-task	ready	"
expect_outcome a-task "reverted — reverted by ${rv:0:12} on 2026-10-04"
expect_outcome b-task "-"

t "O9 control: the same repo without --outcomes shows - on the ready row"
run_guard --root "$o2" "$FO2"
expect_outcome a-task "-"

# --- Y: unordered tasks that share a file (advisory warning) ---------------------

mk_files_repo() { # mk_files_repo <slug:blocked_by:files>... — a graph with files lists (and max_parallel when MK_MAXPAR is set)
  local r spec slug dep files
  r=$(mk_repo)
  mkdir -p "$r/.sparkle/roadmap" "$r/.sparkle/completed"
  {
    printf -- '---\nversion: next\n'
    [ -z "${MK_MAXPAR+x}" ] || printf 'max_parallel: %s\n' "$MK_MAXPAR"
    printf 'tasks:\n'
    for spec in "$@"; do
      IFS=: read -r slug dep files <<< "$spec"
      printf '  - slug: %s\n    goal: g\n    covers: []\n    blocked_by: %s\n    files: %s\n    dropped: []\n' "$slug" "$dep" "$files"
    done
    printf -- 'created: 2026-10-29\n---\n'
  } > "$r/.sparkle/roadmap/feat.md"
  git -C "$r" add -A && git -C "$r" commit -qm "graph"
  printf '%s' "$r"
}

t "Y1: two unordered tasks that share a file warn, naming both and the file"
w=$(mk_files_repo 'a-task:[]:[x.md, y.md]' 'b-task:[]:[y.md, z.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_exit 0
expect_out "warning: a-task and b-task share y.md and no blocked_by orders them"
t "Y1: the rows are unchanged and next is still printed"
expect_out "next	a-task"

t "Y2: the same overlap, ordered by a direct blocked_by, does not warn"
w=$(mk_files_repo 'a-task:[]:[y.md]' 'b-task:[a-task]:[y.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "warning:"

t "Y3: ordered through a chain (c-task -> b-task -> a-task) does not warn"
w=$(mk_files_repo 'a-task:[]:[y.md]' 'b-task:[a-task]:[q.md]' 'c-task:[b-task]:[y.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "warning:"

t "Y4: no shared file does not warn"
w=$(mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[y.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "warning:"

t "Y5: a done task no longer warns"
w=$(mk_files_repo 'a-task:[]:[y.md]' 'b-task:[]:[y.md]')
close_out "$w" a-task
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "warning:"

# --- C: closed, PR open (the task's close-out is on its branch, not yet on the ref) ---

t "C1: a task whose branch holds its close-out is closed, not in-progress, and not next"
c=$(mk_graph_repo)
CF="$c/.sparkle/roadmap/feat.md"
on_branch "$c" feat/a-task .sparkle/completed/a-task-closeout.md "done"
run_guard --root "$c" "$CF"
expect_exit 0
expect_out "a-task	closed	build	-	feat/a-task	"
expect_no_out "a-task	in-progress"
expect_out "next	-"

t "C1: a task it blocks stays blocked, naming it, until the merge lands the close-out"
expect_out "b-task	blocked	spec	a-task"

t "C2 control: a branch with no close-out on its tip stays in-progress"
c2=$(mk_graph_repo)
on_branch "$c2" feat/a-task .sparkle/tasks/a-task.md "# a-task"
run_guard --root "$c2" "$c2/.sparkle/roadmap/feat.md"
expect_out "a-task	in-progress	build"
expect_no_out "a-task	closed"

t "C3: once the close-out is on the ref the task is done, whatever its branch says"
mkdir -p "$c/.sparkle/completed"
close_out "$c" a-task
run_guard --root "$c" "$CF"
expect_out "a-task	done"
expect_no_out "a-task	closed"

# --- MG: merge lines, what to merge first (C5a) ---

# mk_merge_repo -- p-task, q-task and x-task are closed (their PRs are open). r waits on p; s and u
# wait on q; y waits on x; z waits on q but is done. m is in progress and n waits on it; t is closed
# and nothing waits on it.
mk_merge_repo() {
  local m
  m=$(mk_repo)
  mkdir -p "$m/.sparkle/roadmap" "$m/.sparkle/completed"
  {
    printf -- '---
version: next
tasks:
'
    entry p-task '[]' build
    entry q-task '[]' build
    entry x-task '[]' build
    entry r-task '[p-task]' build
    entry s-task '[q-task]' build
    entry u-task '[q-task]' build
    entry y-task '[x-task]' build
    entry z-task '[q-task]' build
    entry m-task '[]' build
    entry n-task '[m-task]' build
    entry t-task '[]' build
    printf -- 'created: 2026-10-29
---
'
  } > "$m/.sparkle/roadmap/feat.md"
  git -C "$m" add -A && git -C "$m" commit -qm "graph"
  close_out "$m" z-task
  for s in p-task q-task x-task t-task; do
    on_branch "$m" "feat/$s" ".sparkle/completed/$s-closeout.md" "done"
  done
  on_branch "$m" feat/m-task .sparkle/tasks/m-task.md "# m-task"
  printf '%s' "$m"
}

mg=$(mk_merge_repo)
MGF="$mg/.sparkle/roadmap/feat.md"
run_guard --root "$mg" "$MGF"
MG_OUT="$OUTPUT"

t "MG1: a closed task that others wait on gets a merge line naming them, in file order"
expect_exit 0
expect_out "merge	q-task	unblocks s-task,u-task"
expect_out "merge	p-task	unblocks r-task"

t "MG2: the task with the most dependents comes first; equal counts stay in file order"
OUTPUT=$(printf '%s
' "$MG_OUT" | grep '^merge')
if [ "$OUTPUT" = "$(printf 'merge	q-task	unblocks s-task,u-task
merge	p-task	unblocks r-task
merge	x-task	unblocks y-task')" ]; then _ok; else _no "merge lines not in order (most dependents, then file order)" "$OUTPUT"; fi

t "MG3: a dependent that is already done is not listed"
expect_no_out "z-task"

t "MG4: a closed task nothing waits on gets no merge line"
expect_no_out "merge	t-task"

t "MG5: an in-progress task that others wait on gets no merge line"
expect_no_out "merge	m-task"
OUTPUT="$MG_OUT"
expect_out "m-task	in-progress"

t "MG6: the rows before the merge lines are unchanged: the closed row still has its columns"
expect_out "p-task	closed	build	-	feat/p-task	"
expect_out "next	-"

t "MG7: no closed task, no merge line"
run_guard --root "$r" "$F"
expect_no_out "merge	"

# --- G: ready tasks that can run together ---

t "G1: ready tasks that share no file are one together line; the one that shares is left out"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[y.md]' 'c-task:[]:[x.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_exit 0
expect_out "together	a-task,b-task"
expect_no_out "together	a-task,b-task,c-task"

t "G2: ready tasks that all share a file give no together line"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[x.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "together"

t "G3: a blocked task is not offered to run together with a ready one"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[x.md]' 'b-task:[a-task]:[y.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "together"

# --- M: max_parallel caps the together lines ---
# The graph's `max_parallel: N` (absent, or not a positive whole number, is 1) is the most tasks
# one together line may name; at 1 there are no together lines. mk_files_repo writes the line
# when MK_MAXPAR is set.

t "M1: with no max_parallel, ready tasks that share no file get no together line"
w=$(mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[y.md]' 'c-task:[]:[z.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_exit 0
expect_no_out "together"
t "M1: the rows and next are unchanged"
expect_out "a-task	ready"
expect_out "next	a-task"

t "M2: max_parallel 1 written out gives no together line either"
w=$(MK_MAXPAR=1 mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[y.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "together"

t "M3: max_parallel 2 stops a line at two tasks; the third waits for a line of its own"
w=$(MK_MAXPAR=2 mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[y.md]' 'c-task:[]:[z.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_out "together	a-task,b-task"
expect_no_out "together	a-task,b-task,c-task"
expect_no_out "c-task,"

t "M4: max_parallel 3 lets all three share one line"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[y.md]' 'c-task:[]:[z.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_out "together	a-task,b-task,c-task"

t "M5: four free tasks at max_parallel 2 make two full lines, the second filled in file order"
w=$(MK_MAXPAR=2 mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[y.md]' 'c-task:[]:[z.md]' 'd-task:[]:[q.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_out "together	a-task,b-task"
expect_out "together	c-task,d-task"

t "M6: a task that does not fit a full line, or shares a file with it, starts the next line"
w=$(MK_MAXPAR=2 mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[x.md]' 'c-task:[]:[y.md]' 'd-task:[]:[y.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_out "together	a-task,c-task"
expect_out "together	b-task,d-task"

for bad in 0 abc -2 2.5 ""; do
  t "M7: an unreadable max_parallel ('$bad') reads as 1, the safe answer: no together line"
  w=$(MK_MAXPAR="$bad" mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[y.md]')
  run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
  expect_exit 0
  expect_no_out "together"
  expect_no_out "expression expected"
done

# --- S: a shared manifest, lockfile or migrations folder counts as a shared file ---

t "S1: two tasks that list different dependency manifests are not on one together line, and the warning says why"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[web/package.json]' 'b-task:[]:[api/package.json]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_exit 0
expect_no_out "together"
expect_out "warning: a-task and b-task share [any dependency manifest or lockfile] and no blocked_by orders them"

t "S1: a manifest in one task and another ecosystem's lockfile in the other collide too"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[package.json]' 'b-task:[]:[services/Cargo.lock]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "together"
expect_out "share [any dependency manifest or lockfile]"

t "S1: the same manifest in both names the file and the kind"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[package.json]' 'b-task:[]:[package.json]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_out "share "
expect_out "package.json"
expect_out "[any dependency manifest or lockfile]"

t "S2: a manifest in one task and ordinary files in the others still run together"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[package.json]' 'b-task:[]:[src/app.ts]' 'c-task:[]:[docs/package-notes.md]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_out "together	a-task,b-task,c-task"
expect_no_out "warning:"

t "S3: two tasks with files under a migrations folder are kept apart, and the warning says why"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[db/migrations/001_users.sql]' 'b-task:[]:[db/migrations/002_orders.sql]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "together"
expect_out "warning: a-task and b-task share [any file under a migrations folder] and no blocked_by orders them"

t "S3: the folder name is matched in any case (EF Core's is Migrations)"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[Data/Migrations/20260101_A.cs]' 'b-task:[]:[Data/migrations/20260102_B.cs]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "together"
expect_out "share [any file under a migrations folder]"

t "S4: a file that only has migrations in its name is not under a migrations folder"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[docs/migrations.md]' 'b-task:[]:[docs/migrations-notes.md]' 'c-task:[]:[src/migrations_helper.ts]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_out "together	a-task,b-task,c-task"
expect_no_out "warning:"

t "S5: two manifest tasks ordered by blocked_by do not warn, and the blocked one is not offered"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[web/package.json]' 'b-task:[a-task]:[api/package.json]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_no_out "warning:"
expect_no_out "together"

t "S6: a task that collides on a manifest does not stop two others sharing a line"
w=$(MK_MAXPAR=3 mk_files_repo 'a-task:[]:[web/package.json]' 'b-task:[]:[api/package.json]' 'c-task:[]:[src/a.ts]' 'd-task:[]:[src/b.ts]')
run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
expect_out "together	a-task,c-task,d-task"
expect_out "b-task	ready"

# Every manifest and lockfile name in context/licence-sbom-tools.md's table is one the script
# knows, so a new ecosystem added there cannot slip past the rule unseen. A `*` is any run of characters.
LICENCE_TABLE="$(dirname "$GUARD")/../context/licence-sbom-tools.md"
mapfile -t names < <(awk '/^\| Manifest \| Lockfiles \|/ { on = 1; next } on && /^\|---/ { next } on && /^\|/ { print; next } on { exit }' "$LICENCE_TABLE" | cut -d'|' -f2,3 | grep -o '`[^`]*`' | tr -d '`')
t "S7: the table in context/licence-sbom-tools.md yielded its manifest and lockfile names"
if [ "${#names[@]}" -ge 30 ]; then _ok; else _no "expected at least 30 names from the table, read ${#names[@]}"; fi
w=$(mk_files_repo 'a-task:[]:[x.md]' 'b-task:[]:[y.md]')
for name in "${names[@]}"; do
  sample="${name//\*/x}"
  t "S7: $sample, in two tasks, counts as a shared dependency file"
  printf -- '---\nversion: next\nmax_parallel: 2\ntasks:\n' > "$w/.sparkle/roadmap/names.md"
  for slug in a-task b-task; do
    printf '  - slug: %s\n    goal: g\n    covers: []\n    blocked_by: []\n    files: [%s/%s]\n    dropped: []\n' "$slug" "${slug%-task}" "$sample" >> "$w/.sparkle/roadmap/names.md"
  done
  printf -- 'created: 2026-10-29\n---\n' >> "$w/.sparkle/roadmap/names.md"
  run_guard --root "$w" "$w/.sparkle/roadmap/names.md"
  expect_no_out "together"
  expect_out "share [any dependency manifest or lockfile]"
done

# --- MD: the places that tell Scout, the go command and the reader about the setting ---

PLUGIN_DIR="$(dirname "$GUARD")/.."
t "MD1: the Scout agent is told to return a parallel line"
if grep -q 'parallel: <n>' "$PLUGIN_DIR/agents/scout-agent.md"; then _ok; else _no "agents/scout-agent.md has no parallel: <n> line"; fi
t "MD2: Scout's graph-writing step says which tasks run alone"
if grep -q '\*\*Runs alone:\*\*' "$PLUGIN_DIR/context/scout.md"; then _ok; else _no "context/scout.md § Write the graph and gate it has no 'Runs alone' rule"; fi
t "MD3: /sparkle:go says the together lines are held to max_parallel"
if grep -q "graph's \`max_parallel\`" "$PLUGIN_DIR/commands/go.md"; then _ok; else _no "commands/go.md does not mention max_parallel"; fi
t "MD3b: /sparkle:go says the tasks in progress count against max_parallel"
if tr -d '\r' < "$PLUGIN_DIR/commands/go.md" | grep -q "counting the tasks already in progress against it"; then _ok; else _no "commands/go.md does not say in-progress tasks count against max_parallel"; fi
t "MD4: the user guide tells the reader about max_parallel"
if grep -q 'max_parallel: N' "$PLUGIN_DIR/docs/user-guide.md"; then _ok; else _no "docs/user-guide.md has no max_parallel: N line"; fi

# --- U: unknown flags ---

t "U4: an unknown -- flag is a usage error that names the flag"
run_guard --root "$r" --offline "$F"
expect_exit 2
expect_out "unknown flag '--offline'"

# --- bug hunt 2026-11-13 (hunter C) -------------------------------------------------------------

t "BUG-440: scout-ready lists the task after a column-0 comment"
  w=$(mk_repo)
  mkdir -p "$w/.sparkle/roadmap"
  {
    printf -- '---\nversion: next\ntasks:\n'
    printf '  - slug: a-task\n    goal: g\n    covers: []\n    blocked_by: []\n    dropped: []\n'
    printf '# the second task, added after review\n'
    printf '  - slug: b-task\n    goal: g\n    covers: []\n    blocked_by: []\n    dropped: []\n'
    printf -- '---\n'
  } > "$w/.sparkle/roadmap/feat.md"
  git -C "$w" add -A && git -C "$w" commit -qm "graph"
  run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
  expect_exit 0
  expect_out "b-task	ready"

t "BUG-441: scout-ready refuses a task list written at column 0"
  w=$(mk_repo)
  mkdir -p "$w/.sparkle/roadmap"
  printf -- '---\nversion: next\ntasks:\n- slug: a-task\n  goal: g\n---\n' > "$w/.sparkle/roadmap/feat.md"
  git -C "$w" add -A && git -C "$w" commit -qm "graph"
  run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
  expect_exit 2
  expect_out "cannot read line 4"

# mk_other_feature_repo [design-file] -- task login (open design) on feat/login, with another
# feature's merged task login-form and its design file already on the base. The optional design
# file name is committed on feat/login as login's own.
mk_other_feature_repo() {
  local d
  d=$(mk_repo)
  mkdir -p "$d/.sparkle/roadmap" "$d/.sparkle/tasks" "$d/.sparkle/design"
  {
    printf -- '---\nversion: next\ntasks:\n'
    printf '  - slug: login\n    goal: g\n    covers: []\n    blocked_by: []\n    dropped: []\n'
    printf -- '---\n'
  } > "$d/.sparkle/roadmap/feat.md"
  printf '# login-form\n' > "$d/.sparkle/tasks/login-form.md"
  printf '# design\n' > "$d/.sparkle/design/login-form-sso-architecture.md"
  git -C "$d" add -A && git -C "$d" commit -qm "graph, and another feature's merged task"
  git -C "$d" checkout -q -b feat/login
  printf '# login\n\n## Implementation Roadmap\n\n### Phases\n- [ ] Phase 1: parse\n- [ ] Phase 2: render\n\n## Design Decisions\n\n- [ ] Architecture design → pending\n\n## Trust Ledger\n\n' \
    > "$d/.sparkle/tasks/login.md"
  [ -z "${1:-}" ] || printf '# design\n' > "$d/.sparkle/design/$1"
  git -C "$d" add -A && git -C "$d" commit -qm "login task"
  git -C "$d" checkout -q -
  printf '%s' "$d"
}

t "BUG-444: another feature's merged task (login-form) keeps its design from closing login's"
  d=$(mk_other_feature_repo)
  run_guard --root "$d" "$d/.sparkle/roadmap/feat.md"
  expect_exit 0
  expect_no_out "build phase"

t "BUG-444 control: login's own design file still moves it to its first phase"
  d=$(mk_other_feature_repo login-sso-architecture.md)
  run_guard --root "$d" "$d/.sparkle/roadmap/feat.md"
  expect_out "build phase 1/2"

t "BUG-445: with max_parallel 2 and one task in progress, no together line suggests two more"
  p=$(MK_MAXPAR=2 mk_files_repo 'x-task:[]:[x.md]' 'a-task:[]:[a.md]' 'b-task:[]:[b.md]')
  git -C "$p" branch -q feat/x-task
  run_guard --root "$p" "$p/.sparkle/roadmap/feat.md"
  expect_out "x-task	in-progress"
  expect_no_out "together"

t "BUG-445: with max_parallel 3 and one task in progress, two ready tasks still share a line"
  p=$(MK_MAXPAR=3 mk_files_repo 'x-task:[]:[x.md]' 'a-task:[]:[a.md]' 'b-task:[]:[b.md]')
  git -C "$p" branch -q feat/x-task
  run_guard --root "$p" "$p/.sparkle/roadmap/feat.md"
  expect_out "together	a-task,b-task"

t "BUG-445: with max_parallel 3 and one task in progress, a line holds two tasks, not three"
  p=$(MK_MAXPAR=3 mk_files_repo 'x-task:[]:[x.md]' 'a-task:[]:[a.md]' 'b-task:[]:[b.md]' 'c-task:[]:[c.md]')
  git -C "$p" branch -q feat/x-task
  run_guard --root "$p" "$p/.sparkle/roadmap/feat.md"
  expect_out "together	a-task,b-task"
  expect_no_out "together	a-task,b-task,c-task"

t "BUG-446: ./x.md and x.md are one file for the overlap warning, and never share a together line"
  w=$(MK_MAXPAR=2 mk_files_repo 'a-task:[]:[./x.md]' 'b-task:[]:[x.md]')
  run_guard --root "$w" "$w/.sparkle/roadmap/feat.md"
  expect_out "warning: a-task and b-task share"
  expect_no_out "together"
