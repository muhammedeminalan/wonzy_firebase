# Soft delete

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/soft-delete.tr.md)

A soft deleted document stays in Firestore and disappears from your app. So a user can undo
it, and you can see who did it and when.

The examples use `clubs`, the `SoftDeleteCollectionRef<Club>` of the
[README](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.md#quick-start).

## What is written

| Call | `isDeleted` | `deletedAt` | `deletedBy` | `updatedAt` |
|---|---|---|---|---|
| `add`, `set` | `false` | `null` | `null` | Server time |
| `softDelete` | `true` | Server time | The `actorId` | Server time |
| `restore` | `false` | `null` | `null` | Server time |
| `hardDelete` | The document is gone | | | |

`MetaFields` in `FireConfig` gives the fields other names.

## Delete and undo

```dart
await clubs.softDelete(clubId, actorId: userId);
await clubs.restore(clubId);
```

Deleting twice is a success. A document that does not exist is `notFound`.

Both can change other fields in the same write, so that Security Rules see one change and nobody
sees half of it:

```dart
await clubs.softDelete(
  clubId,
  actorId: userId,
  changes: (f) => [f['reason'].set('It has no members.')],
);
```

## What is hidden

`get`, `watch`, queries, pages and aggregates leave out soft deleted documents. Ask for them
when you need them:

```dart
final club = await clubs.get(clubId, includeDeleted: true);
final all = await clubs.includeDeleted().getList();
final trash = await clubs.onlyDeleted().getList();
```

`restore` and `hardDelete` work with the id, whether the document is hidden or not.

## Empty the trash

```dart
final monthAgo = DateTime.now().subtract(const Duration(days: 30));
final old = clubs.onlyDeleted().where(
  (f) => f['deletedAt'].isLessThan(monthAgo),
);
final result = await old.hardDeleteAll();
print('${result.dataOrNull?.count} clubs are gone for good.');
```

This needs an index on `isDeleted` and `deletedAt`, and it costs a read and a delete for each
document. For a large collection do it on a server instead, for example with a
[TTL policy](https://firebase.google.com/docs/firestore/ttl) on `deletedAt`. Give the policy an
expiration offset, such as 30 days. Without one it deletes every document in the trash soon, and
nobody can restore it.

Documents in collections below a deleted one stay, for `softDelete` and for `hardDelete`.
Delete them too when nobody should find them.

## Documents from before

A query never finds a document without the field `isDeleted`, because Firestore leaves out
documents that lack a filtered field. So add the field once, before you use soft delete. Take a
collection without soft delete for that, where it is a field like any other:

```dart
final plain = CollectionRef<Club>(
  fire,
  path: 'clubs',
  fromDoc: Club.fromDoc,
  toMap: (club) => club.toMap(),
);
final result = await plain.updateAll((f) => [f['isDeleted'].set(false)]);
```

Do not run it later: it would bring every deleted document back.

## What it does not do

- Firestore does not know about soft delete. Another client, or an old version of your app,
  sees the documents. Your Security Rules have to hide them, and to forbid `delete`. The
  [generator](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_generator/README.md#security-rules)
  writes the names of the fields into your rules, with an example that protects them.
- Every query has one more field, `isDeleted`. So a query that sorts, compares or adds up another
  field needs an index, also if that is its only condition. See
  [Errors](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.md#a-missing-index).
- A unique value, such as a user name, stays taken while the document exists.
- It is not a deletion in the sense of privacy laws. Use `hardDelete` when a user asks to have
  their data removed.
