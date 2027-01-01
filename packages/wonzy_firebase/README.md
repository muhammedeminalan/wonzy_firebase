# wonzy_firebase

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md)

Cloud Firestore for Flutter with typed results, soft delete, pages and writes that know
about being offline. No exceptions to catch. Collections are generated from your classes, or
written by hand.

```dart
final result = await clubs.softDelete(clubId, actorId: userId);
```

- **Typed results.** Every call returns a success or a failure with a code to switch on.
- **Typed fields.** `c.memberCount.isGreaterThan('10')` does not compile.
- **Honest offline behaviour.** A queued write is not called saved. A document that is not in
  the cache is not called missing.
- **Soft delete.** Who and when are written, queries hide the document, `restore` brings it
  back.
- **Pages** that do not lose or repeat documents with equal sort values, also as a live list.
- **Costs you can see.** An observer tells how many documents each call reads.
- **Everything else you need:** batches, transactions, streams, aggregates, OR filters, writes
  to a whole query, a memory cache and a widget.

This is an early version: the API can change before 1.0. The
[roadmap](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/docs/roadmap.md) says
what comes next.

**On this page:**
[Quick start](#quick-start) ·
[Without the generator](#without-the-generator) ·
[Queries and pages](#queries-and-pages) ·
[Writes](#writes) ·
[Batches and transactions](#batches-and-transactions) ·
[Errors](#errors) ·
[Sign in](#sign-in) ·
[Files](#files) ·
[Functions](#functions) ·
[Remote Config](#remote-config) ·
[Guides](#guides) ·
[Limits](#limits) ·
[Compared with other packages](#compared-with-other-packages) ·
[Compatibility](#compatibility) ·
[Versions](#versions)

## Quick start

Add the package. Your app also needs `firebase_core` and a Firebase project, as described in
the [Firebase documentation](https://firebase.google.com/docs/flutter/setup).

```sh
flutter pub add wonzy_firebase cloud_firestore firebase_core \
  dev:wonzy_firebase_generator dev:build_runner
```

Annotate a class. It can use `json_serializable` or `freezed` too:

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

Generate the collection, and use it:

```sh
dart run build_runner build
```

```dart
final fire = WonzyFire(FirebaseFirestore.instance);
```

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

The
[generator](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase_generator)
says which types a field can have, and how subcollections work.

## Without the generator

Describe a collection by hand. Any model works. The fields have no types then: what is
`c.memberCount` with the generator is `f['memberCount']` without it. The rest of this page is
written that way, and everything in it works with both.

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';
```

```dart
class Club {
  const Club({required this.name, this.id = '', this.members = 0});

  Club.fromDoc(FireDoc doc)
    : id = doc.id,
      name = doc.data['name']! as String,
      members = doc.data['members']! as int;

  final String id;
  final String name;
  final int members;

  Map<String, Object?> toMap() => {'name': name, 'members': members};
}

SoftDeleteCollectionRef<Club> clubsOf(WonzyFire fire) => SoftDeleteCollectionRef(
  fire,
  path: 'clubs',
  fromDoc: Club.fromDoc,
  toMap: (club) => club.toMap(),
);
```

```dart
final fire = WonzyFire(FirebaseFirestore.instance);
final clubs = clubsOf(fire);
```

```dart
final added = await clubs.add(const Club(name: 'Chess'));
if (added.isSuccess) print('Added.');

switch (await clubs.get(clubId)) {
  case FireSuccess(data: final club?):
    print(club.name);
  case FireSuccess():
    print('There is no such club.');
  case FireFailure(:final error):
    print('That did not work: ${error.code.name}');
}
```

`CollectionRef` is the same without soft delete. `createdAt` and `updatedAt` are written for
you: `MetaFields` renames them, and `times: FireTimes.none` leaves them out of a collection. A collection below a document names the ids in its path:
`path: 'clubs/{clubId}/posts', ids: {'clubId': clubId}`.

## Queries and pages

```dart
final query = clubs
    .where((f) => f['members'].isGreaterThan(10))
    .orderBy((f) => f['members'].descending());

final list = await query.getList();

final first = await query.getPage(limit: 20);
final next = first.dataOrNull?.next;
if (next != null) {
  final second = await query.getPage(limit: 20, after: next);
}
```

```dart
final subscription = query.watchList().listen((event) {
  switch (event) {
    case FireSuccess(:final data):
      showClubs(data);
    case FireFailure(:final error):
      showError(error);
  }
});
```

A list that hears about changes and grows page by page:

```dart
final pages = clubs.orderBy((f) => f['name'].ascending()).watchPages();
final subscription = pages.stream.listen((event) {
  if (event case FireSuccess(:final data)) showClubs(data.items);
});
await pages.loadMore(); // When the user has scrolled to the end.
```

A widget, with the query right in `build`. A rebuild with an equal query reads nothing again:

```dart
final widget = FireBuilder(
  query: clubs.orderBy((f) => f['name'].ascending()),
  builder: (context, clubs) => switch (clubs) {
    null => const Text('Loading'),
    FireSuccess(:final data) => Text('${data.length} clubs'),
    FireFailure(:final error) => Text(error.code.name),
  },
);
```

Conditions can be joined, counted and written to:

```dart
final popular = clubs.where(
  (f) => f['members'].isGreaterThan(20) | f['name'].isEqualTo('Chess'),
);

final count = await popular.count();
final members = await popular.sum((f) => f['members'].asNumber);
final result = await popular.updateAll((f) => [f['popular'].set(true)]);
```

A condition that compares also sorts by its field: a club without `members` is not in this result,
even if its name is Chess.

`collectionGroup()` finds the documents of every collection with one name, such as the posts
of all clubs.

## Writes

```dart
final result = await clubs.update(
  clubId,
  (f) => [f['name'].set('Chess club'), f['members'].increment(1)],
);

switch (result) {
  case FireSuccess(data: WriteReceipt(status: WriteStatus.confirmed)):
    print('Saved.');
  case FireSuccess(data: final receipt):
    print('Saved on this device. It is sent when the device is online.');
    final answer = await receipt.settled;
    if (!answer.isSuccess) print('The server did not accept it.');
  case FireFailure(:final error):
    print('That did not work: ${error.code.name}');
}
```

```dart
await clubs.softDelete(clubId, actorId: userId);
await clubs.restore(clubId);
final trash = await clubs.onlyDeleted().getList();
await clubs.hardDelete(clubId); // For good.
```

## Batches and transactions

```dart
await fire.runBatch((batch) {
  clubs.inBatch(batch)
    ..softDelete(oldId, actorId: userId)
    ..update(newId, (f) => [f['members'].set(1)]);
});

final result = await fire.runTransaction((transaction) async {
  final part = clubs.inTransaction(transaction);
  final club = await part.get(clubId);
  if (club == null) throw const TransactionAbort('There is no such club.');
  if (club.members >= 30) throw const TransactionAbort('The club is full.');
  part.update(clubId, (f) => [f['members'].set(club.members + 1)]);
  return club.members + 1;
});

final reason = result.errorOrNull?.reason; // What was given to TransactionAbort.
```

## Errors

Nothing throws, so look at every result: the analyzer warns about one that nobody uses. The
short examples here leave that out.

`FirestoreError.code` is an enum: `permissionDenied`, `notFound`, `unavailable`, `timeout`,
`parse` and others. The original error and its stack are in `cause` and `stackTrace`. To report
the unexpected ones:

```dart
final fire = WonzyFire(
  FirebaseFirestore.instance,
  config: FireConfig(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

| When | You get |
|---|---|
| A document does not exist | Success with `null` |
| The device is offline and the document is not in its cache | `unavailable` |
| The server does not answer in time, and the cache has the document | The document of the cache |
| A write is not confirmed in time | Success with `WriteStatus.queued` |
| The server rejects a queued write later | A failure in `WriteReceipt.settled` |
| One document of a list does not fit the model | `parse` with the path of the document |

Reads are repeated when the server is unavailable. Writes never are, because they could be
applied twice.

## Sign in

```dart
import 'package:wonzy_firebase/auth.dart';
```

```dart
final auth = WonzyAuth(FirebaseAuth.instance);
final result = await auth.signInWithEmail(email: email, password: password);
```

Email and password, Google, Apple, phone, guests, a second factor, linking, reauthentication and
deletion. Failures are typed, and do not tell whether an address has an account.
[Sign in](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/auth.md)
says what works on which platform.

`firebase_auth` comes with this package, also for an app that only uses Firestore.

## Files

```dart
import 'package:wonzy_firebase/storage.dart';
```

```dart
final storage = WonzyStorage(FirebaseStorage.instance);
final upload = storage.uploadBytes(path, bytes, contentType: 'image/jpeg');
final result = await upload.result;
```

Uploads show their progress and can be paused, resumed and cancelled. Also: download, URL,
metadata, lists in pages and deletion.
[Files](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/files.md)
has the limits for size and type, and who can read a URL.

`firebase_storage` comes with this package too.

## Functions

```dart
import 'package:wonzy_firebase/functions.dart';
```

```dart
final joinClub = functions.callable<String, int>(
  'joinClub',
  encode: (clubId) => {'clubId': clubId},
  decode: (answer) {
    final json = answer! as Map<String, Object?>;
    return (json['place']! as num).toInt();
  },
);

final result = await joinClub('chess');
```

Declare a callable function once, with types, and call it like a method.
[Functions](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/functions.md)
explains errors, time limits and what the plugin adds to an Android app.

`cloud_functions` comes with this package too.

## Remote Config

```dart
import 'package:wonzy_firebase/remote_config.dart';
```

```dart
final config = WonzyRemoteConfig(FirebaseRemoteConfig.instance);
```

```dart
const maxMembers = RemoteInt('max_members', defaultValue: 30);

final limit = config.value(maxMembers);
```

A parameter has its type and its default in one place, and a wrong value in the console gives the
default. [Remote Config](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/remote-config.md)
shows enums, JSON and live updates.

`firebase_remote_config` comes with this package too.

## Guides

Each call, setting and annotation, with an example and what it returns when it fails:

- [Set up](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/setup.md):
  every setting, the names of the fields, retries, the memory, the SDK below.
- [Models and collections](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/models.md):
  every annotation, a collection by hand, typed fields.
- [Queries](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/queries.md):
  one document, filters, sorting, pages, streams, a widget, sums.
- [Writes](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/writes.md):
  every change of a field, receipts, whole queries, batches, transactions.
- [Soft delete](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/soft-delete.md):
  what is written, the trash, documents from before.
- [Offline writes](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/offline-writes.md):
  what to tell the user, and when.
- [What it costs](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/cost.md):
  the reads of every call, and how to have fewer.
- [Errors](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.md):
  every code, missing indexes, documents that do not fit.
- [Testing](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/testing.md):
  a Firestore in memory, calls that fail, a device that is offline.
- [Sign in](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/auth.md):
  every way to sign in, its platforms, and how to delete an account.
- [Files](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/files.md):
  uploads, limits, URLs, lists.
- [Functions](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/functions.md):
  typed calls, errors of your own, time limits, App Check.
- [Remote Config](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/remote-config.md):
  typed parameters, when new values arrive, live updates.
- [App Check](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/app-check.md):
  setup, debug tokens, and what a rejected call looks like.
- [Crashlytics](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/crashlytics.md):
  report unexpected errors without data of your users.
- [From `cloud_firestore`](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/migrate-from-cloud-firestore.md)
  and [from `cloud_firestore_odm`](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/migrate-from-odm.md):
  move an app that you have.

## Limits

- Soft delete is a convention of your app. Firestore does not know it: your Security Rules
  have to enforce it, and other clients have to respect it.
- A query that sorts a collection with soft delete needs an index, because it has a filter and
  an order. The error message has a link that creates it.
- A query does not find documents without the field `isDeleted`, such as those that were
  written before you used this package. Reading them by id works.
- A queued write is lost when the app ends before it is sent and the SDK has no persistence.
  That is the default on the web.
- After a timeout, a transaction may still be applied.
- Firestore features that are not wrapped yet are available through `nativeQuery`,
  `nativeReference` and `nativeFirestore`.

## Compared with other packages

Checked in January 2027. The
[full table](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/docs/feature-matrix.md)
has more packages, and what they do better.

| | wonzy_firebase | `cloud_firestore` | `firestore_odm` |
|---|---|---|---|
| Failures | Typed results | Exceptions | Exceptions |
| Soft delete | Yes | No | No |
| Tells queued from confirmed writes | Yes | No | No |
| Works without code generation | Yes | Yes | No |
| Typed field names | Yes, with the generator | No | Yes |
| Aggregates, OR filters | Yes | Yes | Yes |
| Live list that grows page by page | Yes | No | No |
| Tells how many documents a call reads | Yes | No | No |

## Compatibility

| | Supported |
|---|---|
| Flutter | 3.38.1 or later |
| Dart | 3.10 or later |
| `cloud_firestore` | 6.10.0 up to, not including, 8.0.0 |
| `firebase_auth` | 6.6.1 up to, not including, 8.0.0 |
| `firebase_storage` | 13.6.0 up to, not including, 15.0.0 |
| `cloud_functions` | 6.5.0 up to, not including, 8.0.0 |
| `firebase_remote_config` | 6.7.0 up to, not including, 8.0.0 |
| `wonzy_firebase_generator` | The same minor version as `wonzy_firebase` |

Recent versions of `cloud_firestore` need a newer Flutter than this. Pub picks the newest one
that fits your SDK.

The tests run against the Firestore emulator on macOS. Other platforms use the same Dart code,
but are not tested automatically yet. Signing in and files are tested without
Firebase only.

## Versions

The package follows [semantic versioning](https://semver.org). 0.8 is what 1.0.0 will be, unless
the first apps in production show that something has to change. From 1.0.0 on, a minor version can
add

- values to an enum and cases to a sealed class whose comment says so: end a `switch` over them
  with `_`,
- members to `WonzyFire`, to the fields of a collection and to the interfaces. When a name in your
  models is taken by then, the generator says so.

What is marked `@experimental` can change in a minor version.

## Türkçe

Flutter için Cloud Firestore: exception yerine tipli sonuçlar, soft delete, sayfalama ve kuyruktaki yazmayı
onaylanmış yazmadan ayıran bir API. Auth, Storage, Functions ve Remote Config de pakette. Koleksiyonlar
sınıflarınızdan üretilir ya da elle yazılır. Bu erken bir sürüm: API 1.0'dan önce değişebilir.

Bu bölüm kısa bir özet. **[Türkçe sayfanın tamamı](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md)**
sorguları, yazmaları, hataları, sınırları ve bütün rehberleri anlatıyor.

Paketi ekleyin. Uygulamanızın ayrıca bir
[Firebase projesine](https://firebase.google.com/docs/flutter/setup) ihtiyacı var:

```sh
flutter pub add wonzy_firebase cloud_firestore firebase_core \
  dev:wonzy_firebase_generator dev:build_runner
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

Koleksiyonu üretin:

```sh
dart run build_runner build
```

Ve kullanın:

```dart
final fire = WonzyFire(FirebaseFirestore.instance);
```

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

Beklenen hatalarda hiçbir çağrı exception fırlatmaz: her sonuç ya `FireSuccess` ya da kodu olan bir
`FireFailure`'dır.

## License

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Not affiliated
with or endorsed by Google.
