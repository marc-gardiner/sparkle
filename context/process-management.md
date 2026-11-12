# Process Management for Parallel Agents

## Problem

When several processes or agents run at once (e.g., build ∥ lint, or a dev server beside a test run), using pattern-based kill commands like `pkill -f "npm test"` will kill ALL matching processes, not just the one you started. This breaks other agents' work.

## Solution: PID-Based Process Control

**Capture the PID of every background process and kill by PID, not by pattern.** A pattern kill can stop another session's processes.

---

## Running Background Processes

### BAD: Pattern-based kill (affects other agents)
```bash
# DON'T DO THIS - kills ALL npm test processes
npm test -- tests/foo.test.ts 2>&1 &
sleep 30 && pkill -f "npm test"
```

### GOOD: PID-based kill (safe for parallel execution)
```bash
# Start process and capture its PID
npm test -- tests/foo.test.ts 2>&1 &
TEST_PID=$!

# Later, kill only YOUR process
kill $TEST_PID 2>/dev/null || true
```

---

## Common Patterns

### Run with timeout, kill only your process
```bash
# Start the process
npm test -- tests/specific.test.ts 2>&1 &
TEST_PID=$!

# Wait with timeout, then kill YOUR process only
( sleep 60 && kill $TEST_PID 2>/dev/null ) &
WATCHDOG_PID=$!

# Wait for test to complete
wait $TEST_PID 2>/dev/null
TEST_EXIT=$?

# Clean up watchdog if test finished first
kill $WATCHDOG_PID 2>/dev/null || true

echo "Test exited with code: $TEST_EXIT"
```

### Check if YOUR process is still running
```bash
# DON'T: pgrep -f "npm test"  (finds ALL npm test processes)
# DO: Check specific PID
if kill -0 $TEST_PID 2>/dev/null; then
    echo "Process $TEST_PID is still running"
else
    echo "Process $TEST_PID has finished"
fi
```

### Run and wait with timeout
```bash
# Start process
npm run build 2>&1 &
BUILD_PID=$!

# Wait up to 120 seconds
TIMEOUT=120
ELAPSED=0
while kill -0 $BUILD_PID 2>/dev/null && [ $ELAPSED -lt $TIMEOUT ]; do
    sleep 5
    ELAPSED=$((ELAPSED + 5))
done

# Kill if still running after timeout
if kill -0 $BUILD_PID 2>/dev/null; then
    echo "Process timed out after ${TIMEOUT}s, killing PID $BUILD_PID"
    kill $BUILD_PID 2>/dev/null || true
    kill -9 $BUILD_PID 2>/dev/null || true  # Force kill if needed
fi
```

---

## Commands to AVOID in Parallel Contexts

| Dangerous Command | Why | Safe Alternative |
|-------------------|-----|------------------|
| `pkill -f "npm test"` | Kills ALL npm test processes | `kill $TEST_PID` |
| `pkill -f "jest"` | Kills ALL jest processes | `kill $JEST_PID` |
| `killall node` | Kills ALL node processes | `kill $NODE_PID` |
| `pgrep -f "pattern"` | Finds OTHER agents' processes | `kill -0 $PID` to check yours |

---

## Process Tree Cleanup

When your process spawns child processes, kill the entire tree:

```bash
# Start process
npm test 2>&1 &
TEST_PID=$!

# Kill process and all its children
kill_tree() {
    local pid=$1
    # Get all child PIDs
    local children=$(pgrep -P $pid 2>/dev/null)
    for child in $children; do
        kill_tree $child
    done
    kill $pid 2>/dev/null || true
}

# Later, clean up
kill_tree $TEST_PID
```

Or use process groups:
```bash
# Start in new process group
setsid npm test 2>&1 &
TEST_PID=$!

# Kill entire process group (negative PID)
kill -- -$TEST_PID 2>/dev/null || true
```

---

## Summary for Agents

1. Use `&` and capture `$!` when running background processes
2. Kill by specific PID: `kill $PID`
3. Do not use `pkill -f`, `killall`, or pattern matching in parallel contexts: they can kill another agent's processes
4. Clean up your processes, even on error (use `|| true` to ignore already-dead processes)
