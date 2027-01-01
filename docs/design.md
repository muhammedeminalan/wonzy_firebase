# Design

Direction approved by the owner on 2027-01-01: a narrow generator on top of an own
runtime, reaching feature parity with rivals over several releases. Everything below
is the proposed detail; each task confirms its part in plan mode before code.

## 1. Why this exists

`gu_data`, the data layer of GÜ Kulüpler, has about 27,000 lines under `lib/src`.
Roughly 1,900 of them are generic Firestore infrastructure that is already tested.
This package extracts that core, removes the app-specific parts and adds generation.

Two users, in this order:

1. The owner, in his own apps. GÜ Kulüpler is the first consumer.
2. Flutter developers on pub.dev.

**What makes it different** (see `feature-matrix.md`): first-class soft delete, a typed
result instead of exceptions, writes that tell "confirmed" from "queued", and Security
Rules field lists generated from the same model.

### Non-goals

- No own bridge to the native Firestore, Auth or Storage SDKs. FlutterFire already calls
  them; a second bridge adds maintenance and no speed.
- No generation of complete Security Rules. Business rules stay hand-written.
- No state management, no UI kit.
- No Firestore Pipelines before 1.0 (Enterprise only, experimental, not emulator-testable).

### Failure modes to avoid

- Options nobody uses.
- A test suite that only proves the in-memory fake works.
- App rules leaking into the core, as `FirestoreRuleCode` does in `gu_data`.

## 2. Packages

| Package | Kind | Installed as |
|---|---|---|
| `wonzy_firebase` | Flutter | `dependencies` |
| `wonzy_firebase_generator` | pure Dart | `dev_dependencies` |
| `wonzy_firebase_core` | pure Dart | Not by hand: the others depend on it |
| `wonzy_firebase_messaging`, `wonzy_firebase_analytics`, `wonzy_firebase_database` | Flutter | `dependencies`, only where the product is used |

[ADR-0006](adr/0006-companion-packages.md) says why Messaging, Analytics and Realtime Database are
packages of their own.

Firebase range: `cloud_firestore: '>=6.10.0 <8.0.0'`. Version 7.0.0 changed the native
SDKs, not the Dart API. Verify the range in `WF-03` and test both ends in CI.

## 3. Core

```dart
sealed class FireResult<T, E extends FireError> {}
final class FireSuccess<T, E extends FireError> extends FireResult<T, E> { final T data; }
final class FireFailure<T, E extends FireError> extends FireResult<T, E> { final E error; }
```

Helpers: `isSuccess`, `dataOrNull`, `errorOrNull`, `fold`, `map`, `flatMap`.

```dart
abstract base class FireError {
  String? get message;       // raw SDK text, for logs only
  Object? get cause;
  StackTrace? get stackTrace;
  bool get isUnexpected;     // true: report to crash reporting
}
```

Each product has its own error with an enum code, for example
`FirestoreError(code: FirestoreErrorCode.permissionDenied, ...)`. Callers switch on `code`.

App rules do not enter the package. A transaction body aborts with
`throw TransactionAbort(reason)`; the result is a failure with
`code: FirestoreErrorCode.abortedByCaller` and the caller's own `reason` object.

`RetryPolicy`, `ReadCache` (TTL + LRU) and `FireClock` also live here.

## 4. Firestore runtime

Entry point:

```dart
final fire = WonzyFire(FirebaseFirestore.instance, config: const FireConfig());
```

`FireConfig`: `metaFields`, `readTimeout`, `writeTimeout`, `retry`, `pageSize`,
`pageProbe`, `onUnexpectedError`. Nothing else until a task needs it.

### 4.1 Semantics contract

