# 0003 — The generator is a separate package without a runtime dependency

**Status:** Accepted

**Context.** `analyzer`, `build` and `source_gen` must not reach a user's app. The
annotations live in `wonzy_firebase`, a Flutter package, which a pure Dart builder should
not depend on. A third, annotation-only package would solve that but adds one more package
to version and release.

**Decision.** Two packages. The generator identifies annotations by name and by package
URL, and reads their constant values. It does not import `wonzy_firebase`.

**Consequences.**
- `pubspec.yaml` cannot express which generator works with which runtime. The generated
  code therefore references a marker constant (`wonzyCodegenV1`) exported by the runtime.
  A breaking change to generated code adds `wonzyCodegenV2` and removes the old one.
- Both packages share the same major and minor version, and the README has a
  compatibility table.
- If this coupling causes real trouble, introduce the annotation package through a new ADR.
