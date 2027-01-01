import 'package:firebase_core/firebase_core.dart';
import 'support.dart';
import 'support.dart' as support;

/// Gives up soon, because nobody answers without a network.
WonzyFire newFire(
  FirebaseFirestore db, {
  Duration readTimeout = const Duration(seconds: 5),
}) => support.newFire(
  db,
  readTimeout: readTimeout,
  writeTimeout: const Duration(seconds: 2),
);

/// Turns the network off for [body] and always on again.
Future<void> _offline(
  FirebaseFirestore db,
  Future<void> Function() body,
) async {
  await db.disableNetwork();
  try {
    await body();
  } finally {
    await db.enableNetwork();
  }
}

void testOffline(FirebaseFirestore Function() db) {
  test('reads use the cache, and never call the unknown missing', () async {
    final things = newCollection(newFire(db()));
    (await things.set('a', {'n': 1})).okay;
    (await things.get('a')).okay;
    final empty = newCollection(newFire(db()));

    await _offline(db(), () async {
      expect((await things.get('a')).okay!['n'], 1);
      expect((await things.getList()).ids, ['a']);
      final page = (await things.getPage()).okay;
      expect(page.isFromCache, isTrue);
      expect(page.hasMore, isTrue);

      for (final result in [
        await things.get('unknown'),
        await empty.getList(),
        await empty.getPage(),
        await things.getPage(after: page.next),
        await things.watch('unknown').first,
        await empty.watchList().first,
      ]) {
        expect(
          result.errorOrNull?.code,
          FirestoreErrorCode.unavailable,
          reason: '$result',
        );
      }
    });
  });

  test('a write is queued, visible at once, and confirmed later', () async {
    final fire = newFire(db());
    final things = newCollection(fire);
    late WriteReceipt added;
    late String id;

    await _offline(db(), () async {
      final receipt = (await things.add({'n': 1})).okay;
      added = receipt;
      id = receipt.id;
      expect(receipt.status, WriteStatus.queued);

      final pending = (await things.get(id)).okay!;
      expect(pending['n'], 1);
      // The server has not set the time yet. This is an estimate.
      expect(pending['createdAt'], isA<DateTime>());
      expect((await things.getList()).okay.single['createdAt'], isNotNull);

      final batch = await fire.runBatch(
        (batch) => things.inBatch(batch).set('b', {'n': 2}),
      );
      expect(batch.okay.status, WriteStatus.queued);
    });

    (await added.settled).okay;
    expect((await things.get(id)).okay!['n'], 1);
    expect((await things.getList()).okay, hasLength(2));
  });

  test('a queued write that the Rules reject is undone and reported', () async {
    final short = newCollection(newFire(db()), rules: 'short');
    (await short.set('a', {'name': 'short'})).okay;
    late WriteReceipt receipt;

    await _offline(db(), () async {
      receipt = (await short.update(
        'a',
        (f) => [f['name'].set('much too long')],
      )).okay;
      expect(receipt.status, WriteStatus.queued);
      expect((await short.get('a')).okay!['name'], 'much too long');
    });

    final settled = await receipt.settled;
    expect(settled.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
    expect((await short.get('a')).okay!['name'], 'short');
  });

  test('a queued update of a missing document is reported', () async {
    final things = newCollection(newFire(db()));
    late WriteReceipt receipt;

    await _offline(db(), () async {
      receipt = (await things.update('a', (f) => [f['n'].set(1)])).okay;
    });

    final settled = await receipt.settled;
    expect(settled.errorOrNull?.code, FirestoreErrorCode.notFound);
  });

  // disableNetwork is not enough here: the SDK of Apple platforms still sends
  // transactions after it.
  test('a transaction fails when there is no server', () async {
    final app = await Firebase.initializeApp(
      name: 'nowhere',
      options: Firebase.app().options,
    );
    addTearDown(app.delete);
    final nowhere = FirebaseFirestore.instanceFor(app: app)
      ..useFirestoreEmulator('localhost', 1);
    final fire = newFire(nowhere);
    final things = newCollection(fire);

    final result = await fire.runTransaction((transaction) async {
      await things.inTransaction(transaction).get('a');
    });

    expect(
      result.errorOrNull?.code,
      anyOf(FirestoreErrorCode.unavailable, FirestoreErrorCode.timeout),
    );
  });

  test('a stream learns later that the list is really empty', () async {
    final things = newCollection(newFire(db()));
    final heard = <Object?>[];

    await _offline(db(), () async {
      final subscription = things.watchList().listen(
        (event) => heard.add(event.errorOrNull?.code ?? event.ids),
      );
      addTearDown(subscription.cancel);
      await until(() => heard.isNotEmpty);
    });
    await until(() => heard.length == 2);

    expect(heard, [FirestoreErrorCode.unavailable, isEmpty]);
  });

  test('a list that becomes empty offline is an empty list', () async {
    final things = newCollection(newFire(db()));
    (await things.set('a', {'n': 1})).okay;
    final heard = <Object?>[];
    final subscription = things.watchList().listen(
      (event) => heard.add(event.errorOrNull?.code ?? event.ids),
    );
    addTearDown(subscription.cancel);
    await until(() => heard.isNotEmpty);

    await _offline(db(), () async {
      (await things.softDelete('a', actorId: 'user')).okay;
      await until(() => heard.length == 2);
    });

    expect(heard, [
      ['a'],
      isEmpty,
    ]);
  });
}
