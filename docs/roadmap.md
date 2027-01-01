# Roadmap

Tasks run in order, one at a time, with the `wf-task` skill. Progress lives in GitHub
milestones and issues, not in this file. `.refs/` paths come from `tool/fetch_refs.sh`;
"Port" points at a row in `docs/references.md`.

"Commits" are suggestions for the smallest sensible steps. Split further when it helps.

| Phase | Milestone | Result |
|---|---|---|
| 0 | `setup` | Public repository, workspace, quality gate, CI |
| 1 | `v0.1.0` | Firestore runtime, usable without generation |
| 2 | `v0.2.0` | Generator |
| 3 | `v0.3.0` | Parity with rivals |
| 4 | `v0.4.0` | Rules field lists, fakes |
| 5 | `v0.5.0` | Auth |
| 6 | `v0.6.0` | Storage |
| 7 | `v0.7.0` | Other Firebase products |
| 8 | `v1.0.0` | GÜ Kulüpler migrated, API frozen |

---

## Phase 0 — Setup

### WF-01 Create the public repository
Run through the `wf-bootstrap` skill.
- **Accept:** names checked on pub.dev and GitHub; repository is public; `main` has one initial commit; merge commits only; branch deletes after merge; `main` is protected once CI exists; git hooks active.
- **Commit (the only one on `main`):** `chore: initial commit`

