import 'support.dart';

void testRules(FirebaseFirestore Function() db) {
  test('a rejected write is permissionDenied', () async {
    final fire = newFire(db());
    final short = newCollection(fire, rules: 'short');
    (await short.set('a', {'name': 'short'})).okay;
    const tooLong = {'name': 'much too long'};

    for (final result in [
      await short.add(tooLong),
      await short.set('b', tooLong),
      await short.update('a', (f) => [f['name'].set('much too long')]),
      await fire.runBatch(
        (batch) => short.inBatch(batch)
          ..set('c', {'name': 'short'})
          ..set('d', tooLong),
      ),
      await fire.runTransaction((transaction) async {
        short.inTransaction(transaction).set('e', tooLong);
      }),
    ]) {
      expect(result.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
    }
    // The batch is all or nothing.
    expect((await short.getList()).ids, ['a']);
  });

  test('a rejected read is permissionDenied', () async {
    final closed = newCollection(newFire(db()), rules: 'closed');

    for (final result in [
      await closed.get('a'),
      await closed.getList(),
      await closed.getPage(),
      await closed.watch('a').first,
      await closed.watchList().first,
    ]) {
      expect(result.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
    }
  });
}
