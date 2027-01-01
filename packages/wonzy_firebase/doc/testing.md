# Testing

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/testing.tr.md)

`FakeFirestore` is a Firestore in memory. Code that uses your collections runs with it as it
does in the app: no Firebase project, no emulator, no device.

```dart
import 'package:wonzy_firebase/testing.dart';
```

The examples use `clubs`, the `SoftDeleteCollectionRef<Club>` of the
[README](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.md#quick-start).
Collections that were generated work in the same way.

## Write a test

Give it to `WonzyFire` in the place of `FirebaseFirestore.instance`:

```dart
test('a new club is at the top of the list', () async {
  final fire = WonzyFire(FakeFirestore());
  final clubs = clubsOf(fire);
  await clubs.set('a', const Club(name: 'Chess', members: 3));
  await clubs.set('b', const Club(name: 'Go', members: 20));

  final result = await clubs
      .orderBy((f) => f['members'].descending())
      .getList();

  expect(result.dataOrNull?.map((club) => club.name), ['Go', 'Chess']);
});
```

Use a new one for every test, so that tests do not see each other's documents.

A server time is the time of the device. Pass a clock when a test depends on it:

```dart
final db = FakeFirestore(clock: () => DateTime.utc(2027));
```

## Make a call fail

`onRequest` is asked before every call that reaches the server. It returns the code with which
the call fails, or `null`:

```dart
db.onRequest = (request) => request.kind == FakeRequestKind.update
    ? FirestoreErrorCode.permissionDenied
    : null;

final result = await clubs.update('a', (f) => [f['name'].set('Go')]);

expect(result.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
```

`request` also has the path and, for a write, the whole document as it would be afterwards.

Choose a code that is final, such as `permissionDenied`, to see a write fail. With one that can
pass, such as `unavailable`, the SDK keeps the write and tries again. So does the fake: the result
is a queued write. It is sent with the next write, or by `enableNetwork()`. A read with
`unavailable` uses the cache, as it does offline.

The call waits when you return a future. So you can look at the screen while it loads, and a
future that never completes is a server that does not answer.

## Go offline

```dart
await db.disableNetwork();
final receipt = (await clubs.set('a', club)).dataOrNull!;
expect(receipt.status, WriteStatus.queued);

await db.enableNetwork();
expect((await receipt.settled).isSuccess, isTrue);
```

Offline, reads know what the device has read or written before. Everything else is
`unavailable`.

The first write waits for `FireConfig.writeTimeout`, which is 5 seconds. Make it shorter in a
test, for example `FireConfig(writeTimeout: Duration(milliseconds: 1))`.

## Test a widget

```dart
testWidgets('the screen hears about a new club', (tester) async {
  final clubs = clubsOf(WonzyFire(FakeFirestore()));
  await tester.pumpWidget(ClubNames(clubs));
  await tester.pumpAndSettle();
  expect(find.text('Chess'), findsNothing);

  await clubs.set('a', const Club(name: 'Chess', members: 3));
  await tester.pumpAndSettle();
  expect(find.text('Chess'), findsOneWidget);
});
```

## What it cannot tell you

- Whether your Security Rules are right. Test them with the
  [emulator](https://firebase.google.com/docs/rules/unit-tests).
- Whether an index is missing. Only a real project says so, with a link that creates it.
- Whether a document is too large (1 MB), or a field has a name that Firestore reserves, such as
  `__name__`.
- Whether a `DocumentReference` works in `arrayUnion`, `arrayRemove`, or a filter that is joined
  with `&` or `|`. There the SDK only takes its own references, so the fake fails with `unknown`.
  Everywhere else a reference works.
- Which code a query fails with when Firestore does not allow its filters together. Here it is
  always `invalidArgument`. The SDK and the server also use `failedPrecondition` and `unknown`.
- What the SDK of one platform does differently from the others.

To keep the fake honest, more than 30 tests of this package run twice: with it, and with the SDK on
macOS and the emulator. They cover values, filters, pages, streams, transactions, rejected calls and
the time offline. What only the fake is tested for comes from the documentation and the source of
the SDK.