| Topic | Rule |
|---|---|
| Read timeout | Try the server; on timeout only, try the local cache once. An empty cache is not an empty result: return `timeout`. |
| Later pages | Never fall back to the cache: a short cached page would look like the end of the list. A first page can, and says so in `isFromCache`. |
| Write timeout | The write stays in the SDK queue. Return success with `WriteStatus.queued`, never an error: a retry would write twice. |
| Late failure | `WriteReceipt.settled` completes with the final server outcome, so a queued write rejected by Rules is still observable. |
| Retry | Reads only, on `aborted` and `unavailable`. The SDK repeats the body of a transaction itself. Writes are never retried. |
| Streams | An error becomes a `FireFailure` event; the stream stays open when the SDK keeps it open. |
| Missing document | Success with `null` for reads. `notFound` for `update` and `softDelete`. |
| Uncached document offline | `unavailable`, not "does not exist". A stream that already had an answer keeps it. |
| Parse error | `FirestoreErrorCode.parse` with the path. A list with one bad document fails as a whole; never drop it silently. |
| Pending timestamps | Use the SDK's `ServerTimestampBehavior.estimate`, for every timestamp field. |
| `DateTime` | Stored as `Timestamp`, returned in UTC. |

```dart
enum WriteStatus { confirmed, queued }

final class WriteReceipt {
  final WriteStatus status;
  final Future<FireResult<void, FirestoreError>> settled;
}
```

### 4.2 Soft delete

Meta fields, renameable through `MetaFields`: `createdAt`, `updatedAt`, `isDeleted`,
`deletedAt`, `deletedBy`. Times come from the server. `FireTimes` says for each collection
which of `createdAt` and `updatedAt` are written; what is left out is an ordinary field.

- `softDelete(id, actorId:)` and `restore(id)` write only the meta fields, and the `changes` that
  the caller adds to the same write.
- Restore writes `null` to `deletedAt` and `deletedBy`; it does not remove the keys, so
  Rules can check them.
- Queries of a soft-delete collection exclude deleted documents by default.
  `includeDeleted()` and `onlyDeleted()` opt out.
- A single read of a deleted document returns `null` unless `includeDeleted: true`.
- Physical deletion is a separate, explicit method: `hardDelete(id)`.

### 4.3 Pagination

`getPage({int? limit, PageCursor? after})` returns `PageResult<T>(items, next, isFromCache)`.
The cursor is opaque and wraps the last returned document, so equal sort values are safe.

`gu_data` reports another page whenever the page is full, which is wrong when the total is
an exact multiple of the limit. Two correct choices exist and both have a cost:

| `PageProbe` | Behaviour | Cost |
|---|---|---|
| `lookahead` (default) | Ask for `limit + 1`, hide the extra document | One extra read per non-final page |
| `optimistic` | Ask for `limit`; `next` is set when the page is full | One empty query when the total is an exact multiple |

### 4.4 Transactions and batches

Typed handles with the same verbs. Reads come before writes; a read after a write is a
`StateError`. A batch holds at most 500 writes; exceeding it fails before anything is sent.
A failed entry poisons the batch: nothing commits.

### 4.5 Without generation

The runtime is complete without the generator. Existing models plug in by hand:

```dart
final clubs = SoftDeleteCollectionRef<Club>(
  fire,
  path: 'clubs',
  fromDoc: (doc) => Club.fromJson(doc.data, id: doc.id),
  toMap: (club) => club.toJson(),
);
```

This is how GÜ Kulüpler migrates without rewriting its models.

## 5. Generator

Input:

```dart
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'club.g.dart';

@FireCollection('clubs', softDelete: true)
class Club {
  const Club({required this.id, required this.name, required this.memberCount});

  @FireId()
  final String id;
  final String name;
  final int memberCount;
}
```

Use:

```dart
final page = await fire.clubs
    .where((c) => c.name.isEqualTo('Chess'))
    .orderBy((c) => c.memberCount.descending())
    .getPage(limit: 20);

final updated = await fire.clubs.update(
  id,
  (c) => [c.memberCount.increment(1)],
);
if (updated.isSuccess) print('One more member.');

final deleted = await fire.clubs.softDelete(id, actorId: uid);
if (deleted.isSuccess) print('Deleted. restore() brings it back.');
```

