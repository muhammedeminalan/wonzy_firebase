// The code of README.md, compiled and run. The last test fails when the README
// has a block that is not in this file.
//
// The code prints and names things that it does not use, as examples do.
// ignore_for_file: avoid_print, unused_local_variable

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

import 'support/database_stubs.dart';
import 'support/snippets.dart';

class Message {
  const Message({required this.author, required this.text});

  final String author;
  final String text;
}

void create(String roomId) {
  final db = WonzyDatabase(FirebaseDatabase.instance);

  final messages = DatabaseListRef<Message>(
    db,
    path: 'rooms/{roomId}/messages',
    keys: {'roomId': roomId},
    fromNode: (node) => Message(
      author: node.fields['author']! as String,
      text: node.fields['text']! as String,
    ),
    toValue: (message) => {
      'author': message.author,
      'text': message.text,
      'sentAt': ServerValue.timestamp,
    },
  );
}

void keepQueue() {
  FirebaseDatabase.instance.setPersistenceEnabled(true);
}

void createWithReports(
  void Function(DatabaseError error, StackTrace? stackTrace) report,
) {
  final db = WonzyDatabase(
    FirebaseDatabase.instance,
    config: DatabaseConfig(
      onUnexpectedError: (error) => report(error, error.stackTrace),
    ),
  );
}

DatabaseListRef<Message> messagesOf(WonzyDatabase db, String roomId) =>
    DatabaseListRef(
      db,
      path: 'rooms/{roomId}/messages',
      keys: {'roomId': roomId},
      fromNode: (node) => Message(
        author: node.fields['author']! as String,
        text: node.fields['text']! as String,
      ),
      toValue: (message) => {'author': message.author, 'text': message.text},
    );

DatabaseValueRef<T> valueAt<T extends Object>(WonzyDatabase db, String path) =>
    DatabaseValueRef(
      db,
      path: path,
      fromNode: (node) => node.value as T,
      toValue: (value) => value,
    );

void main() {
  const roomId = 'a';
  late StubDatabase stub;
  late WonzyDatabase db;
  late DatabaseListRef<Message> messages;

  setUp(() async {
    stub = StubDatabase();
    db = stub.open();
    messages = messagesOf(db, roomId);
    for (var i = 0; i < 3; i++) {
      unawaited(messages.push(Message(author: 'Ada', text: '$i')));
    }
  });

  test('the SDK needs a Firebase app', () {
    final noApp = throwsA(
      isA<FirebaseException>().having((e) => e.code, 'code', 'no-app'),
    );
    expect(() => create(roomId), noApp);
    expect(keepQueue, noApp);
    expect(() => createWithReports((_, _) {}), noApp);
  });

  test('quick start', () async {
    final result = await messages.push(
      const Message(author: 'Ada', text: 'Hi'),
    );
    expect(result.isSuccess, isTrue);

    switch (await messages.getPage(isDescending: true)) {
      case FireSuccess(:final data):
        print('${data.items.length} messages, more: ${data.hasMore}');
      case FireFailure(:final error):
        print('That did not work: ${error.code}');
    }

    final topic = DatabaseValueRef<String>(
      db,
      path: 'rooms/{roomId}/topic',
      keys: {'roomId': roomId},
      fromNode: (node) => node.value as String,
      toValue: (topic) => topic,
    );
    expect((await topic.set('Trains')).isSuccess, isTrue);
    expect((await topic.get()).dataOrNull, 'Trains');
  });

  testWidgets('streams', (tester) async {
    final newest = messages.orderByKey(limitToLast: 20).watchList();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StreamBuilder(
          stream: newest,
          builder: (context, snapshot) => switch (snapshot.data) {
            null => const Text('Loading'),
            FireFailure(:final error) => Text('Problem: ${error.code.name}'),
            FireSuccess(:final data) => Text('${data.length} messages'),
          },
        ),
      ),
    );
    expect(find.text('Loading'), findsOneWidget);
    stub.emit(messages.path);
    await tester.pump();
    await tester.pump();
    expect(find.text('3 messages'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('writes', () async {
    const message = Message(author: 'Ada', text: 'Hi');
    final written = await messages.push(message);
    switch (written) {
      case FireSuccess(data: PushReceipt(isConfirmed: true)):
        print('Saved.');
      case FireSuccess(:final data):
        print('Queued as ${data.key}. It is sent when you are online.');
        final settled = await data.settled;
        print(settled.isSuccess ? 'Saved now.' : 'Rejected after all.');
      case FireFailure(:final error):
        print('Not written: ${error.code}');
    }

    final key = messages.newKey();
    final result = await db.update({
      messages.child(key).path: {'author': 'Ada', 'text': 'Hi'},
      'rooms/$roomId/lastText': 'Hi',
      'drafts/ada/$roomId': null,
    });
    expect(result.isSuccess, isTrue);
    expect((await messages.child(key).get()).dataOrNull?.text, 'Hi');
  });

  test('transactions', () async {
    stub.transactionValues = [null, 2];
    final seats = valueAt<int>(db, 'seats');
    final taken = await seats.runTransaction((free) {
      if (free == null || free == 0) throw const DatabaseAbort('sold out');
      return free - 1;
    });
    expect(taken.dataOrNull, 1);
  });

  test('queries and pages', () async {
    final scores = messages;
    final adults = messages.orderByChild('age', startAt: 18, limitToLast: 50);
    final recent = messages.orderByKey(limitToLast: 50);
    final best = scores.orderByValue(startAt: 100);
    for (final query in [adults, recent, best]) {
      expect((await query.getList()).isSuccess, isTrue);
    }

    final first = await messages.getPage(limit: 20, isDescending: true);
    final second = await messages.getPage(
      limit: 20,
      isDescending: true,
      after: first.dataOrNull?.next,
    );
    expect(second.isSuccess, isTrue);
  });

  test('presence', () async {
    final presence = valueAt<String>(db, 'presence/ada');
    final subscription = db.watchConnection().listen((isConnected) async {
      if (!isConnected) return;
      final order = await presence.setOnDisconnect('offline');
      if (order.isSuccess) unawaited(presence.set('online'));
    });
    await pumpEventQueue();
    await subscription.cancel();
    expect(stub.sent.skip(3), [
      'onDisconnect presence/ada offline',
      'set presence/ada online',
    ]);
  });

  test('every error code is in the table', () {
    for (final code in DatabaseErrorCode.values) {
      expectText('README.md', '| `${code.name}` |');
    }
  });

  test('every Dart block of the README is in this file', () {
    expectSnippets('README.md', sources: ['test/readme_test.dart']);
  });
}
