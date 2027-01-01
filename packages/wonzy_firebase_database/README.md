# wonzy_firebase_database

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_database/README.tr.md)

Firebase Realtime Database for Flutter with typed results, pages and writes that know about being
offline. No exceptions to catch.

```dart
final result = await messages.push(const Message(author: 'Ada', text: 'Hi'));
```

- **Typed results.** Every call returns a success or a failure with a code to switch on. A child
  that does not fit the model is a failure with its path, not a crash.
- **Honest offline behaviour.** The future of a write in the SDK does not complete while the
  device is offline. Here it comes back after a few seconds, and says that the write is queued.
- **Errors that mean what they say.** On iOS and macOS the SDK calls a read without a network
  "permission denied". Here it is `unavailable`.
- **Pages** in both directions, that do not lose or repeat children with equal values.
- **Nothing that stops the app.** A field with a `.` in its name, or a wrong bound, stops an iOS
  app inside of the SDK. Here it is a failure, and nothing is sent.

This is an early version: the API can change before 1.0. It is a companion of
[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase),
which is for Cloud Firestore, and does not need it.

**On this page:**
[Firestore or Realtime Database?](#firestore-or-realtime-database) ·
[Quick start](#quick-start) ·
[Every call](#every-call) ·
[Streams](#streams) ·
[Writes](#writes) ·
[Queries and pages](#queries-and-pages) ·
[Presence](#presence) ·
[Errors](#errors) ·
[Settings](#settings) ·
[Limits](#limits) ·
[Compatibility](#compatibility)

## Firestore or Realtime Database?

For most new apps, take [Cloud Firestore](https://firebase.google.com/docs/database/rtdb-vs-firestore).
It can filter by several fields, sort in both directions, read a document without everything
below it, and grow without limits that you have to plan for.

Take the Realtime Database for:

- **Presence.** The server can write something when a device disconnects. Firestore cannot.
- **Small values that change all the time**, such as a cursor, a position or a game. You pay for
  the bytes and not for each read and write.

Many apps use both: Firestore for the data, and this for who is online.

## Quick start

Add the package. Your app also needs a Firebase project with a Realtime Database, as described in
the [Firebase documentation](https://firebase.google.com/docs/database/flutter/start).

```sh
flutter pub add wonzy_firebase_database firebase_database firebase_core
```

Say where a list is, and how a child becomes a model and back:

```dart
import 'package:firebase_database/firebase_database.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';
```

```dart
final db = WonzyDatabase(FirebaseDatabase.instance);

final messages = DatabaseListRef<Message>(
  db,
  path: 'rooms/{roomId}/messages',
  keys: {'roomId': roomId},
  fromNode: (node) => Message(
    author: node.fields['author']! as String,
    text: node.fields['text']! as String,
  ),
  toValue: (message) => {
    'author': message.author,
    'text': message.text,
    'sentAt': ServerValue.timestamp,
  },
);
```

Then read and write:

```dart
switch (await messages.getPage(isDescending: true)) {
  case FireSuccess(:final data):
    print('${data.items.length} messages, more: ${data.hasMore}');
  case FireFailure(:final error):
    print('That did not work: ${error.code}');
}
```

A single place, such as a counter or a setting, is a `DatabaseValueRef`. `messages.child(key)`
returns one too. Like `keys` above, it throws an `ArgumentError` for something that cannot be a
key. Ask `isDatabaseKey(key)` first when the key comes from a link or a user.

```dart
final topic = DatabaseValueRef<String>(
  db,
  path: 'rooms/{roomId}/topic',
  keys: {'roomId': roomId},
  fromNode: (node) => node.value as String,
  toValue: (topic) => topic,
);
```

`fromNode` gets a `DatabaseNode`: the `key`, the `path`, the `value`, and `fields`, the children of a
map by their name. What `fromNode` throws becomes a failure with `parse` and the path. `toValue`
returns what is stored: a `bool`, a number, a text, or a list or map of them. What it throws becomes
`invalidArgument`, and nothing is sent. Under [Limits](#limits) is what the database changes on the
way.

## Every call

| On a `DatabaseListRef` | Returns | |
|---|---|---|
| `getList()` | `List<T>` | All children, or those of a [query](#queries-and-pages) |
| `getPage(...)` | `PageResult<T>` | `limit` of them, `after` a page, forwards or backwards |
| `watchList()` | A stream of `List<T>` | Now and after every change |
| `push(value)` | `PushReceipt` | Adds a child, with its `key` |
| `newKey()` | `String` | A key for a child that you write later. Works offline |
| `child(key)` | `DatabaseValueRef<T>` | One child |

| On a `DatabaseValueRef` | Returns | |
|---|---|---|
| `get()` | `T?` | The value, or `null` when there is none |
| `watch()` | A stream of `T?` | Now and after every change |
| `set(value)` | `DatabaseReceipt` | Replaces everything at this place |
| `update(changes)` | `DatabaseReceipt` | Changes single fields. `null` removes one |
| `remove()` | `DatabaseReceipt` | Removes everything at this place. Also succeeds when there is nothing |
| `runTransaction(change)` | `T?` | What is stored afterwards |
| `setOnDisconnect(value)`, `removeOnDisconnect()`, `cancelOnDisconnect()` | `DatabaseReceipt` | See [Presence](#presence) |

The calls return it in a `DatabaseResult`, short for `FireResult<T, DatabaseError>`, and the streams
send one for each event. Only `newKey()` and `child(key)` return their value directly. A reference
also has its `path`, and the one of a child its `key`. On the `WonzyDatabase` there are `update` for
several places, and `watchConnection`, a stream of `bool` that usually begins with `false`. Every
object has the one of the SDK: `nativeDatabase`, `nativeReference`, `nativeQuery`. Their calls throw.

## Streams

`watch` and `watchList` send the data now and after every change. An error is an event, not an
error of the stream, so a `StreamBuilder` has one thing to look at:

```dart
StreamBuilder(
  stream: newest,
  builder: (context, snapshot) => switch (snapshot.data) {
    null => const Text('Loading'),
    FireFailure(:final error) => Text('Problem: ${error.code.name}'),
    FireSuccess(:final data) => Text('${data.length} messages'),
  },
)
```

Create the stream once, for example in `initState`, and not in `build`.

Without a connection and without data, the SDK says nothing. So after `readTimeout` there is one
failure, `unavailable` offline and `timeout` otherwise, and the data follows when the device is
online. The stream also goes on after a child that does not fit the model. When the Rules reject it,
it ends after the failure: listen again when the user has the permission.

## Writes

```dart
final written = await messages.push(message);
switch (written) {
  case FireSuccess(data: PushReceipt(isConfirmed: true)):
    print('Saved.');
  case FireSuccess(:final data):
    print('Queued as ${data.key}. It is sent when you are online.');
    final settled = await data.settled;
    print(settled.isSuccess ? 'Saved now.' : 'Rejected after all.');
  case FireFailure(:final error):
    print('Not written: ${error.code}');
}
```

A queued write shows up in the streams of this device at once. **It is kept in memory: when the
app is closed before it is sent, it is lost.** On Android, iOS and macOS the SDK keeps the queue
on the device when you ask for it, before anything else:

```dart
FirebaseDatabase.instance.setPersistenceEnabled(true);
```

Do not call it on the web: it throws there.

A `DatabaseReceipt` has `isConfirmed`, which is `true` when the server has the write, and `settled`,
its last answer. Do not wait for `settled` with a screen: it takes until the device is online.

```dart
final child = messages.child(messageKey);
await child.update({'text': 'Hello', 'likes': ServerValue.increment(1)});
await child.remove();
```

`set` replaces, `update` changes single fields, and `remove` removes. `db.update` writes to
several places at once, all of it or nothing:

```dart
final key = messages.newKey();
final result = await db.update({
  messages.child(key).path: {'author': 'Ada', 'text': 'Hi'},
  'rooms/$roomId/lastText': 'Hi',
  'drafts/ada/$roomId': null,
});
```

To change a value that others change too, use `ServerValue.increment` in an `update`, or a
transaction:

```dart
final taken = await seats.runTransaction((free) {
  if (free == null || free == 0) throw const DatabaseAbort('sold out');
  return free - 1;
});
```

The SDK often runs it with `null` first, before it knows the value. An abort for `null` therefore
asks the server before it counts.

## Queries and pages

The server sorts by one thing: a field, the key, or the value itself.

```dart
final adults = messages.orderByChild('age', startAt: 18, limitToLast: 50);
final recent = messages.orderByKey(limitToLast: 50);
final best = scores.orderByValue(startAt: 100);
```

Each of them is a `DatabaseQuery`, with `getList`, `watchList` and `getPage`. They take:

| Parameter | The list |
|---|---|
| `startAt`, `startAfter` | Starts with this value, or right after it |
| `endAt`, `endBefore` | Ends with this value, or right before it |
| `equalTo` | Only this value. Not for `orderByKey`: use `child(key)` |
| `limitToFirst`, `limitToLast` | At most so many, from the start or from the end. Not together with `getPage` |

```dart
final chess = clubs.orderByChild('kind', equalTo: 'chess', limitToFirst: 10);
final inTown = clubs.orderByChild('address/city', equalTo: 'Ankara');
```

A query has one start, one end and one limit. `startAt` with `startAfter`, `equalTo` with another
bound and two limits fail with `invalidArgument`, and so does a bound that is not a `bool`, a number
or a text. A bound that is `null` is no bound: `equalTo: null` returns all children. For those without
the field use `endBefore: false`. Without an order, a list is sorted by key, which for `push` is the
order in which the devices made the keys.

The [order](https://firebase.google.com/docs/database/flutter/lists-of-data#data-order) is: no
value, `false`, `true`, numbers, texts, and maps last. Equal values are sorted by key. There is no
descending order, but pages can go backwards:

```dart
final first = await messages.getPage(limit: 20, isDescending: true);
final second = await messages.getPage(
  limit: 20,
  isDescending: true,
  after: first.dataOrNull?.next,
);
```

For a chat, sort by the time of the server and not by key. The key of a message that waited in the
queue of a device is older than messages that others have loaded already. By key it would be stored
between those, and nobody would see it before the next start. So:

1. Store `ServerValue.timestamp` in a field such as `sentAt`. The server fills it in when the
   message arrives.
2. Load pages of `orderByChild('sentAt')` backwards.
3. Watch `orderByChild('sentAt', startAt: …)` from the time of the newest message that you have.
   That one comes again, so leave out the keys that you know.

The [example](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase_database/example)
does this.

A query by a field or a value needs an index in the
[Rules](https://firebase.google.com/docs/database/security/indexing-data). Without it a read
fails, and a stream downloads the whole list:

```json
"messages": { ".indexOn": ["age", ".value"] }
```

## Presence

The server writes the value when the device disconnects, also when the app is stopped or the
network breaks. It does so once, so give the order again after every connection, and before you
say "online":

```dart
final subscription = db.watchConnection().listen((isConnected) async {
  if (!isConnected) return;
  final order = await presence.setOnDisconnect('offline');
  if (order.isSuccess) unawaited(presence.set('online'));
});
```

`removeOnDisconnect` removes the value instead. `cancelOnDisconnect` takes back the orders for this
place and everything below it, for example when the user signs out. Stop listening first, or the next
connection says "online" again:

```dart
await subscription.cancel();
await presence.cancelOnDisconnect();
await presence.remove();
```

The server notices a broken network after a minute or so. An order is queued like a write, and
`settled` of its receipt says later when the Rules rejected it. On Android the plugin does not wait
for the server: there the receipt of an order is always confirmed, also offline and when the Rules
rejected it.

## Errors

| Code | What happened |
|---|---|
| `permissionDenied` | The Rules rejected it. On iOS and macOS also a read without an index |
| `unauthenticated` | The token of the user is not valid any more |
| `unavailable` | Offline, and the device does not have the data. For a transaction it is `timeout` |
| `timeout` | No answer in time. A transaction may still be applied |
| `disconnected` | The connection broke during a transaction, which may have been applied |
| `aborted` | A transaction lost against other writes, also one of this app |
| `cancelled` | `purgeOutstandingWrites` dropped the write |
| `indexNotDefined` | A read needs `.indexOn` in the Rules |
| `invalidArgument` | A wrong key, value or query. Nothing was sent |
| `parse` | A child does not fit the model. `error.path` says which one |
| `abortedByCaller` | The transaction threw a `DatabaseAbort`. See `error.reason` |
| `unknown` | Anything else. See `error.cause` |

`error.isUnexpected` is `true` for the ones that are usually a bug: `indexNotDefined`,
`invalidArgument`, `parse` and `unknown`. On iOS and macOS a missing index is not among them, because
it is `permissionDenied`. Send them to your crash reports:

```dart
final db = WonzyDatabase(
  FirebaseDatabase.instance,
  config: DatabaseConfig(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

A `DatabaseError` has the `code`, a value of `DatabaseErrorCode`, the `path` when it is known, the
`reason` of a `DatabaseAbort`, and for your logs `message`, `cause` and `stackTrace`.

## Settings

| Setting of `DatabaseConfig` | Default | What it does |
|---|---|---|
| `readTimeout` | 10 seconds | How long a read or a transaction waits. A stream with nothing to show says so once after it, and goes on |
| `writeTimeout` | 5 seconds | How long a write waits for the server. After it, the write is queued, which is a success |
| `pageSize` | 20 | The children of a page without a `limit` |
| `onUnexpectedError` | Nothing | Hears of every error with `isUnexpected` |

A number that cannot work throws an `ArgumentError`.

## Limits

- **With `setPersistenceEnabled(true)` a read can be old, and nothing says so.** The SDK returns
  what is on the device, which can be a part of a list, without a network, **and also when the
  Rules reject the read**. Android does it too when the server needs more than three seconds.
  `isFromCache` of a page says only that there was no connection. A stream ends with the rejection.
- **What you write is not always what you read.** `null` and empty lists and maps are not stored,
  and a map with small whole numbers as keys comes back as a list, which `node.fields` takes care
  of.
- **A number without decimals is an `int`.** `5.0` comes back as `5`, on every platform and up to
  2^53. Read a number that can have decimals with `(value as num).toDouble()`, and never with
  `value as double`.
- **A read downloads everything below its path.** Keep what you do not need together in different
  places.
- **No page starts after a child that is sorted by a map.** Sort by a field that
  holds no map and no list.
- **On Windows** the SDK treats `startAfter` and `endBefore` as `startAt` and `endAt`. The children
  that are too many are left out here, but they count for a limit. So a list or a page can have
  fewer children than its limit. `next` is right all the same.
- **Not here:** events for single children, `keepSynced` and priorities. The SDK is one step away,
  with `nativeDatabase`, `nativeReference` and `nativeQuery`, and has all of its faults there.

The tests run against the Realtime Database emulator on macOS. What is special about Android, the
web and Windows comes from the source of the SDKs, and is tested with stubs only.

## Compatibility

Flutter 3.38.1 and later, `firebase_database` 12.5.0 up to 13.x, `firebase_core` 4.14.0 up to 5.x.

## Türkçe

Flutter için Firebase Realtime Database: tipli sonuçlar, iki yönde sayfalama ve kuyruktaki yazmayı onaylanmış
yazmadan ayıran bir API. Yakalamanız gereken exception yok. Bu erken bir sürüm: API 1.0'dan önce değişebilir.

**Kuyruktaki bir yazma bellekte tutulur: uygulama yazma gönderilmeden kapanırsa kaybolur.**

Bu bölüm kısa bir özet.
**[Türkçe sayfanın tamamı](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_database/README.tr.md)**
stream'leri, yazmaları, sorguları, presence'ı, hataları ve sınırları anlatıyor.

Paketi ekleyin. Uygulamanızın ayrıca
[Realtime Database'i olan bir Firebase projesine](https://firebase.google.com/docs/database/flutter/start)
ihtiyacı var:

```sh
flutter pub add wonzy_firebase_database firebase_database firebase_core
```

Bir listenin nerede olduğunu ve bir child'ın (alt düğüm) nasıl modele dönüştüğünü söyleyin:

```dart
import 'package:firebase_database/firebase_database.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';
```

```dart
final db = WonzyDatabase(FirebaseDatabase.instance);

final messages = DatabaseListRef<Message>(
  db,
  path: 'rooms/{roomId}/messages',
  keys: {'roomId': roomId},
  fromNode: (node) => Message(
    author: node.fields['author']! as String,
    text: node.fields['text']! as String,
  ),
  toValue: (message) => {
    'author': message.author,
    'text': message.text,
    'sentAt': ServerValue.timestamp,
  },
);
```

Sonra okuyun ve yazın:

```dart
switch (await messages.getPage(isDescending: true)) {
  case FireSuccess(:final data):
    print('${data.items.length} messages, more: ${data.hasMore}');
  case FireFailure(:final error):
    print('That did not work: ${error.code}');
}
```

## License

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Not affiliated with or
endorsed by Google.
