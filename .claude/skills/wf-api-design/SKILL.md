---
name: wf-api-design
description: Rules for public Dart API in wonzy_firebase. Use when adding, renaming or removing anything users can import.
---

# Public API

Every exported name is a promise. Start private; export when a task needs it.

## Before adding
1. Write the call site first, as it would appear in the README.
2. Check the name against `cloud_firestore`, `flutter` and common packages. Users import
   them together; avoid `Result`, `Query`, `Filter`, `Field`. Prefix with `Fire` or `Firestore`.
3. Ask whether an existing member covers it.

## Shape
- Expected failure: `FireResult`. Programmer mistake: `ArgumentError` or `StateError`.
- Named parameters beyond the first; `required` instead of nullable when it is required.
- `final class` by default, `sealed` for closed sets, `interface` only for what users implement.
- Immutable values with `const` constructors and value equality where comparison makes sense.
- No SDK type in a signature, except in members that are named as an escape hatch (`nativeQuery`).
- No positional booleans. Use an enum or a named parameter.
- Irreversible operations say so in the name: `hardDelete`, not `delete`.
- Adding a value to an exported enum breaks exhaustive switches. Treat it as breaking.

## Documentation
First line: one sentence that says what it does. Then the failures it can return, offline
behaviour, and cost in reads when it is not obvious. Add an example for entry points.

## Changing published API
- Before 1.0, a breaking change raises the minor version. Afterwards, the major.
- Deprecate first when possible: `@Deprecated('Use x instead. Removed in 0.5.0.')`.
- CHANGELOG entry with before and after code.
- Anything that changes generated code follows ADR-0003.
