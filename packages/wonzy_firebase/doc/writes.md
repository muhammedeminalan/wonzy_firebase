# Writes

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/writes.tr.md)

Every way to write: create, change, delete, many documents at once, and a change that depends on
what is there. A write returns a receipt, which says whether the server has it already.

- [Create](#create)
- [Change some fields](#change-some-fields)
- [Every change](#every-change)
- [Delete](#delete)
- [The receipt](#the-receipt)
- [A whole query](#a-whole-query)
- [Several writes together](#several-writes-together)
- [Read, then write](#read-then-write)
- [When it fails](#when-it-fails)

The examples use `fire.clubs` of
[Models and collections](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/models.md#the-model-of-the-examples).
In a collection that is written by hand, `c.name` is `f['name']`.

## Create

`add` makes up an id, and `set` takes yours:

```dart
final added = await fire.clubs.add(
  const Club(name: 'Chess club', tags: ['youth']),
);
if (added case FireSuccess(:final data)) print('The id is ${data.id}.');
```

```dart
await fire.clubs.set('go', const Club(name: 'Go club'));
```

The `id` of the model is not written. `createdAt` and `updatedAt` are the time of the server.

`set` replaces a document that exists: fields that the model does not have are gone, both times
start again, and a soft delete is undone. To change a document, use `update`.

When something else needs the id first, such as the path of a picture, ask for one. This costs
nothing and works offline:

```dart
final id = fire.clubs.newId();
final picture = 'clubs/$id/picture.jpg';
await fire.clubs.set(id, const Club(name: 'Rowing club'));
```

## Change some fields

```dart
final result = await fire.clubs.update(
  clubId,
  (c) => [
    c.name.set('Chess and Go'),
    c.memberCount.increment(1),
    c.tags.arrayUnion(['go']),
    c.address.city.set('Ankara'),
  ],
);
```

Only these fields are sent, and `updatedAt`. All of them are applied, or none. `update` never
creates a document: when there is none, it fails with `notFound`. An empty list and two changes of
the same field fail with `invalidArgument`.

## Every change

| Change | For | What the server does |
|---|---|---|
| `c.name.set('Go')` | Every field, but not the id and not one that is written for you | Replaces the value. The limits of the model are checked first |
| `c.rating.delete()` | The same fields | Removes the field. The document must still fit the model afterwards |
| `c.memberCount.increment(1)` | `int`, `double`, `num` | Adds to the number. A missing one counts as 0. Use `-1` to take away |
| `c.tags.arrayUnion(['go'])` | `List`, `Set` | Adds the items that are not in the list yet |
| `c.tags.arrayRemove(['youth'])` | `List`, `Set` | Removes the items, each time they occur |
| `c.openedAt.serverTimestamp()` | `DateTime` | Sets the time when the server applies the change |

`increment`, `arrayUnion` and `arrayRemove` lose no change of somebody else, and they work
offline. Prefer them to reading a value and writing it back. But only the server knows the result,
so limits of the model such as `@Min` are not checked. Where a number must not fall below 0, use a
[transaction](#read-then-write) or the Security Rules.

```dart
await fire.clubs.update(
  clubId,
  (c) => [
    c.rating.delete(),
    c.tags.arrayRemove(['youth']),
    c.openedAt.serverTimestamp(),
    c.address.set(const Address(city: 'Izmir', street: 'Main Street')),
  ],
);
```

`c.address.city.set(...)` needs an address that exists. Without one, the document gets an address
with a city only, which may not fit the model. Set the whole `c.address` then, as above.

## Delete

```dart
await fire.clubs.softDelete(clubId, actorId: userId);
await fire.clubs.restore(clubId);
await fire.clubs.hardDelete(clubId); // For good.
```

`softDelete` and `restore` exist in a collection with soft delete: [Soft
delete](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/soft-delete.md)
explains them, also how `changes` writes other fields at the same time. `hardDelete` is in every
collection. It succeeds as well when there is no such document. Documents in collections below it
stay.

## The receipt

Each write that is not refused at once returns a `WriteReceipt`:

```dart
final saved = await fire.clubs.update(clubId, (c) => [c.name.set('Go')]);
if (saved case FireSuccess(:final data)) {
  print(data.isConfirmed ? 'Saved.' : 'Saved on this device.');
  final answer = await data.settled;
  if (!answer.isSuccess) print('The server did not accept it.');
}
```

| Property | Tells |
|---|---|
| `status` | `WriteStatus.confirmed`: the server has it. `WriteStatus.queued`: the device keeps it and sends it later |
| `isConfirmed` | The same as a `bool` |
| `settled` | The final answer of the server. Offline it waits, so do not keep a screen waiting for it |

`add` returns an `AddReceipt`, which also has the `id`. A write to a whole query returns a
`BulkReceipt`, which also has the `count`. What to tell the user is in
[Offline writes](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/offline-writes.md).

## A whole query

```dart
final renamed = await fire.clubs
    .where((c) => c.address.city.isEqualTo('Smyrna'))
    .updateAll((c) => [c.address.city.set('Izmir')]);
switch (renamed) {
  case FireSuccess(:final data):
    print('${data.count} clubs changed.');
  case FireFailure(:final error):
    print('Stopped after ${error.writtenCount ?? 0} clubs.');
}
```

| Call | On | Does |
|---|---|---|
| `updateAll` | Every query | The same changes in each document |
| `hardDeleteAll` | Every query | Deletes each document for good |
| `softDeleteAll` | A query with soft delete | Moves each document to the trash |
| `restoreAll` | `onlyDeleted()` | Brings each document back |

```dart
final empty = fire.clubs.where((c) => c.memberCount.isEqualTo(0));
final trashed = await empty.softDeleteAll(actorId: userId);
final restored = await fire.clubs.onlyDeleted().restoreAll();
final gone = await empty.hardDeleteAll();
```

They find the documents on the server and write them in groups of 500. This is not one
transaction: when it fails in the middle, the groups before stay, and `writtenCount` of the error
says how many documents they had. Offline it fails and writes nothing. The app has to stay open
until it is done, so use a server for many thousand documents.

## Several writes together

A batch is applied as a whole, or not at all:

```dart
final sent = await fire.runBatch((batch) {
  final clubs = fire.clubs.inBatch(batch);
  final newId = clubs.add(const Club(name: 'Chess club'));
  fire
      .clubPosts(clubId: newId)
      .inBatch(batch)
      .set('hello', const ClubPost(slug: 'hello', title: 'Welcome'));
  clubs.softDelete(clubId, actorId: userId);
});
```

`inBatch` gives a collection the same writes: `add`, `set`, `update`, `hardDelete`, and
`softDelete` and `restore` with soft delete. Inside of a batch they return nothing to wait for,
only `add` returns the new id. The result of `runBatch` is one receipt for all.

A batch takes up to 500 writes of one or several collections. When one is invalid, or the function
throws, nothing is sent. Offline the batch is queued as a whole. The function cannot be `async`.

For a write that this package does not have, such as one that merges, use the batch of the SDK:

```dart
final counted = await fire.runBatch((batch) {
  batch.nativeBatch.set(
    fire.nativeFirestore.doc('counters/clubs'),
    {'visits': FieldValue.increment(1)},
    SetOptions(merge: true),
  );
});
```

Do not commit it yourself. Its writes set no times, and do not count towards the 500.

## Read, then write

When the new value depends on the old one, use a transaction. It runs again when somebody else
changes the document in the meantime:

```dart
enum JoinProblem { noSuchClub, isFull }
```

```dart
final joined = await fire.runTransaction((transaction) async {
  final clubs = fire.clubs.inTransaction(transaction);
  final club = await clubs.get(clubId);
  if (club == null) throw const TransactionAbort(JoinProblem.noSuchClub);
  if (club.memberCount >= 30) {
    throw const TransactionAbort(JoinProblem.isFull);
  }
  clubs.update(clubId, (c) => [c.memberCount.set(club.memberCount + 1)]);
  return club.memberCount + 1;
}, maxAttempts: 3);

final text = switch (joined) {
  FireSuccess(:final data) => 'You are member number $data.',
  FireFailure(:final error) => switch (error.reason) {
    JoinProblem.noSuchClub => 'This club is gone.',
    JoinProblem.isFull => 'This club is full.',
    _ => 'Please try again.',
  },
};
```

- `inTransaction` gives a collection `get` and the same writes as a batch. With soft delete, `get`
  takes `includeDeleted: true`.
- What the function returns is the data of the result.
- All reads come before the first write. The other way round throws a `StateError`.
- The function can run up to `maxAttempts` times, 5 by default. So it must not change anything but
  the database: no counter of the app, no message on the screen.
- `TransactionAbort` stops it. Nothing is written, the code is `abortedByCaller`, and `reason` is
  what you gave it.
- It needs the server. Offline it fails. After `timeout` it may still be applied, so read the
  document again with `ReadPolicy.serverOnly`.

`transaction.nativeTransaction` is the one of the SDK, for a read or a write that this package
does not have.

## When it fails

| Code | Why |
|---|---|
| `permissionDenied`, `unauthenticated` | The Security Rules said no |
| `notFound` | `update`, `softDelete` or `restore` of a document that does not exist. Offline, `settled` says so later. In a transaction that has read before that it is missing, it is `invalidArgument` |
| `invalidArgument` | The write cannot work: a limit of the model, two changes of one field, a change of the id or of a field that is written for you, an empty `actorId`, more than 500 writes in a batch. Nothing was sent, and `message` says why |
| `abortedByCaller` | Your `TransactionAbort` |
| `aborted` | A transaction lost against other writes each time |
| `unavailable`, `timeout` | A transaction or a write to a whole query without the server. Single writes and batches are queued instead |

This package never repeats a write, because it could be applied twice. All codes are in
[Errors](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.md#what-the-codes-mean).

In signatures, `CollectionWrites` and `SoftDeleteWrites` are a collection in a batch, and
`TransactionCollection` and `SoftDeleteTransactionCollection` one in a transaction. The function
of `runBatch` gets a `FireBatch`, and the one of `runTransaction` a `FireTransaction`. A change is
a `FieldChange`. `increment`, `arrayUnion`, `arrayRemove` and `serverTimestamp` are extensions:
`IntFieldChanges`, `NumberFieldChanges`, `ListFieldChanges` and `TimeFieldChanges`. So a file that
uses them needs the import of this package, even if it names nothing else of it.
