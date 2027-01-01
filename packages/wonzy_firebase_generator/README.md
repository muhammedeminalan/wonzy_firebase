# wonzy_firebase_generator

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_generator/README.tr.md)

The code generator for
[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase).
It writes typed Firestore collections, filters and updates from annotated Dart classes.

**On this page:**
[Install](#install) ·
[Use](#use) ·
[What is generated](#what-is-generated) ·
[Models](#models) ·
[Security Rules](#security-rules) ·
[Limits](#limits) ·
[Build options](#build-options) ·
[Build time](#build-time)

## Install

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

final updated = await fire.clubs.update(
  id,
  (c) => [c.memberCount.increment(1)],
);
if (updated.isSuccess) print('One more member.');

final deleted = await fire.clubs.softDelete(id, actorId: uid);
if (deleted.isSuccess) print('Deleted. restore() brings it back.');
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
  `@FireCollection(times: FireTimes.created)` or `FireTimes.updated` sets that one and leaves
  the other one to you, and `FireTimes.none` both.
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

### Limits of a field

```dart
@NotEmpty()
@MaxLength(40)
final String name;

@Min(1)
@Max(5)
final int? stars;
```

| Annotation | For | Allows |
|---|---|---|
| `@Min(1)`, `@Max(5)` | `int`, `double`, `num` | The limit itself too |
| `@MaxLength(40)` | `String`, `List`, `Set`, `Map` | Up to 40 characters, items or entries |
| `@NotEmpty()` | `String`, `List`, `Set`, `Map` | At least one. A text of spaces is not empty |

A write that breaks a limit sends nothing. It fails with `FirestoreErrorCode.invalidArgument`,
and the message names the field but not the value:
`The field "Club.name" must have a length of at most 40.`

> **This does not protect your data.** It helps the user of your app, who gets an answer at once
> and offline. Anybody can write to Firestore without your app, so repeat every limit in your
> Security Rules.

- Checked are whole documents with every model in them, also in lists and maps, `set` in an
  update, and the models that `arrayUnion` adds.
- Not checked are changes whose result only the server knows: a number after `increment`, and
  the length of a list after `arrayUnion` or `arrayRemove`. Neither is `delete()`, which removes
  a `@NotEmpty()` field from the document.
- A limit is a number that is known when the code is generated. A constant that depends on
  `kDebugMode` or on `--dart-define` keeps the value that it has there, whatever the app is
  compiled with.
- `null` breaks no limit.
- Documents that are older than a limit can be read, found and updated. Writing one as a whole
  fails until its values are right.
- A character is a UTF-16 code unit, as in `String.length`: an emoji has two or more. The
  Firestore emulator counted the same for `size()` in Security Rules. Their reference only says
  "characters".
- Check the input in your form too. A wrong value that reaches a write counts as a bug, and
  `FireConfig.onUnexpectedError` hears of it.

## Security Rules

Security Rules cannot import anything, so the fields of a model are written there a second
time. The `rules` command does that, in marked blocks of your own file. Put both markers where
your conditions can call the function:

```
// wonzy:begin users
// wonzy:end users
```

Run the command after you changed a model, in the package that has the models:

```sh
dart run wonzy_firebase_generator:rules --file=firestore.rules
```

It writes the function into the block. This is a whole file for the class below, where users may
change their own document, but not their role:

```dart
@FireCollection('users', softDelete: true)
class User {
  const User({required this.name, this.role = 'member'});

  final String name;
  final String role;
}
```

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // wonzy:begin users
    function usersFields() {
      return [
        'name',
        'role',
        'createdAt',
        'updatedAt',
        'isDeleted',
        'deletedAt',
        'deletedBy'
      ];
    }
    // wonzy:end users

    match /users/{userId} {
      function isOwner() {
        return request.auth != null && request.auth.uid == userId;
      }

      // Only for update: a new document has no resource.data.
      function changes() {
        return request.resource.data.diff(resource.data).affectedKeys();
      }

      allow create: if isOwner()
        && request.resource.data.keys().hasOnly(usersFields())
        && request.resource.data.role == 'member'
        && request.resource.data.isDeleted == false
        && request.resource.data.deletedAt == null
        && request.resource.data.deletedBy == null;

      allow update: if isOwner()
        && changes().hasOnly(usersFields())
        && !changes().hasAny(['role', 'isDeleted', 'deletedAt', 'deletedBy']);
    }
  }
}
```

**The list alone protects nothing.** It says which fields a document can have, and `role` and
`isDeleted` are among them. So every condition needs two more parts:

1. Who may write, here `isOwner()`.
2. What only a server or an admin may change: `hasAny` for an update, and the first value for a
   new document. Leave the fields of the soft delete out of `hasAny` when users may delete and
   restore their own document.

`changes()` has only what an update changes, so a document may have more fields, such as those
of a Cloud Function, and an app still cannot touch them. Do not add them to the list. In a
condition for `create`, `changes()` denies every document.

Types and values are not checked either. Everything that the example does not allow, such as
reading, is denied.

About the blocks:

- A block has the name of the accessor in Dart: `clubPosts` for `fire.clubPosts(clubId: id)`.
  The command shows what to paste for a collection without a block.
- The list has every field that `wonzy_firebase` writes: the stored names of the model and the
  fields that the package sets by itself. The id, ignored fields and names inside of a map are
  not in it.
- Only text between the markers changes. When a block contains anything else than its own
  function, a marker is missing, or a text only looks like a marker, such as
  `/// wonzy:begin users`, the command stops and does not touch the file.
- The file is replaced in one step, so an error cannot leave half of it. For that the command
  needs the right to create a file next to it.

### Renamed meta fields

When the `MetaFields` of your `FireConfig` change a name, pass it. One option is for one field:

```sh
dart run wonzy_firebase_generator:rules --file=firestore.rules \
  --meta-field=createdAt=created_at --meta-field=updatedAt=updated_at
```

The command looks for `MetaFields` in `lib/` and fails when a name there is not passed. With
several configs, pass the names for the database of the file. `--meta-field=createdAt=createdAt`
is the usual name.

It cannot see a `FireConfig` of another package, and cannot read a name that is no constant. For
a name that you pass and no constant confirms, it prints a warning.

### In CI

With `--check` the command changes nothing. When a block does not fit the models, it prints the
difference and fails:

```
firestore.rules is not up to date.

Line 4, block `users`:
  - 'nick'
  + 'name'
```

For GitHub Actions, after Flutter is set up:

```yaml
- run: flutter pub get
- name: Security Rules fit the models
  run: dart run wonzy_firebase_generator:rules --file=firestore.rules --check
```

The command needs no generated code, so it can run before `build_runner`. Use the same
`--meta-field` options as without `--check`. One command checks one file: `--file` twice is an
error, so add a step for each file.

It compares the blocks, not your conditions: it cannot see whether they call the function. A
collection without a block is only a note.

| Exit code | Meaning |
|---|---|
| 0 | Every block fits the models |
| 1 | The file has no block, or `--check` found a difference |
| 64 | The command line is wrong |
| 65 | The file or a model has a mistake, a renamed meta field is not passed, or a file cannot be used. Nothing was written |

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
- a limit on a type that cannot have it, such as `@Min` on a `String`, or on a field that a
  write does not contain, such as the document id
- an accessor with the name of a member of `WonzyFire`, or of another collection in the same
  library

An object of a subclass is stored with the fields of the annotated class only. The generator
cannot see that a factory with a body, or your own code, creates one.

The generator sees one library at a time. When two libraries have the same accessor, Dart
reports an ambiguous extension member where both are imported and the name is used. Set
`accessor:` in one of them.

The `rules` command reads the models of one package, so a file with Security Rules cannot have
blocks for the collections of several packages.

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

## Türkçe

[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md)
için kod üreteci. Annotation eklediğiniz Dart sınıflarından tipli Firestore koleksiyonları, filtreler ve
güncellemeler yazar.

Bu bölüm kısa bir özet.
**[Türkçe sayfanın tamamı](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_generator/README.tr.md)**
tipleri, alan sınırlarını ve Security Rules komutunu anlatıyor.

Paketleri ekleyin. `wonzy_firebase` ile generator'ın minor sürümü aynı olmalıdır:

```sh
flutter pub add wonzy_firebase dev:wonzy_firebase_generator dev:build_runner
```

Bir sınıfa annotation ekleyin:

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

Generator'ı bir kez çalıştırın ya da dosyaları izlemesini sağlayın:

```sh
dart run build_runner build
dart run build_runner watch
```

Koleksiyonu kullanın:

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

## License

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Not affiliated
with or endorsed by Google.
