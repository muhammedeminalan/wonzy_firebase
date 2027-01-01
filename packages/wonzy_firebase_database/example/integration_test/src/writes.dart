import 'support.dart';

void testWrites(FirebaseDatabase Function() native) {
  late WonzyDatabase db;
  setUp(() => db = newDatabase(native()));

  test('a write is confirmed, and can be read', () async {
    final list = newList(db);
    final receipt = (await list.push({'name': 'Ada', 'age': 36.0})).okay;
    expect(receipt.isConfirmed, isTrue);
    expect((await list.child(receipt.key).get()).okay, {
      'name': 'Ada',
      // A double without decimals comes back as an int.
      'age': 36,
      'key': receipt.key,
    });
  });

  test('update changes, adds and removes', () async {
    final child = newList(db).child('a');
    (await child.set({'x': 1, 'y': 1})).okay;
    (await child.update({'x': null, 'deep/z': 2})).okay;
    expect((await child.get()).okay, {
      'y': 1,
      'deep': {'z': 2},
      'key': 'a',
    });
    (await child.remove()).okay;
    expect((await child.get()).okay, isNull);
  });

  test('a rejected write is a failure with its path', () async {
    final list = newList(db, rules: 'locked');
    final error = (await list.child('a').set({'x': 1})).errorOrNull;
    expect(error?.code, DatabaseErrorCode.permissionDenied);
    expect(error?.path, '${list.path}/a');
  });

  test('a rejected write is undone in a stream', () async {
    final list = newList(db, rules: 'short');
    (await list.child('a').set({'name': 'Ada'})).okay;
    final seen = <Object?>[];
    final subscription = list.watchList().listen(
      (result) => seen.add([for (final c in result.okay) c['name']]),
    );
    await until(() => seen.isNotEmpty);
    final error = (await list.child('b').set({'name': 'Too long'})).errorOrNull;
    expect(error?.code, DatabaseErrorCode.permissionDenied);
    await until(() => seen.length == 3);
    expect(seen, [
      ['Ada'],
      ['Ada', 'Too long'],
      ['Ada'],
    ]);
    await subscription.cancel();
  });

  test(
    'an update of several places is applied in full or not at all',
    () async {
      final open = newList(db);
      final locked = newList(db, rules: 'locked');
      final result = await db.update({
        '${open.path}/a': {'x': 1},
        '${locked.path}/a': {'x': 1},
      });
      expect(result.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
      expect((await open.getList()).okay, isEmpty);

      final other = newList(db);
      (await db.update({
        '${open.path}/a': {'x': 1},
        '${other.path}/b': {'x': 2},
      })).okay;
      expect((await open.getList()).okay.keys, ['a']);
      expect((await other.getList()).okay.keys, ['b']);
    },
  );

  test('the time of the server is an estimate first', () async {
    final child = newList(db).child('a');
    final seen = <Object?>[];
    final subscription = child.watch().listen(
      (result) => seen.add(result.okay?['at']),
    );
    await until(() => seen.isNotEmpty);
    (await child.set({'at': ServerValue.timestamp})).okay;
    final stored = (await child.get()).okay!['at'];
    await until(() => seen.last == stored);
    expect(seen.first, isNull);
    expect(seen.skip(1), everyElement(isA<int>()));
    await subscription.cancel();
  });

  test('ServerValue.increment counts', () async {
    final list = newList(db);
    final increment = {'n': ServerValue.increment(2)};
    (await list.child('a').update(increment)).okay;
    (await list.child('a').update(increment)).okay;
    expect((await list.child('a').get()).okay?['n'], 4);
  });

  test('a whole number is an int in a stream and a transaction', () async {
    final child = newList(db).child('a');
    final seen = <Object?>[];
    final subscription = child.watch().listen(
      (result) => seen.add(result.okay?['n']),
    );
    (await child.set({'n': 5.0})).okay;
    await until(() => seen.lastOrNull != null);
    expect(seen.last, isA<int>());
    final changed = await child.runTransaction((_) => {'n': 6.0, 'x': 1.5});
    expect(changed.okay?['n'], isA<int>());
    expect(changed.okay?['x'], 1.5);
    await subscription.cancel();
  });

  test('a path that the SDK would stop the app for is a failure', () async {
    final result = await newList(db).child('a').update({'b.c': 1});
    expect(result.errorOrNull?.code, DatabaseErrorCode.invalidArgument);
  });
}
