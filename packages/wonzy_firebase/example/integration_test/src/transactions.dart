import 'support.dart';

enum _Refusal { full }

void testTransactions(FirebaseFirestore Function() db) {
  test('a batch of 500 writes with server times', () async {
    final fire = newFire(db(), writeTimeout: slowWrite);
    final things = newCollection(fire);

    final result = await fire.runBatch((batch) {
      for (var i = 0; i < 500; i++) {
        things.inBatch(batch).set('d$i', {'n': i});
      }
    });

    expect(result.okay.status, WriteStatus.confirmed);
    expect((await things.getList()).okay, hasLength(500));
  }, timeout: slowTest);

  test('a batch with an update of a missing document writes nothing', () async {
    final fire = newFire(db());
    final things = newCollection(fire);

    final result = await fire.runBatch(
      (batch) => things.inBatch(batch)
        ..set('a', {'n': 1})
        ..update('missing', (f) => [f['n'].set(1)]),
    );

    expect(result.errorOrNull?.code, FirestoreErrorCode.notFound);
    expect((await things.getList()).okay, isEmpty);
  });

  test('ten transactions at once lose no change', () async {
    final fire = newFire(db(), readTimeout: const Duration(seconds: 30));
    final things = newCollection(fire);
    (await things.set('a', {'n': 0})).okay;

    final results = await Future.wait([
      for (var i = 0; i < 10; i++)
        fire.runTransaction((transaction) async {
          final part = things.inTransaction(transaction);
          final n = (await part.get('a'))!['n']! as int;
          part.update('a', (f) => [f['n'].set(n + 1)]);
        }),
    ]);

    final applied = results.where((result) => result.isSuccess).length;
    for (final result in results.where((result) => !result.isSuccess)) {
      // The SDK gives up after five attempts.
      expect(result.errorOrNull?.code, FirestoreErrorCode.aborted);
    }
    expect((await things.get('a')).okay!['n'], applied);
  });

  test('an update of what the transaction found missing', () async {
    final fire = newFire(db());
    final things = newCollection(fire);

    final result = await fire.runTransaction((transaction) async {
      final part = things.inTransaction(transaction);
      expect(await part.get('a'), isNull);
      part.update('a', (f) => [f['n'].set(1)]);
    });

    expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
    expect((await things.get('a')).okay, isNull);
  });

  test('a transaction does not change the local cache', () async {
    final fire = newFire(db());
    final things = newCollection(fire);
    (await things.set('a', {'n': 1})).okay;
    (await things.get('a')).okay;

    (await fire.runTransaction((transaction) async {
      things.inTransaction(transaction).update('a', (f) => [f['n'].set(2)]);
    })).okay;

    final local = await things.get('a', policy: ReadPolicy.cacheOnly);
    expect(local.okay!['n'], 1);
    expect((await things.get('a')).okay!['n'], 2);
  });

  test('an abort hands over its reason and writes nothing', () async {
    final fire = newFire(db());
    final things = newCollection(fire);

    final result = await fire.runTransaction<void>((transaction) async {
      final part = things.inTransaction(transaction);
      await part.get('a');
      part.set('a', {'n': 1});
      throw const TransactionAbort(_Refusal.full);
    });

    expect(result.errorOrNull?.code, FirestoreErrorCode.abortedByCaller);
    expect(result.errorOrNull?.reason, _Refusal.full);
    expect((await things.get('a')).okay, isNull);
  });

  test('a read after a write is a StateError', () async {
    final fire = newFire(db());
    final things = newCollection(fire);

    await expectLater(
      fire.runTransaction((transaction) async {
        final part = things.inTransaction(transaction)..set('a', {'n': 1});
        await part.get('a');
      }),
      throwsStateError,
    );
    expect((await things.get('a')).okay, isNull);
  });

  test('a transaction says that a soft deleted document is gone', () async {
    final fire = newFire(db());
    final things = newCollection(fire);
    (await things.set('a', {'n': 1})).okay;
    (await things.softDelete('a', actorId: 'user')).okay;

    final result = await fire.runTransaction((transaction) async {
      final part = things.inTransaction(transaction);
      return (
        await part.get('a'),
        (await part.get('a', includeDeleted: true))?['n'],
      );
    });

    expect(result.okay, (null, 1));
  });
}
