import 'package:cloud_firestore/cloud_firestore.dart'
    show FieldPath, FieldValue, Timestamp;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

import '../support/club.dart';
import '../support/firestore_stubs.dart';

enum _Kind { sport, art }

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
      'kind': 'sport',
      'at': Timestamp(1, 5000),
      'address': {'city': 'Izmir'},
      'note': null,
    });
    await db.doc('things/b').set({
      'size': 2,
      'tags': ['y'],
      'kind': 'art',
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
        'an enum': ((f) => f['kind'].isEqualTo(_Kind.art), ['b']),
        'a list of enums': ((f) => f['kind'].isIn(_Kind.values), ['a', 'b']),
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

  final badQueries = <String, FireQuery<String, DocFields> Function()>{
    'no values': () => things.where((f) => f['size'].isIn([])),
    '31 values': () =>
        things.where((f) => f['size'].isIn(List.generate(31, (i) => i))),
    '11 excluded values': () =>
        things.where((f) => f['size'].isNotIn(List.generate(11, (i) => i))),
    'no field name': () => things.where((f) => f[''].isEqualTo(1)),
    'a limit of 0': () => things.limit(0),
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

  test('getPage refuses a query with its own limit', () async {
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
            f['kind'].set(_Kind.art),
          ],
        ),
        {
          'n': 2.5,
          'list': [1, 2, 3],
          'address': {'city': 'Izmir'},
          'kind': 'art',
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
