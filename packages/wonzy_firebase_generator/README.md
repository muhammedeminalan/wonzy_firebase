# wonzy_firebase_generator

The code generator for
[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase).
It writes typed Firestore collections, filters and updates from annotated Dart classes.

> **In development.** It is not published on pub.dev. The
> [roadmap](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/docs/roadmap.md)
> plans the first version for 0.2.0.

## Install

From version 0.2.0 on:

```sh
flutter pub add wonzy_firebase dev:wonzy_firebase_generator dev:build_runner
```

Use the same minor version of `wonzy_firebase` and `wonzy_firebase_generator`. Generated code
does not compile with a runtime that it does not fit. Dart 3.10 or later is needed.

## Use

Annotate a class:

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

Run the generator once, or let it watch the files:

```sh
dart run build_runner build
dart run build_runner watch
```

Use the collection:

```dart
final page = await fire.clubs
    .where((c) => c.name.isEqualTo('Chess'))
    .orderBy((c) => c.memberCount.descending())
    .getPage(limit: 20);

await fire.clubs.update(id, (c) => [c.memberCount.increment(1)]);
await fire.clubs.softDelete(id, actorId: uid);
```

A value of the wrong type, or a change that the type of a field does not have, does not
compile.

## What is generated

| For | Name | What it is |
|---|---|---|
| `Club` with `@FireCollection` | `ClubCollection` | The collection. `ClubCollection(fire, cache: ...)` keeps documents in memory |
| | `fire.clubs` | The collection without a cache |
| | `ClubFields` | The fields for filters, sort orders and updates |
| `Address` with `@FireModel` | `address.toFireMap()`, `AddressFireModel.fromFireMap(map)` | The map that Firestore stores, and back |
| | `AddressFieldRef` | The fields inside of the map: `c.address.city` |

The code goes into the `.g.dart` part that other generators use too. Classes of `freezed` with
one variant work, and so does `json_serializable` on the same class.

## Models

- Every field needs a parameter with the same name in the unnamed constructor.
- A `String` named `id` is the document id. Mark a field with another name with `@FireId()`.
  Filters call the id `documentId`.
- Reading fails when a field is missing or has another type. Give a new field a default value
  or a type that accepts `null` while old documents exist.
- `createdAt` and `updatedAt` are read and never written by the model: the package sets them.
  With `softDelete: true` the same is true for `isDeleted`, `deletedAt` and `deletedBy`.
  Another type, such as `int createdAt`, is a build error. The generator does not know the
  names that `FireConfig` sets, so this is also true when you have renamed them.
- `@FireField(name: 'member_count')` changes the stored name. It is one name, also with a dot
  in it.
- `@FireField(ignore: true)` leaves a field out. Its parameter needs a default value or a type
  that accepts `null`.

- A change inside of a map that is `null` or missing, such as `c.address.city.set('Ankara')`,
  creates a map with only this field. Set the whole `address` first if the model needs more.

### Types

| Type | Stored as |
|---|---|
| `String`, `int`, `double`, `num`, `bool` | The same |
| `DateTime` | A timestamp. It comes back in UTC |
| An enum | The name of the value |
| `GeoPoint`, `Blob`, `DocumentReference<Map<String, dynamic>>` | The same. Import `cloud_firestore` for them |
| A class with `@FireModel()` | A map |
| `List<T>`, `Set<T>` | A list |
| `Map<String, T>` | A map |

Each of them may be nullable, also inside of a list, set or map.

### Subcollections

The path names the ids of the parents. They become required parameters:

```dart
@FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')
class ClubPost { ... }

final posts = await fire.clubPosts(clubId: id).getList();
```

Without `accessor` the last part of the path is the name, here `fire.posts(clubId: id)`.

## Limits

These are build errors that name the field and suggest a fix:

- any other type, such as `dynamic`, a record or a class without `@FireModel()`. There are no
  custom converters
- a list directly inside of a list, which Firestore cannot store
- a class that is private, has type parameters, has inherited fields or has no unnamed
  constructor
- a class with several variants, such as a union of `freezed`, or a factory that redirects to a
  subclass. Use one class with an enum
- a name of the table above that exists in the library already, or that the type of a field
  imports without a prefix, and a model called like a name that generated code needs, such as
  `Map`, `Typed` or `Fire`
- a field with the name of a member of the generated fields, such as `set` in a `@FireModel()`.
  Rename it in Dart and keep the stored name with `@FireField(name: 'set')`
- an accessor with the name of a member of `WonzyFire`, or of another collection in the same
  library

An object of a subclass is stored with the fields of the annotated class only. The generator
cannot see that a factory with a body, or your own code, creates one.

The generator sees one library at a time. When two libraries have the same accessor, Dart
reports an ambiguous extension member where both are imported and the name is used. Set
`accessor:` in one of them.

An import of a `@FireModel()` class with `show` must show the generated names too:
`show Address, AddressFieldRef, AddressFireModel`.

## Build options

There are none. To look for models in some directories only, which is rarely needed, use
`build.yaml` of your app:

```yaml
targets:
  $default:
    builders:
      wonzy_firebase_generator:wonzy_firebase:
        generate_for:
          - lib/models/**.dart
```

## Build time

Measured with 20 libraries, each with one collection of eight or nine fields and one
`@FireModel()`, on an Apple M3 with Dart 3.14 and `build_runner` 2.17.2:

| Build | Time | Of this, the generator |
|---|---|---|
| The first one, which compiles the builders | 15 s | 0.4 to 1.1 s |
| After a change in one model | 0.9 s | 0.3 s |
| Without a change | 0.5 s | 0 s |

After a change the generator runs for the changed library and for those that import it. Only
files whose content is different are written.

## License

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Not affiliated
with or endorsed by Google.
