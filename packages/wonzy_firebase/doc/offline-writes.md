# Offline writes

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/offline-writes.tr.md)

Firestore keeps writes on the device and sends them when it can. A write that waits is not an
error, and it is not saved on the server either. This package tells you which one it is.

The examples use `clubs`, the `SoftDeleteCollectionRef<Club>` of the
[README](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.md#quick-start).

## Three outcomes

```dart
switch (await clubs.update(clubId, (f) => [f['name'].set('Go')])) {
  case FireSuccess(data: WriteReceipt(status: WriteStatus.confirmed)):
    print('Saved.');
  case FireSuccess():
    print('Saved on this device. It is sent when the device is online.');
  case FireFailure(:final error):
    print('That did not work: ${error.code.name}');
}
```

The call waits for the server as long as `FireConfig.writeTimeout` says, 5 seconds unless you
change it. Without an answer by then, the write is `queued`. So no write blocks your app, and
none returns `timeout`.

Your app sees a queued write at once: `get`, queries and streams of this device include it.

## When the server says no later

A queued write can still be rejected, for example by your Security Rules. Firestore then undoes
it on the device. `settled` tells you:

```dart
final saved = await clubs.add(const Club(name: 'Chess'));
if (saved case FireSuccess(data: final receipt)) {
  unawaited(
    receipt.settled.then((answer) {
      if (!answer.isSuccess) showError('The club could not be saved.');
    }),
  );
}
```

`settled` has no time limit: offline it waits until the device is online again. Do not keep a
screen waiting for it. When the app is closed first, nobody hears the answer, but the write is
still sent the next time the app runs, if the SDK keeps its data on the device.

| Platform | Keeps queued writes when the app is closed |
|---|---|
| Android, iOS, macOS | Yes, unless you turn persistence off |
| Web | No, unless you turn persistence on |

## What is different offline

| Call | Offline |
|---|---|
| `add`, `set`, `update`, `softDelete`, `restore`, `hardDelete` | `queued` |
| `update`, `softDelete`, `restore` of a missing document | `queued`, later `notFound` in `settled` |
| `runBatch` | `queued` as a whole |
| `updateAll` and the other writes to a query | Fail: the documents have to be found first |
| `runTransaction` | Fails: it needs the newest documents |

To add up, prefer `increment` to a transaction. It works offline and loses no change:

```dart
await clubs.update(clubId, (f) => [f['members'].increment(1)]);
```

## Reads

A read asks the server and falls back to what the device knows. `ReadPolicy` changes that:

```dart
final now = await clubs.getList(policy: ReadPolicy.cacheFirst);
```

| Policy | Asks | Costs |
|---|---|---|
| `serverFirst`, the default | The server, then the cache | Reads |
| `serverOnly` | The server | Reads |
| `cacheFirst` | The cache, then the server when it knows nothing | Often nothing |
| `cacheOnly` | The cache | Nothing |

"Not in the cache" is never reported as "does not exist". It is `unavailable`, so you do not
tell a user that their document is gone when the device is only offline.

A stream starts with what the device knows, and goes on with what the server sends. A page or
a live list says in `isFromCache` where it comes from.
