import 'package:flutter/foundation.dart';

import 'support.dart';

void testPages(FirebaseDatabase Function() native) {
  late WonzyDatabase db;
  late DatabaseListRef<Fields> list;

  setUp(() {
    db = newDatabase(native());
    list = newList(db);
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<List<Object?>> allPages(
    DatabaseQuery<Fields> query,
    int limit, {
    required bool isDescending,
  }) async {
    final keys = <Object?>[];
    PageCursor? next;
    do {
      final page = (await query.getPage(
        limit: limit,
        after: next,
        isDescending: isDescending,
      )).okay;
      expect(page.isFromCache, isFalse);
      expect(page.items.length, page.hasMore ? limit : lessThan(limit + 1));
      keys.addAll(page.items.keys);
      next = page.next;
    } while (next != null);
    return keys;
  }

  test('equal and missing values are neither lost nor repeated', () async {
    final sorted = <String>[];
    final changes = <String, Object?>{};
    for (final (kind, value) in [
      ('1none', null),
      ('2false', false),
      ('3one', 1),
      ('4text', 'x'),
    ]) {
      for (var i = 0; i < 7; i++) {
        sorted.add('$kind$i');
        changes['${list.path}/$kind$i'] = {'n': value, 'x': i};
      }
    }
    (await db.update(changes)).okay;

    for (final platform in [
      null,
      // Starts over for children without a value, because the plugin of
      // Android cannot start after them. It has to get the same pages.
      TargetPlatform.android,
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      for (final isDescending in [false, true]) {
        final expected = isDescending ? sorted.reversed : sorted;
        for (final limit in [1, 3, 7, 28]) {
          for (final query in [list.orderByChild('n'), list]) {
            expect(
              await allPages(query, limit, isDescending: isDescending),
              expected,
              reason: '$limit, $isDescending, $platform',
            );
          }
        }
        expect(
          await allPages(
            list.orderByChild('n', equalTo: 1),
            2,
            isDescending: isDescending,
          ),
          expected.where((key) => key.startsWith('3')),
        );
      }
    }
  });

  test('keys that are numbers do not disturb the order', () async {
    // The order of the docs: whole numbers of 32 bits first.
    const sorted = [
      ...['-5', '2', '000000000002', '10', '2147483647'],
      ...['2147483648', 'Z', 'a'],
    ];
    for (final key in sorted.reversed) {
      (await list.child(key).set({'x': 1})).okay;
    }
    for (final platform in [null, TargetPlatform.android]) {
      debugDefaultTargetPlatformOverride = platform;
      for (final isDescending in [false, true]) {
        for (final query in [list.orderByChild('n'), list]) {
          for (final limit in [1, 2]) {
            expect(
              await allPages(query, limit, isDescending: isDescending),
              isDescending ? sorted.reversed : sorted,
            );
          }
        }
      }
    }
  });

  test('no page skips a key between two numbers', () async {
    // The next key of 0 is 1 for the SDK, and the one of 9 is 10.
    const sorted = ['0', '-0', '1', '01', '001', '2', '9', '09', 'a'];
    (await db.update({
      for (final key in sorted.reversed) '${list.path}/$key': {'n': 1, 'x': 1},
    })).okay;
    for (final platform in [null, TargetPlatform.android]) {
      debugDefaultTargetPlatformOverride = platform;
      for (final isDescending in [false, true]) {
        for (final limit in [1, 2]) {
          for (final query in [
            list,
            // The same value for all of them, and no value.
            list.orderByChild('n'),
            list.orderByChild('in/n'),
          ]) {
            expect(
              await allPages(query, limit, isDescending: isDescending),
              isDescending ? sorted.reversed : sorted,
              reason: '$limit, $isDescending, $platform',
            );
          }
          expect(
            await allPages(
              list.orderByKey(startAfter: '1', endBefore: 'a'),
              limit,
              isDescending: isDescending,
            ),
            isDescending
                ? ['09', '9', '2', '001', '01']
                : ['01', '001', '2', '9', '09'],
          );
        }
      }
    }
    final query = list.orderByKey(startAfter: '9', limitToFirst: 1);
    expect((await query.getList()).okay.keys, ['09']);
    expect((await query.watchList().first).okay.keys, ['09']);
  });
}
