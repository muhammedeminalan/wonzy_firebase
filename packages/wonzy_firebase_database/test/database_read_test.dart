import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/src/database_node.dart';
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
        'm2': {'text': 'Ho'},
      }),
    );
    db = stub.open(config: DatabaseConfig(onUnexpectedError: reported.add));
    messages = messagesOf(db);
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  DatabaseErrorCode? codeOf(DatabaseResult<Object?> result) =>
      result.errorOrNull?.code;

  test('a child becomes a model', () async {
    final result = await messages.child('m1').get();
    expect(result.dataOrNull, const Message('Hi', rank: 2));
  });

  test('a child that does not exist is null, not an error', () async {
    final result = await messages.child('m9').get();
    expect(result, isA<FireSuccess<Message?, DatabaseError>>());
    expect(result.dataOrNull, isNull);
  });

  test('a list becomes models, in order', () async {
    final result = await messages.getList();
    expect(result.dataOrNull, [
      const Message('Hi', rank: 2),
      const Message('Ho'),
    ]);
  });

  test('a list that does not exist is empty', () async {
    stub.tree = {};
    expect((await messages.getList()).dataOrNull, isEmpty);
  });

  test('a list that came back as an array has no child for a hole', () async {
    final names = DatabaseListRef<String>(
      db,
      path: 'names',
      fromNode: (node) => '${node.key}=${node.value}',
      toValue: (name) => name,
    );
    stub.tree = {
      'names': [null, 'A', null, 'B'],
    };
    expect((await names.getList()).dataOrNull, ['1=A', '3=B']);
  });

  test('the node has the key, the path and the value', () async {
    final nodes = DatabaseListRef<DatabaseNode>(
      db,
      path: 'rooms/a/messages',
      fromNode: (node) => node,
      toValue: (node) => node.value,
    );
    final node = (await nodes.getList()).dataOrNull!.first;
    expect(node.key, 'm1');
    expect(node.path, 'rooms/a/messages/m1');
    expect(node.value, {'text': 'Hi', 'rank': 2});
    expect('$node', 'DatabaseNode(rooms/a/messages/m1)');
    final same = (await nodes.child('m1').get()).dataOrNull!;
    expect((same.key, same.path), (node.key, node.path));
  });

  test('the fields of an array are its children', () {
    const node = DatabaseNode(key: 'a', path: 'a', value: ['x', null, 'z']);
    expect(node.fields, {'0': 'x', '2': 'z'});
  });

  test('a list that is one value is a failure, not empty', () async {
    stub.tree = {
      'rooms': {
        'a': {'messages': 'just text'},
      },
    };
    for (final result in [await messages.getList(), await messages.getPage()]) {
      expect(codeOf(result), DatabaseErrorCode.parse);
      expect(result.errorOrNull?.path, 'rooms/a/messages');
      expect('${result.errorOrNull}', isNot(contains('just text')));
    }
  });

  test('a whole number is an int at every depth, others stay', () {
    expect(
      decodeValue({
        'whole': 5.0,
        'negative': -5.0,
        'zero': -0.0,
        'list': [
          1.0,
          {'deep': 2.0},
        ],
        'last exact': 9007199254740992.0,
      }),
      {
        'whole': isA<int>().having((n) => n, 'value', 5),
        'negative': isA<int>().having((n) => n, 'value', -5),
        'zero': isA<int>().having((n) => n, 'value', 0),
        'list': [
          isA<int>(),
          {'deep': isA<int>()},
        ],
        'last exact': isA<int>(),
      },
    );
    for (final number in [
      5.5,
      -0.1,
      9007199254740994.0,
      1e300,
      double.infinity,
    ]) {
      expect(decodeValue(number), same(number));
    }
  });

  test('maps inside of a value have keys of type String', () async {
    stub.tree = {
      'a': {
        'list': [
          {'b': 1},
        ],
      },
    };
    final value = DatabaseValueRef<Object>(
      db,
      path: 'a',
      fromNode: (node) => node.value,
      toValue: (value) => value,
    );
    final data = (await value.get()).dataOrNull! as Map<String, Object?>;
    expect((data['list']! as List).single, isA<Map<String, Object?>>());
  });

  test('a child that does not fit is a failure with its path', () async {
    stub.tree = treeOf({
      'm1': {'text': 'Hi'},
      'm2': {'text': 5},
    });
    final result = await messages.getList();
    expect(codeOf(result), DatabaseErrorCode.parse);
    expect(result.errorOrNull?.path, 'rooms/a/messages/m2');
    expect(reported, [result.errorOrNull]);
  });

  test('a value where fields were expected is one too', () async {
    stub.tree = treeOf({'m1': 'just text'});
    final result = await messages.child('m1').get();
    expect(codeOf(result), DatabaseErrorCode.parse);
    expect(result.errorOrNull?.message, contains('no fields'));
    expect(result.errorOrNull?.path, 'rooms/a/messages/m1');
  });

  test('a rejected read is a failure, and nobody is told', () async {
    stub.onGet = () => throw databaseException('permission-denied');
    final result = await messages.child('m1').get();
    expect(codeOf(result), DatabaseErrorCode.permissionDenied);
    expect(result.errorOrNull?.path, 'rooms/a/messages/m1');
    expect(reported, isEmpty);
  });

  test('a read that fails without a connection is offline', () async {
    stub.isConnected = false;
    for (final code in ['permission-denied', 'unknown']) {
      stub.onGet = () => throw databaseException(code, message: 'odd');
      final result = await messages.getList();
      expect(codeOf(result), DatabaseErrorCode.unavailable, reason: code);
      expect(result.errorOrNull?.cause, isNotNull);
      expect(result.errorOrNull?.path, 'rooms/a/messages');
    }
  });

  test('a clear error is not blamed on the connection', () async {
    stub
      ..isConnected = false
      ..onGet = () => throw databaseException('index-not-defined');
    expect(codeOf(await messages.getList()), DatabaseErrorCode.indexNotDefined);
  });

  test('an error stays as it is when the connection is not known', () {
    fakeAsync((async) {
      stub
        ..isConnected = null
        ..onGet = () => throw databaseException('permission-denied');
      DatabaseResult<Object?>? result;
      unawaited(messages.getList().then((value) => result = value));
      async.elapse(const Duration(milliseconds: 1100));
      expect(codeOf(result!), DatabaseErrorCode.permissionDenied);
    });
  });

  for (final (isConnected, code) in [
    (true, DatabaseErrorCode.timeout),
    (false, DatabaseErrorCode.unavailable),
  ]) {
    test('a read that gets no answer is $code', () {
      fakeAsync((async) {
        stub
          ..isConnected = isConnected
          ..onGet = () => Completer<void>().future;
        DatabaseResult<Object?>? result;
        unawaited(messages.child('m1').get().then((value) => result = value));
        async.elapse(const Duration(milliseconds: 9900));
        expect(result, isNull);
        async.elapse(const Duration(milliseconds: 200));
        expect(codeOf(result!), code);
      });
    });
  }

  group('a rejected read of a sorted list', () {
    Future<String?> messageOn(
      TargetPlatform platform,
      DatabaseQuery<Message> query,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      stub.onGet = () =>
          throw databaseException('permission-denied', message: 'No.');
      return (await query.getList()).errorOrNull?.message;
    }

    test('mentions the index on Apple platforms', () async {
      final byRank = messages.orderByChild('rank');
      for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
        expect(
          await messageOn(platform, byRank),
          allOf(startsWith('No. '), contains('".indexOn": "rank"')),
        );
      }
      expect(
        await messageOn(TargetPlatform.iOS, messages.orderByValue()),
        contains('".indexOn": ".value"'),
      );
    });

    test('does not where a missing index has its own code', () async {
      expect(
        await messageOn(TargetPlatform.android, messages.orderByChild('rank')),
        'No.',
      );
    });

    test('does not for an order by key, which needs no index', () async {
      expect(await messageOn(TargetPlatform.iOS, messages), 'No.');
    });
  });

  test('a listener that throws changes nothing', () async {
    final db = stub.open(
      config: DatabaseConfig(onUnexpectedError: (_) => throw StateError('no')),
    );
    stub.onGet = () => throw databaseException('unknown');
    expect(codeOf(await messagesOf(db).getList()), DatabaseErrorCode.unknown);
  });
}
