import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

import 'support/database_stubs.dart';
import 'support/message.dart';

const _list = 'rooms/a/messages';

void main() {
  late StubDatabase stub;
  late WonzyDatabase db;
  late DatabaseListRef<Message> messages;

  setUp(() {
    stub = StubDatabase(
      treeOf({
        'm1': {'text': 'Hi'},
      }),
    );
    db = stub.open();
    messages = messagesOf(db);
  });

  test('a list comes now and after every change', () async {
    final events = StreamIterator(messages.watchList());
    unawaited(pumpEventQueue().then((_) => stub.emit(_list)));
    expect(await events.moveNext(), isTrue);
    expect(events.current.dataOrNull, [const Message('Hi')]);

    final written = await messages.child('m2').set(const Message('Ho'));
    expect(written.isSuccess, isTrue);
    stub.emit(_list);
    expect(await events.moveNext(), isTrue);
    expect(events.current.dataOrNull, hasLength(2));
    await events.cancel();
  });

  test('a value is null while there is none', () async {
    final seen = <int?>[];
    final subscription = counterOf(
      db,
    ).watch().listen((result) => seen.add(result.dataOrNull));
    stub.emit('rooms/a/count');
    expect((await counterOf(db).set(1)).isSuccess, isTrue);
    stub.emit('rooms/a/count');
    await pumpEventQueue();
    expect(seen, [null, 1]);
    await subscription.cancel();
    expect(stub.watched, isEmpty);
  });

  test('a stream has the bounds and the limit of its query', () {
    messages
        .orderByChild('rank', startAt: 1, limitToLast: 2)
        .watchList()
        .listen((_) {});
    expect(stub.queries.single.map((modifier) => modifier['name']), [
      'orderByChild',
      'startAt',
      'limitToLast',
    ]);
  });

  test('a child that does not fit is an event, and the next one comes', () {
    fakeAsync((async) {
      final events = <DatabaseResult<List<Message>>>[];
      messages.watchList().listen(events.add);
      stub
        ..tree = treeOf({
          'm1': {'text': 1},
        })
        ..emit(_list)
        ..tree = treeOf({
          'm1': {'text': 'Hi'},
        })
        ..emit(_list);
      async.flushMicrotasks();
      expect(events.first.errorOrNull?.code, DatabaseErrorCode.parse);
      expect(events.first.errorOrNull?.path, '$_list/m1');
      expect(events.last.dataOrNull, [const Message('Hi')]);
    });
  });

  test('a rejected stream says why, and ends', () async {
    final events = messages.watchList().toList();
    stub.watched[_list]!.addError(databaseException('permission-denied'));
    final only = (await events).single;
    expect(only.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
    expect(only.errorOrNull?.path, _list);
    expect(stub.watched, isEmpty);
  });

  test('a stream of the SDK that ends, ends', () async {
    final events = messages.watchList().toList();
    unawaited(stub.watched[_list]!.close());
    expect(await events, isEmpty);
  });

  for (final (isConnected, code) in [
    (false, DatabaseErrorCode.unavailable),
    (true, DatabaseErrorCode.timeout),
  ]) {
    test('a stream with nothing to show says $code once, and goes on', () {
      fakeAsync((async) {
        stub.isConnected = isConnected;
        final events = <DatabaseResult<List<Message>>>[];
        messages.watchList().listen(events.add);
        async.elapse(const Duration(milliseconds: 9900));
        expect(events, isEmpty);
        async.elapse(const Duration(hours: 1));
        expect(events.single.errorOrNull?.code, code);
        expect(events.single.errorOrNull?.path, _list);
        stub.emit(_list);
        async.flushMicrotasks();
        expect(events.last.dataOrNull, [const Message('Hi')]);
      });
    });
  }

  test('a stream that has shown something does not complain', () {
    fakeAsync((async) {
      final events = <DatabaseResult<List<Message>>>[];
      messages.watchList().listen(events.add);
      stub.emit(_list);
      async.elapse(const Duration(hours: 1));
      expect(events.single.isSuccess, isTrue);
    });
  });

  test('a value that comes while the connection is checked wins', () {
    fakeAsync((async) {
      // The check waits for an answer that never comes.
      stub.isConnected = null;
      final events = <DatabaseResult<List<Message>>>[];
      messages.watchList().listen(events.add);
      async.elapse(const Duration(milliseconds: 10500));
      stub.emit(_list);
      async.elapse(const Duration(hours: 1));
      expect(events.single.isSuccess, isTrue);
    });
  });

  test('nothing is left after a cancel', () {
    fakeAsync((async) {
      final subscription = messages.watchList().listen(
        (_) => fail('Nobody listens.'),
      );
      unawaited(subscription.cancel());
      async.flushMicrotasks();
      expect(stub.watched, isEmpty);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('a paused stream keeps its events', () async {
    final events = <Object>[];
    final subscription = messages.watchList().listen(events.add)..pause();
    stub.emit(_list);
    await pumpEventQueue();
    expect(events, isEmpty);
    expect(stub.watched[_list]!.isPaused, isTrue);
    subscription.resume();
    await pumpEventQueue();
    expect(events, hasLength(1));
    await subscription.cancel();
  });

  test('a pause is not a server that does not answer', () {
    fakeAsync((async) {
      final events = <DatabaseResult<List<Message>>>[];
      final subscription = messages.watchList().listen(events.add);
      async.elapse(const Duration(seconds: 9));
      subscription.pause();
      async.elapse(const Duration(hours: 1));
      stub.emit(_list);
      subscription.resume();
      async.elapse(const Duration(hours: 1));
      expect(events.single.isSuccess, isTrue);
      unawaited(subscription.cancel());
    });
  });

  test('a pause while the connection is checked is none either', () {
    fakeAsync((async) {
      stub.isConnected = null;
      final events = <DatabaseResult<List<Message>>>[];
      final subscription = messages.watchList().listen(events.add);
      async.elapse(const Duration(milliseconds: 10500));
      subscription.pause();
      async.elapse(const Duration(hours: 1));
      stub.emit(_list);
      subscription.resume();
      async.elapse(const Duration(hours: 1));
      expect(events.single.isSuccess, isTrue);
      unawaited(subscription.cancel());
    });
  });

  test('a stream with nothing to show says so after a pause, once', () {
    fakeAsync((async) {
      final events = <DatabaseResult<List<Message>>>[];
      final subscription = messages.watchList().listen(events.add);
      async.elapse(const Duration(seconds: 5));
      subscription
        ..pause()
        ..resume();
      async.elapse(const Duration(milliseconds: 9900));
      expect(events, isEmpty);
      async.elapse(const Duration(milliseconds: 200));
      expect(events.single.errorOrNull?.code, DatabaseErrorCode.timeout);
      subscription
        ..pause()
        ..resume();
      async.elapse(const Duration(hours: 1));
      expect(events, hasLength(1));
      unawaited(subscription.cancel());
    });
  });

  test('two listeners have a subscription each', () async {
    final stream = messages.watchList();
    final first = stream.listen((_) {});
    final controller = stub.watched[_list];
    final second = stream.listen((_) {});
    expect(stub.watched[_list], isNot(same(controller)));
    await first.cancel();
    await second.cancel();
  });
}
