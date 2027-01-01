# Models and collections

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/models.tr.md)

A collection knows where its documents are and how to turn them into your class. The generator
writes it from annotations. Without the generator you write a few lines yourself. Everything else
in these guides works with both.

- [The model of the examples](#the-model-of-the-examples)
- [Every annotation](#every-annotation)
- [A collection by hand](#a-collection-by-hand)
- [Fields by name](#fields-by-name)
- [Typed fields by hand](#typed-fields-by-hand)
- [Names that only generated code uses](#names-that-only-generated-code-uses)

## The model of the examples

[Queries](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/queries.md)
and
[Writes](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/writes.md)
use these classes:

```dart
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'club.g.dart';
```

```dart
enum Sport { chess, football, swimming }

@FireModel()
class Address {
  const Address({required this.city, this.street});

  final String city;
  final String? street;
}

@FireCollection('clubs', softDelete: true)
class Club {
  const Club({
    required this.name,
    this.id = '',
    this.sport = Sport.chess,
    this.memberCount = 0,
    this.rating,
    this.tags = const [],
    this.address,
    this.openedAt,
    this.createdAt,
  });

  final String id;
  @NotEmpty()
  @MaxLength(40)
  final String name;
  final Sport sport;
  @Min(0)
  @FireField(name: 'member_count')
  final int memberCount;
  final double? rating;
  final List<String> tags;
  final Address? address;
  final DateTime? openedAt;
  final DateTime? createdAt;
}

@FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')
class ClubPost {
  const ClubPost({required this.slug, required this.title});

  @FireId()
  final String slug;
  final String title;
}
```

After `dart run build_runner build`, `fire.clubs` is the collection of the clubs, and
`fire.clubPosts(clubId: id)` the one of the posts of a club.

## Every annotation

| Annotation | On | What it does |
|---|---|---|
| `@FireCollection('clubs')` | A class | Makes a collection. A path such as `clubs/{clubId}/posts` is one below a document |
| `softDelete: true` | | Documents are marked as deleted, and can be restored |
| `accessor: 'clubPosts'` | | The name after `fire.`, when the last part of the path does not fit |
| `times: FireTimes.created` | | Which times are [written for you](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/setup.md#fields-that-are-written-for-you) |
| `@FireModel()` | A class | Makes a map inside of a document, such as `Address` |
| `@FireId()` | A `String` | This is the id of the document. Not needed for a field with the name `id` |
| `@FireField(name: 'member_count')` | A field | The name in Firestore |
| `@FireField(ignore: true)` | A field | Neither read nor written |
| `@Min(0)`, `@Max(5)` | A number | The smallest and the largest value that may be written |
| `@MaxLength(40)` | A text, list, set or map | The largest length that is written |
| `@NotEmpty()` | A text, list, set or map | At least one character, item or entry |

The
[generator](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_generator/README.md#models)
says which types a field can have, and what is checked when. What can go wrong:

| When | You get |
|---|---|
| The generator cannot use a class | A build error that names the field |
| A whole document, or a value given to `set` in an update, breaks a limit | A failure with `invalidArgument`. Nothing is sent. `increment`, `arrayUnion` and `delete` are not checked, because only the server knows the result |
| A document misses a field that has no default value and cannot be `null`, or a field has another type | A failure with `parse`, and `path` says which document |

```dart
final result = await fire.clubs.add(const Club(name: ''));
if (result case FireFailure(:final error)) {
  // invalidArgument: The field "Club.name" must not be empty.
  print('${error.code.name}: ${error.message}');
}
```

## A collection by hand

For a class without annotations, such as one of another package, describe the collection yourself:

```dart
final visits = CollectionRef<Visit>(
  fire,
  path: 'members/{memberId}/visits',
  ids: {'memberId': memberId},
  fromDoc: (doc) => Visit(
    id: doc.id,
    place: doc.data['place']! as String,
    at: doc.data['at']! as DateTime,
  ),
  toMap: (visit) => {'place': visit.place, 'at': visit.at},
);
```

`SoftDeleteCollectionRef` takes the same and can delete softly.

| Parameter | What it is |
|---|---|
| `path` | Where the documents are |
| `ids` | The ids for the names in the path. An id from a link can never lead to another collection this way |
| `fromDoc` | Makes your model from a `FireDoc`. When it throws, the read fails with `parse` |
| `toMap` | The fields to write, without the id and without the fields that are written for you |
| `cache` | A `FireCache`, to [keep documents in memory](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/setup.md#keep-documents-in-memory) |
| `times` | A `FireTimes`, both times by default |

A path that is not one of a collection, a missing id and an id with a `/` throw an
`ArgumentError`.

A `FireDoc` has the `id`, the whole `path` and the fields in `data`. Each time in it is a
`DateTime` in UTC, and not a `Timestamp`.

## Fields by name

A collection that is written by hand has no typed fields. Its accessor is a `DocFields`: ask it
for a field by name, and a dot goes into a map. Everything that
[Queries](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/queries.md)
and
[Writes](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/writes.md)
do with `c.name` works with `f['name']` too:

```dart
final inHall = visits
    .where((f) => f['place'].isEqualTo('Hall') & f['tags'].contains('new'))
    .orderBy((f) => f['at'].descending());
final inIzmir = visits.where((f) => f['address.city'].isEqualTo('Izmir'));
final points = await inHall.sum((f) => f['points'].asNumber);
```

The price: a wrong name or a value of another type is not an error of the compiler. The query just
finds nothing. Give each value as it is stored, for example
`f['sport'].isEqualTo(Sport.chess.name)`: nobody turns an enum or a class of yours into a text
here. `sum` and `average` want a number, which `asNumber` promises. An `AnyFieldRef`, as such a
field is called, has every change too: `set`, `delete`, `increment`, `arrayUnion`, `arrayRemove`
and `serverTimestamp`.

For a name that has a dot itself, write the field as a list of names:

```dart
const site = FieldRef<String>(['web.site']);
final found = visits.where((_) => site.isEqualTo('example.com'));
```

## Typed fields by hand

You can have typed fields without the generator too. Write what it would write:

```dart
final class VisitFields extends TypedFields {
  const VisitFields();

  FieldRef<DateTime> get at => const FieldRef(['at']);
  FieldRef<int> get points => const FieldRef(['points']);
  FieldRef<Sport> get sport =>
      FieldRef(const ['sport'], encode: (sport) => sport.name);
  ListFieldRef<String, List<String>> get tags => ListFieldRef(const ['tags']);
}
```

```dart
final typed = TypedCollection<Visit, VisitFields>(
  fire,
  path: 'visits',
  fields: const VisitFields(),
  fromDoc: Visit.fromDoc,
  toMap: (visit) => visit.toMap(),
);
final busy = typed.where((v) => v.points.isGreaterThan(10));
```

`encode` turns a value into something that Firestore can store, here the name of an enum value. A
`ListFieldRef` adds `contains`, `containsAny`, `arrayUnion` and `arrayRemove`, and has
`encodeItem` for its items. `TypedSoftDeleteCollection` is the same with soft delete.
`TypedFields` brings `documentId`, the id of the document.

## Names that only generated code uses

You see these in a `.g.dart` file. Do not call them: they can change with the generator, in a
major version.

| Name | For |
|---|---|
| `FireMapReader`, `FireValueReader` | Read a field and say which one does not fit |
| `FieldRules` | The limits of `@Min`, `@Max`, `@MaxLength` and `@NotEmpty` |
| `MapFieldRef` | The fields inside of a map, such as `c.address.city` |
| `wonzyCodegenV1` | Makes the compiler say when generator and package do not fit together |
