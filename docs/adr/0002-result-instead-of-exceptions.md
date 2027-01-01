# 0002 — Expected failures are values

**Status:** Accepted

**Context.** The Firebase SDKs throw. Callers forget to catch, and the signature does not
say what can fail.

**Decision.** Public methods return `FireResult<T, E>`, a sealed class. `E` is the error
type of that product. `ArgumentError` and `StateError` stay for programmer mistakes.

**Consequences.** `switch` is exhaustive. Each product keeps a small error vocabulary.
Callers who prefer exceptions can use `getOrThrow()`, if a task ever shows the need.
