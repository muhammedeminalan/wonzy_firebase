// What was written shows in the next read.
// ignore_for_file: unused_result

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/fire_call.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';
import 'package:wonzy_firebase/src/firestore/firestore_watcher.dart';

import '../support/firestore_stubs.dart';

void main() {
  late List<FireCall> calls;

  /// What each call was about, without the time.
  List<String> told() => [
    for (final call in calls)
      '$call'.replaceFirst(RegExp(r'\d+ ms, '), '').substring(9),
  ];

  WonzyFire fireWith(FirebaseFirestore db) => WonzyFire(
    db,
    config: FireConfig(retry: RetryPolicy.none, observer: calls.add),
  );

  /// Returns when the real clock has moved on, and says how far. Durations are
  /// measured with it, also inside [fakeAsync].
  Duration passTime() {
    final time = Stopwatch()..start();
    while (time.elapsed == Duration.zero) {}
    return time.elapsed;
  }

  SoftDeleteCollectionRef<String> postsOf(WonzyFire fire, {FireCache? cache}) =>
      SoftDeleteCollectionRef<String>(
        fire,
        path: 'clubs/{clubId}/posts',
        ids: const {'clubId': 'secret'},
        fromDoc: (doc) => doc.id,
        toMap: (value) => {'text': value},
        cache: cache,
      );

  setUp(() => calls = []);

  test('a path has no ids', () {
    expect(pathPattern('clubs'), 'clubs');
    expect(pathPattern('clubs/a'), 'clubs/{id}');
    expect(pathPattern('clubs/a/posts'), 'clubs/{id}/posts');
    expect(pathPattern('clubs/a/posts/b'), 'clubs/{id}/posts/{id}');
  });

  group('with a database', () {
    late SoftDeleteCollectionRef<String> posts;
    late WonzyFire fire;

    setUp(() async {
      final db = FakeFirebaseFirestore();
      fire = fireWith(db);
      posts = postsOf(fire);
      for (var i = 0; i < 3; i++) {
        await db.doc('clubs/secret/posts/p$i').set({
          'n': i,
          'isDeleted': false,
        });
      }
    });

    test('reads are told with what they cost', () async {
      await posts.get('p1');
      await posts.get('unknown');
      await posts.getList();
      await posts.where((f) => f['n'].isEqualTo(9)).getList();
      final page = await posts
          .orderBy((f) => f['n'].ascending())
          .getPage(limit: 1);
      await posts
          .orderBy((f) => f['n'].ascending())
          .getPage(limit: 2, after: page.dataOrNull!.next);
      await posts.count();
      await posts.sum((f) => f['n'].asNumber);
      await posts.average((f) => f['n'].asNumber);

      expect(told(), [
        'get, clubs/{id}/posts/{id}, 1 documents, 1 reads)',
        'get, clubs/{id}/posts/{id}, 0 documents, 1 reads)',
        'getList, clubs/{id}/posts, 3 documents, 3 reads)',
        'getList, clubs/{id}/posts, 0 documents, 1 reads)',
        // One more than the page has.
        'getPage, clubs/{id}/posts, 2 documents, 2 reads)',
        'getPage, clubs/{id}/posts, 2 documents, 2 reads)',
        'count, clubs/{id}/posts, 0 documents, 1 reads)',
        'sum, clubs/{id}/posts, 0 documents, 1 reads)',
        'average, clubs/{id}/posts, 0 documents, 1 reads)',
      ]);
    });

    test('writes are told and cost no read', () async {
      await posts.add('x');
      await posts.set('p1', 'x');
      await posts.update('p1', (f) => [f['n'].set(1)]);
      await posts.softDelete('p1', actorId: 'secret');
      await posts.restore('p1');
      await posts.hardDelete('p1');
      await fire.runBatch((batch) {
        posts.inBatch(batch)
          ..set('p1', 'x')
          ..set('p2', 'x');
      });

      expect(told(), [
        'set, clubs/{id}/posts/{id}, 1 documents, 0 reads)',
        'set, clubs/{id}/posts/{id}, 1 documents, 0 reads)',
        'update, clubs/{id}/posts/{id}, 1 documents, 0 reads)',
        'softDelete, clubs/{id}/posts/{id}, 1 documents, 0 reads)',
        'restore, clubs/{id}/posts/{id}, 1 documents, 0 reads)',
        'hardDelete, clubs/{id}/posts/{id}, 1 documents, 0 reads)',
        'batch, 2 documents, 0 reads)',
      ]);
    });

    test('a write to a query is a search and its batches', () async {
      await posts.hardDeleteAll();

      expect(told(), [
        'findAll, clubs/{id}/posts, 3 documents, 3 reads)',
        'batch, 3 documents, 0 reads)',
      ]);
    });

    test('a transaction that is stopped still counts its reads', () async {
      await fire.runTransaction((transaction) async {
        await posts.inTransaction(transaction).get('a');
        throw const TransactionAbort('full');
      });

      expect(told(), [
        'transaction, 0 documents, 1 reads, failed: abortedByCaller)',
      ]);
    });

    test('a transaction counts its reads and its writes', () async {
      await fire.runTransaction((transaction) async {
        final scope = posts.inTransaction(transaction);
        await scope.get('p0');
        await scope.get('p1');
        scope.hardDelete('p0');
      });

      expect(told(), ['transaction, 1 documents, 2 reads)']);
    });

    test('a document in memory is not told', () async {
      final cached = postsOf(fire, cache: const FireCache());
      await cached.get('p1');
      await cached.get('p1');

      expect(calls, hasLength(1));
    });

    test('an invalid id does not reach the SDK, or the observer', () async {
      await posts.get('a/secret');
      await posts.set('a/secret', 'x');

      expect(calls, isEmpty);
    });
  });

  group('of the SDK', () {
    CollectionRef<String> clubsOf(StubDocument document, {StubQuery? query}) =>
        CollectionRef(
          fireWith(
            StubFirestore(
              onCollection: () => StubCollection(document, query: query),
            ),
          ),
          path: 'clubs',
          fromDoc: (doc) => doc.id,
          toMap: (_) => {},
        );

    test('what the cache answers is local and free', () async {
      final clubs = clubsOf(
        StubDocument(onGet: (_) async => StubSnapshot({}, isFromCache: true)),
        query: StubQuery(
          onGet: (options) async => StubQuerySnapshot([
            StubSnapshot({}),
          ], isFromCache: options.source == Source.cache),
        ),
      );
      await clubs.get('a');
      await clubs.get('a', policy: ReadPolicy.cacheOnly);
      await clubs.getList(policy: ReadPolicy.cacheOnly);

      expect(told(), [
        'get, clubs/{id}, 1 documents, 0 reads, local)',
        'get, clubs/{id}, 1 documents, 0 reads, local)',
        'getList, clubs, 1 documents, 0 reads, local)',
      ]);
    });

    test('cacheFirst tells the one that answered', () async {
      final clubs = clubsOf(
        StubDocument(
          onGet: (options) async => options.source == Source.cache
              ? throw sdkError('unavailable')
              : StubSnapshot({}),
        ),
      );
      await clubs.get('a', policy: ReadPolicy.cacheFirst);
      await clubs.get('a', policy: ReadPolicy.cacheOnly);

      expect(told(), [
        'get, clubs/{id}, 1 documents, 1 reads)',
        'get, clubs/{id}, 0 documents, 0 reads, failed: unavailable)',
      ]);
    });

    test('a failure has its code only', () async {
      final clubs = clubsOf(
        StubDocument(
          onGet: (_) => throw sdkError('permission-denied', 'clubs/secret'),
          onWrite: (_) => throw sdkError('permission-denied', 'clubs/secret'),
        ),
      );
      await clubs.get('a');
      await clubs.set('a', 'x');

      expect(told(), [
        'get, clubs/{id}, 0 documents, 0 reads, failed: permissionDenied)',
        'set, clubs/{id}, 0 documents, 0 reads, failed: permissionDenied)',
      ]);
    });

    test('a queued write is local', () {
      late Duration passed;
      final clubs = clubsOf(
        StubDocument(
          onWrite: (_) {
            passed = passTime();
            return Completer<void>().future;
          },
        ),
      );
      fakeAsync((async) {
        unawaited(clubs.hardDelete('a'));
        async.elapse(const FireConfig().writeTimeout);
      });

      expect(told(), ['hardDelete, clubs/{id}, 1 documents, 0 reads, local)']);
      expect(calls.single.duration, greaterThanOrEqualTo(passed));
    });

    test('equal reads at the same time are one call', () async {
      final clubs = clubsOf(StubDocument(onGet: (_) async => StubSnapshot({})));
      await Future.wait([clubs.get('a'), clubs.get('a')]);

      expect(calls, hasLength(1));
    });

    test('an observer that throws changes nothing, also later', () async {
      for (final observer in <FireObserver>[
        (_) => throw StateError('no'),
        (_) async => throw StateError('no'),
      ]) {
        final clubs = CollectionRef<String>(
          WonzyFire(
            FakeFirebaseFirestore(),
            config: FireConfig(observer: observer),
          ),
          path: 'clubs',
          fromDoc: (doc) => doc.id,
          toMap: (_) => {},
        );

        expect((await clubs.add('x')).isSuccess, isTrue);
        await pumpEventQueue();
      }
    });
  });

  group('a stream', () {
    late StreamController<DocumentSnapshot<Json>> documents;
    late StreamController<QuerySnapshot<Json>> lists;

    setUp(() {
      documents = StreamController();
      lists = StreamController();
    });

    Future<void> listenToDocument() async {
      final subscription = CollectionRef<String>(
        fireWith(
          StubFirestore(
            onCollection: () =>
                StubCollection(StubDocument(events: documents.stream)),
          ),
        ),
        path: 'clubs',
        fromDoc: (doc) => doc.id,
        toMap: (_) => {},
      ).watch('a').listen((_) {});
      addTearDown(subscription.cancel);
      await pumpEventQueue();
    }

    test('of a document costs what the server sends', () async {
      await listenToDocument();
      final passed = passTime();
      documents
        ..add(StubSnapshot({'n': 1}, isFromCache: true))
        ..add(StubSnapshot({'n': 1})) // Nothing new, but it was paid for.
        ..add(StubSnapshot({'n': 1}))
        ..add(StubSnapshot({'n': 2}))
        ..add(StubDocumentSnapshot(null, hasPendingWrites: true))
        ..addError(sdkError('permission-denied'));
      await pumpEventQueue();

      expect(told(), [
        'watch, clubs/{id}, 1 documents, 0 reads, local)',
        'watch, clubs/{id}, 1 documents, 1 reads)',
        'watch, clubs/{id}, 1 documents, 1 reads)',
        'watch, clubs/{id}, 0 documents, 0 reads, local)',
        'watch, clubs/{id}, 0 documents, 0 reads, failed: permissionDenied)',
      ]);
      expect(calls.first.duration, greaterThanOrEqualTo(passed));
      expect(
        calls.skip(1).map((call) => call.duration),
        everyElement(Duration.zero),
      );
    });

    FirestoreWatcher watcher() {
      final guard = FirestoreGuard(FireConfig(observer: calls.add));
      return FirestoreWatcher(guard, FirestoreReader(guard));
    }

    void listenToList() {
      final subscription = watcher()
          .watchList(
            StubQuery(events: lists.stream),
            (doc) => doc.id,
            path: 'clubs',
          )
          .listen((_) {});
      addTearDown(subscription.cancel);
    }

    test('of a list costs its changes', () async {
      listenToList();
      final two = [StubSnapshot({}), StubSnapshot({}, id: 'b')];
      lists
        ..add(StubQuerySnapshot(two, isFromCache: true))
        ..add(StubQuerySnapshot(two, changed: 0))
        ..add(StubQuerySnapshot(two, changed: 1))
        ..add(StubQuerySnapshot(two, changed: 0));
      await pumpEventQueue();

      expect(told(), [
        'watchList, clubs, 2 documents, 0 reads, local)',
        'watchList, clubs, 2 documents, 2 reads)',
        'watchList, clubs, 1 documents, 1 reads)',
      ]);
    });

    test('of an empty list fails without an answer, and costs one read '
        'with it', () {
      fakeAsync((async) {
        listenToList();
        lists.add(StubQuerySnapshot([], isFromCache: true));
        async.elapse(FirestoreWatcher.patience);
        lists.add(StubQuerySnapshot([]));
        async.flushMicrotasks();
      });

      expect(told(), [
        'watchList, clubs, 0 documents, 0 reads, failed: unavailable)',
        'watchList, clubs, 0 documents, 1 reads)',
      ]);
    });

    test('of live pages costs nothing when the device is back', () async {
      final subscription = watcher()
          .watchPages(
            StubQuery(events: lists.stream),
            (doc) => doc.id,
            path: 'clubs',
            limit: 1,
            probe: PageProbe.lookahead,
          )
          .listen((_) {});
      addTearDown(subscription.cancel);
      final one = [StubSnapshot({})];
      lists
        ..add(StubQuerySnapshot(one))
        ..add(StubQuerySnapshot(one, isFromCache: true, changed: 0))
        ..add(StubQuerySnapshot(one, changed: 0));
      await pumpEventQueue();

      expect(told(), [
        'watchList, clubs, 1 documents, 1 reads)',
        'watchList, clubs, 0 documents, 0 reads, local)',
        'watchList, clubs, 0 documents, 0 reads)',
      ]);
    });
  });
}
