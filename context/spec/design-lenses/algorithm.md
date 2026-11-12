# Algorithm design — a lens of the options stage

`context/spec/design-options.md` loads this file when a task has an open **Algorithm** decision.
The shared rules (what to read first, the file name, 2-4 real options, the decision marker) are
in that file; this one holds what is specific to algorithms and data processing.

Output: `.sparkle/design/<slug>-<feature>-algorithm.md`

## Read first

Beyond what `design-options.md` has you read, take the profile's Principles, Architecture,
Personas and External systems sections, and `.sparkle/quality.md` (latency and throughput targets
and the standard each is held to). Data volumes and growth are not in the profile: take them from
the task, or ask.

The algorithm has to:

- follow the profile's Principles and the patterns in its Architecture section;
- meet the latency and throughput targets and any SLA;
- scale to the expected data volume and the concurrent load;
- fit the domain's own constraints.

## Method

1. **Problem.** What is solved, the inputs (type, size, source), the outputs, the edge cases, the
   invariants that must hold.
2. **Constraints.** Time and space limits, expected growth, real-time needs, accuracy, concurrency.
3. **Options.** 2-4 distinct approaches. For each: the approach, time and space complexity with
   the reason, data structures, pros, cons, where it is best and where it is worst.
4. **Complexity.** Per option: best, average and worst case and when each happens; memory
   pattern (constant, grows with input); cache behaviour where it matters.
5. **Decide.** Justify the choice against the real constraints, name the trade-offs, say how
   each edge case is handled.

## Output template

```markdown
# Algorithm Decision: [Feature Name]

**Created**: [Date]
**Status**: DECIDED
**Decision Type**: Algorithm

## Problem Statement

[The problem, briefly]

## Inputs & Outputs

### Inputs
| Name | Type | Size/Range | Source |
|------|------|------------|--------|
| [Input] | [Type] | [Expected size] | [Where from] |

### Outputs
| Name | Type | Description |
|------|------|-------------|
| [Output] | [Type] | [What it represents] |

### Edge Cases
1. [Edge case] - [Expected behavior]
2. [Empty or null input] - [Expected behavior]

## Constraints

### Performance Requirements
- **Maximum Latency**: [e.g. < 100ms at the 95th percentile]
- **Throughput**: [e.g. 1000 requests/second]
- **Memory Budget**: [e.g. < 512MB]

### Scale Requirements
- **Current Data Size**: [e.g. ~10,000 records]
- **Expected Growth**: [e.g. 10x over 2 years]
- **Peak Load**: [e.g. 100 concurrent operations]

### Other Constraints
- [Constraint]

## Options Explored

### Option 1: [Name]
- **Approach**: [How it works]
- **Pseudocode**:
  ```
  function solve(input):
      [step]
      return result
  ```
- **Time Complexity**:
  - Best: O(?) - [when]
  - Average: O(?) - [typical case]
  - Worst: O(?) - [when]
- **Space Complexity**: O(?) - [why]
- **Data Structures**: [List, with purpose]
- **Pros**:
  - [Pro]
- **Cons**:
  - [Con]
- **Best For**: [Scenarios]
- **Worst For**: [Scenarios]

### Option 2: [Name]
[Same structure]

## Complexity Comparison

| Metric | Option 1 | Option 2 | Option 3 |
|--------|----------|----------|----------|
| Time (Best) | O(?) | O(?) | O(?) |
| Time (Avg) | O(?) | O(?) | O(?) |
| Time (Worst) | O(?) | O(?) | O(?) |
| Space | O(?) | O(?) | O(?) |
| Implementation | [Simple/Medium/Complex] | | |

## Performance Projection

At expected scale ([data size]):
| Option | Expected Latency | Memory Usage |
|--------|------------------|--------------|
| Option 1 | [estimate] | [estimate] |

## Decision

**Chosen**: Option [N] - [Name]

### Rationale
[Why this algorithm, tied to the constraints]

### Trade-offs Accepted
- [Trade-off and mitigation]

## Implementation Details

### Data Structures
| Structure | Purpose | Operations Used |
|-----------|---------|-----------------|
| [Name] | [Why] | [O(?) operations] |

### Algorithm Steps
1. [Step] - [Purpose]

### Edge Case Handling
| Edge Case | Handling |
|-----------|----------|
| [Case] | [How handled] |

### Error Handling
| Error Condition | Response |
|-----------------|----------|
| [Condition] | [What to do] |

## Performance Expectations

### At Current Scale
- Expected latency: [estimate]
- Memory usage: [estimate]
- Throughput: [estimate]

### At 10x Scale
- Expected latency: [estimate]
- Memory usage: [estimate]
- Bottlenecks: [Where it will struggle]

### Optimization Opportunities
- [Future optimization, if needed]

## Validation Checklist

- [ ] Meets latency requirements
- [ ] Meets memory requirements
- [ ] Handles all edge cases
- [ ] Scales to the expected data size
- [ ] Implementation feasible
- [ ] Follows the profile's Principles and Architecture patterns

## Testing Strategy

### Unit Tests
- [Test case]
- [Edge case tests]

### Performance Tests
- [Benchmark at expected scale]
- [Stress test at 10x scale]

## Next Steps

1. [Step]
```

## Notes

- Use real data sizes and requirements where you can.
- Big-O is not everything. Constants matter: an O(n log n) with a large constant can lose to O(n^2)
  at small n.
- Ask what matters for this use case, and plan for growth without over-building for unlikely cases.
- A simple algorithm that meets the requirements beats a clever one that is hard to maintain.
