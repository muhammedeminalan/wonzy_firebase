import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show QuerySnapshot;
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';
import 'package:wonzy_firebase/src/firestore/firestore_watcher.dart';

import '../support/firestore_stubs.dart';

typedef _List = FirestoreResult<LoadedPages<String>>;

const _timeout = Duration(seconds: 5);

/// The lists that [LivePages] has asked for.
final class _Lists {
  final opened = <({int size, StreamController<_List> events})>[];

  Stream<_List> open(int size) {
    final events = StreamController<_List>();
    opened.add((size: size, events: events));
    return events.stream;
  }

  List<int> get listening => [
    for (final (:size, :events) in opened)
      if (events.hasListener) size,
  ];

  /// The newest list gets the first [count] numbers.
  void send(int count, {bool hasMore = true, bool isFromCache = false}) =>
      opened.last.events.add(
        FireSuccess(
          LoadedPages(
            items: [for (var i = 0; i < count; i++) '$i'],
            hasMore: hasMore,
            isFromCache: isFromCache,
          ),
        ),
      );

  void fail(FirestoreErrorCode code) =>
      opened.last.events.add(FireFailure(FirestoreError(code)));
}

/// How many items a result has, or why it has none.
Object _short(_List result) => switch (result) {
  FireSuccess(:final data) => data.items.length,
  FireFailure(:final error) => error.code,
};

