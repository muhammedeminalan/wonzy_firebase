# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

0.8.0 is the first version on pub.dev. The ones below it were steps in the repository.

## 1.0.0 (2027-01-02)

The API of 0.8.0 is stable: a breaking change needs version 2.0.0. What is marked
`@experimental` is not part of that promise.

## 0.8.1 (2027-01-02)

### Added

- The documentation in Turkish: `README.tr.md`, a Turkish version of every guide in `doc/`, and a
  short part in the README.
- Four guides with every call, setting and annotation of Firestore, in both languages: set up,
  models and collections, queries, writes. Each has examples that are compiled and run by the tests,
  and says what a call returns when it fails.
- The guides for sign in, files, functions, Remote Config and testing now have every call, setting
  and error code too, and a list of their parts.

### Fixed

- `downloadBytes` always fails with `tooLarge` for a file above `maxBytes`. On iOS and macOS a
  small file could come through when the device was busy.
- The guide for functions said that a function with `consumeAppCheckToken` accepts each token only
  once. The server only marks a used token: your function has to read `request.app.alreadyConsumed`
  and refuse it.
- The guide for sign in says how to delete an account together with its data: ask again who is
  there, delete the data, and call `deleteAccount` last.

## 0.8.0 (2027-01-01)

### Added

- `FireTimes` for a collection: both times, only `createdAt`, only `updatedAt`, or none.
- `softDelete` and `restore` take `changes` of other fields for the same write.
- `FireBatch.nativeBatch` and `FireTransaction.nativeTransaction`: the ones of the SDK, for a
  write that the package does not cover.
- `newId()` makes an id before anything is written.
- `runTransaction` takes `maxAttempts`.
- `FakeFirestore` supports writes that merge, and says what is wrong next to
  `fake_cloud_firestore`.
- `StorageConfig`, and `WonzyStorage.nativeStorage`.

### Changed

- The analyzer warns about a result that nobody uses, and about a query that nobody reads.
- `getPage` fails with `invalidArgument` for a cursor of another collection or another order. It
  left out documents before.
- Same thing, same name: `unavailable` instead of `network` in `AuthErrorCode`, and
  `unsupportedPlatform` instead of `unsupported` in `StorageErrorCode`. In `WonzyStorage`,
  `getPage`, `getFileInfo` and `getDownloadUrl` instead of `list`, `metadata` and `downloadUrl`.
- `WonzyStorage(config: StorageConfig(uploadPolicy:))` instead of `uploadPolicy:`, and
  `uploadFile(path, localPath:)`, because two texts in the wrong order compiled.
- `WonzyAuth(clock:)` instead of `SignInThrottle(clock:)`, `FireCall.errorCode` instead of
  `error`, and `LoadedPages` instead of `LivePage`.
- `FireError` is a base class: extend it instead of implementing it. `FieldRef` and
  `ListFieldRef` cannot be extended.
- Signing in with a provider, a phone number or a second factor is `@experimental` until it was
  tried on devices.

## 0.7.0 (not published)

### Added

- `WonzyFunctions` in `functions.dart`: callable functions with types for the request and the
  answer, and a typed `FunctionsError`.
- `WonzyRemoteConfig` in `remote_config.dart`: typed parameters with their defaults, `refresh` and
  live updates.
- Guides to App Check and Crashlytics.

### Changed

- The package depends on `cloud_functions`, `firebase_remote_config` and `firebase_core`.
- The result types are in the package `wonzy_firebase_core`. The imports stay the same.

## 0.6.0 (not published)

### Added

- `WonzyStorage` in `storage.dart`: uploads with progress, pause, resume and cancel, downloads,
  URLs, metadata, lists in pages and `hardDelete`, with a typed `StorageError`.
- `StorageUploadPolicy`: checks size and content type before an upload.

### Changed

- The package depends on `firebase_storage`.

## 0.5.0 (not published)

### Added

- `WonzyAuth` in `auth.dart`: email and password, Google, Apple, phone, guests and other
  providers, with a typed `AuthError` that does not tell whether an address has an account.
- Linking, unlinking, reauthentication and deletion of an account, and custom claims.
- Signing in with a second factor. It needs Identity Platform.
- `SignInThrottle`: makes somebody who types wrong passwords wait. Off by default.

### Changed

- The package depends on `firebase_auth`.

## 0.4.0 (not published)

### Added

- `FakeFirestore` in `testing.dart`: a Firestore in memory for tests, with calls that fail or
  wait, and a device that goes offline.
- Guides to move an app from `cloud_firestore` and from `cloud_firestore_odm`.

## 0.3.0 (not published)

### Added

- `&` and `|` join filters, in any depth.
- `count`, `sum` and `average` on the server.
- Bounds of a sorted query: `ascending` and `descending` take `startAt`,
  `startAfter`, `endAt` and `endBefore`.
- `limitToLast`.
- `updateAll`, `softDeleteAll`, `restoreAll` and `hardDeleteAll` write to every
  document of a query. A failure says how many documents were written before it.
- `ReadPolicy` for `get` and `getList`: server first, server only, cache first
  or cache only.
- Equal reads at the same time share one read of the server.
- `FireQuery.watchPages`: a list that hears about changes and grows page by
  page, with one listener.
- `FireBuilder`: a widget for a query that can be written in `build`. Queries,
  filters and orders with the same conditions are equal.
- `collectionGroup()`: the documents of every collection with one name.
- `FireConfig.observer` hears about every call of the SDK: operation, path
  without ids, duration, documents, estimated reads, cache or server.
- `@Min`, `@Max`, `@MaxLength` and `@NotEmpty` for the fields of a model. A write that
  breaks one sends nothing and fails with `invalidArgument`. Only Security Rules protect
  the data.
- Guides: soft delete, offline writes, costs and errors.

### Changed

- `get(id, refresh: true)` is now `get(id, policy: ReadPolicy.serverOnly)`, and
  fails offline instead of returning what the cache has.

## 0.2.0 (not published)

### Added

- `@FireCollection`, `@FireModel`, `@FireId` and `@FireField` describe models for
  `wonzy_firebase_generator`, which writes `fire.clubs`, typed filters and typed updates.
- `ListFieldRef`, `MapFieldRef`, and changes that fit the type of the field: `increment`,
  `arrayUnion`, `arrayRemove` and `serverTimestamp`.

## 0.1.0 (not published)

### Added

- `FireResult`, a typed success or failure, and `FireError`, what every failure tells.
- `FirestoreError` with a `FirestoreErrorCode` to switch on, and `TransactionAbort`.
- `FireConfig`, `MetaFields`, `RetryPolicy` and `PageProbe`: the settings.
- `WriteReceipt`: tells a confirmed write from a queued one, and reports a late rejection.
- `FireDoc`: a document with UTC times, and reads that tell a missing document from an unknown one.
- `AddReceipt`: the id of a new document, also while the write is queued.
- Soft delete: who and when are written, a restore keeps the keys, and a physical delete is called `hardDelete`.
- `PageResult` and `PageCursor`: pages that keep documents with equal sort values apart, and know whether another one follows and whether they come from the local cache.
- Streams of documents and lists: errors are events, estimated server times, and an offline device that later learns that a list is really empty.
- Batches of up to 500 writes, and transactions that read before they write and can be stopped with a reason.
- `WonzyFire`, with `CollectionRef` and `SoftDeleteCollectionRef` for models written by hand: reads, queries, pages, streams and writes.
- A memory cache for single documents, with a time limit and a size limit per collection.
- An example app, and tests that run against the Firestore emulator.
