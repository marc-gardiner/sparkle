# System Architecture

## Component Structure

### Components/Modules
One module: `hello.py`, exporting `greet(name: str = "World") -> str`.

### Shared/Common Code
None — nothing to share yet.

## System Architecture

### High-Level Architecture
A single Python file with one function and a `__main__` CLI entry point.
No layers, no services.

### Component Responsibilities
`hello.py` owns both the greeting logic and the CLI entry point.

### Data Flow Patterns

#### CLI invocation
`sys.argv[1]` (or the default `"World"`) flows into `greet()`, which returns
a string that `__main__` prints.

## Design Patterns Used

None — the whole program is one pure function.

## Integration Patterns

None — no external systems.

## C4 Architecture

Not generated for this fixture; it is too small to warrant C4 documentation.

## Recent Architecture Changes

None yet.

## Notes

Keep this flat. A second module is a signal the fixture has grown past its
purpose.
