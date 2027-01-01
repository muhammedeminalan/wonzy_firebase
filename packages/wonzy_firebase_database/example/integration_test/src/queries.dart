import 'support.dart';

void testQueries(FirebaseDatabase Function() native) {
  late WonzyDatabase db;
  late DatabaseListRef<Fields> list;

  /// Every kind of value, in the order of the docs.
  const sorted = {
    'none1': null,
    'none2': null,
    'false': false,
    'true': true,
    'one1': 1,
    'one2': 1,
    'two': 2.5,
    'textB': 'B',
    'textA': 'a',
    'map': {'x': 1},
  };

  Future<void> fill(DatabaseListRef<Fields> list) async {
    for (final MapEntry(:key, :value) in sorted.entries.toList().reversed) {
      (await list.child(key).set({'n': value, 'x': 1})).okay;
    }
  }

  setUp(() {
    db = newDatabase(native());
    list = newList(db);
  });

  Future<List<Object?>> keysOf(DatabaseQuery<Fields> query) async =>
      (await query.getList()).okay.keys;

  test('the order of the types', () async {
    await fill(list);
    expect(await keysOf(list.orderByChild('n')), sorted.keys);
  });

  test('bounds', () async {
    await fill(list);
    expect(await keysOf(list.orderByChild('n', equalTo: 1)), ['one1', 'one2']);
    // What has no value, as the docs of orderByChild say.
    expect(await keysOf(list.orderByChild('n', endBefore: false)), [
      'none1',
      'none2',
    ]);
    // Texts and maps are after the numbers.
    expect(await keysOf(list.orderByChild('n', startAfter: 1)), [
      'two',
      'textB',
      'textA',
      'map',
    ]);
    expect(await keysOf(list.orderByChild('n', endAt: 'B', limitToLast: 2)), [
      'two',
      'textB',
    ]);
  });

  test('the order of values', () async {
    final scores = DatabaseListRef<int>(
      db,
      path: list.path,
      fromNode: (node) => node.value as int,
      toValue: (score) => score,
    );
    for (final (key, score) in [('a', 3), ('b', 1), ('c', 2)]) {
      (await scores.child(key).set(score)).okay;
    }
    expect((await scores.orderByValue().getList()).okay, [1, 2, 3]);
    expect((await scores.orderByValue(startAt: 2).getList()).okay, [2, 3]);
  });

  test('small whole numbers as keys', () async {
    for (final key in ['1', '2', '4']) {
      (await list.child(key).set({'n': 1})).okay;
    }
    // The SDK returns an array with a hole.
    expect((await list.nativeReference.get()).value, isList);
    expect(await keysOf(list), ['1', '2', '4']);
  });

  test('one value is not an empty list', () async {
    (await counterIn(db, list).set(1)).okay;
    final wrong = listAt(db, '${list.path}/count');
    for (final result in [
      await wrong.getList(),
      await wrong.watchList().first,
    ]) {
      expect(result.errorOrNull?.code, DatabaseErrorCode.parse);
      expect(result.errorOrNull?.path, wrong.path);
    }
  });

  test('without an index a read fails, and a stream sorts', () async {
    final list = newList(db, rules: 'unindexed');
    await fill(list);
    final query = list.orderByChild('n');
    final error = (await query.getList()).errorOrNull;
    // Android and the web say indexNotDefined.
    expect(error?.code, DatabaseErrorCode.permissionDenied);
    expect(error?.message, contains('".indexOn": "n"'));
    final first = await query.watchList().first;
    expect(first.okay.keys, sorted.keys);
  });

  test('a rejected stream says why, and ends', () async {
    final events = await newList(db, rules: 'locked').watchList().toList();
    expect(events.single.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
  });

  test('a child that does not fit is named, and the stream goes on', () async {
    final strict = DatabaseListRef<String>(
      db,
      path: list.path,
      fromNode: (node) => node.fields['name']! as String,
      toValue: (name) => {'name': name},
    );
    (await list.child('a').set({'name': 5})).okay;
    final error = (await strict.getList()).errorOrNull;
    expect(error?.code, DatabaseErrorCode.parse);
    expect(error?.path, '${list.path}/a');

    final events = <DatabaseResult<List<String>>>[];
    final subscription = strict.watchList().listen(events.add);
    await until(() => events.isNotEmpty);
    expect(events.single.errorOrNull?.code, DatabaseErrorCode.parse);
    (await strict.child('a').set('Ada')).okay;
    await until(() => events.last.isSuccess);
    expect(events.last.okay, ['Ada']);
    await subscription.cancel();
  });
}
