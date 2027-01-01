# From cloud_firestore_odm

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/migrate-from-odm.tr.md)

The repository of [`cloud_firestore_odm`](https://pub.dev/packages/cloud_firestore_odm) is archived
since April 2026. Its last generator does not run with Flutter 3.50, which we tried in January
2027, because it needs an older analyzer. Code that it has generated before still works, with
`cloud_firestore` 5.

`wonzy_firebase` needs `cloud_firestore` 6.10 or later, which the ODM does not allow. So an app
cannot have both, and you move all collections at once. Your documents stay as they are.

## 1. Look at your times first

Open a document with a `DateTime` in the Firebase console.

- If it is a *timestamp*, all is well. You have used `firestoreJsonConverters`.
- If it is a *string*, `json_serializable` has written text. Then the field is a `String` here too:
  a `DateTime` would fail to read it. Keep the text, or change the documents with a script.

## 2. Change the models

Before:

```dart no-test
@firestoreSerializable
class Club {
  Club({required this.id, required this.name, required this.memberCount}) {
    _$assertClub(this);
  }

  @Id()
  final String id;
  final String name;
  @Min(0)
  final int memberCount;
}

@Collection<Club>('clubs')
@Collection<Post>('clubs/*/posts')
final clubsRef = ClubCollectionReference();
```

After:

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

| ODM | wonzy_firebase |
|---|---|
| `@Collection<Club>('clubs')` on a variable | `@FireCollection('clubs')` on the class |
| `'clubs/*/posts'` | `'clubs/{clubId}/posts'` |
| `@Id()` | `@FireId()` |
| `@JsonKey(name: 'member_count')` | `@FireField(name: 'member_count')` |
| `@JsonSerializable` for a nested class | `@FireModel()` |
| `@Min`, `@Max` and `_$assertClub(this)` in the constructor | `@Min`, `@Max`, `@MaxLength` and `@NotEmpty`, and nothing in the constructor |
| A `JsonConverter` | `CollectionRef` with your own functions, as in [the README](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.md#without-the-generator) |

The ODM checks the limits of a field when an object is created, so also while it reads: an old
document that breaks one cannot be read. Here they are checked when you write, and the call fails
with `invalidArgument`.

Remove `cloud_firestore_odm`, its generator and its part of `build.yaml`. `json_serializable` can
stay when other classes need it. Then add `wonzy_firebase` and its
[generator](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase_generator).

With `softDelete: true`, your old documents need the field `isDeleted` before a query finds them.
[From cloud_firestore](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/migrate-from-cloud-firestore.md#2-add-the-field-for-soft-delete)
says how. Without soft delete there is nothing to do.

## 3. Change the calls

| ODM | wonzy_firebase |
|---|---|
| `clubsRef.doc(id).get()` | `fire.clubs.get(id)` |
| `clubsRef.add(club)` | `fire.clubs.add(club)` |
| `clubsRef.doc(id).set(club)` | `fire.clubs.set(id, club)` |
| `clubsRef.doc(id).update(name: 'Go')` | `fire.clubs.update(id, (c) => [c.name.set('Go')])` |
| `clubsRef.doc(id).delete()` | `fire.clubs.hardDelete(id)` or `fire.clubs.softDelete(id, actorId: userId)` |
| `clubsRef.whereMemberCount(isGreaterThan: 10).get()` | `fire.clubs.where((c) => c.memberCount.isGreaterThan(10)).getList()` |
| `clubsRef.orderByName(descending: true)` | `fire.clubs.orderBy((c) => c.name.descending())` |
| `clubsRef.doc(id).snapshots()` | `fire.clubs.watch(id)` |
| `clubsRef.doc(id).posts` | `fire.posts(clubId: id)` |

`FirestoreBuilder` with a query becomes `FireBuilder`:

```dart
FireBuilder(
  query: fire.clubs.orderBy((c) => c.name.ascending()),
  builder: (context, clubs) => switch (clubs) {
    null => const Text('Loading'),
    FireSuccess(:final data) => Text('${data.length} clubs'),
    FireFailure(:final error) => Text(error.code.name),
  },
)
```

For one document, use a `StreamBuilder` with `fire.clubs.watch(id)`.

## 4. What is different

- A call returns a model or a failure, and not a snapshot. Nothing throws when the server says no.
- A document without a field that the model needs is the failure `parse`, with the path of the
  document.
- An empty answer offline is the failure `unavailable`, and not an empty list.
- `createdAt` and `updatedAt` are written for you. If your Security Rules list the allowed fields,
  add them, or go without them with `times: FireTimes.none`.
- A `DateTime` is in UTC. The ODM returned the local time.
- `select` has no counterpart. It did not save any reads.
