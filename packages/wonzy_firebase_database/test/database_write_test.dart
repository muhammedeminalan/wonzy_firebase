import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_database/firebase_database.dart' show ServerValue;
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

import 'support/database_stubs.dart';
import 'support/message.dart';

void main() {
  late StubDatabase stub;
  late WonzyDatabase db;
  late DatabaseListRef<Message> messages;
  final reported = <DatabaseError>[];

  setUp(() {
    reported.clear();
    stub = StubDatabase(
      treeOf({
        'm1': {'text': 'Hi', 'rank': 2},
      }),
    );
    db = stub.open(config: DatabaseConfig(onUnexpectedError: reported.add));
    messages = messagesOf(db);
  });

  test('set replaces the value and is confirmed', () async {
    final result = await messages.child('m1').set(const Message('Ho'));
    expect(result.dataOrNull?.isConfirmed, isTrue);
    expect((await result.dataOrNull?.settled)?.isSuccess, isTrue);
    expect(stub.sent, ['set rooms/a/messages/m1 {text: Ho}']);
  });

  test('update changes some fields, also deep ones, and removes', () async {
    final result = await messages.child('m1').update({
      'rank': null,
      'from/name': 'Ada',
      'at': ServerValue.timestamp,
    });
    expect(result.isSuccess, isTrue);
    expect(stub.at('rooms/a/messages/m1'), {
      'text': 'Hi',
      'from': {'name': 'Ada'},
      'at': {'.sv': 'timestamp'},
    });
  });

  test('remove removes', () async {
    expect((await messages.child('m1').remove()).isSuccess, isTrue);
    expect(stub.sent, ['set rooms/a/messages/m1 null']);
  });

  test('push adds a child and returns its key', () async {
    final receipt = (await messages.push(const Message('Ho'))).dataOrNull!;
    expect(receipt.isConfirmed, isTrue);
    expect(stub.at('rooms/a/messages/${receipt.key}'), {'text': 'Ho'});
    expect('$receipt', 'PushReceipt(${receipt.key}, confirmed)');
    expect(messages.newKey(), isNot(receipt.key));
  });

  test('db.update writes to several places at once', () async {
    final result = await db.update({
      messages.child('m1').path: null,
      'rooms/a/last': 'Ho',
    });
    expect(result.dataOrNull?.isConfirmed, isTrue);
    expect(stub.sent, [
      'update  {rooms/a/messages/m1: null, rooms/a/last: Ho}',
    ]);
    expect(stub.at('rooms/a'), {'messages': <String, Object?>{}, 'last': 'Ho'});
  });

  test('a rejected write is a failure with its path', () async {
    stub.onWrite = () async => throw databaseException('permission-denied');
    final result = await messages.push(const Message('Ho'));
    expect(result.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
    expect(result.errorOrNull?.path, startsWith('rooms/a/messages/new'));
    expect(reported, isEmpty);
  });

  group('a write without an answer', () {
    /// Starts a write, and returns its receipt after the time limit.
    DatabaseReceipt queue(FakeAsync async, Completer<void> server) {
      stub.onWrite = () => server.future;
      DatabaseResult<DatabaseReceipt>? result;
      unawaited(
        messages
            .child('m1')
            .set(const Message('Ho'))
            .then((value) => result = value),
      );
      async.elapse(const Duration(milliseconds: 4900));
      expect(result, isNull);
      async.elapse(const Duration(milliseconds: 200));
      return result!.dataOrNull!;
    }

    test('is queued, and settled when the server has it', () {
      fakeAsync((async) {
        final server = Completer<void>();
        final receipt = queue(async, server);
        expect(receipt.isConfirmed, isFalse);
        expect('$receipt', 'DatabaseReceipt(queued)');

        DatabaseResult<void>? settled;
        unawaited(receipt.settled.then((value) => settled = value));
        async.elapse(const Duration(days: 1));
        expect(settled, isNull);
        server.complete();
        async.flushMicrotasks();
        expect(settled?.isSuccess, isTrue);
      });
    });

    test('can be rejected later', () {
      fakeAsync((async) {
        final server = Completer<void>();
        final receipt = queue(async, server);
        DatabaseResult<void>? settled;
        unawaited(receipt.settled.then((value) => settled = value));
        server.completeError(databaseException('permission-denied'));
        async.flushMicrotasks();
        expect(settled?.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
      });
    });

    test('hurts nobody when it is rejected and nobody looks', () {
      fakeAsync((async) {
        final server = Completer<void>();
        queue(async, server);
        server.completeError(databaseException('permission-denied'));
        async.flushMicrotasks();
      });
    });
  });

  group('nothing is sent for', () {
    final calls = {
      'a key that is too long': () => messages.child('a' * 768).remove(),
      'a new key in a path that is too long': () => DatabaseListRef<Message>(
        db,
        path: 'a' * 760,
        fromNode: Message.fromNode,
        toValue: (message) => message.toMap(),
      ).push(const Message('Ho')),
      'a value that cannot be stored': () =>
          messages.child('m1').set(Message('Ho', rank: DateTime(2026))),
      'an update without a change': () => messages.child('m1').update({}),
      'an update of a wrong field': () =>
          messages.child('m1').update({r'$rank': 1}),
      'a multi-path update with one wrong path': () =>
          db.update({'rooms/a/last': 'x', 'rooms/b.c': 'x'}),
      'a model that cannot be written': () => DatabaseValueRef<Message>(
        db,
        path: 'a',
        fromNode: Message.fromNode,
        toValue: (_) => throw StateError('odd'),
      ).set(const Message('Ho')),
      'a wrong value to push': () =>
          messages.push(const Message('Ho', rank: double.nan)),
      'a wrong value for later': () => messages
          .child('m1')
          .setOnDisconnect(Message('Ho', rank: DateTime(2026))),
    };
    for (final MapEntry(key: name, value: call) in calls.entries) {
      test(name, () async {
        final error = (await call()).errorOrNull;
        expect(error?.code, DatabaseErrorCode.invalidArgument);
        expect(stub.sent, isEmpty);
        expect(reported, [error]);
      });
    }

    test('a wrong path in a read, a stream or a transaction', () async {
      final wrong = messages.child('a' * 768);
      final results = [
        await wrong.get(),
        await wrong.watch().single,
        await wrong.runTransaction((value) => value),
      ];
      for (final result in results) {
        expect(result.errorOrNull?.code, DatabaseErrorCode.invalidArgument);
        expect(result.errorOrNull?.path, wrong.path);
      }
      expect(stub.queries, isEmpty);
      expect(() => wrong.nativeReference, throwsA(isA<DatabaseError>()));
    });
  });

  test('no child has a key that cannot be one', () {
    // `db.update` takes `child('a/b').path`, so it must not exist.
    for (final key in ['a/b', 'a.b', 'a#', '', '/']) {
      expect(isDatabaseKey(key), isFalse);
      expect(() => messages.child(key), throwsArgumentError, reason: key);
    }
    expect(messages.child('a b').key, 'a b');
  });

  group('on disconnect', () {
    test('a value is set, removed, and the order taken back', () async {
      final child = messages.child('m1');
      expect(
        (await child.setOnDisconnect(const Message('Bye'))).isSuccess,
        isTrue,
      );
      expect((await child.removeOnDisconnect()).isSuccess, isTrue);
      expect((await child.cancelOnDisconnect()).isSuccess, isTrue);
      expect(stub.sent, [
        'onDisconnect rooms/a/messages/m1 {text: Bye}',
        'onDisconnect rooms/a/messages/m1 null',
        'cancelOnDisconnect rooms/a/messages/m1 null',
      ]);
      expect(stub.at('rooms/a/messages/m1'), {'text': 'Hi', 'rank': 2});
    });

    test('a rejected order is a failure', () async {
      stub.onWrite = () async => throw databaseException('permission-denied');
      final result = await messages.child('m1').removeOnDisconnect();
      expect(result.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
    });

    test('offline it does not wait for ever', () {
      fakeAsync((async) {
        final server = Completer<void>();
        stub.onWrite = () => server.future;
        DatabaseResult<DatabaseReceipt>? result;
        unawaited(
          messages
              .child('m1')
              .removeOnDisconnect()
              .then((value) => result = value),
        );
        async.elapse(const Duration(seconds: 6));
        expect(result?.dataOrNull?.isConfirmed, isFalse);

        // What the Rules say later is not lost.
        DatabaseResult<void>? settled;
        unawaited(result!.dataOrNull!.settled.then((value) => settled = value));
        server.completeError(databaseException('permission-denied'));
        async.flushMicrotasks();
        expect(settled?.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
      });
    });
  });
}