Generated per model: field accessors, converters, a typed collection class and an
extension on `WonzyFire`. Output goes to the shared `.g.dart` part, so it lives next to
`json_serializable` output.

- A field named `id` of type `String` is the document id; `@FireId()` is needed only for
  another name.
- Subcollections: `@FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')` gives
  `fire.clubPosts(clubId: id)`.
- Supported types: `String`, `int`, `double`, `num`, `bool`, `DateTime`, enums, `List`,
  `Set`, `Map<String, V>`, `GeoPoint`, `DocumentReference`, `Blob`, nested `@FireModel()`
  classes, nullable forms of all of these.
- Model fields that match meta fields are read-only: read from the document, never written.
- An unsupported type is a build error that names the field and suggests a fix. Never
  fall back to `dynamic`.
- Generated code references `wonzyCodegenV1` from the runtime. Incompatible versions fail
  to compile instead of misbehaving (ADR-0003).

## 6. Rules field lists

Firestore Rules have no imports, so the tool edits a marked block in the user's own file:

```
// wonzy:begin clubs
function clubsFields() { return ['name', 'memberCount', 'createdAt', ...]; }
// wonzy:end clubs
```

`dart run wonzy_firebase_generator:rules --file firebase/firestore.rules` rewrites only
the marked blocks. `--check` changes nothing and exits with 1 on drift, for CI.

- **Models** come from `lib/` of the package where the command runs, through the analysis of
  the builder. Neither a build nor generated code is needed.
- **The name** of a block is the accessor of the collection: `clubPosts` for
  `clubs/{clubId}/posts` with that accessor. It is a name in Dart, so `clubPostsFields` is one
  in Rules. Two libraries with the same accessor are an error, but only for that block.
- **The list** has the stored names that the package writes: the fields of the model and the
  meta fields, without the id, ignored fields and what is inside of a map. Names that
  `MetaFields` changes at run time are passed with `--meta-field=createdAt=created_at`. One
  that is set in `lib/` and not passed is an error. A name without a constant that confirms it
  is a warning, because the config can be in another package.
- **Nothing of the user is deleted.** Text outside of the blocks stays byte-identical. A marker
  without its partner, a second block with the same name, an unknown name, text that only looks
  like a marker, or anything but the function of that block is an error, and the file is not
  written. The new content replaces the file in one step, so a full disk cannot cut it off.
- **The list is no protection by itself.** It contains fields such as `isDeleted`. The README
  shows conditions for the owner and for the fields of a server, and the emulator tests use
  that text.
- **A collection without a block** is no error, because not every collection needs a list. The
  command prints the block to paste. A file without any block is not up to date.

| Exit code | Meaning |
|---|---|
| 0 | Every block fits the models |
| 1 | The file has no block, or `--check` found drift |
| 64 | Wrong command line |
| 65 | A mistake in the file or in a model, a renamed meta field that is not passed, or a file that cannot be used |

## 7. Native code

Only where Firebase has no API. Candidates: the iOS badge count, a Notification Service
Extension for images, background uploads; see `wf-native`. So far there is none: `WF-94` found a way without
native code of our own for badges, and the image extension is a guide.

Performance comes from fewer reads, the cache, aggregates and decoding large lists off the
UI isolate. Firestore calls stay on the root isolate; only plain Dart data crosses over.

## 8. Testing

| Layer | Tool | Proves |
|---|---|---|
| Unit | `flutter_test`, hand-written stubs | Error mapping, timeouts, cache, retry |
| Fake | `fake_cloud_firestore` | Query building, payloads |
| Contract | The same suite with `FakeFirestore` and the emulator | `testing.dart` behaves like the SDK |
| Generator | `build_test` golden and compile tests | Exact output and diagnostics |
| Emulator | `integration_test` against the Firestore emulator | Real types, indexes, Rules, limits |

The fake does not enforce Rules or index limits. A behaviour listed in 4.1 is done only
when an emulator test or a stub that reproduces SDK behaviour covers it.