### WF-02 Community files
- **Branch:** `docs/wf-02-community-files`
- **Scope:** review the supplied `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, issue and PR templates; replace placeholders if a name changed; write the root `README.md` with status "in development"; set repository topics and description; enable private vulnerability reporting.
- **Accept:** GitHub community profile has no missing item; README claims nothing that does not exist yet.
- **Commits:** one per file.

### WF-03 Workspace and package skeletons
- **Branch:** `build/wf-03-workspace`
- **Scope:** root `pubspec.yaml` with `publish_to: none` and `workspace:`; both packages with `resolution: workspace`, `LICENSE`, `README.md`, `CHANGELOG.md`, `example/`, an entry library and one smoke test; shared `analysis_options.yaml`; `coverage` as a dev dependency of the generator (`tool/check.sh` uses it).
- **Read:** workspaces and pubspec docs; current versions of every dependency on pub.dev.
- **Accept:** `dart pub get` resolves from the root; the lowest and highest allowed `cloud_firestore` both resolve and analyze; SDK constraint is the lowest that works, with the reason in the PR.
- **Commits:** `build: add pub workspace` · `build(firebase): add package skeleton` · `build(generator): add package skeleton` · `style: add shared lint rules`

### WF-04 Quality gate and CI
- **Branch:** `ci/wf-04-quality-gate`
- **Scope:** make `tool/check.sh` and `.github/workflows/ci.yml` (both supplied) work with the real packages; verify the action pins; require the `ci-ok` check on `main`.
- **Accept:** CI is green; a deliberate format error, lint error and failing test each turn it red (show the runs, then drop them); a push to `main` is rejected.
- **Commits:** one per fix.

### WF-05 Package score in CI
- **Branch:** `ci/wf-05-package-score`
- **Scope:** score both packages on every PR. Plain `pana` cannot resolve unpublished workspace siblings; evaluate `pana_workspace` (https://pub.dev/packages/pana_workspace) and read its source before trusting it. Add `dart pub publish --dry-run` for both.
- **Accept:** the PR shows both scores; losing points fails the job.

**Phase gate:** report to the owner.

---

## Phase 1 — Firestore runtime (`v0.1.0`)

### WF-10 Result and error contract
- **Branch:** `feat/wf-10-result` · **Port:** Result · **Design:** §3
- **Accept:** exhaustive `switch` compiles without a default; `map` and `flatMap` keep the error untouched; `src/core` imports no Firebase package (add a test that scans imports).
- **Commits:** `feat(core): add FireResult` · `feat(core): add map and flatMap` · `feat(core): add FireError contract` · `test(core): forbid Firebase imports in core`

### WF-11 Firestore errors
- **Branch:** `feat/wf-11-firestore-errors` · **Port:** Firestore errors, Abort in a transaction
- **Accept:** a table test covers every SDK code plus an unknown one; package-only codes never come out of the SDK mapping; original error and stack are kept.

### WF-12 Config, meta fields and payloads
- **Branch:** `feat/wf-12-config` · **Port:** Meta fields, Soft delete · **Design:** §4, §4.2
- **Accept:** renamed meta fields work in every payload; duplicate or empty names are rejected; restore writes `null` instead of removing keys.

### WF-13 Guarded execution
- **Branch:** `feat/wf-13-guard` · **Port:** Service (`_guard`, `_guardRead`, `_guardWrite`), Retry · **Design:** §4.1
- **Accept:** each row of the semantics table about timeouts and retry has a test with a controlled clock; no real waiting; `onUnexpectedError` gets the original stack; a throwing listener changes nothing.

### WF-14 Reads
- **Branch:** `feat/wf-14-reads` · **Port:** Document type, Id and parse helpers
- **Accept:** missing document gives `null`; one unparsable document fails the list with its path; invalid ids fail before any call; pending server times are estimated for every timestamp field.

### WF-15 Writes with receipts
- **Branch:** `feat/wf-15-writes` · **Port:** Service, Write listener · **ADR:** 0004
- **Accept:** confirmed, queued, rejected-in-time and rejected-late cases are tested; a late rejection reaches `settled` and never becomes an unhandled error; `add` returns the id even when queued.

### WF-16 Soft delete
- **Branch:** `feat/wf-16-soft-delete` · **Port:** Soft delete · **Design:** §4.2
- **Accept:** default queries exclude deleted documents; `includeDeleted`, `onlyDeleted` and `hardDelete` are explicit; an empty `actorId` is rejected.

### WF-17 Pagination
- **Branch:** `feat/wf-17-pagination` · **Port:** Paging · **Design:** §4.3
- **Accept:** totals of 0, 1, `limit - 1`, `limit`, `limit + 1` and `2 × limit` for both probe modes; equal sort values lose and repeat nothing; later pages never come from the cache.

### WF-18 Streams
- **Branch:** `feat/wf-18-streams` · **Port:** Service (`watchDoc`, `watchList`, `_results`)
- **Accept:** an error event does not end the stream by itself; an uncached document offline is `unavailable`; cancelling leaks no listener.

### WF-19 Transactions and batches
- **Branch:** `feat/wf-19-transactions` · **Port:** Service (guarded types), Abort in a transaction · **Design:** §4.4
- **Accept:** 500 writes pass and 501 fail before sending; a poisoned batch commits nothing; an abort reason arrives as the same object; an async batch body is rejected.
- **Check:** the SDK may already queue writes differently on each platform; read the resolved source.

### WF-20 Memory cache
- **Branch:** `feat/wf-20-memory-cache` · **Port:** Memory cache
- **Accept:** TTL, LRU, joined concurrent loads, and a stale read that must not overwrite a newer write; invalidation bookkeeping stays bounded (test with 10,000 keys); only server results are stored.

### WF-21 Collection references
- **Branch:** `feat/wf-21-collections` · **Design:** §4.5
- **Accept:** the hand-written example in §4.5 compiles and works; a collection without soft delete has no soft delete methods; `nativeQuery` and `nativeReference` exist.

### WF-22 Example, README and emulator tests
- **Branch:** `docs/wf-22-example` (split into two PRs if it grows)
- **Scope:** a small example app; package README with a copy-paste quick start, comparison, limits and compatibility; emulator tests for the semantics table and Rules-rejected writes.
- **Read:** `.refs/firestore_odm/.github/workflows/ci.yml`, job `e2e-emulator`: `cloud_firestore` has no Linux desktop implementation, so choose the runner on purpose.
- **Accept:** every README snippet is compiled by a test; emulator tests run in CI.

### WF-23 Release 0.1.0
Run through the `wf-release` skill. **The first version cannot be automated**: pub.dev
only accepts automated publishing for a package that already exists. The owner publishes
it by hand, then enables automation.
- **Accept:** 0.1.0 is live; full score, or each missing point explained; automated publishing enabled and protected by an environment.

**Phase gate:** report to the owner.

---

## Phase 2 — Generator (`v0.2.0`)

### WF-30 Annotations
- **Branch:** `feat/wf-30-annotations` · **Design:** §5
- **Scope:** `FireCollection`, `FireModel`, `FireId`, `FireField(name:)`, `wonzyCodegenV1`.
- **Accept:** constants with `@Target`; exported from the main library; documented with examples.

### WF-31 Model analysis and diagnostics
- **Branch:** `feat/wf-31-model-analysis` · **ADR:** 0003
- **Scope:** `SharedPartBuilder`, annotation lookup by name and package, an intermediate model independent of analyzer types.
- **Accept:** inheritance, generics, private fields, missing constructor parameters, duplicate field names and bad paths each give a clear error with the element location; an unrelated class with the same annotation name is ignored.

### WF-32 Converters
- **Branch:** `feat/wf-32-converters` · **Port:** Converters · **Design:** §5 types
- **Accept:** a round trip for every supported type and its nullable form; old documents without a new defaulted field still read; unknown enum values fail with the field name; meta fields are never written.

### WF-33 Typed filters and ordering
- **Branch:** `feat/wf-33-filters`
- **Accept:** wrong value types do not compile (negative compile tests); nested fields build dotted paths; field names with special characters use `FieldPath`; the 30-value limit of `whereIn` is checked.

### WF-34 Typed updates
- **Branch:** `feat/wf-34-updates`
- **Accept:** `set`, `delete`, `increment`, `arrayUnion`, `arrayRemove`, `serverTimestamp`; `increment` only on numbers, array operations only on lists; the same field twice is an error; `updatedAt` is added automatically.

### WF-35 Collections and subcollections
- **Branch:** `feat/wf-35-accessors`
- **Accept:** the API in §5 compiles as written; subcollection ids are named and required; accessor name clashes are build errors that suggest `accessor:`.

### WF-36 Generator hardening
- **Branch:** `test/wf-36-generator-hardening`
- **Accept:** golden tests for five realistic models; output passes the strict lints and is formatted; works next to `json_serializable` and `freezed`; an incremental rebuild touches only changed models; build time for 20 models recorded.

### WF-37 Release 0.2.0
- **Accept:** both packages released; compatibility table updated; the quick start now uses generation.

**Phase gate:** report to the owner.

---

## Phase 3 — Parity (`v0.3.0`)

Before starting, run `wf-rivals` and update `feature-matrix.md`.

| Task | Branch | Scope | Accept |
|---|---|---|---|
| WF-40 | `feat/wf-40-composite-filters` | `&` and `\|` on typed filters | Precedence and nesting match the native `Filter`; the disjunction limit is documented |
| WF-41 | `feat/wf-41-aggregates` | `count`, `sum`, `average` | Typed results; empty sets and missing fields match the emulator |
| WF-42 | `feat/wf-42-value-cursors` | `startAt`, `startAfter`, `endAt`, `endBefore`, `limitToLast` | Cursor shape must match the ordering |
| WF-43 | `feat/wf-43-bulk` | `updateAll`, `softDeleteAll`, `restoreAll`, `hardDeleteAll` | Batches of 500; partial failure reports what was done; paged reads, not one huge query |
| WF-44 | `feat/wf-44-cache-policies` | Policies and deduplication | Each policy tested online, offline and stale |
| WF-45 | `feat/wf-45-observer` | One `FireObserver`: operation, path pattern, duration, document count, cache or server | No ids or field values by default; read counter in the example app |
| WF-46 | `feat/wf-46-live-pages` | Live pagination | Inserts, deletes and reorders across page borders; listener count bounded and documented |
| WF-47 | `feat/wf-47-builder-widget` | `FireBuilder` | Does not resubscribe on rebuild with an equal query |
| WF-48 | `feat/wf-48-validators` | `@Min`, `@Max`, `@MaxLength`, `@NotEmpty` | Checked before sending; invalid data is `invalidArgument` naming the field |
| WF-49 | `feat/wf-49-collection-groups` | Collection groups, several instances and databases | The required index is explained in the error docs |
| WF-50 | `docs/wf-50-guides` | Guides: soft delete, offline writes, cost, errors | Snippets are compiled |
| WF-51 | `chore/wf-51-release` | Release 0.3.0 | – |

---

## Phase 4 — Rules and testing (`v0.4.0`)

| Task | Branch | Scope | Accept |
|---|---|---|---|
| WF-60 | `feat/wf-60-rules-fields` | `rules` command, design §6 | Text outside the markers is byte-identical; missing markers print instructions; a second run changes nothing |
| WF-61 | `feat/wf-61-rules-check` | `--check` and a CI recipe | Drift exits with 1 and prints the difference |
| WF-62 | `test/wf-62-rules-emulator` | Rules test with the generated block | An extra field is rejected and a valid write accepted, in the emulator |
| WF-63 | `feat/wf-63-fakes` | `testing.dart`: in-memory typed collections with injectable failures and queued writes | One contract suite runs against the fake and the emulator |
| WF-64 | `docs/wf-64-migration` | Guides from `cloud_firestore_odm` and raw `cloud_firestore` | Tried on a sample project |
| WF-65 | `chore/wf-65-release` | Release 0.4.0 | – |

Research, no promise: index suggestions from generated queries. Write an ADR first.

---

## Phase 5 — Auth (`v0.5.0`)

**Port:** Auth, Login lockout. Check the current FlutterFire docs for every provider; flows
differ per platform.

| Task | Branch | Scope | Accept |
|---|---|---|---|
| WF-70 | `feat/wf-70-auth-core` | `AuthError`, user type, state stream, token claims | The SDK user type stays behind a documented escape hatch |
| WF-71 | `feat/wf-71-auth-email` | Register, sign in, verify, reset, change password and email | Messages do not reveal whether an account exists |
| WF-72 | `feat/wf-72-auth-providers` | Anonymous, Google, Apple, phone, generic credential | No new runtime dependency without approval; platform support table |
| WF-73 | `feat/wf-73-auth-account` | Link, unlink, reauthenticate, delete | The recent-login error leads to one documented flow |
| WF-74 | `feat/wf-74-auth-mfa` | Multi-factor sign-in | Resolver flow tested; required Firebase plan documented |
| WF-75 | `feat/wf-75-auth-throttle` | Optional lockout after failed attempts | Documented as a client-side brake, not security |
| WF-76 | `chore/wf-76-release` | Release 0.5.0 | README states the new plugin dependency |

---

## Phase 6 — Storage (`v0.6.0`)

**Port:** Storage.

| Task | Branch | Scope | Accept |
|---|---|---|---|
| WF-80 | `feat/wf-80-storage-upload` | Upload from bytes and file, progress, metadata | Web has no `dart:io`; the package stays web and WASM compatible |
| WF-81 | `feat/wf-81-storage-control` | Pause, resume, cancel | State stream ends in exactly one terminal state |
| WF-82 | `feat/wf-82-storage-files` | URL, download, metadata, list with pages, delete | Same page type as Firestore |
| WF-83 | `feat/wf-83-storage-policy` | Size and content type policy | Rejected before any network call; not a replacement for Rules |
| WF-84 | `chore/wf-84-release` | Release 0.6.0 | – |

---

## Phase 7 — Other products (`v0.7.0`)

### WF-90 Packaging decision
Decided in [ADR-0006](adr/0006-companion-packages.md): Functions and Remote Config are in
`wonzy_firebase`. Messaging, Analytics and Realtime Database are companion packages. App Check and
Crashlytics get a guide.

| Task | Branch | Scope |
|---|---|---|
| WF-91 | `feat/wf-91-functions` | Typed callable functions, regions, timeouts, errors |
| WF-92 | `feat/wf-92-remote-config` | Typed parameters with defaults and live updates |
| WF-93 | `docs/wf-93-app-check` | Guide: activation and debug providers, compiled by a test |
| WF-94 | `feat/wf-94-messaging` | `wonzy_firebase_messaging`: permission, token, topics, open events; native badge and image notifications through `wf-native` |
| WF-95 | `feat/wf-95-analytics-crashlytics` | `wonzy_firebase_analytics`: typed events. Guide: unexpected errors wired to Crashlytics |
| WF-96 | `feat/wf-96-realtime-database` | `wonzy_firebase_database`: result, streams and paging for Realtime Database |
| WF-97 | `chore/wf-97-release` | Release 0.7.0 |

---

## Phase 8 — Stable (`v1.0.0`)

| Task | Scope | Accept |
|---|---|---|
| WF-100 | Migrate `gu_data` in the GÜ Kulüpler repository, in its own branch there | Its full test suite is green; list every API that felt wrong |
| WF-101 | Benchmarks against raw `cloud_firestore` | Method and numbers published, unflattering ones too |
| WF-102 | API review and freeze, as version 0.8.0 | No experimental API left unmarked |
| WF-103 | Release 1.0.0 | A demo app passes on Android and iOS with the published 0.8.0. The owner chose this on 2027-01-02, in place of an app in production |
