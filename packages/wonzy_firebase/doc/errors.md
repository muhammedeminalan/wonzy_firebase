# Errors

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.tr.md)

No call throws when something goes wrong that an app has to live with. It returns a
`FireFailure` with a `FirestoreError`. What still throws is a mistake in the code, such as a
negative timeout: an `ArgumentError` or a `StateError`.

The examples use `clubs`, the `SoftDeleteCollectionRef<Club>` of the
[README](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.md#quick-start).

## Tell the user

`code` is an enum. A minor version can add values, so end a `switch` with `_`. Most apps need
few texts:

```dart
String textOf(FirestoreError error) => switch (error.code) {
  FirestoreErrorCode.unavailable ||
  FirestoreErrorCode.timeout => 'You seem to be offline.',
  FirestoreErrorCode.permissionDenied => 'You are not allowed to do that.',
  FirestoreErrorCode.unauthenticated => 'Please sign in again.',
  FirestoreErrorCode.notFound => 'This is gone. Somebody may have deleted it.',
  _ => 'Something went wrong. Please try again.',
};
```

`message` is for you, not for the user. It is in English, and it can have the path of a document
or a value, such as an address that your `fromDoc` could not read. So think about it before you
send it to a service that collects errors: `code` and `stackTrace` have no data of a user.

## Lose no failure

A call that fails does not stop your code. Forget the result, and nobody learns that the Security
Rules rejected a write. So the analyzer warns when a result is not used (`unused_result`):

```dart
final result = await clubs.update(clubId, (f) => [f['name'].set('Chess')]);
if (result case FireFailure(:final error)) show(textOf(error));
```

Where a failure really does not matter, say so:

```dart
unawaited(clubs.update(clubId, (f) => [f['views'].increment(1)]));
```

The other examples in these guides are short, and leave out what to do with the result.

## What the codes mean

| Code | Usual reason | What to do |
|---|---|---|
| `permissionDenied` | Security Rules, also for a query that could return a hidden document | Fix the Rules or the query |
| `unauthenticated` | The session has ended | Sign in |
| `notFound` | `update` of a document that does not exist | `set` creates it |
| `alreadyExists` | The document exists | Use another id |
| `aborted` | A transaction lost against other writes again and again | Try later, or use `increment` |
| `unavailable` | Offline, and the device does not know the answer | Try again when online |
| `timeout` | The connection is slow, and the device does not know the answer | Try again |
| `invalidArgument` | The call is wrong | Read `message` |
| `failedPrecondition` | A missing index | Follow the link in `message` |
| `resourceExhausted` | The free quota is used up | Look at the console |
| `parse` | A document does not fit the model | See below |
| `abortedByCaller` | Your `TransactionAbort` | `reason` has what you gave it |
| `cancelled`, `unknown` | Anything else | Look at `cause` |

Reads are tried again by themselves, as `FireConfig.retry` says. Writes are not: a write whose
answer got lost would be applied twice.

## Report the unexpected ones

Being offline is normal. A missing index is a bug. `onUnexpectedError` only hears about the
second kind:

```dart
final fire = WonzyFire(
  firestore,
  config: FireConfig(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

## A missing index

Firestore needs an index for filters and orders on several fields. A collection with soft
delete has one field more than you see: `isDeleted`. So this needs an index on `isDeleted` and
`name`:

```dart
final result = await clubs.orderBy((f) => f['name'].ascending()).getList();
if (result case FireFailure(:final error)) print(error.message);
```

The message has a link that creates the index. Put it into `firestore.indexes.json` as well, or
the next Firebase project misses it. The command `firebase firestore:indexes` prints what the
project has.

The emulator does not need indexes, so it does not tell you about a missing one.

`sum` and `average` need one too when there is a filter, and soft delete is a filter: the sum of
`members` needs an index on `isDeleted` and `members`.

A [collection group](https://firebase.google.com/docs/firestore/query-data/queries#collection-group-query)
needs an index for every filter and order, also on a single field.

## A document that does not fit

When `fromDoc` throws, the read fails with `parse`, and `path` says which document it was:

```dart
final result = await clubs.getList();
if (result case FireFailure(:final error)
    when error.code == FirestoreErrorCode.parse) {
  report(error, error.stackTrace);
}
```

One wrong document fails the whole list. Otherwise your app would show a list that misses
something, and nobody would know. Give new fields a default value while old documents exist.

To show what can be read all the same, read the documents as they are and build the models
yourself. This is a collection with the same path for documents of any kind:

```dart
final raw = SoftDeleteCollectionRef<FireDoc>(
  fire,
  path: 'clubs',
  fromDoc: (doc) => doc,
  toMap: (doc) => doc.data,
);

final docs = (await raw.getList()).dataOrNull ?? [];
final readable = <Club>[];
for (final doc in docs) {
  try {
    readable.add(Club.fromDoc(doc));
  } on Object catch (error) {
    print('${doc.path} does not fit: $error');
  }
}
```
