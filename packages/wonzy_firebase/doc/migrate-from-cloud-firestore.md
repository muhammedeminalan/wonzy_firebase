# From cloud_firestore

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/migrate-from-cloud-firestore.tr.md)

`wonzy_firebase` uses `cloud_firestore`, and both work side by side in one app. So move one
collection at a time. Your documents stay as they are.

The examples use a `Club` with the fields `name` and `memberCount`.

## 1. Describe the collection

Before, with `withConverter` or with maps:

```dart
final db = FirebaseFirestore.instance;
final old = db.collection('clubs');
```

After, with the
[generator](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase_generator):

```dart
@FireCollection('clubs', softDelete: true)
class Club {
  const Club({required this.id, required this.name, required this.memberCount});

  @FireId()
  final String id;
  final String name;
  final int memberCount;
}
```

It writes `fire.clubs`. Without the generator, `CollectionRef` and `SoftDeleteCollectionRef` take
the functions that you have for `withConverter`, see the
[quick start](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.md#quick-start).

Names in Dart that differ from those in Firestore need `@FireField(name: 'member_count')`.

## 2. Add the field for soft delete

Skip this without `softDelete: true`.

A query with soft delete only finds documents with `isDeleted: false`, and your old documents do
not have that field. Add it once, before the new app is out. Take a collection without soft delete
for that, where it is a field like any other:

```dart
final plain = CollectionRef<String>(
  fire,
  path: 'clubs',
  fromDoc: (doc) => doc.id,
  toMap: (_) => {},
);
final result = await plain.updateAll((f) => [f['isDeleted'].set(false)]);
```

Two things to know:

- An old version of the app that is still installed writes documents without the field. Move the
  reading code when nobody uses such a version any more, or run a server function that adds it.
- Do not run it later. It would bring every deleted document back.

## 3. Change the calls

| Before | After |
|---|---|
| `old.doc(id).get()` | `fire.clubs.get(id)` |
| `old.add(map)` | `fire.clubs.add(club)` |
| `old.doc(id).set(map)` | `fire.clubs.set(id, club)` |
| `old.doc(id).update({'name': 'Go'})` | `fire.clubs.update(id, (c) => [c.name.set('Go')])` |
| `old.doc(id).update({'memberCount': FieldValue.increment(1)})` | `fire.clubs.update(id, (c) => [c.memberCount.increment(1)])` |
| `old.doc(id).delete()` | `fire.clubs.softDelete(id, actorId: userId)` or `fire.clubs.hardDelete(id)` |
| `old.doc(id).snapshots()` | `fire.clubs.watch(id)` |
| `old.where('memberCount', isGreaterThan: 10).get()` | `fire.clubs.where((c) => c.memberCount.isGreaterThan(10)).getList()` |
| `old.orderBy('name').snapshots()` | `fire.clubs.orderBy((c) => c.name.ascending()).watchList()` |
| `old.count().get()` | `fire.clubs.count()` |
| `old.orderBy('name').startAfterDocument(last).limit(20).get()` | `fire.clubs.orderBy((c) => c.name.ascending()).getPage(limit: 20, after: page.next)` |
| `db.batch()` and `batch.commit()` | `fire.runBatch((batch) => fire.clubs.inBatch(batch).hardDelete(id))` |
| `db.runTransaction((t) => t.get(old.doc(id)))` | `fire.runTransaction((t) => fire.clubs.inTransaction(t).get(id))` |

For everything else there is the SDK: `fire.clubs.nativeReference` is its collection, and
`nativeQuery` the query.

## 4. Replace try and catch

Nothing throws when the server says no. So a `catch` around these calls never runs, and the failure
is in the result:

```dart
switch (await fire.clubs.get(id)) {
  case FireSuccess(data: final club?):
    print(club.name);
  case FireSuccess():
    print('There is no such club.');
  case FireFailure(:final error):
    print('That did not work: ${error.code.name}');
}
```

`dataOrNull` and `errorOrNull` are shorter when you need only one of them.

## 5. What is different

- A write waits at most five seconds for the server and then says that it is queued. The `Future` of
  `cloud_firestore` does not complete while the device is offline.
- Offline, a document that the device does not know is the failure `unavailable`. `cloud_firestore`
  gives you an empty list for a query, as if there were no documents.
- `createdAt` and `updatedAt` are written for you. If your Security Rules list the allowed fields,
  add these, and `isDeleted`, `deletedAt` and `deletedBy` with soft delete. A collection with
  `times: FireTimes.none` goes without the times.
- Every time is a `DateTime` in UTC, and not a `Timestamp`.
- `set` with `merge` has no counterpart. `update` changes some fields, and `set` replaces them all.
  Where you need it, the batch of the SDK has it:

  ```dart
  await fire.runBatch(
    (batch) => batch.nativeBatch.set(
      fire.clubs.nativeReference.doc(id),
      {'memberCount': FieldValue.increment(1)},
      SetOptions(merge: true),
    ),
  );
  ```

  Such a write gets no meta fields, so `updatedAt` stays as it is.
- A model cannot hold `FieldValue.serverTimestamp()`. For a server time of your own in a new
  document, write twice in one batch: `set` the model, then `update` it with
  `(c) => [c.joinedAt.serverTimestamp()]`.
- An exception of your own that stops a transaction is the failure `unknown`. Throw a
  `TransactionAbort` instead, with what you want to know in `reason`.
- A name of this package can be one of your app, such as `FieldRef`. Hide it where you import the
  package, or give the import a prefix. Only the libraries with models need it without a prefix.
