---
name: wf-codegen
description: Rules for the build_runner generator (annotations, analysis, emitted code, diagnostics, golden tests). Use when working in packages/wonzy_firebase_generator or on annotations.
paths:
  - "packages/wonzy_firebase_generator/**"
  - "packages/wonzy_firebase/lib/src/annotations/**"
---

# Generator

## First
Look up the resolved `analyzer`, `build` and `source_gen` versions and read their source in
the pub cache. The analyzer element model changed a lot; remembered APIs are often gone.

## Structure
```
annotation → CollectionSpec / ModelSpec / FieldSpec → emitter → formatted code
```
- **Analysis** is the only layer that touches `package:analyzer`. It returns plain specs.
- **Emitters** take specs and return code. They can be tested without the analyzer.
- Builder: `SharedPartBuilder`, so output joins `json_serializable` in one `.g.dart` part.

## Annotation lookup
The generator does not import `wonzy_firebase` (ADR-0003). Match name **and** package. A
name alone would catch someone else's `FireCollection`.

## Emitted code
- No `dynamic`; explicit casts that fail with the field name.
- Passes the strict lints of this repository without `ignore_for_file`, except the
  header that build tools add.
- Private helpers start with `_$`; public names come from the model name.
- Deterministic: same input, same bytes. Order follows the declaration, never a set.
- Put logic in the runtime and call it. Generated code stays thin, so a bug can be fixed
  without regenerating.
- References `wonzyCodegenV1`.

## Diagnostics
`InvalidGenerationSource` with `element:` and `todo:`. Say what is wrong, where, and what
to write instead:
```
Club.rules has the unsupported type `RegExp`.
Use a supported type, or exclude the field with @FireField(ignore: true).
```

## Tests
- Golden: the full expected output for small models.
- Compile: resolve and analyze the output, not just compare text.
- Negative: wrong types must not compile.
- Diagnostics: exact message and element.
- Update goldens only after reading the diff, in a separate commit.

## Consumers
Test with plain classes, `json_serializable` and `freezed` in the same file, and with the
oldest and newest allowed `analyzer`.
