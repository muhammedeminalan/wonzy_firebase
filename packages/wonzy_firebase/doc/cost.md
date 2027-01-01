# What it costs

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/cost.tr.md)

Firestore bills every document that is read, written or deleted. Reads are where apps waste
money, mostly without knowing it.

The examples use `clubs`, the `SoftDeleteCollectionRef<Club>` of the
[README](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.md#quick-start).
For prices see [Firestore pricing](https://firebase.google.com/docs/firestore/pricing).

## Count your reads first

An observer hears about every call of the SDK:

```dart
var reads = 0;
final fire = WonzyFire(
  firestore,
  config: FireConfig(
    observer: (call) {
      reads += call.reads;
      // Such as: FireCall(getList, clubs, 84 ms, 20 documents, 20 reads)
      print(call);
    },
  ),
);
```

Open a screen, look at the number, go back and open it again. A list that is read twice, or a
stream that starts again with every build, shows at once. A `FireCall` has no ids and no values,
so you can send it to your analytics.

`reads` is an estimate. The bill is what counts.

## Every call

| Call | Reads |
|---|---|
| `get` | 1, also when the document does not exist |
| `getList` | 1 for each document, and at least 1 |
| `getPage` | As `getList`, and 1 more to know whether there is another page |
| `count`, `sum`, `average` | 1 for every 1000 documents that match |
| `watch`, `watchList`, `FireBuilder` | 1 for each document at the start, and 1 for each change |
| `watchPages` | As `watchList`, and `loadMore` reads the earlier pages again |
| `updateAll`, `softDeleteAll`, `restoreAll`, `hardDeleteAll` | 1 for each document, and a write or a delete |
| `update`, `set`, `softDelete` and other single writes | 0 |
| `runTransaction` | 1 for each `get`, again when it is repeated |

An answer of the local cache is free. Equal reads at the same time are one read, and so are equal
streams on Android and Apple platforms. A query that compares two or more fields also pays for
the [index entries](https://firebase.google.com/docs/firestore/pricing) it looks at.

## Read less

**Load pages, not lists.** A `getList` without a limit costs more with every new document.

```dart
final page = await clubs.getPage(limit: 20);
```

`PageProbe.optimistic` in `FireConfig` saves the one more read of each page. Then the last page
can be empty.

**Count on the server.** This is one read for up to 1000 clubs, and not one for each:

```dart
final big = await clubs.where((f) => f['members'].isGreaterThan(100)).count();
```

**Keep documents in memory** that many screens read, such as the profile of a user:

```dart
final cached = SoftDeleteCollectionRef<Club>(
  fire,
  path: 'clubs',
  fromDoc: Club.fromDoc,
  toMap: (club) => club.toMap(),
  cache: const FireCache(ttl: Duration(minutes: 10)),
);
```

Within ten minutes, a second `get` of a club is free. A write of this device removes it from
memory. A change of another device is not seen until then.

**Show what the device has** when a list does not change much:

```dart
final list = await clubs.getList(policy: ReadPolicy.cacheFirst);
```

**Listen once.** A stream that stops and starts again can pay for all its documents again. With
`FireBuilder`, a rebuild with an equal query goes on listening. With a `StreamBuilder`, make the
stream in `initState`, and not in `build`.

**Use pages for a long live list with care.** Five pages of 20 with `watchPages` cost
20 + 40 + 60 + 80 + 100 = 300 reads, and with `getPage` 100. Live data for the first page and
`getPage` for the rest is often enough.
