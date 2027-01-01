import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

import 'support/database_stubs.dart';
import 'support/message.dart';

/// Every kind of value, in the order of the database, many of them equal.
const List<Object?> _ranks = [
  ...[null, null, null, null, null],
  ...[false, false, true],
  ...[-1.5, 1, 1, 1, 1, 1, 2],
  ...['', 'B', 'a', 'a', 'a'],
];

const List<TargetPlatform> _platforms = [
  TargetPlatform.iOS,
  TargetPlatform.android,
  TargetPlatform.windows,
];

void main() {
  late StubDatabase stub;
  late DatabaseListRef<Message> messages;
  final sorted = <String>[];

  setUp(() {
    sorted.clear();
    final all = <String, Object?>{};
    for (final (index, rank) in _ranks.indexed) {
      final key = 'k${index.toString().padLeft(2, '0')}';
      sorted.add(key);
      all[key] = {'text': key, 'rank': ?rank};
    }
    stub = StubDatabase(treeOf(all));
    messages = messagesOf(stub.open());
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  /// The pages of [query], each as the texts of its children.
  Future<List<List<String>>> pagesOf(
    DatabaseQuery<Message> query,
    int limit, {
    bool isDescending = false,
  }) async {
    final pages = <List<String>>[];
    PageCursor? next;
    do {
      final page = (await query.getPage(
        limit: limit,
        after: next,
        isDescending: isDescending,
      )).dataOrNull!;
      pages.add([for (final message in page.items) message.text]);
      next = page.next;
      expect(pages.length, lessThan(50), reason: 'The pages do not end.');
    } while (next != null);
    return pages;
  }

  for (final platform in _platforms) {
    for (final isDescending in [false, true]) {
      for (final limit in [1, 2, 3, 5, 19, 20, 21]) {
        final direction = isDescending ? 'backwards' : 'forwards';
        test('pages of $limit $direction on ${platform.name} lose and repeat '
            'no child', () async {
          debugDefaultTargetPlatformOverride = platform;
          final expected = isDescending ? sorted.reversed : sorted;
          for (final query in [messages.orderByChild('rank'), messages]) {
            final pages = await pagesOf(
              query,
              limit,
              isDescending: isDescending,
            );
            expect(pages.expand((page) => page), expected);
            expect(pages.length, (_ranks.length / limit).ceil());
            expect(pages.take(pages.length - 1).map((p) => p.length), [
              for (var i = 1; i < pages.length; i++) limit,
            ]);
          }
        });
      }
    }

    test('the bounds of the query hold on ${platform.name}', () async {
      debugDefaultTargetPlatformOverride = platform;
      Future<List<String>> all(
        DatabaseQuery<Message> query, {
        required bool back,
      }) async => (await pagesOf(
        query,
        2,
        isDescending: back,
      )).expand((page) => page).toList();

      for (final back in [false, true]) {
        List<String> range(int start, int end) {
          final keys = sorted.sublist(start, end);
          return back ? keys.reversed.toList() : keys;
        }

        expect(
          await all(messages.orderByChild('rank', equalTo: 1), back: back),
          range(9, 14),
        );
        expect(
          await all(messages.orderByChild('rank', endAt: false), back: back),
          range(0, 7),
        );
        expect(
          await all(
            messages.orderByChild('rank', startAt: true, endAt: 1),
            back: back,
          ),
          range(7, 14),
        );
        // Without the field, which is all of the pages that start over.
        expect(
          await all(
            messages.orderByChild('rank', endBefore: false),
            back: back,
          ),
          range(0, 5),
        );
        // More children have the value of the bound than fit on a page.
        expect(
          await all(messages.orderByChild('rank', startAfter: 1), back: back),
          range(14, 20),
        );
        expect(
          await all(messages.orderByChild('rank', endBefore: 1), back: back),
          range(0, 9),
        );
        expect(
          await all(
            messages.orderByKey(startAfter: 'k02', endBefore: 'k05'),
            back: back,
          ),
          range(3, 5),
        );
      }
    });

    test('a bound that is not in costs no empty page on '
        '${platform.name}', () async {
      debugDefaultTargetPlatformOverride = platform;
      final query = messages.orderByKey(startAfter: 'k02', endBefore: 'k05');
      for (final isDescending in [false, true]) {
        expect(
          await pagesOf(query, 2, isDescending: isDescending),
          hasLength(1),
        );
      }
    });

    for (final limit in [1, 2]) {
      test('pages of $limit on ${platform.name} do not skip keys between two '
          'numbers', () async {
        debugDefaultTargetPlatformOverride = platform;
        // The SDKs go on at 10 after 9, and at 1 after 0.
        const keys = [
          ...['0', '-0', '1', '01', '001', '2', '000000000002'],
          ...['9', '09', 'a', 'a b', 'b'],
        ];
        stub.tree = treeOf({
          for (final key in keys.reversed) key: {'text': key, 'rank': 1},
        });
        for (final query in [
          messages,
          messages.orderByChild('rank'),
          messages.orderByChild('nothing'),
        ]) {
          for (final isDescending in [false, true]) {
            final pages = await pagesOf(
              query,
              limit,
              isDescending: isDescending,
            );
            expect(
              pages.expand((page) => page),
              isDescending ? keys.reversed : keys,
            );
            expect(pages, hasLength(12 ~/ limit));
          }
        }
      });
    }

    test('a child is not lost because its key comes before the one of the '
        'cursor on ${platform.name}', () async {
      debugDefaultTargetPlatformOverride = platform;
      stub.tree = treeOf({
        for (final (key, rank) in [('d', 1), ('e', 1), ('b', 2), ('a', 3)])
          key: {'text': key, 'rank': rank},
      });
      final query = messages.orderByChild('rank');
      for (final limit in [1, 2, 3]) {
        final pages = await pagesOf(query, limit);
        expect(pages.expand((page) => page), ['d', 'e', 'b', 'a']);
        final back = await pagesOf(query, limit, isDescending: true);
        expect(back.expand((page) => page), ['a', 'b', 'e', 'd']);
      }
    });
  }

  test('a page costs one child more than it has, and the one before', () async {
    final page = (await messages.getPage(limit: 3)).dataOrNull!;
    final next = await messages.getPage(limit: 3, after: page.next);
    expect(next.isSuccess, isTrue);
    expect([for (final query in stub.queries) query.last['limit']], [4, 5]);
  });

  test('where the SDK is fine, a missing field costs nothing extra', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final query = messages.orderByChild('rank');
    final page = (await query.getPage(limit: 2)).dataOrNull!;
    final next = await query.getPage(limit: 2, after: page.next);
    expect(next.isSuccess, isTrue);
    expect(stub.queries.last, [
      {'type': 'orderBy', 'name': 'orderByChild', 'path': 'rank'},
      {'type': 'cursor', 'name': 'startAt', 'key': 'k01'},
      {'type': 'limit', 'name': 'limitToFirst', 'limit': 4},
    ]);
  });

  test('the size of a page comes from the config', () async {
    final db = stub.open(config: const DatabaseConfig(pageSize: 4));
    final page = (await messagesOf(db).getPage()).dataOrNull!;
    expect(page.items, hasLength(4));
    expect(page.hasMore, isTrue);
  });

  test('a list without children has one empty page', () async {
    stub.tree = {};
    final page = (await messages.getPage()).dataOrNull!;
    expect(page.items, isEmpty);
    expect(page.hasMore, isFalse);
    expect(page.isFromCache, isFalse);
  });

  test('a page that was read offline says so', () async {
    stub.isConnected = false;
    expect((await messages.getPage()).dataOrNull!.isFromCache, isTrue);
  });

  test('children that were added before the cursor do not end the pages on '
      'Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final query = messages.orderByChild('rank');
    final page = (await query.getPage(limit: 2)).dataOrNull!;
    stub.tree = treeOf({
      for (var i = 0; i < 9; i++) 'a$i': {'text': 'a$i'},
      ...stub.at('rooms/a/messages')! as Map<String, Object?>,
    });
    final texts = <String>[];
    var next = page.next;
    var pages = 1;
    while (next != null) {
      final more = (await query.getPage(limit: 2, after: next)).dataOrNull!;
      texts.addAll(more.items.map((message) => message.text));
      next = more.next;
      expect(++pages, lessThan(50), reason: 'The pages do not end.');
    }
    expect(texts, sorted.skip(2));
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
    test('children that were removed before the cursor do not end the pages on '
        '${platform.name}', () async {
      debugDefaultTargetPlatformOverride = platform;
      final query = messages.orderByChild('rank');
      final page = (await query.getPage(limit: 2)).dataOrNull!;
      // Three are left, which is a page of two and one more.
      stub.tree = treeOf({
        for (final key in ['k02', 'k03', 'k04']) key: {'text': key},
      });
      final next = (await query.getPage(
        limit: 2,
        after: page.next,
      )).dataOrNull!;
      expect(next.items, [const Message('k02'), const Message('k03')]);
      expect(next.hasMore, isTrue);
    });
  }

  test('only children without a value come again on Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final query = messages.orderByChild('rank');
    await pagesOf(query, 3, isDescending: true);
    // The last page starts after k02, with three children without a value.
    expect(
      [for (final query in stub.queries) query.last['limit']],
      [
        ...[4, 5, 5, 5, 5, 5],
        7,
      ],
    );
  });

  test('the end of the query holds for those that come again on '
      'Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    stub.tree = treeOf({
      for (final key in ['a', 'b', 'c']) key: {'text': key},
      for (final key in ['d', 'e']) key: {'text': key, 'rank': 1},
    });
    final query = messages.orderByChild('rank', endAt: false);
    final pages = await pagesOf(query, 2);
    expect(pages.expand((page) => page), ['a', 'b', 'c']);
  });

  test('no cursor is without a value on Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    for (final isDescending in [false, true]) {
      await pagesOf(
        messages.orderByChild('rank'),
        2,
        isDescending: isDescending,
      );
    }
    final cursors = stub.queries
        .expand((query) => query)
        .where((modifier) => modifier['type'] == 'cursor');
    expect(cursors, isNotEmpty);
    expect(cursors.map((cursor) => cursor['value']), everyElement(isNotNull));
  });

  test('a child that does not fit fails its page, with its path', () async {
    stub.tree = treeOf({
      'a': {'text': 'A'},
      'b': {'text': 1},
      'c': {'text': 2},
    });
    final result = await messages.getPage(limit: 1);
    expect(result.dataOrNull?.items, [const Message('A')]);
    final error = (await messages.getPage(limit: 2)).errorOrNull;
    expect(error?.code, DatabaseErrorCode.parse);
    expect(error?.path, 'rooms/a/messages/b');
  });

  test('no page starts after a child that is sorted by a map or a '
      'list', () async {
    for (final rank in [
      {'x': 1},
      [1],
    ]) {
      stub.tree = treeOf({
        for (final key in ['a', 'b']) key: {'text': key, 'rank': rank},
      });
      final query = messages.orderByChild('rank');
      final error = (await query.getPage(limit: 1)).errorOrNull;
      expect(error?.code, DatabaseErrorCode.parse);
      expect(error?.path, 'rooms/a/messages/a');
      expect((await query.getPage(limit: 2)).isSuccess, isTrue);
    }
  });

  group('a page is refused with', () {
    void expectRefused(DatabaseResult<Object?> result) {
      expect(result.errorOrNull?.code, DatabaseErrorCode.invalidArgument);
    }

    test('a limit that is not positive', () async {
      expectRefused(await messages.getPage(limit: 0));
    });

    test('a query that has a limit', () async {
      expectRefused(await messages.orderByKey(limitToFirst: 9).getPage());
      expectRefused(await messages.orderByKey(limitToLast: 9).getPage());
    });

    test('a cursor of another query, list or direction', () async {
      final next = (await messages.getPage(limit: 1)).dataOrNull!.next;
      final other = DatabaseListRef<Message>(
        stub.open(),
        path: 'rooms/b/messages',
        fromNode: Message.fromNode,
        toValue: (message) => message.toMap(),
      );
      stub.queries.clear();
      expectRefused(await messages.orderByChild('rank').getPage(after: next));
      expectRefused(await messages.getPage(after: next, isDescending: true));
      expectRefused(await other.getPage(after: next));
      expectRefused(await messages.getPage(after: const _OtherCursor()));
      expect(stub.queries, isEmpty);
    });
  });

  test('a page that the server rejects is a failure', () async {
    stub.onGet = () => throw databaseException('permission-denied');
    final result = await messages.getPage();
    expect(result.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
  });
}

final class _OtherCursor extends PageCursor {
  const _OtherCursor();
}
