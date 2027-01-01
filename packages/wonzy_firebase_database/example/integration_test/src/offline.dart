import 'dart:async';

import 'support.dart';

void testOffline(
  FirebaseDatabase Function() native,
  FirebaseDatabase Function() nativeOther,
) {
  late WonzyDatabase db;
  late DatabaseListRef<Fields> list;

  setUp(() {
    db = newDatabase(native(), readTimeout: const Duration(seconds: 4));
    list = newList(db);
  });
  tearDown(() async {
    await native().goOnline();
    // The SDK of Apple platforms says that it is connected for ever when it
    // goes offline in the moment of connecting.
    await db.watchConnection().firstWhere((isConnected) => isConnected);
  });

  /// What another device sees in [list].
  Future<List<Object?>> theirKeys() async =>
      (await listAt(newDatabase(nativeOther()), list.path).getList()).okay.keys;

  test('a write is queued, seen here at once, and sent later', () async {
    final seen = <List<Object?>>[];
    final subscription = list.watchList().listen(
      (result) => seen.add(result.okay.keys),
    );
    await until(() => seen.isNotEmpty);
    await native().goOffline();

    final receipt = (await list.push({'x': 1})).okay;
    expect(receipt.isConfirmed, isFalse);
    expect(seen.last, [receipt.key]);
    DatabaseResult<void>? settled;
    unawaited(receipt.settled.then((result) => settled = result));
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(settled, isNull);
    expect(await theirKeys(), isEmpty);

    await native().goOnline();
    await until(() => settled != null);
    expect(settled?.isSuccess, isTrue);
    expect(await theirKeys(), [receipt.key]);
    await subscription.cancel();
  });

  test('the recipe for a chat shows a message that waited', () async {
    // `n` is the time. This device has no connection, and the other one loads
    // the messages before this one has sent its own.
    final message = {'n': ServerValue.timestamp};
    (await list.push(message)).okay;
    await native().goOffline();
    final waiting = (await list.push(message)).okay;
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final theirs = listAt(newDatabase(nativeOther()), list.path);
    final newest = (await theirs.push(message)).okay;
    final page =
        (await theirs.orderByChild('n').getPage(limit: 1, isDescending: true))
            .okay;
    expect(page.items.keys, [newest.key]);

    final byTime = <Object?>[];
    final byKey = <Object?>[];
    final subscriptions = [
      theirs
          .orderByChild('n', startAt: page.items.single['n'])
          .watchList()
          .listen((result) => byTime.addAll(result.okay.keys)),
      theirs
          .orderByKey(startAfter: newest.key)
          .watchList()
          .listen((result) => byKey.addAll(result.okay.keys)),
    ];
    await native().goOnline();
    await until(() => byTime.contains(waiting.key));
    // Its key is older than the newest message, so by key it is missing.
    expect(byKey, isEmpty);
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  });

  test('a queued write can be rejected, and is undone', () async {
    final short = newList(db, rules: 'short');
    final seen = <int>[];
    final subscription = short.watchList().listen(
      (result) => seen.add(result.okay.length),
    );
    await until(() => seen.isNotEmpty);
    await native().goOffline();
    final receipt = (await short.push({'name': 'Too long'})).okay;
    expect(receipt.isConfirmed, isFalse);
    expect(seen.last, 1);

    await native().goOnline();
    final error = (await receipt.settled).errorOrNull;
    expect(error?.code, DatabaseErrorCode.permissionDenied);
    await until(() => seen.last == 0);
    await subscription.cancel();
  });

  test('a queued write can be dropped', () async {
    await native().goOffline();
    final receipt = (await list.push({'x': 1})).okay;
    await native().purgeOutstandingWrites();
    final error = (await receipt.settled).errorOrNull;
    expect(error?.code, DatabaseErrorCode.cancelled);
  });

  test('a read says unavailable, and not permissionDenied', () async {
    (await list.child('a').set({'x': 1})).okay;
    await native().goOffline();
    final results = [
      await list.child('a').get(),
      await list.getList(),
      await list.orderByChild('n').getPage(),
    ];
    for (final result in results) {
      expect(result.errorOrNull?.code, DatabaseErrorCode.unavailable);
    }
  });

  test('a read of what is watched works, and a page says so', () async {
    (await list.child('a').set({'x': 1})).okay;
    final seen = <Object>[];
    final subscription = list.watchList().listen(seen.add);
    await until(() => seen.isNotEmpty);
    await native().goOffline();
    expect((await list.getList()).okay.keys, ['a']);
    final page = (await list.getPage()).okay;
    expect(page.items.keys, ['a']);
    expect(page.isFromCache, isTrue);
    await subscription.cancel();
  });

  test('a stream says unavailable once, and comes when online', () async {
    await native().goOffline();
    final events = <DatabaseResult<List<Fields>>>[];
    final subscription = list.watchList().listen(events.add);
    await until(() => events.isNotEmpty);
    expect(events.single.errorOrNull?.code, DatabaseErrorCode.unavailable);
    await native().goOnline();
    await until(() => events.length == 2);
    expect(events.last.okay, isEmpty);
    await subscription.cancel();
  });

  test('a transaction times out, and may still be applied', () async {
    final counter = counterIn(db, list);
    await native().goOffline();
    final result = await counter.runTransaction((count) => (count ?? 0) + 1);
    expect(result.errorOrNull?.code, DatabaseErrorCode.timeout);
    await native().goOnline();
    await Future<void>.delayed(const Duration(seconds: 1));
    expect((await counter.get()).okay, 1);
  });

  test('the server does what it was told for a disconnect', () async {
    final presence = DatabaseValueRef<String>(
      db,
      path: '${list.path}/presence',
      fromNode: (node) => node.value as String,
      toValue: (state) => state,
    );
    final connection = <bool>[];
    // The recipe of the README.
    final subscription = db.watchConnection().listen((isConnected) async {
      connection.add(isConnected);
      if (!isConnected) return;
      final order = await presence.setOnDisconnect('offline');
      if (order.isSuccess) unawaited(presence.set('online'));
    });
    final theirs = <Object?>[];
    final other = nativeOther()
        .ref(presence.path)
        .onValue
        .listen((event) => theirs.add(event.snapshot.value));

    await until(() => theirs.lastOrNull == 'online');
    await native().goOffline();
    await until(() => theirs.lastOrNull == 'offline');
    // The order is used up, so the recipe has to give it again.
    await native().goOnline();
    await until(() => theirs.lastOrNull == 'online');
    await native().goOffline();
    await until(() => theirs.lastOrNull == 'offline');
    expect(connection.where((isConnected) => isConnected), hasLength(2));

    await subscription.cancel();
    await other.cancel();
  });

  test('a rejected order for a disconnect is a failure', () async {
    final locked = newList(db, rules: 'locked').child('a');
    final result = await locked.setOnDisconnect({'x': 1});
    expect(result.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
  });
}
