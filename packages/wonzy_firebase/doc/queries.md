# Queries

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/queries.tr.md)

Every way to read: one document, a list, pages, a stream, a widget and a number. Each of them
returns a `FireResult`, and none throws when the device is offline or the server says no.

- [One document](#one-document)
- [Filters](#filters)
- [Join filters](#join-filters)
- [Sort](#sort)
- [Limit](#limit)
- [A list](#a-list)
- [Pages](#pages)
- [Listen](#listen)
- [A widget](#a-widget)
- [A list that grows](#a-list-that-grows)
- [Count and add up](#count-and-add-up)
- [All collections with one name](#all-collections-with-one-name)
- [Server or cache](#server-or-cache)
- [When it fails](#when-it-fails)

The examples use `fire.clubs` of [Models and
collections](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/models.md#the-model-of-the-examples).
In a collection that is written by hand, `c.name` is `f['name']`. `fire.clubs` has soft delete, so
everything here leaves the deleted documents out. `includeDeleted()` and `onlyDeleted()` in [Soft
delete](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/soft-delete.md#what-is-hidden)
bring them back.

## One document

```dart
switch (await fire.clubs.get(clubId)) {
  case FireSuccess(data: final club?):
    print(club.name);
  case FireSuccess():
    print('There is no such club.');
  case FireFailure(:final error):
    print('That did not work: ${error.code.name}');
}
```

A document that does not exist is a success with `null`, and so is one that is soft deleted. When
the device is offline and does not know the document, the result is a failure with `unavailable`,
or with `timeout` on a slow connection, because nobody knows whether it exists.

`watch` has the same results, now and after every change:

```dart
final subscription = fire.clubs.watch(clubId).listen((result) {
  print(result.dataOrNull?.memberCount);
});
```

Cancel the subscription when the screen closes. Two calls of `get` for one document at the same
time cost one read, except with `ReadPolicy.serverOnly`.

## Filters

`where` takes a function that gets the fields of the model and returns a condition:

```dart
final big = fire.clubs.where((c) => c.memberCount.isGreaterThan(100));
```

A query reads nothing until you call something like `getList`. It never changes: each method
returns a new one, so you can keep `big` and build on it.

| Condition | Finds documents where the field |
|---|---|
| `c.sport.isEqualTo(Sport.chess)` | Is equal. `isEqualTo(null)` finds fields that are `null`, and not those that are missing |
| `c.sport.isNotEqualTo(Sport.chess)` | Exists, is not `null` and is not equal |
| `c.memberCount.isLessThan(10)` | Is less |
| `c.memberCount.isLessThanOrEqualTo(10)` | Is less or equal |
| `c.memberCount.isGreaterThan(10)` | Is greater |
| `c.memberCount.isGreaterThanOrEqualTo(10)` | Is greater or equal |
| `c.sport.isIn([Sport.chess, Sport.football])` | Is one of 1 to 30 values |
| `c.sport.isNotIn([Sport.chess])` | Exists, is not `null` and is none of 1 to 10 values |
| `c.tags.contains('youth')` | Is a list with this item |
| `c.tags.containsAny(['youth', 'beginners'])` | Is a list with at least one of 1 to 30 items |

They work with each field that fits: with the fields of a map, such as `c.address.city`, and with
the id, which is called `documentId` in every model:

```dart
final inIzmir = fire.clubs.where((c) => c.address.city.isEqualTo('Izmir'));
final some = fire.clubs.where((c) => c.documentId.isIn([clubId, 'go']));
```

## Join filters

`&` needs both conditions, `|` at least one. Two calls of `where` are the same as `&`:

```dart
final popular = fire.clubs.where(
  (c) =>
      c.sport.isEqualTo(Sport.chess) &
      (c.memberCount.isGreaterThan(100) | c.tags.contains('official')),
);
```

Put brackets around `|` as above, because `&` binds tighter. Three limits of Firestore:

- A condition that compares also sorts by its field. So `popular` does not find a club without the
  field `member_count`, even if it has the tag.
- A query can have 30 alternatives, after every `&` has been multiplied out. Each value of `isIn`
  and `containsAny` counts as one.
- Conditions on several fields can need an
  [index](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.md#a-missing-index).
  With soft delete, `isDeleted` is always one of them. So comparing, sorting by or adding up a
  single other field needs an index too.

## Sort

```dart
final sorted = fire.clubs
    .orderBy((c) => c.memberCount.descending())
    .orderBy((c) => c.name.ascending());
```

The second order only counts for clubs with the same number of members. Documents without the
field are left out.

An order can also say where the list begins and ends:

```dart
final withIz = fire.clubs.orderBy(
  (c) => c.name.ascending(startAt: 'Iz', endAt: 'Iz\uf8ff'),
);
```

| Bound | The list |
|---|---|
| `startAt` | Begins with this value |
| `startAfter` | Begins right after it |
| `endAt` | Ends with this value |
| `endBefore` | Ends right before it |

`ascending` and `descending` both take them. With `descending` the list begins at the larger
value. An order can only have a bound when each order before it has the same one. To read a list
part by part, use [pages](#pages) instead: they do not lose documents with equal values.

## Limit

```dart
final top = fire.clubs.orderBy((c) => c.rating.descending()).limit(3);
final last = fire.clubs.orderBy((c) => c.name.ascending()).limitToLast(3);
```

`limit` keeps the first documents, `limitToLast` the last ones in the same order. The latter needs
an `orderBy`. The last call of one of them counts.

## A list

```dart
final result = await big.getList();
for (final club in result.dataOrNull ?? const <Club>[]) {
  print('${club.name}: ${club.memberCount}');
}
```

It reads each document that matches, so give it a limit when the collection can grow. One document
that does not fit the model fails the whole list with `parse`.

## Pages

```dart
final byName = fire.clubs.orderBy((c) => c.name.ascending());

PageCursor? next;
do {
  final page = await byName.getPage(limit: 20, after: next);
  if (page case FireSuccess(:final data)) show(data.items);
  next = page.dataOrNull?.next;
} while (next != null);
```

| Property of `PageResult` | Tells |
|---|---|
| `items` | The documents of this page |
| `next` | The `PageCursor` for the next page, `null` after the last one |
| `hasMore` | Whether there is a next page |
| `isFromCache` | The server did not answer, and the cache may not know all documents |

A `PageCursor` belongs to its query: another order or another collection fails with
`invalidArgument`. Without `limit`, a page has `FireConfig.pageSize` documents. `getPage` and
`watchPages` cannot be used after `limit` or `limitToLast`. Only the first page can come from the
cache: offline, a later one fails with `unavailable` or `timeout`.

## Listen

```dart
final subscription = big.watchList().listen((result) {
  switch (result) {
    case FireSuccess(:final data):
      show(data);
    case FireFailure(:final error):
      print(error.code.name);
  }
});
```

The first event comes from what the device knows, the next ones when something changes. When it
knows nothing, the first one comes from the server, and is `unavailable` after two seconds without
an answer. A change of this device shows at once, also offline. Cancel the subscription when the
screen closes.

A failure is an event and not an error of the stream. After one of the server, such as
`permissionDenied`, nothing follows: listen again to try again. After `unavailable`, the list
still comes as soon as the server answers.

## A widget

`FireBuilder` does all of that for a widget. The query can be in `build`, because an equal query
is not read again:

```dart
final list = FireBuilder(
  query: fire.clubs.orderBy((c) => c.name.ascending()).limit(20),
  builder: (context, result) => switch (result) {
    null => const Text('Loading'),
    FireSuccess(data: []) => const Text('No clubs yet.'),
    FireSuccess(:final data) => Column(
      children: [for (final club in data) Text(club.name)],
    ),
    FireFailure(:final error) => Text(error.code.name),
  },
);
```

The result is `null` until there is an answer. To try again after a failure, give the widget
another `key`.

## A list that grows

`watchPages` is a list that hears about changes and gets longer when the user scrolls:

```dart
final pages = byName.watchPages(pageSize: 20);
final subscription = pages.stream.listen((result) {
  if (result case FireSuccess(:final data)) {
    show(data.items);
    if (!data.hasMore) print('That is all.');
  }
});

final longer = await pages.loadMore();
if (longer case FireFailure(:final error)) print(error.code.name);
```

It returns a `LivePages`. Keep it, for example in the state of a widget, because it knows how many
pages are loaded. Each event has a `LoadedPages` with all `items` so far, `hasMore` and
`isFromCache`.

`loadMore` returns the longer list too. When it fails, the list stays as it was, and the next call
tries again. Offline it fails with `timeout`, unless the cache has the whole page. When the last
listener leaves while it loads, it fails with `cancelled`. Calling it while nobody listens is a
mistake in the code and throws a `StateError`.

Each `loadMore` reads the earlier pages again, as
[What it costs](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/cost.md)
explains.

## Count and add up

The server does this without sending the documents:

```dart
final count = await big.count();
final members = await big.sum((c) => c.memberCount);
final rating = await big.average((c) => c.rating);
print('${count.dataOrNull} clubs, ${members.dataOrNull} members');
```

| Call | Returns | A document without a number |
|---|---|---|
| `count()` | `int` | Counts |
| `sum(field)` | `double`, also for a field with an `int` | Counts as 0 |
| `average(field)` | `double?`, `null` when no document has a number | Is left out |

They need the server: offline they fail with `unavailable` or `timeout`. A queued write does not
count yet.

## All collections with one name

`fire.clubPosts` has the posts of one club. `collectionGroup` finds the posts of all clubs:

```dart
final news = await fire
    .clubPosts(clubId: 'any')
    .collectionGroup()
    .where((p) => p.title.isEqualTo('News'))
    .getList();
```

Only the name `posts` counts here, not the id of the club. It needs two things that other queries
do not need: an index for each filter and each order, and Security Rules for `match
/{path=**}/posts/{postId}`. Without them it fails with `failedPrecondition` or `permissionDenied`.

## Server or cache

```dart
final fresh = await fire.clubs.get(clubId, policy: ReadPolicy.serverOnly);
final quick = await big.getList(policy: ReadPolicy.cacheFirst);
```

`get` and `getList` take a `ReadPolicy`. The four values are in
[Offline writes](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/offline-writes.md#reads).

## When it fails

| Code | Why |
|---|---|
| `unavailable`, `timeout` | The server did not answer, and the cache does not know it or may not be asked, as for a count |
| `permissionDenied` | The Security Rules do not allow a query that could find a hidden document, whatever it finds now |
| `failedPrecondition` | An index is missing. `message` has the link that creates it |
| `invalidArgument` | The query cannot work: no value for `isIn`, a limit of 0, a cursor of another order or collection |
| `parse` | A document does not fit the model. `path` says which one |

All codes are in
[Errors](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.md#what-the-codes-mean).

In signatures you see these types: a `FireQuery` is any query, and every collection is one too.
`SoftDeleteQuery` is one without the deleted documents, and `DeletedQuery` has only those. A
condition is a `FireFilter`, an order a `FireOrder`, and `FirestoreResult<T>` is short for
`FireResult<T, FirestoreError>`. What a result can do, such as `fold` and `map`, is in
[wonzy_firebase_core](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_core/README.md).
