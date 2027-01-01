import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';

import '../support/firestore_stubs.dart';

typedef _Page = FirestoreResult<PageResult<String>>;

final class _OtherCursor extends PageCursor {
  const _OtherCursor();
}

String _id(FireDoc doc) => doc.id;

void main() {
  const limit = 3;
  final reader = FirestoreReader(
    const FirestoreGuard(FireConfig(retry: RetryPolicy.none)),
  );

  List<String> names(int count) => [for (var i = 0; i < count; i++) 'd$i'];

  for (final probe in PageProbe.values) {
    group('with ${probe.name}', () {
      for (final total in [0, 1, limit - 1, limit, limit + 1, 2 * limit]) {
        test('$total documents are returned once and in order', () async {
          final db = FakeFirebaseFirestore();
          for (final id in names(total)) {
            // The same value for all: only the id tells them apart.
            await db.doc('clubs/$id').set({'rank': 1});
          }
          final query = db.collection('clubs').orderBy('rank');

          final pages = <PageResult<String>>[];
          PageCursor? after;
          do {
            final page = (await reader.getPage(
              query,
              _id,
              limit: limit,
              probe: probe,
              after: after,
              path: 'clubs',
              order: 'clubs, rank ascending',
            )).dataOrNull!;
            pages.add(page);
            after = page.next;
          } while (after != null);

          expect([for (final page in pages) ...page.items], names(total));
          final fullPages = total ~/ limit;
          final expectedPages = switch (probe) {
            PageProbe.lookahead => total == 0 ? 1 : (total / limit).ceil(),
            PageProbe.optimistic => fullPages + 1,
          };
          expect(pages, hasLength(expectedPages));
          expect(
            [for (final page in pages) page.hasMore],
            [for (var i = 1; i < expectedPages; i++) true, false],
          );
        });
      }
    });
  }

  Future<_Page> page(
    StubQuery query, {
    PageCursor? after,
    PageProbe probe = PageProbe.lookahead,
    FirestoreReader? by,
    FromDoc<String> fromDoc = _id,
    int limit = limit,
    String order = 'clubs, rank ascending',
  }) => (by ?? reader).getPage(
    query,
    fromDoc,
    limit: limit,
    probe: probe,
    after: after,
    path: 'clubs',
    order: order,
  );

  StubQuery answers(List<String> ids, {bool isFromCache = false}) => StubQuery(
    onGet: (_) async => StubQuerySnapshot([
      for (final id in ids) StubSnapshot(const {}, id: id),
    ], isFromCache: isFromCache),
  );

  test('lookahead reads one document more, optimistic does not', () async {
    final lookahead = answers([]);
    final optimistic = answers([]);

    await page(lookahead);
    await page(optimistic, probe: PageProbe.optimistic);

    expect(lookahead.calls, ['limit 4']);
    expect(optimistic.calls, ['limit 3']);
  });

  test('the extra document is not parsed', () async {
    final result = await page(
      answers(['a', 'b', 'c', 'broken']),
      fromDoc: (doc) =>
          doc.id == 'broken' ? throw const FormatException() : doc.id,
    );

    expect(result.dataOrNull?.items, ['a', 'b', 'c']);
    expect(result.dataOrNull?.hasMore, isTrue);
  });

  test(
    'a later page continues after the last document that was shown',
    () async {
      final first = await page(answers(['a', 'b', 'c', 'd']));
      final second = answers(['d']);

      await page(second, after: first.dataOrNull?.next);

      expect(second.calls, ['after c', 'limit 4']);
    },
  );

  test('a later page comes from the server only', () async {
    final cursor = (await page(answers(['a', 'b', 'c', 'd']))).dataOrNull?.next;
    final asked = <GetOptions>[];

    fakeAsync((async) {
      _Page? result;
      unawaited(
        page(
          StubQuery(
            onGet: (options) {
              asked.add(options);
              return Completer<QuerySnapshot<Json>>().future;
            },
          ),
          after: cursor,
        ).then((value) => result = value),
      );
      async.elapse(const Duration(minutes: 1));

      expect(result?.errorOrNull?.code, FirestoreErrorCode.timeout);
    });
    expect(asked.single.source, Source.server);
    expect(
      asked.single.serverTimestampBehavior,
      ServerTimestampBehavior.estimate,
    );
  });

  test('a short first page of the cache does not end the list', () async {
    final result = await page(answers(['a'], isFromCache: true));

    expect(result.dataOrNull?.items, ['a']);
    expect(result.dataOrNull?.hasMore, isTrue);
  });

  test('a page says whether it comes from the cache', () async {
    final cached = await page(answers(['a'], isFromCache: true));
    final confirmed = await page(answers(['a']));

    expect(cached.dataOrNull?.isFromCache, isTrue);
    expect(confirmed.dataOrNull?.isFromCache, isFalse);
  });

  test('an empty first page of the cache is unavailable', () async {
    final result = await page(answers([], isFromCache: true));

    expect(result.errorOrNull?.code, FirestoreErrorCode.unavailable);
  });

  test('one document that does not fit fails the page', () async {
    final result = await page(
      answers(['a', 'b']),
      fromDoc: (doc) => doc.id == 'b' ? throw const FormatException() : doc.id,
    );

    expect(result.errorOrNull?.code, FirestoreErrorCode.parse);
    expect(result.errorOrNull?.path, 'clubs/b');
  });

  test('a cursor belongs to its collection and order', () async {
    final after = (await page(answers(['a', 'b', 'c', 'd']))).dataOrNull?.next;

    for (final order in ['clubs, name ascending', 'posts, rank ascending']) {
      final result = await page(
        StubQuery(onGet: (_) => fail('the SDK must not be called')),
        after: after,
        order: order,
      );

      expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
    }
  });

  for (final (label, limit, cursor) in [
    ('a limit of 0', 0, null),
    ('a negative limit', -1, null),
    ('a cursor of something else', 1, const _OtherCursor()),
  ]) {
    test('$label is invalid and reads nothing', () async {
      final reported = <FirestoreError>[];
      final result = await page(
        StubQuery(onGet: (_) => fail('the SDK must not be called')),
        by: FirestoreReader(
          FirestoreGuard(FireConfig(onUnexpectedError: reported.add)),
        ),
        limit: limit,
        after: cursor,
      );

      expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
      expect(reported, hasLength(1));
    });
  }
}
