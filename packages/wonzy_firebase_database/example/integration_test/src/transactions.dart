import 'support.dart';

void testTransactions(
  FirebaseDatabase Function() native,
  FirebaseDatabase Function() nativeOther,
) {
  late WonzyDatabase db;
  late DatabaseListRef<Fields> list;
  late DatabaseValueRef<int> counter;

  /// The same number, as another device sees it.
  late DatabaseValueRef<int> theirs;

  setUp(() {
    db = newDatabase(native());
    list = newList(db);
    counter = counterIn(db, list);
    theirs = counterIn(newDatabase(nativeOther()), list);
  });

  test('two devices do not lose a count', () async {
    final results = await Future.wait([
      for (var i = 0; i < 10; i++) ...[
        counter.runTransaction((count) => (count ?? 0) + 1),
        theirs.runTransaction((count) => (count ?? 0) + 1),
      ],
    ]);
    for (final result in results) {
      result.okay;
    }
    expect((await counter.get()).okay, 20);
  });

  test('an abort for an unknown value asks the server', () async {
    (await theirs.set(3)).okay;
    final seen = <int?>[];
    final result = await counter.runTransaction((count) {
      seen.add(count);
      if (count == null) throw const DatabaseAbort('nothing');
      return count - 1;
    });
    expect(result.okay, 2);
    expect(seen, [null, 3]);
  });

  test('an abort changes nothing', () async {
    final missing = await counter.runTransaction(
      (_) => throw const DatabaseAbort('no'),
    );
    expect(missing.errorOrNull?.reason, 'no');
    expect((await counter.get()).okay, isNull);

    (await theirs.set(3)).okay;
    final present = await counter.runTransaction(
      (count) => count == 3 ? throw const DatabaseAbort('three') : count,
    );
    expect(present.errorOrNull?.reason, 'three');
    expect((await counter.get()).okay, 3);
  });

  test('a write of this app at the same place ends it', () async {
    (await theirs.set(1)).okay;
    final transaction = counter.runTransaction((count) => (count ?? 0) + 1);
    (await counter.set(50)).okay;
    final error = (await transaction).errorOrNull;
    expect(error?.code, DatabaseErrorCode.aborted);
    expect((await counter.get()).okay, 50);
  });

  test('a rejected one is a failure', () async {
    final locked = counterIn(db, newList(db, rules: 'locked'));
    final result = await locked.runTransaction((_) => 1);
    expect(result.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
  });
}
