import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/src/query_shape.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

import 'support/database_stubs.dart';
import 'support/message.dart';

void main() {
  late StubDatabase stub;
  late DatabaseListRef<Message> messages;

  setUp(() {
    stub = StubDatabase();
    messages = messagesOf(stub.open());
  });

  group('the SDK gets', () {
    Future<List<Map<String, dynamic>>> sent(
      DatabaseQuery<Message> query,
    ) async {
      expect((await query.getList()).isSuccess, isTrue);
      return stub.queries.single;
    }

    test('the order first, then the bounds and the limit', () async {
      expect(
        await sent(
          messages.orderByChild(
            'from/age',
            startAt: 18,
            endBefore: 65,
            limitToLast: 5,
          ),
        ),
        [
          {'type': 'orderBy', 'name': 'orderByChild', 'path': 'from/age'},
          {'type': 'cursor', 'name': 'startAt', 'value': 18},
          {'type': 'cursor', 'name': 'endBefore', 'value': 65},
          {'type': 'limit', 'name': 'limitToLast', 'limit': 5},
        ],
      );
    });

    test('a start and an end for equalTo', () async {
      expect(await sent(messages.orderByValue(equalTo: 'x', limitToFirst: 2)), [
        {'type': 'orderBy', 'name': 'orderByValue'},
        {'type': 'cursor', 'name': 'startAt', 'value': 'x'},
        {'type': 'cursor', 'name': 'endAt', 'value': 'x'},
        {'type': 'limit', 'name': 'limitToFirst', 'limit': 2},
      ]);
    });

    test('keys as bounds of an order by key', () async {
      expect(await sent(messages.orderByKey(startAt: 'a', endAt: 'b')), [
        {'type': 'orderBy', 'name': 'orderByKey'},
        {'type': 'cursor', 'name': 'startAt', 'value': 'a'},
        {'type': 'cursor', 'name': 'endAt', 'value': 'b'},
      ]);
    });

    test('one child more for a key that is not in', () async {
      final query = messages.orderByKey(startAfter: 'a', limitToFirst: 2);
      expect(await sent(query), [
        {'type': 'orderBy', 'name': 'orderByKey'},
        {'type': 'cursor', 'name': 'startAt', 'value': 'a'},
        {'type': 'limit', 'name': 'limitToFirst', 'limit': 3},
      ]);
      // The query for everything else is the one of the SDK.
      await query.nativeQuery.get();
      expect(stub.queries.last.skip(1), [
        {'type': 'cursor', 'name': 'startAfter', 'value': 'a'},
        {'type': 'limit', 'name': 'limitToFirst', 'limit': 2},
      ]);
    });

    test('an order by key for the list itself', () async {
      expect(await sent(messages), [
        {'type': 'orderBy', 'name': 'orderByKey'},
      ]);
    });
  });

  group('a bound that is not in, with keys between two numbers', () {
    const keys = ['0', '-0', '1', '01', '001', '2', '9', '09', 'a', 'b'];
    final queries = {
      (DatabaseListRef<Message> m) => m.orderByKey(startAfter: '9'): [
        ...['09', 'a', 'b'],
      ],
      (DatabaseListRef<Message> m) => m.orderByKey(endBefore: '1'): [
        ...['0', '-0'],
      ],
      (DatabaseListRef<Message> m) =>
          m.orderByKey(startAfter: '1', limitToFirst: 2): [
        '01',
        '001',
      ],
      (DatabaseListRef<Message> m) =>
          m.orderByKey(startAfter: '3', limitToFirst: 1): [
        '9',
      ],
      (DatabaseListRef<Message> m) =>
          m.orderByKey(startAfter: '9', limitToLast: 2): [
        'a',
        'b',
      ],
      (DatabaseListRef<Message> m) =>
          m.orderByKey(endBefore: '2', limitToLast: 2): [
        '01',
        '001',
      ],
      (DatabaseListRef<Message> m) =>
          m.orderByKey(endBefore: '8', limitToLast: 1): [
        '2',
      ],
    };
    for (final (index, MapEntry(key: query, value: expected))
        in queries.entries.indexed) {
      for (final platform in [TargetPlatform.iOS, TargetPlatform.windows]) {
        test('loses nothing on ${platform.name}, $index', () async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          stub.tree = treeOf({
            for (final key in keys) key: {'text': key},
          });
          final list = (await query(messages).getList()).dataOrNull!;
          expect([for (final message in list) message.text], expected);
        });
      }
    }
  });

  group('no read, page or stream starts with', () {
    final wrong = {
      'two starts': (DatabaseListRef<Message> m) =>
          m.orderByChild('rank', startAt: 1, startAfter: 2),
      'two ends': (DatabaseListRef<Message> m) =>
          m.orderByChild('rank', endAt: 1, endBefore: 2),
      'equalTo and a start': (DatabaseListRef<Message> m) =>
          m.orderByValue(equalTo: 1, startAt: 1),
      'equalTo and an end': (DatabaseListRef<Message> m) =>
          m.orderByValue(equalTo: 1, endBefore: 1),
      'two limits': (DatabaseListRef<Message> m) =>
          m.orderByKey(limitToFirst: 1, limitToLast: 1),
      'no children': (DatabaseListRef<Message> m) =>
          m.orderByKey(limitToFirst: 0),
      'a field that cannot be one': (DatabaseListRef<Message> m) =>
          m.orderByChild('a.b'),
      'no field': (DatabaseListRef<Message> m) => m.orderByChild(''),
      'a key that cannot be one': (DatabaseListRef<Message> m) =>
          m.orderByKey(startAt: 'a/b'),
      'a bound that is a time': (DatabaseListRef<Message> m) =>
          m.orderByChild('at', startAt: DateTime(2026)),
      'a bound that is no number': (DatabaseListRef<Message> m) =>
          m.orderByChild('at', endAt: double.nan),
    };
    for (final MapEntry(key: name, value: query) in wrong.entries) {
      test(name, () async {
        final results = [
          await query(messages).getList(),
          await query(messages).getPage(),
          await query(messages).watchList().single,
        ];
        for (final result in results) {
          expect(result.errorOrNull?.code, DatabaseErrorCode.invalidArgument);
          expect(result.errorOrNull?.path, 'rooms/a/messages');
        }
        expect(stub.queries, isEmpty);
        expect(stub.watched, isEmpty);
        expect(
          () => query(messages).nativeQuery,
          throwsA(isA<DatabaseError>()),
        );
      });
    }
  });

  test('a bound can be false, the empty text or zero', () async {
    for (final bound in [false, '', 0]) {
      final query = messages.orderByChild('rank', endBefore: bound);
      expect((await query.getList()).isSuccess, isTrue, reason: '$bound');
    }
  });

  test('an error about a bound does not repeat it', () async {
    final results = [
      await messages.orderByKey(startAt: 'ada@example.com').getList(),
      await messages
          .orderByChild('mail', equalTo: ['ada@example.com'])
          .getList(),
    ];
    for (final result in results) {
      expect('${result.errorOrNull}', isNot(contains('ada')));
    }
  });

  test('shapes with the same content are equal, others are not', () {
    // Each has one thing of its own.
    List<QueryShape> shapes() => [
      const QueryShape(),
      const QueryShape(order: QueryOrder.value),
      const QueryShape(order: QueryOrder.child, child: 'a'),
      const QueryShape(order: QueryOrder.child, child: 'b'),
      for (final bound in ['a', 'b']) ...[
        QueryShape(startAt: bound),
        QueryShape(startAfter: bound),
        QueryShape(endAt: bound),
        QueryShape(endBefore: bound),
        QueryShape(equalTo: bound),
      ],
      const QueryShape(limitToFirst: 1),
      const QueryShape(limitToLast: 1),
    ];
    expect(shapes(), shapes());
    expect(shapes().map((s) => s.hashCode), shapes().map((s) => s.hashCode));
    expect(shapes().toSet(), hasLength(shapes().length));
  });

  test('keys are compared as the database does', () {
    // The order of the docs: whole numbers of 32 bits by value, then the rest.
    const sorted = [
      '-2147483648',
      '-1',
      '0',
      '1',
      '01',
      '000000000000001',
      '2',
      '10',
      '2147483647',
      '-',
      '-2147483649',
      '-Nx',
      '2147483648',
      '99999999999',
      'Z',
      'a',
      'a1',
      'b',
    ];
    final shuffled = sorted.reversed.toList()..sort(compareKeys);
    expect(shuffled, sorted);
    expect(compareKeys('a', 'a'), 0);
    expect(compareKeys('7', '7'), 0);
  });

  test('the value that a child is sorted by', () {
    const node = DatabaseNode(
      key: 'k',
      path: 'k',
      value: {
        'a': {'b': 1},
        'list': ['x', 'y'],
      },
    );
    Object? by(String child) =>
        QueryShape(order: QueryOrder.child, child: child).sortValueOf(node);
    expect(by('a/b'), 1);
    expect(by('a/b/c'), isNull);
    expect(by('c'), isNull);
    expect(by('list/1'), 'y');
    expect(by('list/2'), isNull);
    expect(by('list/x'), isNull);
    expect(by('list/-1'), isNull);
    expect(const QueryShape().sortValueOf(node), 'k');
    expect(
      const QueryShape(order: QueryOrder.value).sortValueOf(node),
      node.value,
    );
  });

  test('the SDK is one step away', () {
    expect(messages.nativeReference.path, 'rooms/a/messages');
    expect(messages.child('b').nativeReference.path, 'rooms/a/messages/b');
    expect(messages.nativeQuery.path, 'rooms/a/messages');
  });
}