void main() {
  group('a list', () {
    late _Lists lists;
    late LivePages<String> pages;
    late List<Object> heard;

    setUp(() {
      lists = _Lists();
      pages = LivePages(lists.open, pageSize: 2, timeout: _timeout);
      heard = [];
    });

    StreamSubscription<_List> listen() =>
        pages.stream.listen((result) => heard.add(_short(result)));

    test('reads nothing before somebody listens', () {
      expect(lists.opened, isEmpty);
      expect(pages.loadMore, throwsStateError);
    });

    test('has one listener, and two while it loads', () async {
      listen();
      lists.send(2);
      await pumpEventQueue();
      expect(lists.listening, [2]);

      final more = pages.loadMore();
      await pumpEventQueue();
      expect(lists.listening, [2, 4]);

      lists.send(4);
      expect(_short(await more), 4);
      await pumpEventQueue();
      expect(lists.listening, [4]);
      expect(heard, [2, 4]);

      lists.send(3, hasMore: false);
      await pumpEventQueue();
      expect(heard, [2, 4, 3]);

      lists.fail(FirestoreErrorCode.permissionDenied);
      await pumpEventQueue();
      expect(heard, [2, 4, 3, FirestoreErrorCode.permissionDenied]);
    });

    test('hears about changes while it loads', () async {
      listen();
      lists.send(2);
      await pumpEventQueue();
      final more = pages.loadMore();
      lists.opened.first.events.add(
        const FireSuccess(LoadedPages(items: ['changed'], hasMore: true)),
      );
      await pumpEventQueue();
      expect(heard, [2, 1]);

      lists.send(4);
      await more;
      await pumpEventQueue();
      expect(heard, [2, 1, 4]);
    });

    test('loads one page for calls at the same time', () async {
      listen();
      lists.send(2);
      await pumpEventQueue();
      final more = [pages.loadMore(), pages.loadMore()];
      lists.send(4);
      expect((await Future.wait(more)).map(_short), [4, 4]);
      expect(lists.opened, hasLength(2));
    });

    test('waits for the first page before it loads the next one', () async {
      listen();
      final more = pages.loadMore();
      await pumpEventQueue();
      expect(lists.listening, [2]);

      lists.send(2);
      await pumpEventQueue();
      expect(lists.listening, [2, 4]);
      lists.send(4);

      expect(_short(await more), 4);
      await pumpEventQueue();
      expect(heard, [2, 4]);
    });

    test('has no next page when the first one fails or is all', () async {
      for (final (send, outcome) in [
        (() => lists.send(1, hasMore: false), 1),
        (
          () => lists.fail(FirestoreErrorCode.permissionDenied),
          FirestoreErrorCode.permissionDenied,
        ),
      ]) {
        final subscription = pages.stream.listen((_) {});
        final more = pages.loadMore();
        await pumpEventQueue();
        send();

        expect(_short(await more), outcome);
        expect(lists.listening, [2]);
        await subscription.cancel();
      }
    });

    test('does not load when there is no more', () async {
      listen();
      lists.send(1, hasMore: false);
      await pumpEventQueue();

      expect(_short(await pages.loadMore()), 1);
      expect(lists.opened, hasLength(1));
    });

    test('waits for the server when the cache has a part of the page', () {
      fakeAsync((async) {
        listen();
        lists.send(2);
        async.flushMicrotasks();
        Object? loaded;
        unawaited(pages.loadMore().then((result) => loaded = _short(result)));
        lists.send(3, isFromCache: true);
        async.elapse(_timeout - const Duration(seconds: 1));
        expect(loaded, isNull);
        expect(heard, [2]);

        lists.send(3, hasMore: false);
        async.flushMicrotasks();
        expect(loaded, 3);
        expect(heard, [2, 3]);
        // The timer is gone.
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('takes a whole page from the cache', () async {
      listen();
      lists.send(2);
      await pumpEventQueue();
      final more = pages.loadMore();
      lists.send(4, isFromCache: true);

      expect(_short(await more), 4);
    });

    test('stays as it is when the next page does not come', () {
      fakeAsync((async) {
        listen();
        lists.send(2);
        async.flushMicrotasks();
        Object? loaded;
        unawaited(pages.loadMore().then((result) => loaded = _short(result)));
        async.elapse(_timeout);

        expect(loaded, FirestoreErrorCode.timeout);
        expect(lists.listening, [2]);

        // And can try again.
        unawaited(pages.loadMore().then((result) => loaded = _short(result)));
        lists.send(4);
        async.flushMicrotasks();
        expect(loaded, 4);
        expect(lists.opened.map((list) => list.size), [2, 4, 4]);
        expect(heard, [2, 4]);
      });
    });

    test('does not show a failure of the next page', () async {
      listen();
      lists.send(2);
      await pumpEventQueue();
      final more = pages.loadMore();
      lists.fail(FirestoreErrorCode.permissionDenied);

      expect(_short(await more), FirestoreErrorCode.permissionDenied);
      await pumpEventQueue();
      expect(lists.listening, [2]);
      expect(heard, [2]);
    });

    test('loads the same pages again after it has failed', () async {
      listen();
      lists.fail(FirestoreErrorCode.permissionDenied);
      await pumpEventQueue();
      final more = pages.loadMore();
      lists.send(2);
      await more;
      await pumpEventQueue();

      expect(lists.opened.map((list) => list.size), [2, 2]);
      expect(heard, [FirestoreErrorCode.permissionDenied, 2]);
    });

    test('is shared by its listeners', () async {
      final first = listen();
      lists.send(2);
      await pumpEventQueue();
      final second = listen();
      await pumpEventQueue();
      expect(lists.opened, hasLength(1));
      expect(heard, [2, 2]);

      lists.send(1);
      await pumpEventQueue();
      expect(heard, [2, 2, 1, 1]);

      await first.cancel();
      expect(lists.listening, [2]);
      await second.cancel();
      expect(lists.listening, isEmpty);
    });

    test('keeps the number of its pages for who comes back', () async {
      final subscription = listen();
      lists.send(2);
      await pumpEventQueue();
      final more = pages.loadMore();
      lists.send(4);
      await more;
      await subscription.cancel();
      heard.clear();

      listen();
      await pumpEventQueue();
      expect(lists.opened.map((list) => list.size), [2, 4, 4]);
      // Nothing old.
      expect(heard, isEmpty);
    });

    test('ends the loading when nobody listens any more', () async {
      final subscription = listen();
      lists.send(2);
      await pumpEventQueue();
      final more = pages.loadMore();
      await subscription.cancel();

      expect(_short(await more), FirestoreErrorCode.cancelled);
      expect(lists.listening, isEmpty);
    });
  });

  group('what the SDK sends', () {
    Future<List<String>> heard(
      List<StubQuerySnapshot> snapshots, {
      PageProbe probe = PageProbe.lookahead,
    }) {
      const guard = FirestoreGuard(FireConfig());
      final query = StubQuery(events: Stream.fromIterable(snapshots));
      return FirestoreWatcher(guard, FirestoreReader(guard))
          .watchPages(
            query,
            (doc) => doc.id,
            path: 'clubs',
            limit: 1,
            probe: probe,
          )
          .map((result) => result.dataOrNull!)
          .map(
            (page) => [
              ...page.items,
              if (page.hasMore) 'more',
              if (page.isFromCache) 'cache',
            ].join(' '),
          )
          .toList();
    }

    final a = StubSnapshot({});
    final b = StubSnapshot({}, id: 'b');

    test('the document that looks ahead is not an item', () async {
      expect(
        await heard([
          StubQuerySnapshot([a, b]),
          StubQuerySnapshot([a]),
        ]),
        ['a more', 'a'],
      );
      expect(
        await heard([
          StubQuerySnapshot([a]),
        ], probe: .optimistic),
        ['a more'],
      );
    });

    test('the server says whether the cache knew the end', () async {
      expect(
        await heard([
          StubQuerySnapshot([a], isFromCache: true),
          StubQuerySnapshot([a], isFromCache: true, changed: 0),
          StubQuerySnapshot([a], changed: 0),
        ]),
        ['a more cache', 'a'],
      );
    });

    test('nothing in the cache has nothing after it', () async {
      expect(
        await heard([
          StubQuerySnapshot([a]),
          StubQuerySnapshot([], isFromCache: true, changed: 1),
        ]),
        ['a', 'cache'],
      );
    });
  });

  group('of a query', () {
    late FakeFirebaseFirestore db;
    late CollectionRef<String> clubs;
    late List<FireCall> calls;

    setUp(() async {
      calls = [];
      db = FakeFirebaseFirestore();
      clubs = CollectionRef(
        WonzyFire(db, config: FireConfig(pageSize: 2, observer: calls.add)),
        path: 'clubs',
        fromDoc: (doc) => doc.id,
        toMap: (_) => {},
      );
      for (final (i, id) in ['a', 'b', 'c', 'd', 'e'].indexed) {
        await db.doc('clubs/$id').set({'rank': i * 10});
      }
    });

    LivePages<String> ranked({int? pageSize}) => clubs
        .orderBy((f) => f['rank'].ascending())
        .watchPages(pageSize: pageSize);

    test('a change is in the right place across the pages', () async {
      final pages = ranked();
      LoadedPages<String>? last;
      final subscription = pages.stream.listen(
        (result) => last = result.dataOrNull,
      );
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      expect(last!.items, ['a', 'b']);
      expect(last!.hasMore, isTrue);

      await pages.loadMore();
      await pumpEventQueue();
      expect(last!.items, ['a', 'b', 'c', 'd']);

      await db.doc('clubs/new').set({'rank': 5});
      await pumpEventQueue();
      expect(last!.items, ['a', 'new', 'b', 'c']);

      await db.doc('clubs/a').delete();
      await pumpEventQueue();
      expect(last!.items, ['new', 'b', 'c', 'd']);

      // From the first page to the second.
      await db.doc('clubs/new').update({'rank': 25});
      await pumpEventQueue();
      expect(last!.items, ['b', 'c', 'new', 'd']);

      await pages.loadMore();
      await pumpEventQueue();
      expect(last!.items, ['b', 'c', 'new', 'd', 'e']);
      expect(last!.hasMore, isFalse);
      expect(calls.first.path, 'clubs');
    });

    test('a listener cannot change the list of the others', () async {
      final list = (await clubs.watchPages().stream.first).dataOrNull!.items;

      expect(list.clear, throwsUnsupportedError);
    });

    test('has pages of the given size', () async {
      final first = await ranked(pageSize: 3).stream.first;

      expect(first.dataOrNull!.items, ['a', 'b', 'c']);
    });

    test('uses the settings', () {
      fakeAsync((async) {
        const timeout = Duration(seconds: 1);
        final events = StreamController<QuerySnapshot<Json>>();
        final query = StubQuery(events: events.stream);
        final pages = CollectionRef<String>(
          WonzyFire(
            StubFirestore(
              onCollection: () => StubCollection(StubDocument(), query: query),
            ),
            config: const FireConfig(
              pageProbe: PageProbe.optimistic,
              readTimeout: timeout,
            ),
          ),
          path: 'clubs',
          fromDoc: (doc) => doc.id,
          toMap: (_) => {},
        ).watchPages(pageSize: 2);
        final subscription = pages.stream.listen((_) {});
        expect(query.calls, ['limit 2']);

        Object? loaded;
        unawaited(pages.loadMore().then((result) => loaded = _short(result)));
        async.elapse(timeout);
        expect(loaded, FirestoreErrorCode.timeout);

        unawaited(subscription.cancel());
        async.flushMicrotasks();
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('a limit or an impossible size is an event', () async {
      final limited = await clubs.limit(1).watchPages().stream.first;
      final empty = await clubs.watchPages(pageSize: 0).stream.first;

      expect(_short(limited), FirestoreErrorCode.invalidArgument);
      expect(limited.errorOrNull!.message, contains('watchPages'));
      expect(_short(empty), FirestoreErrorCode.invalidArgument);
    });
  });
}
