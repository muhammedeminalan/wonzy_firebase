import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/testing.dart';

typedef _Json = Map<String, dynamic>;

/// What the contract suite does not reach through typed collections.
void main() {
  late FakeFirestore db;
  setUp(() => db = FakeFirestore());

  Future<List<String>> ids(Query<_Json> query) async => [
    for (final doc in (await query.get()).docs) doc.id,
  ];

  Future<void> save(Map<String, _Json> docs, {String path = 'things'}) async {
    for (final MapEntry(key: id, value: fields) in docs.entries) {
      await db.collection(path).doc(id).set(fields);
    }
  }

  test('every operator compares values of one type only', () async {
    await save({
      'a': {'n': 1},
      'b': {'n': 2},
      'c': {'n': 3},
      'null': {'n': null},
      'text': {'n': '2'},
      'none': {},
    });
    final things = db.collection('things');

    expect(await ids(things.where('n', isEqualTo: 2)), ['b']);
    expect(await ids(things.where('n', isNotEqualTo: 2)), ['a', 'c', 'text']);
    expect(await ids(things.where('n', isLessThan: 2)), ['a']);
    expect(await ids(things.where('n', isLessThanOrEqualTo: 2)), ['a', 'b']);
    expect(await ids(things.where('n', isGreaterThan: 2)), ['c']);
    expect(await ids(things.where('n', isGreaterThanOrEqualTo: 2)), ['b', 'c']);
    expect(await ids(things.where('n', whereIn: [1, '2', 9])), ['a', 'text']);
    expect(await ids(things.where('n', whereNotIn: [1, 2])), ['c', 'text']);
    expect(await ids(things.where('n', isNull: true)), ['null']);
    expect(await ids(things.where('n', isNull: false)), [
      'a',
      'b',
      'c',
      'text',
    ]);
  });

  test('operators for lists', () async {
    await save({
      'a': {
        'tags': [1, 2],
      },
      'b': {
        'tags': [3],
      },
      'text': {'tags': 1},
    });
    final things = db.collection('things');

    expect(await ids(things.where('tags', arrayContains: 1)), ['a']);
    expect(await ids(things.where('tags', arrayContainsAny: [2, 3])), [
      'a',
      'b',
    ]);
  });

  test('a filter on the id takes ids, paths and references', () async {
    await save({'a': {}, 'b': {}, 'c': {}});
    await save({'x': {}}, path: 'things/a/parts');
    final things = db.collection('things');
    final id = FieldPath.documentId;

    expect(await ids(things.where(id, isEqualTo: 'b')), ['b']);
    expect(await ids(things.where(id, whereIn: [things.doc('c')])), ['c']);
    expect(await ids(things.where(id, isGreaterThan: 'a')), ['b', 'c']);
    final parts = db.collectionGroup('parts');
    expect(await ids(parts.where(id, isEqualTo: 'things/a/parts/x')), ['x']);
    await expectLater(
      ids(parts.where(id, isEqualTo: 'x')),
      throwsArgumentError,
    );
  });

  test('a reference can be stored and searched', () async {
    final owner = db.doc('users/a');
    await save({
      'a': {'owner': owner},
      'b': {'owner': db.doc('users/b')},
    });

    final query = db.collection('things').where('owner', isEqualTo: owner);

    expect(await ids(query), ['a']);
    expect((await query.get()).docs.single.data()['owner'], owner);
  });

  test('inequalities sort by their fields, by name, and then the id', () async {
    await save({
      'a': {'x': 2, 'y': 1},
      'b': {'x': 1, 'y': 2},
      'c': {'x': 1, 'y': 1},
      'd': {'x': 1, 'y': 1},
      'e': {'x': 1},
    });
    final query = db
        .collection('things')
        .where('y', isGreaterThan: 0)
        .where('x', isGreaterThan: 0);

    expect(await ids(query), ['c', 'd', 'b', 'a']);
    expect(await ids(query.orderBy('y', descending: true)), [
      'b',
      'a',
      'd',
      'c',
    ]);
  });

  test('an order leaves out documents without its field', () async {
    await save({
      'a': {'n': 1},
      'b': {},
      'c': {'n': null},
    });

    expect(await ids(db.collection('things').orderBy('n')), ['c', 'a']);
  });

  test('NaN is only found by asking for it', () async {
    await save({
      'a': {'n': double.nan},
      'b': {'n': 0},
    });
    final things = db.collection('things');
    expect(await ids(things.where('n', isLessThan: 1)), ['b']);
    expect(await ids(things.where('n', isLessThan: double.nan)), isEmpty);
    expect(await ids(things.where('n', whereIn: [double.nan, 0])), ['b']);
    expect(await ids(things.where('n', isEqualTo: double.nan)), ['a']);
  });

  test('the cache forgets what the server does not find any more', () async {
    final things = db.collection('things');
    await save({
      'a': {'n': 1},
      'b': {'n': 1},
    });
    final ones = things.where('n', isEqualTo: 1);
    expect(await ids(ones), ['a', 'b']);
    // The cache of this device does not hear of a transaction.
    await db.runTransaction((transaction) async {
      transaction.update(things.doc('a'), {'n': 2});
    });
    Future<int> cached() async =>
        (await ones.get(const GetOptions(source: Source.cache))).size;
    expect(await cached(), 2);
    expect(await ids(ones), ['b']);
    expect(await cached(), 1);
  });

  test('a page can start after a time that is not set yet', () async {
    final things = db.collection('things');
    await db.disableNetwork();
    for (final id in ['a', 'b']) {
      unawaited(things.doc(id).set({'at': FieldValue.serverTimestamp()}));
    }
    final sorted = things.orderBy('at');
    final docs = (await sorted.get(
      const GetOptions(
        serverTimestampBehavior: ServerTimestampBehavior.estimate,
      ),
    )).docs;
    expect(docs, hasLength(2));
    await expectLater(sorted.startAfterDocument(docs.first).get(), completes);
  });

  test('a query that Firestore refuses fails everywhere', () async {
    final query = db.collection('things').limitToLast(1);
    final fails = throwsA(
      isA<FirebaseException>().having(
        (e) => e.code,
        'code',
        'invalid-argument',
      ),
    );
    await expectLater(query.get(const GetOptions(source: Source.cache)), fails);
    await expectLater(query.count().get(), fails);
    expect(query.snapshots(), emitsError(isA<FirebaseException>()));
  });

  test('limits and bounds', () async {
    await save({
      for (final (i, id) in 'abcde'.split('').indexed) id: {'n': i},
    });
    final sorted = db.collection('things').orderBy('n');
    final third = await db.doc('things/c').get();

    expect(await ids(sorted.limit(2)), ['a', 'b']);
    expect(await ids(sorted.limitToLast(2)), ['d', 'e']);
    expect(await ids(sorted.startAt([3])), ['d', 'e']);
    expect(await ids(sorted.startAfter([3])), ['e']);
    expect(await ids(sorted.endAt([1])), ['a', 'b']);
    expect(await ids(sorted.endBefore([1])), ['a']);
    expect(await ids(sorted.startAfterDocument(third)), ['d', 'e']);
    expect(
      await ids(
        db
            .collection('things')
            .orderBy('n', descending: true)
            .startAfterDocument(third)
            .limit(1),
      ),
      ['b'],
    );
  });

  test('a group has the collections of one name at every depth', () async {
    await save({'a': {}}, path: 'posts');
    await save({'b': {}}, path: 'clubs/x/posts');
    await save({'c': {}}, path: 'clubs/x/old_posts');

    expect(await ids(db.collectionGroup('posts')), ['b', 'a']);
  });

  test('numbers of a query, without what is not a number', () async {
    await save({
      'a': {'n': 1},
      'b': {'n': 2},
      'c': {'n': '3'},
      'd': {},
    });
    final things = db.collection('things');

    final all = await things.count().get();
    final sums = await things.aggregate(sum('n')).get();
    final means = await things.aggregate(average('n')).get();
    expect((all.count, sums.getSum('n'), means.getAverage('n')), (4, 3, 1.5));
    expect(() => things.aggregate(count(), sum('n')), throwsUnimplementedError);

    final none = await db.collection('none').aggregate(average('n')).get();
    expect((none.getSum('n'), none.getAverage('n')), (0, null));
  });

  test('an aggregate needs the server and ignores writes that wait', () async {
    final things = db.collection('things');
    await save({'a': {}});
    await db.disableNetwork();
    final write = things.add({});
    await expectLater(
      things.count().get(),
      throwsA(
        isA<FirebaseException>().having((e) => e.code, 'code', 'unavailable'),
      ),
    );

    await db.enableNetwork();
    await write;
    expect((await things.count().get()).count, 2);
  });

  test('more than 30 alternatives are refused', () async {
    final things = db.collection('things');
    Query<_Json> query(int a, int b) => things.where(
      Filter.and(
        Filter('a', whereIn: List.generate(a, (i) => i)),
        Filter.or(
          Filter('b', arrayContainsAny: List.generate(b - 1, (i) => i)),
          Filter('b', isEqualTo: 1),
        ),
      ),
    );

    expect(await ids(query(5, 6)), isEmpty);
    await expectLater(
      ids(query(1, 30).where('c', whereIn: [1, 2])),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'invalid-argument',
        ),
      ),
    );
  });

  test('equal queries are equal', () {
    Query<_Json> query(Object value) => db
        .collection('things')
        .where('tags', arrayContainsAny: [value])
        .orderBy('n')
        .startAt([value])
        .limit(2);

    expect(query(1), query(1));
    expect(query(1).hashCode, query(1).hashCode);
    expect(query(1), isNot(query(2)));
    expect(query(1), isNot(query(1).limitToLast(2)));
    expect(db.collection('a'), isNot(db.collectionGroup('a')));
    expect(db.collection('a'), isNot(FakeFirestore().collection('a')));
  });
}
