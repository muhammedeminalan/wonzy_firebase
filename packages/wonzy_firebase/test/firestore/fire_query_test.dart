// What was written shows in the next read.
// ignore_for_file: unused_result

import 'package:cloud_firestore/cloud_firestore.dart'
    show FieldPath, FieldValue, Timestamp;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

import '../support/club.dart';
import '../support/firestore_stubs.dart';

/// The orders and cursors among the [calls] of the SDK.
List<String> sorting(List<String> calls) => [
  for (final call in calls)
    if (call != 'filter' && !call.startsWith('limit')) call,
];

void main() {
  late FakeFirebaseFirestore db;
  late CollectionRef<String> things;

  setUp(() async {
    db = FakeFirebaseFirestore();
    things = CollectionRef<String>(
      WonzyFire(db),
      path: 'things',
      fromDoc: (doc) => doc.id,
      toMap: (_) => {},
    );
    await db.doc('things/a').set({
      'size': 1,
      'tags': ['x', 'y'],
      'at': Timestamp(1, 5000),
      'address': {'city': 'Izmir'},
      'note': null,
    });
    await db.doc('things/b').set({
      'size': 2,
      'tags': ['y'],
      'at': Timestamp(2, 0),
      'address': {'city': 'Ankara'},
      'note': 'n',
    });
    await db.doc('things/c').set({'size': 3, 'tags': <String>[], 'note': 'm'});
  });

  final filters =
      <String, (FireFilter Function(DocFields fields), List<String>)>{
        'isEqualTo': ((f) => f['size'].isEqualTo(2), ['b']),
        'isEqualTo null': ((f) => f['note'].isEqualTo(null), ['a']),
        'isNotEqualTo': ((f) => f['size'].isNotEqualTo(2), ['a', 'c']),
        'isNotEqualTo null': ((f) => f['note'].isNotEqualTo(null), ['b', 'c']),
        'isLessThan': ((f) => f['size'].isLessThan(2), ['a']),
        'isLessThanOrEqualTo': (
          (f) => f['size'].isLessThanOrEqualTo(2),
          ['a', 'b'],
        ),
        'isGreaterThan': ((f) => f['size'].isGreaterThan(2), ['c']),
        'isGreaterThanOrEqualTo': (
          (f) => f['size'].isGreaterThanOrEqualTo(2),
          ['b', 'c'],
        ),
        'isIn': ((f) => f['size'].isIn([1, 3]), ['a', 'c']),
        'isNotIn': ((f) => f['size'].isNotIn([1, 3]), ['b']),
        'contains': ((f) => f['tags'].contains('x'), ['a']),
        'containsAny': ((f) => f['tags'].containsAny(['x', 'y']), ['a', 'b']),
        'a field in a map': (
          (f) => f['address.city'].isEqualTo('Izmir'),
          ['a'],
        ),
        'a time with microseconds': (
          (f) => f['at'].isEqualTo(
            DateTime.fromMicrosecondsSinceEpoch(1000005, isUtc: true),
          ),
          ['a'],
        ),
      };
  for (final MapEntry(key: label, value: (filter, ids)) in filters.entries) {
    test('filters by $label', () async {
      expect((await things.where(filter).getList()).dataOrNull, ids);
    });
  }

  group('composite filters', () {
    final size = const DocFields()['size'];
    final note = const DocFields()['note'];
    final tags = const DocFields()['tags'];
    final cases = <String, (FireFilter, List<String>)>{
      '|': (size.isEqualTo(1) | size.isEqualTo(3), ['a', 'c']),
      '&': (size.isGreaterThan(1) & note.isEqualTo('m'), ['c']),
      '& before |': (
        size.isEqualTo(3) | size.isEqualTo(1) & note.isEqualTo('n'),
        ['c'],
      ),
      'brackets': (
        (size.isEqualTo(3) | size.isEqualTo(2)) & note.isEqualTo('n'),
        ['b'],
      ),
      'every operator inside': (
        size.isLessThan(1) |
            size.isGreaterThanOrEqualTo(4) |
            tags.contains('x') & note.isEqualTo(null) |
            tags.containsAny(['y']) &
                note.isNotEqualTo(null) &
                size.isNotEqualTo(9) &
                size.isLessThanOrEqualTo(2) &
                size.isIn([2]) &
                size.isNotIn([3]) &
                size.isGreaterThan(0),
        ['a', 'b'],
      ),
    };
    for (final MapEntry(key: label, value: (filter, ids)) in cases.entries) {
      test(label, () async {
        expect((await things.where((_) => filter).getList()).dataOrNull, ids);
      });
    }

    test('are all used, together with single ones', () async {
      final query = things
          .where((_) => size.isEqualTo(1) | size.isEqualTo(2))
          .where((_) => tags.contains('y'))
          .where((_) => note.isEqualTo('n') | note.isEqualTo('m'));

      expect((await query.getList()).dataOrNull, ['b']);
    });

    test('reach the SDK in one call', () {
      // Older versions of it keep only the last filter.
      final calls = <String>[];
      CollectionRef<String>(
            WonzyFire(
              StubFirestore(onCollection: () => RecordingCollection(calls, [])),
            ),
            path: 'things',
            fromDoc: (doc) => doc.id,
            toMap: (_) => {},
          )
          .where((_) => size.isEqualTo(1) | size.isEqualTo(2))
          .where((_) => size.isEqualTo(1) | size.isEqualTo(3))
          .nativeQuery;

      expect(calls, ['filter']);
    });

    test('have a text that shows how they are joined', () {
      expect(
        '${size.isEqualTo(1) & size.isEqualTo(2) & size.isEqualTo(3)}',
        '(size isEqualTo 1 & size isEqualTo 2 & size isEqualTo 3)',
      );
      expect(
        '${size.isEqualTo(1) | size.isEqualTo(2) & size.isEqualTo(3)}',
        '(size isEqualTo 1 | (size isEqualTo 2 & size isEqualTo 3))',
      );
    });

    test('take up to 30 conditions', () async {
      FireFilter any(int count) => [
        for (var i = 0; i < count; i++) size.isEqualTo(i),
      ].reduce((a, b) => a | b);

      final thirty = await things.where((_) => any(30)).getList();
      final more = await things.where((_) => any(31)).getList();

      expect(thirty.dataOrNull, ['a', 'b', 'c']);
      expect(more.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
    });
  });

  test('every filter and every order counts', () async {
    final query = things
        .where((f) => f['size'].isGreaterThan(1))
        .where((f) => f['tags'].contains('y'));

    expect((await query.getList()).dataOrNull, ['b']);
    expect(
      (await things.orderBy((f) => f['size'].descending()).getList())
          .dataOrNull,
      ['c', 'b', 'a'],
    );
    expect(
      (await things.orderBy((f) => f['size'].ascending()).limit(2).getList())
          .dataOrNull,
      ['a', 'b'],
    );
  });

  test('a query does not change the one it was made from', () async {
    things
      ..where((f) => f['size'].isEqualTo(1))
      ..limit(1);

    expect((await things.getList()).dataOrNull, hasLength(3));
  });

  test('getPage walks through the query', () async {
    final query = things.orderBy((f) => f['size'].descending());

    final first = (await query.getPage(limit: 2)).dataOrNull!;
    final second = (await query.getPage(
      limit: 2,
      after: first.next,
    )).dataOrNull!;

    expect(first.items, ['c', 'b']);
    expect(first.hasMore, isTrue);
    expect(second.items, ['a']);
    expect(second.hasMore, isFalse);
  });

  test('getPage uses the page size and the probe of the settings', () async {
    final pages = CollectionRef<String>(
      WonzyFire(
        db,
        config: const FireConfig(pageSize: 3, pageProbe: PageProbe.optimistic),
      ),
      path: 'things',
      fromDoc: (doc) => doc.id,
      toMap: (_) => {},
    );

    final page = (await pages.getPage()).dataOrNull!;

    expect(page.items, hasLength(3));
    expect(page.hasMore, isTrue);
  });

  test('watchList follows the query', () async {
    final events = things
        .where((f) => f['size'].isLessThan(3))
        .watchList()
        .map((event) => event.dataOrNull);

    final expectation = expectLater(
      events,
      emitsInOrder([
        ['a', 'b'],
        ['a'],
      ]),
    );
    await pumpEventQueue();
    await db.doc('things/b').update({'size': 4});
    await expectation;
  });

  group('getPage sorts both pages by', () {
    // Firestore sorts by the field of a range itself. The SDK does not know it
    // when it starts after a document, so the page after would be wrong.
    Future<List<String>> ordersOf(
      FireQuery<String, DocFields> Function(CollectionRef<String> things) build,
    ) async {
      final calls = <String>[];
      final docs = [
        StubSnapshot({'size': 1}),
        StubSnapshot({'size': 2}, id: 'b'),
      ];
      final query = build(
        CollectionRef<String>(
          WonzyFire(
            StubFirestore(onCollection: () => RecordingCollection(calls, docs)),
          ),
          path: 'things',
          fromDoc: (doc) => doc.id,
          toMap: (_) => {},
        ),
      );
      final first = (await query.getPage(limit: 1)).dataOrNull!;
      final orders = sorting(calls);
      calls.clear();
      await query.getPage(limit: 1, after: first.next);

      expect(sorting(calls), [...orders, 'after a']);
      return orders;
    }

    for (final (label, filter) in <(String, FireFilter Function(DocFields f))>[
      ('<', (f) => f['size'].isLessThan(3)),
      ('<=', (f) => f['size'].isLessThanOrEqualTo(3)),
      ('>', (f) => f['size'].isGreaterThan(0)),
      ('>=', (f) => f['size'].isGreaterThanOrEqualTo(0)),
      ('!=', (f) => f['size'].isNotEqualTo(3)),
      ('!= null', (f) => f['size'].isNotEqualTo(null)),
      ('not in', (f) => f['size'].isNotIn([3])),
    ]) {
      test('the field of a filter with $label', () async {
        expect(await ordersOf((things) => things.where(filter)), ['size up']);
      });
    }

    test('nothing for a filter that does not sort', () async {
      expect(
        await ordersOf(
          (things) => things
              .where((f) => f['size'].isEqualTo(1))
              .where((f) => f['size'].isIn([1]))
              .where((f) => f['tags'].contains('x'))
              .where((f) => f['note'].isEqualTo(null))
              .where((f) => f.documentId.isGreaterThan('a')),
        ),
        isEmpty,
      );
    });

    test('the fields inside a composite filter', () async {
      expect(
        await ordersOf(
          (things) => things.where(
            (f) =>
                f['size'].isGreaterThan(0) |
                f['note'].isLessThan('x') & f['tags'].contains('y'),
          ),
        ),
        ['note up', 'size up'],
      );
    });

    test('a field once, when the caller sorts by it', () async {
      expect(
        await ordersOf(
          (things) => things
              .where((f) => f['size'].isGreaterThan(0))
              .where((f) => f['size'].isLessThan(9))
              .orderBy((f) => f['size'].descending()),
        ),
        ['size down'],
      );
    });

    test('several fields by name, in the last direction', () async {
      expect(
        await ordersOf(
          (things) => things
              .where((f) => f['size'].isGreaterThan(0))
              .where((f) => f['address.zip'].isGreaterThan(0))
              .where((f) => f['address'].isGreaterThan(0))
              .where((f) => f['address.city'].isGreaterThan(0))
              .orderBy((f) => f['note'].descending()),
        ),
        [
          'note down',
          'address down',
          'address.city down',
          'address.zip down',
          'size down',
        ],
      );
    });
  });

  group('bounds', () {
    late List<String> calls;
    late CollectionRef<String> recorded;

    setUp(() {
      calls = [];
      recorded = CollectionRef<String>(
        WonzyFire(
          StubFirestore(onCollection: () => RecordingCollection(calls, [])),
        ),
        path: 'things',
        fromDoc: (doc) => doc.id,
        toMap: (_) => {},
      );
    });

    test('of several orders make up one position', () {
      recorded
          .orderBy((f) => f['city'].ascending(startAt: 'A', endBefore: 'B'))
          .orderBy((f) => f['size'].descending(startAt: 9))
          .orderBy((f) => f['name'].ascending())
          .nativeQuery;

      expect(calls, [
        'city up',
        'size down',
        'name up',
        'startAt A, 9',
        'endBefore B',
      ]);
    });

    test('exist for both sides, with and without the value', () {
      recorded
          .orderBy((f) => f['size'].descending(startAfter: 9, endAt: 1))
          .nativeQuery;

      expect(calls, ['size down', 'startAfter 9', 'endAt 1']);
    });

    test('are encoded as the field is', () {
      final level = FieldRef<Duration>(const [
        'level',
      ], encode: (value) => value.inSeconds);

      recorded
          .orderBy(
            (f) => level.ascending(
              startAt: const Duration(minutes: 1),
              endAt: const Duration(minutes: 2),
            ),
          )
          .nativeQuery;
      expect(calls, ['level up', 'startAt 60', 'endAt 120']);

      calls.clear();
      recorded
          .orderBy(
            (f) => level.ascending(
              startAfter: const Duration(minutes: 1),
              endBefore: const Duration(minutes: 2),
            ),
          )
          .nativeQuery;
      expect(calls, ['level up', 'startAfter 60', 'endBefore 120']);
    });

    test('stay when the pages need further orders', () async {
      await recorded
          .where((f) => f['name'].isNotEqualTo('x'))
          .orderBy((f) => f['size'].ascending(startAt: 1))
          .getPage();

      expect(sorting(calls), ['size up', 'name up', 'startAt 1']);
    });

    test('limitToLast is the last call, and replaces limit', () {
      final sorted = recorded.orderBy((f) => f['size'].ascending(endAt: 5));

      sorted.limit(2).limitToLast(3).nativeQuery;
      expect(calls, ['size up', 'endAt 5', 'last 3']);

      calls.clear();
      sorted.limitToLast(3).limit(2).nativeQuery;
      expect(calls, ['size up', 'endAt 5', 'limit 2']);
    });
  });

  test('limitToLast returns the end of the list, in its order', () async {
    final last = await things
        .orderBy((f) => f['size'].ascending())
        .limitToLast(2)
        .getList();

    expect(last.dataOrNull, ['b', 'c']);
  });

  final badQueries = <String, FireQuery<String, DocFields> Function()>{
    'a bad condition in a composite': () => things.where(
      (f) => f['size'].isEqualTo(1) | f['size'].isLessThan(null),
    ),
    '< null': () => things.where((f) => f['size'].isLessThan(null)),
    '<= null': () => things.where((f) => f['size'].isLessThanOrEqualTo(null)),
    '> null': () => things.where((f) => f['size'].isGreaterThan(null)),
    '>= null': () =>
        things.where((f) => f['size'].isGreaterThanOrEqualTo(null)),
    'contains null': () => things.where((f) => f['tags'].contains(null)),
    'a value that is converted to null': () => things.where(
      (_) => FieldRef<int>(const ['size'], encode: (_) => null).isEqualTo(1),
    ),
    '31 values for a list': () =>
        things.where((f) => f['tags'].containsAny(List.generate(31, (i) => i))),
    'no values': () => things.where((f) => f['size'].isIn([])),
    '31 values': () =>
        things.where((f) => f['size'].isIn(List.generate(31, (i) => i))),
    '11 excluded values': () =>
        things.where((f) => f['size'].isNotIn(List.generate(11, (i) => i))),
    'no field name': () => things.where((f) => f[''].isEqualTo(1)),
    'a limit of 0': () => things.limit(0),
    'limitToLast without an order': () => things.limitToLast(1),
    'a bound after an order without one': () => things
        .orderBy((f) => f['size'].ascending())
        .orderBy((f) => f['note'].ascending(startAt: 'a')),
    'an order without a bound between two with one': () => things
        .orderBy((f) => f['size'].ascending(startAt: 1))
        .orderBy((f) => f['note'].ascending())
        .orderBy((f) => f['at'].ascending(startAt: 2)),
    'startAt and startAfter': () => things
        .orderBy((f) => f['size'].ascending(startAt: 1))
        .orderBy((f) => f['note'].ascending(startAfter: 'a')),
    'endAt and endBefore': () =>
        things.orderBy((f) => f['size'].ascending(endAt: 1, endBefore: 2)),
  };
  for (final MapEntry(key: label, value: query) in badQueries.entries) {
    test('a query with $label is an invalid argument', () async {
      final results = [
        await query().getList(),
        await query().getPage(),
        await query().watchList().first,
      ];

      expect(
        results.map((result) => result.errorOrNull?.code),
        everyElement(FirestoreErrorCode.invalidArgument),
      );
      expect(() => query().nativeQuery, throwsA(isA<FirestoreError>()));
    });
  }

  test('as many values as Firestore takes are fine', () async {
    final thirty = List.generate(30, (i) => i);

    final results = [
      await things.where((f) => f['size'].isIn(thirty)).getList(),
      await things.where((f) => f['tags'].containsAny(thirty)).getList(),
      await things.where((f) => f['size'].isNotIn(thirty.take(10))).getList(),
    ];

    expect(results.map((result) => result.errorOrNull), everyElement(isNull));
  });

  test('getPage refuses a query with its own limit', () async {
    final last = await things.limitToLast(2).getPage();
    expect(last.errorOrNull?.code, FirestoreErrorCode.invalidArgument);

    final result = await things.limit(2).getPage();

    expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
    expect(result.errorOrNull?.message, contains('limit'));
  });

  test('the texts name the field', () {
    const field = FieldRef<int>(['address', 'zip']);

    expect('$field', 'address.zip');
    expect('${field.isEqualTo(3)}', 'address.zip isEqualTo 3');
    expect('${field.descending()}', 'address.zip descending');
    expect('${field.ascending()}', 'address.zip ascending');
    expect('${field.set(3)}', 'address.zip: 3');
    expect('${const DocFields().documentId}', 'documentId');
  });

  test('the id can be filtered and sorted by', () async {
    expect(
      (await things.where((f) => f.documentId.isEqualTo('b')).getList())
          .dataOrNull,
      ['b'],
    );
    expect(
      (await things.orderBy((f) => f.documentId.descending()).getList())
          .dataOrNull,
      ['c', 'b', 'a'],
    );
  });

  group('a FieldRef', () {
    late CollectionRef<Club> clubs;

    setUp(() {
      clubs = CollectionRef<Club>(
        WonzyFire(db),
        path: 'clubs',
        fromDoc: Club.fromDoc,
        toMap: (club) => club.toMap(),
      );
    });

    Future<Map<String, Object?>?> change(
      List<FieldChange> Function(DocFields fields) changes,
    ) async {
      await db.doc('clubs/a').set({
        'n': 1,
        'list': [1, 2],
        'gone': true,
      });
      final result = await clubs.update('a', changes);
      expect(result.isSuccess, isTrue, reason: '$result');
      return (await db.doc('clubs/a').get()).data()?..remove('updatedAt');
    }

    test('makes every kind of change', () async {
      expect(
        await change(
          (f) => [
            f['n'].increment(1.5),
            f['gone'].delete(),
            f['list'].arrayUnion([2, 3]),
            f['address.city'].set('Izmir'),
          ],
        ),
        {
          'n': 2.5,
          'list': [1, 2, 3],
          'address': {'city': 'Izmir'},
        },
      );
      expect(
        await change(
          (f) => [
            f['list'].arrayRemove([1]),
          ],
        ),
        containsPair('list', [2]),
      );
      expect(
        await change((f) => [f['at'].serverTimestamp()]),
        containsPair('at', isA<Timestamp>()),
      );
    });

    test(
      'uses its encoder for changes and filters, but not for null',
      () async {
        FieldRef<Duration?> time(DocFields _) =>
            FieldRef(const ['time'], encode: (value) => value!.inSeconds);
        const minute = Duration(minutes: 1);

        expect(
          await change((f) => [time(f).set(minute)]),
          containsPair('time', 60),
        );
        Future<int> count(
          FireFilter Function(FieldRef<Duration?>) filter,
        ) async => (await clubs.where((f) => filter(time(f))).nativeQuery.get())
            .docs
            .length;
        expect(await count((f) => f.isEqualTo(minute)), 1);
        expect(await count((f) => f.isIn([minute])), 1);
        expect(await count((f) => f.isEqualTo(null)), 0);
        expect(
          await change((f) => [time(f).set(null)]),
          containsPair('time', null),
        );
      },
    );

    test('can name a field that contains a dot', () async {
      final transaction = StubTransaction();
      final fire = WonzyFire(
        StubFirestore(onTransaction: (body, _) => body(transaction)),
      );
      final clubs = CollectionRef<Club>(
        fire,
        path: 'clubs',
        fromDoc: Club.fromDoc,
        toMap: (club) => club.toMap(),
      );

      await fire.runTransaction((transaction) async {
        clubs
            .inTransaction(transaction)
            .update(
              'a',
              (f) => [
                const FieldRef<int>(['a.b']).set(1),
                f['a.b'].set(2),
              ],
            );
      });

      expect(transaction.writes.single.$2, {
        FieldPath(const ['a.b']): 1,
        'a.b': 2,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  });
}
