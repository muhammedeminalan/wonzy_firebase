import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

import 'support/database_stubs.dart';
import 'support/message.dart';

void main() {
  group('a config is refused with', () {
    const wrong = {
      'no time to read': DatabaseConfig(readTimeout: Duration.zero),
      'no time to write': DatabaseConfig(writeTimeout: Duration.zero),
      'empty pages': DatabaseConfig(pageSize: 0),
    };
    for (final MapEntry(key: name, value: config) in wrong.entries) {
      test(name, () {
        expect(() => StubDatabase().open(config: config), throwsArgumentError);
      });
    }
  });

  test('a reference is refused with a path that is none', () {
    final db = StubDatabase().open();
    for (final path in ['rooms/{roomId}', 'rooms//a', 'rooms.a', '']) {
      expect(
        () => DatabaseListRef<Message>(
          db,
          path: path,
          fromNode: Message.fromNode,
          toValue: (message) => message.toMap(),
        ),
        throwsArgumentError,
      );
      expect(
        () => DatabaseValueRef<int>(
          db,
          path: path,
          fromNode: (node) => node.value as int,
          toValue: (count) => count,
        ),
        throwsArgumentError,
      );
    }
  });

  test('a reference knows its path and its key', () {
    final db = StubDatabase().open();
    expect(messagesOf(db).path, 'rooms/a/messages');
    expect(messagesOf(db).child('m1').key, 'm1');
    expect(counterOf(db).key, 'count');
    expect(
      DatabaseValueRef<int>(
        db,
        path: 'count',
        fromNode: (node) => node.value as int,
        toValue: (count) => count,
      ).key,
      'count',
    );
  });

  test('the connection is a bool', () async {
    final stub = StubDatabase();
    expect(await stub.open().watchConnection().single, isTrue);
    stub.isConnected = false;
    expect(await stub.open().watchConnection().single, isFalse);
  });
}
