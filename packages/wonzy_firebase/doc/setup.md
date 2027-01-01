# Set up

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/setup.tr.md)

Every setting of Firestore: what it is called, what you get without it, and when to change it. All
of them have a default, so the first line below is enough to start.

- [Create it once](#create-it-once)
- [What to import](#what-to-import)
- [Every setting](#every-setting)
- [Fields that are written for you](#fields-that-are-written-for-you)
- [Try again](#try-again)
- [See every call](#see-every-call)
- [Keep documents in memory](#keep-documents-in-memory)
- [The SDK below](#the-sdk-below)

## Create it once

```dart
final fire = WonzyFire(FirebaseFirestore.instance);
```

Create it after `Firebase.initializeApp`, and share it in the whole app. Several of them know
nothing of each other: each has its own settings and its own memory, and a batch of one throws a
`StateError` for a collection of another.

That is what you want for a second database or a second Firebase project:

```dart
final archive = WonzyFire(
  FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: 'archive'),
);
```

## What to import

| Import of `package:wonzy_firebase/` | Has |
|---|---|
| `wonzy_firebase.dart` | Firestore and the annotations. Most apps start with this one |
| `firestore.dart` | Firestore without the annotations |
| `auth.dart`, `storage.dart`, `functions.dart`, `remote_config.dart` | One product each |
| `core.dart` | What all of them share and export too: `FireResult`, `FireError`, `PageResult`, `RetryPolicy` |
| `testing.dart` | `FakeFirestore`, for tests only |

## Every setting

```dart
final fire = WonzyFire(
  firestore,
  config: FireConfig(
    metaFields: const MetaFields(createdAt: 'created_at'),
    readTimeout: const Duration(seconds: 8),
    writeTimeout: const Duration(seconds: 3),
    retry: const RetryPolicy(maxAttempts: 2),
    pageSize: 50,
    pageProbe: PageProbe.optimistic,
    onUnexpectedError: (error) => report(error, error.stackTrace),
    observer: logSlowCalls,
  ),
);
```

| Setting of `FireConfig` | Default | What it does |
|---|---|---|
| `metaFields` | `MetaFields()` | The names of the fields that are written for you |
| `readTimeout` | 10 seconds | How long one attempt of a read, or a whole transaction, waits for the server. `get`, `getList` and a first page then look into the cache, and fail with `timeout` when it knows nothing |
| `writeTimeout` | 5 seconds | How long a write waits to be confirmed. After that it is a success with `WriteStatus.queued` |
| `retry` | `RetryPolicy()` | How often a read is tried again |
| `pageSize` | 20 | The size of a page when `getPage` and `watchPages` do not say it |
| `pageProbe` | `PageProbe.lookahead` | How a page knows whether there is another one: `lookahead` reads one document more, `optimistic` says yes when the page is full |
| `onUnexpectedError` | Nothing | Hears of every failure that looks like a bug. See [Errors](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.md#report-the-unexpected-ones) |
| `observer` | Nothing | Hears of every call, see [below](#see-every-call) |

`fire.config` has them when you need to read one. A setting that cannot work, such as `pageSize:
0`, throws an `ArgumentError` right here, and not at the first call.

## Fields that are written for you

Every document gets the time when it was created and the time when it was changed last, both from
the server. A collection with soft delete gets three more. To use other names, give `MetaFields`
the ones that your database has:

```dart
const names = MetaFields(
  createdAt: 'created_at',
  updatedAt: 'updated_at',
  isDeleted: 'is_deleted',
  deletedAt: 'deleted_at',
  deletedBy: 'deleted_by',
);
```

The names count for all collections of this `WonzyFire`. Two equal names, an empty one and one
with a dot throw an `ArgumentError`. A generated model does not know them. If yours has a field
for one of the times, give it the same name: `@FireField(name: 'created_at') final DateTime?
createdAt;`. Otherwise it stays `null`.

Which of the two times a collection gets, `FireTimes` says. It goes into the annotation, or into a
collection that you write by hand:

```dart
final visits = CollectionRef<Visit>(
  fire,
  path: 'visits',
  fromDoc: Visit.fromDoc,
  toMap: (visit) => visit.toMap(),
  times: FireTimes.created,
);
```

| Value | `createdAt` | `updatedAt` | Good for |
|---|---|---|---|
| `FireTimes.both`, the default | Yes | Yes | Most collections |
| `FireTimes.created` | Yes | No | Documents that never change, such as a log |
| `FireTimes.updated` | No | Yes | A counter |
| `FireTimes.none` | No | No | Documents that other code reads too, and that may not have more fields |

`hasCreated` and `hasUpdated` tell the same in code. A time that is not written for you is a field
like any other: your model can have it and set it.

## Try again

A read that fails with `unavailable` or `aborted` is tried again, three times in total: after 250
and after 500 milliseconds.

```dart
const patient = RetryPolicy(
  maxAttempts: 5,
  delays: [Duration(milliseconds: 200), Duration(seconds: 1)],
);
const once = RetryPolicy.none;
```

`maxAttempts` counts the first attempt too. `delays` are the waits in between, and the last one
repeats when there are not enough of them. No write is ever tried again: it could be applied
twice.

## See every call

`observer` is a `FireObserver`, a function that is called with a `FireCall` after each call of the
SDK:

```dart
void logSlowCalls(FireCall call) {
  if (call.duration < const Duration(seconds: 1)) return;
  final place = call.path ?? 'several collections';
  print('${call.operation.name} $place: ${call.duration.inMilliseconds} ms');
}
```

| Property of `FireCall` | Tells |
|---|---|
| `operation` | What was done, as a `FireOperation` |
| `path` | Where, without ids: `clubs/{id}/posts`. `null` for a batch and a transaction |
| `duration` | How long it took with all attempts. Zero for the later events of a stream |
| `documentCount` | How many documents came back or were written. For a later event of a stream, how many changed. 0 for a sum and after an error |
| `reads` | How many reads Firestore probably bills |
| `isLocal` | The server had no part in it: the cache answered, or the write is queued |
| `errorCode` | Why it failed, or `null` |

`FireOperation` has a value for each kind of call: `get`, `getList`, `getPage`, `count`, `sum`,
`average`, `watch`, `watchList`, `set`, `update`, `softDelete`, `restore`, `hardDelete`, `batch`,
`transaction`, and `findAll` for the search before a write to a whole query. Later versions can
add some, so end a `switch` over it with `_`. `add` counts as `set`, `watchPages` as `watchList`,
and a write to a whole query as one `findAll` and a `batch` for each group.

A `FireCall` has no id and no value of a field. So it can go to your analytics or your performance
monitoring. Whatever the observer throws is ignored. What to do with the numbers is in
[What it costs](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/cost.md).

## Keep documents in memory

A `FireCache` makes a second `get` of the same document free. A collection that was generated
takes it in its constructor, one written by hand as the parameter `cache`:

```dart
final profiles = ClubCollection(
  fire,
  cache: const FireCache(ttl: Duration(minutes: 10), maxEntries: 200),
);
final first = await profiles.get(clubId); // One read.
final again = await profiles.get(clubId); // No read.
```

| Setting of `FireCache` | Default | What it does |
|---|---|---|
| `ttl` | 5 minutes | How long a document is used after it was read |
| `maxEntries` | 100 | How many documents one collection keeps. The one that nobody used for the longest time goes first |

The memory belongs to the `WonzyFire`: two collections with the same path and equal settings share
it. `fire.clubs` has no memory, so read through the collection that you gave one. A write through
the same `WonzyFire` removes the document from memory, and one through the SDK does not. Changes
of others show after the `ttl`, so use `watch` where that matters, or `ReadPolicy.serverOnly` to
ask now.

Empty it when the user signs out, or the next one sees documents that they may not read. It does
not touch the cache that the SDK keeps on the device:

```dart
fire.clearCache();
```

## The SDK below

What this package does not cover, the SDK still does. Nothing is hidden:

| Property | Is | Know this |
|---|---|---|
| `fire.nativeFirestore` | `FirebaseFirestore` | Its calls throw a `FirebaseException` |
| `clubs.nativeReference` | `CollectionReference` | Its queries find soft deleted documents too, and its writes set no times |
| `query.nativeQuery` | `Query` with every condition, also the one of soft delete | Reads of it are not seen by `observer`. Asking for it throws a `FirestoreError` when the query cannot work |
| `batch.nativeBatch`, `transaction.nativeTransaction` | `WriteBatch`, `Transaction` | See [Write](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/writes.md#several-writes-together) |

For example, to use the emulator while you develop:

```dart
fire.nativeFirestore.useFirestoreEmulator('localhost', 8080);
```

Or to keep the data on the device in a browser too, which is off there without this:

```dart
fire.nativeFirestore.settings = const Settings(persistenceEnabled: true);
```

Both come before the first call.

`WonzyFire` also takes a `clock`, a `FireClock` that says how old a document in memory is. An app
does not need it. A test can pass its own, such as `clock: () => DateTime.utc(2027)`. Without one
it is `systemClock`.
