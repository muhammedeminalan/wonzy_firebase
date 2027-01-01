# CLAUDE.md — wonzy_firebase

Single source of truth for anyone (human or Claude) working in this repository.
Skills and agents refer to this file; they do not repeat it.

**Project:** an open source Flutter package that wraps the Firebase SDKs with a
typed result, soft delete, pagination, caching and code generation.
**Owner:** Muhammed Emin Alan (`muhammedeminalan`). **License:** MIT.

| Document | Read it for |
|---|---|
| `docs/design.md` | What is being built, public API shape, semantics |
| `docs/roadmap.md` | Ordered tasks (`WF-xx`), acceptance criteria, references |
| `docs/feature-matrix.md` | What rivals have, what is missing, target version |
| `docs/references.md` | Where to look before writing code |
| `docs/adr/` | Locked decisions and how to change one |

## 1. Working protocol

1. **Talk to the owner in Turkish. Write everything in the repository in English**:
   code, comments, commits, branches, PRs, issues, docs. One exception: the documentation for
   users also exists in Turkish (`*.tr.md` and a short part in each package README). Change both
   languages in the same PR.
2. **One task at a time**, in roadmap order, through the `wf-task` skill. Do not
   merge, skip or reorder tasks.
3. **Plan first.** Every task starts in plan mode. No code before the plan is approved.
4. **Look before you write.** Open the references listed in the task. Never write a
   Firebase, analyzer or source_gen call from memory: check the resolved version in
   `pubspec.lock` and read its source in the pub cache or its official docs.
5. **Uncertain means ask.** Use `AskUserQuestion` with named options. Do not guess at
   public API, naming or behaviour.
6. **No claim without evidence.** "Passing" means the command was run and its output read.
7. **Do not deviate** from an accepted ADR. To change one, propose a new ADR first.

### Stop and ask the owner

- Before any release, tag or `dart pub publish`.
- At the end of every phase.
- Before adding a runtime dependency.
- Before a breaking change to a published API.
- At `WF-90` (packaging of Messaging, Analytics, Crashlytics).

## 2. Git: branch, few commits, PR

Full rules: `wf-git-flow` skill.

- Nothing is committed to `main` directly. The only exception is the very first commit (`WF-01`).
- One task = one GitHub issue = one branch = one PR.
- **Few commits that say something.** Code, tests and docs of one change go together. No
  commits for a typo, a rename or one more test: they belong to the change they are part of.
  A task needs one to five.
- **English Conventional Commits**: `feat(firestore): add soft delete payload`.
- PRs are merged with a **merge commit**. Never squash: the commits are written to be read.
- Never use `--no-verify`, `--force`, `reset --hard` or rewrite pushed history.

## 3. Architecture

```
packages/
  wonzy_firebase/             # the package users install
    lib/
      wonzy_firebase.dart     # exports core + firestore + annotations
      core.dart  firestore.dart  auth.dart  storage.dart  testing.dart
      functions.dart  remote_config.dart
      src/{annotations,core,firestore,auth,storage,functions,remote_config,testing}/
    example/  test/
  wonzy_firebase_core/        # result and error types, pure Dart, shared by all
  wonzy_firebase_<product>/   # companions: messaging, analytics, database. ADR-0006
  wonzy_firebase_generator/   # dev dependency, pure Dart
    lib/{wonzy_firebase_generator.dart,src/}  bin/  test/
```

- The products below `src/` import only `src/core`, never each other.
- `src/core` imports no Firebase product package. Pure Dart only.
- A companion depends on `wonzy_firebase_core`, never on `wonzy_firebase` or another companion.
- The generator never imports `wonzy_firebase` (it is a Flutter package). See ADR-0003.
- Nobody imports another package's `src/`.
- A public file appears under `lib/` only when its module ships. No empty placeholders.

## 4. Code rules

- Lints: `very_good_analysis` with `strict-casts`, `strict-inference`, `strict-raw-types`.
- Every public member has a doc comment (`public_member_api_docs`). Comments say why, not what.
- No exceptions cross the public API for expected failures: return `FireResult`.
  `ArgumentError` / `StateError` are for programmer mistakes only.
- No speculative options, abstractions or parameters. Each one must trace to a task.
- No app-specific rules, strings or constants. This is a general purpose package.
- Time and randomness are injected. No `DateTime.now()` or `Random()` in `src/` outside the clock.
- Surgical changes: touch only what the task needs.

## 5. Definition of done

- [ ] Acceptance criteria of the task are met and shown with command output.
- [ ] `bash tool/check.sh` is green.
- [ ] Coverage of `lib/` is at least 90 %.
- [ ] Review agents ran; every critical and important finding is fixed.
- [ ] README, CHANGELOG (`Unreleased`) and `docs/feature-matrix.md` updated when behaviour changed.
- [ ] PR is merged with CI green and the issue is closed.
