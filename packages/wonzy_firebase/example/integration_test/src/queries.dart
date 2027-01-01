import 'package:flutter/foundation.dart' show listEquals;
import 'support.dart';

void testQueries(FirebaseFirestore Function() db) {
  test('filters', () async {
    final fire = newFire(db());
    final things = newCollection(fire);
    (await fire.runBatch(
      (batch) => things.inBatch(batch)
        ..set('a', {
          'n': 1,
          'tags': ['x', 'y'],
          'note': null,
          'map': {'city': 'Izmir'},
          'at': DateTime.utc(2027, 1, 1, 0, 0, 0, 0, 1),
        })
        ..set('b', {
          'n': 2,
          'tags': ['y'],
          'note': 'n',
        })
        ..set('c', {'n': 3, 'tags': <String>[]}),
    )).okay;

    final filters = <FireFilter Function(DocFields), List<String>>{
      (f) => f['n'].isEqualTo(2): ['b'],
      (f) => f['n'].isNotEqualTo(2): ['a', 'c'],
      (f) => f['n'].isLessThan(2): ['a'],
      (f) => f['n'].isLessThanOrEqualTo(2): ['a', 'b'],
      (f) => f['n'].isGreaterThan(2): ['c'],
      (f) => f['n'].isGreaterThanOrEqualTo(2): ['b', 'c'],
      (f) => f['n'].isIn([1, 3]): ['a', 'c'],
      (f) => f['n'].isNotIn([1, 3]): ['b'],
      (f) => f['tags'].contains('x'): ['a'],
      (f) => f['tags'].containsAny(['x', 'y']): ['a', 'b'],
      (f) => f['map.city'].isEqualTo('Izmir'): ['a'],
      (f) => f['at'].isEqualTo(DateTime.utc(2027, 1, 1, 0, 0, 0, 0, 1)): ['a'],
      (f) => f.documentId.isIn(['a', 'c']): ['a', 'c'],
      // Only a field that exists can be null or not null.
      (f) => f['note'].isEqualTo(null): ['a'],
      (f) => f['note'].isNotEqualTo(null): ['b'],
    };
    for (final MapEntry(key: filter, value: ids) in filters.entries) {
      final result = await things.where(filter).getList();
      expect(result.ids, ids, reason: '${filter(const DocFields())}');
    }
  });

  for (final probe in PageProbe.values) {
    test('pages keep equal sort values apart (${probe.name})', () async {
      final fire = newFire(db(), pageProbe: probe);
      final things = newCollection(fire);
      final ids = [for (var i = 0; i < 9; i++) 'd$i'];
      (await fire.runBatch((batch) {
        for (final id in ids) {
          things.inBatch(batch).set(id, {'rank': 1});
        }
      })).okay;
      final query = things.orderBy((f) => f['rank'].descending());

      final pages = <List<Object?>>[];
      PageCursor? after;
      do {
        final page = (await query.getPage(limit: 3, after: after)).okay;
        expect(page.isFromCache, isFalse);
        pages.add([for (final fields in page.items) fields['id']]);
        after = page.next;
      } while (after != null);

      // Equal values are sorted by id, in the direction of the query.
      expect(pages.expand((page) => page), ids.reversed);
      expect(pages, hasLength(probe == PageProbe.lookahead ? 3 : 4));
    });
  }

  test('soft deleted documents', () async {
    final things = newCollection(newFire(db()));
    for (final id in ['a', 'b']) {
      (await things.set(id, {'n': 1})).okay;
    }
    // Written by something else, without the meta fields.
    await things.nativeReference.doc('c').set({'n': 1});
    (await things.softDelete('a', actorId: 'user')).okay;

    expect((await things.getList()).ids, ['b']);
    expect((await things.onlyDeleted().getList()).ids, ['a']);
    expect((await things.includeDeleted().getList()).ids, ['a', 'b', 'c']);
    expect((await things.get('a')).okay, isNull);
    expect((await things.get('c')).okay, isNotNull);
    final deleted = (await things.get('a', includeDeleted: true)).okay!;
    expect(deleted['deletedBy'], 'user');
    expect(deleted['deletedAt'], deleted['updatedAt']);

    (await things.restore('a')).okay;
    expect((await things.getList()).ids, ['a', 'b']);
  });

  test('writes to every document of a query', () async {
    final fire = newFire(db());
    final things = newCollection(fire);
    for (var part = 0; part < 3; part++) {
      final receipt = await fire.runBatch((batch) {
        final writes = things.inBatch(batch);
        for (var i = part * 400; i < (part + 1) * 400; i++) {
          writes.set('$i', {'n': i, 'state': 'new'});
        }
      });
      expect(receipt.okay.isConfirmed, isTrue);
    }

    // They do not match any more once they are written.
    final updated = await things
        .where((f) => f['state'].isEqualTo('new'))
        .where((f) => f['n'].isGreaterThanOrEqualTo(100))
        .updateAll((f) => [f['state'].set('old'), f['n'].increment(5000)]);
    expect(updated.okay.count, 1100);
    expect(updated.okay.isConfirmed, isTrue);
    expect(
      (await things.where((f) => f['n'].isGreaterThan(9999)).count()).okay,
      0,
    );
    expect(
      (await things.where((f) => f['state'].isEqualTo('old')).count()).okay,
      1100,
    );

    final deleted = await things
        .where((f) => f['state'].isEqualTo('new'))
        .softDeleteAll(actorId: 'me');
    expect(deleted.okay.count, 100);
    expect((await things.count()).okay, 1100);
    final restored = await things
        .onlyDeleted()
        .orderBy((f) => f['n'].ascending())
        .limitToLast(10)
        .restoreAll();
    expect(restored.okay.count, 10);
    expect(
      (await things.where((f) => f['state'].isEqualTo('new')).getList()).ids,
      [for (var i = 90; i < 100; i++) '$i'],
    );

    // A limit stays a limit.
    expect((await things.limit(3).hardDeleteAll()).okay.count, 3);
    expect((await things.onlyDeleted().hardDeleteAll()).okay.count, 90);
    expect((await things.includeDeleted().count()).okay, 1107);
  });

  test('bounds of a sorted list', () async {
    final things = newCollection(newFire(db()));
    for (var i = 0; i < 6; i++) {
      (await things.set('$i', {'n': i ~/ 2, 'name': 'name$i'})).okay;
    }
    Future<List<Object?>> idsOf(List<FireOrder Function(DocFields f)> orders) =>
        orders
            .fold<FireQuery<Fields, DocFields>>(things, (q, o) => q.orderBy(o))
            .getList()
            .then((result) => result.ids);

    expect(await idsOf([(f) => f['n'].ascending(startAt: 1)]), [
      '2',
      '3',
      '4',
      '5',
    ]);
    expect(await idsOf([(f) => f['n'].ascending(startAfter: 1)]), ['4', '5']);
    expect(await idsOf([(f) => f['n'].descending(startAt: 1, endBefore: 0)]), [
      '3',
      '2',
    ]);
    // One position in the list, not one bound for each field.
    expect(
      await idsOf([
        (f) => f['n'].ascending(startAt: 1, endAt: 2),
        (f) => f['name'].descending(startAt: 'name2', endAt: 'name5'),
      ]),
      ['2', '5'],
    );
    expect(
      (await things
              .orderBy((f) => f['name'].ascending(endBefore: 'name5'))
              .limitToLast(2)
              .getList())
          .ids,
      ['3', '4'],
    );

    // Every page stays inside the bounds.
    final sorted = things.orderBy(
      (f) => f['n'].ascending(startAt: 1, endBefore: 2),
    );
    final first = (await sorted.getPage(limit: 1)).okay;
    final second = (await sorted.getPage(limit: 1, after: first.next)).okay;
    expect([...first.items, ...second.items].map((doc) => doc['id']), [
      '2',
      '3',
    ]);
    expect(second.next, isNull);
  });

  test('aggregates', () async {
    final things = newCollection(newFire(db()));
    (await things.set('a', {
      'n': 1,
      'deep': {'side-length': 1.5},
    })).okay;
    (await things.set('b', {'n': 2})).okay;
    (await things.set('c', {'n': 'text'})).okay;
    (await things.set('d', {'n': null})).okay;
    (await things.set('e', {'other': 1})).okay;

    expect((await things.count()).okay, 5);
    expect((await things.limit(2).count()).okay, 2);
    expect((await things.sum((f) => f['n'].asNumber)).okay, 3.0);
    expect((await things.average((f) => f['n'].asNumber)).okay, 1.5);
    expect((await things.sum((f) => f['deep.side-length'].asNumber)).okay, 1.5);

    final none = things.where((f) => f['n'].isGreaterThan(5));
    expect((await none.count()).okay, 0);
    expect((await none.sum((f) => f['n'].asNumber)).okay, 0.0);
    expect((await none.average((f) => f['n'].asNumber)).okay, isNull);
    // Documents, but no number.
    expect((await things.sum((f) => f['x'].asNumber)).okay, 0.0);
    expect((await things.average((f) => f['x'].asNumber)).okay, isNull);
  });

  test('composite filters', () async {
    final things = newCollection(newFire(db()));
    for (var i = 0; i < 6; i++) {
      (await things.set('$i', {'n': i, 'even': i.isEven})).okay;
    }
    Future<List<Object?>> idsOf(FireFilter Function(DocFields f) filter) async {
      final page = await things.where(filter).getPage(limit: 2);
      expect(page.okay.items.length, lessThanOrEqualTo(2));
      return (await things.where(filter).getList()).ids;
    }

    expect(
      await idsOf((f) => f['n'].isEqualTo(1) | f['n'].isEqualTo(4)),
      unorderedEquals(['1', '4']),
    );
    expect(
      await idsOf(
        (f) =>
            f['n'].isEqualTo(5) |
            f['even'].isEqualTo(true) & f['n'].isGreaterThan(0),
      ),
      unorderedEquals(['2', '4', '5']),
    );
    expect(
      await idsOf(
        (f) => [
          for (var i = 0; i < 30; i++) f['n'].isEqualTo(i),
        ].reduce((a, b) => a | b),
      ),
      hasLength(6),
    );
    // A comparison also sorts by its field, so a document without it is lost.
    (await things.set('none', {'even': true})).okay;
    expect(
      await idsOf((f) => f['n'].isGreaterThan(3) | f['even'].isEqualTo(true)),
      unorderedEquals(['0', '2', '4', '5']),
    );
    // 2 * 16 alternatives are more than Firestore takes.
    final tooMany = await things
        .where((f) => f['even'].isEqualTo(true) | f['even'].isEqualTo(false))
        .where((f) => f['n'].isIn(List.generate(16, (i) => i)))
        .getList();
    expect(tooMany.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
  });

  test('queries that Firestore refuses', () async {
    final things = newCollection(newFire(db()));
    final refused = {
      'two of contains': things.where(
        (f) => f['tags'].contains('a') & f['more'].contains('b'),
      ),
      'contains and containsAny': things.where(
        (f) => f['tags'].contains('a') & f['more'].containsAny(['b']),
      ),
      'isNotIn and or': things.where(
        (f) =>
            f['n'].isNotIn([1]) & (f['a'].isEqualTo(1) | f['b'].isEqualTo(1)),
      ),
      'isNotIn and in': things.where(
        (f) => f['n'].isNotIn([1]) & f['a'].isIn([1, 2]),
      ),
      'isNotIn and containsAny': things.where(
        (f) => f['n'].isNotIn([1]) & f['tags'].containsAny(['a']),
      ),
      'two of isNotEqualTo': things.where(
        (f) => f['n'].isNotEqualTo(1) & f['m'].isNotEqualTo(1),
      ),
      'one field twice in the order': things
          .orderBy((f) => f['n'].ascending())
          .orderBy((f) => f['n'].descending()),
      'limitToLast without an order': things.limitToLast(1),
    };
    for (final MapEntry(key: name, value: query) in refused.entries) {
      expect(
        (await query.getList()).errorOrNull?.code,
        // Some are refused by the SDK and some by the server, each in its way.
        isIn([
          FirestoreErrorCode.invalidArgument,
          FirestoreErrorCode.failedPrecondition,
          FirestoreErrorCode.unknown,
        ]),
        reason: name,
      );
    }
    // Each alternative can look into one list.
    final allowed = things.where(
      (f) => f['tags'].contains('a') | f['more'].contains('b'),
    );
    expect((await allowed.getList()).ids, isEmpty);
  });

  test('a collection group', () async {
    final fire = newFire(db());
    final posts = [
      newCollection(fire, rules: 'posts'),
      newCollection(fire, rules: 'posts'),
    ];
    // The emulator can still have posts of an earlier run.
    final run = posts.first.nativeReference.path;
    (await fire.runBatch((batch) {
      for (final (i, collection) in posts.indexed) {
        collection.inBatch(batch)
          ..set('a$i', {'run': run, 'n': i})
          ..set('b$i', {'run': run, 'n': i + 10});
      }
    })).okay;
    (await posts.first.softDelete('b0', actorId: 'me')).okay;

    final group = posts.first.collectionGroup().where(
      (f) => f['run'].isEqualTo(run),
    );
    final ranked = group.orderBy((f) => f['n'].ascending());
    expect((await ranked.getList()).ids, ['a0', 'a1', 'b1']);
    expect((await group.count()).okay, 3);
    final first = (await ranked.getPage(limit: 2)).okay;
    final second = (await ranked.getPage(limit: 2, after: first.next)).okay;
    expect([for (final post in second.items) post['id']], ['b1']);

    final written = await group
        .where((f) => f['n'].isLessThan(5))
        .updateAll((f) => [f['n'].increment(1)]);
    expect(written.okay.count, 2);
    expect((await posts.last.get('a1')).okay!['n'], 2);
  });

  test('pages of a range without orderBy lose nothing', () async {
    // The ids are in the opposite order of the values.
    final things = newCollection(newFire(db()));
    for (var i = 0; i < 7; i++) {
      (await things.set('id${9 - i}', {'n': i, 'other': i % 2})).okay;
    }

    for (final query in [
      things.where((f) => f['n'].isGreaterThan(1)),
      things.where((f) => f['n'].isNotEqualTo(0)),
      things
          .where((f) => f['n'].isGreaterThan(1))
          .orderBy((f) => f['other'].descending()),
    ]) {
      final all = (await query.getList()).ids;
      final paged = <Object?>[];
      PageCursor? after;
      do {
        final page = (await query.getPage(limit: 2, after: after)).okay;
        paged.addAll([for (final fields in page.items) fields['id']]);
        after = page.next;
      } while (after != null);

      expect(paged, all);
    }
  });

  test('live pages have every document once, in the right place', () async {
    final fire = newFire(db());
    final things = newCollection(fire);
    (await fire.runBatch((batch) {
      for (var i = 0; i < 5; i++) {
        things.inBatch(batch).set('d$i', {'rank': i * 10});
      }
    })).okay;
    final pages = things
        .orderBy((f) => f['rank'].ascending())
        .watchPages(pageSize: 2);
    String? last;
    final subscription = pages.stream.listen(
      (list) =>
          last = [for (final thing in list.okay.items) thing['id']].join(),
    );
    addTearDown(subscription.cancel);

    // In 2 of 150 runs the emulator did not answer a listener of the longer
    // query, neither ours nor one of the bare SDK. An app asks again too.
    Future<LoadedPages<Fields>> loadMore() async {
      final page = await pages.loadMore();
      final isTimeout = page.errorOrNull?.code == FirestoreErrorCode.timeout;
      return (isTimeout ? await pages.loadMore() : page).okay;
    }

    Future<void> hears(String ids) => until(() => last == ids);
    await hears('d0d1');
    await loadMore();
    await hears('d0d1d2d3');
    (await things.set('new', {'rank': 5})).okay;
    await hears('d0newd1d2');
    (await things.hardDelete('d0')).okay;
    await hears('newd1d2d3');
    (await things.update('new', (f) => [f['rank'].set(25)])).okay;
    await hears('d1d2newd3');
    final all = await loadMore();
    expect([for (final thing in all.items) thing['id']].join(), 'd1d2newd3d4');
    expect(all.hasMore, isFalse);
  });

  test('a stream hears of every change, also of local ones', () async {
    final things = newCollection(newFire(db()));
    final heard = <List<Object?>>[];
    final subscription = things
        .where((f) => f['n'].isGreaterThan(0))
        .watchList()
        .listen((event) {
          final now = [for (final fields in event.okay) fields['n']];
          // Comes once more when the server has set the times.
          if (heard.isEmpty || !listEquals(heard.last, now)) heard.add(now);
        });
    addTearDown(subscription.cancel);

    await until(() => heard.length == 1);
    (await things.set('a', {'n': 1})).okay;
    (await things.update('a', (f) => [f['n'].set(2)])).okay;
    (await things.softDelete('a', actorId: 'user')).okay;
    await until(() => heard.length == 4);

    expect(heard, [
      isEmpty,
      [1],
      [2],
      isEmpty,
    ]);
  });

  test('a time is never null in a stream', () async {
    final things = newCollection(newFire(db()));
    final times = <Object?>[];
    final subscription = things.watch('a').listen((event) {
      if (event.okay case final fields?) times.add(fields['createdAt']);
    });
    addTearDown(subscription.cancel);

    (await things.set('a', {})).okay;
    await until(() => times.isNotEmpty);
    final saved = (await things.get('a')).okay!['createdAt'];
    await until(() => times.last == saved);

    expect(times, everyElement(isA<DateTime>()));
  });
}
