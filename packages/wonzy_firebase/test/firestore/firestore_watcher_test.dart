import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';
import 'package:wonzy_firebase/src/firestore/firestore_watcher.dart';

import '../support/firestore_stubs.dart';

String _name(FireDoc doc) => doc.data['name']! as String;

/// A short form of a result: its data, or the code of its error.
Object? _short<T>(FirestoreResult<T> result) =>
    result.fold(onSuccess: (data) => data, onFailure: (error) => error.code);

void main() {
  const guard = FirestoreGuard(FireConfig(retry: RetryPolicy.none));
  final watcher = FirestoreWatcher(guard, FirestoreReader(guard));
  const unavailable = FirestoreErrorCode.unavailable;
  const patience = FirestoreWatcher.patience;

  group('watchDocument', () {
    late StreamController<DocumentSnapshot<Json>> events;
    late List<Object?> heard;
    late StreamSubscription<Object?> subscription;

    void listen({DeletedFilter? filter}) => subscription = watcher
        .watchDocument(
          StubCollection(StubDocument(events: events.stream)),
          'a',
          _name,
          filter: filter,
        )
        .listen((result) => heard.add(_short(result)));

    Future<void> send(List<StubDocumentSnapshot> snapshots) {
      snapshots.forEach(events.add);
      return pumpEventQueue();
    }

    setUp(() {
      events = StreamController.broadcast();
      heard = [];
    });
    tearDown(() async {
      await subscription.cancel();
      await events.close();
    });

    test('every change is an event, a missing document is null', () async {
      listen();
      await send([
        StubDocumentSnapshot({'name': 'Chess'}),
        StubDocumentSnapshot({'name': 'Art'}),
        StubDocumentSnapshot(null),
        StubDocumentSnapshot({'name': 'Art'}),
      ]);

      expect(heard, ['Chess', 'Art', null, 'Art']);
    });

    test('the confirmation of a cached document is no event', () async {
      listen();
      await send([
        StubDocumentSnapshot({'name': 'Chess'}, isFromCache: true),
        StubDocumentSnapshot({'name': 'Chess'}),
      ]);

      expect(heard, ['Chess']);
    });

    test('offline and not cached is unavailable, until it is known', () {
      fakeAsync((async) {
        listen();
        events
          ..add(StubDocumentSnapshot(null, isFromCache: true))
          ..add(StubDocumentSnapshot(null, isFromCache: true));
        async.elapse(patience - const Duration(milliseconds: 1));
        expect(heard, isEmpty);

        async.elapse(const Duration(milliseconds: 1));
        expect(heard, [unavailable]);

        events.add(StubDocumentSnapshot(null));
        async.elapse(patience);
        expect(heard, [unavailable, null]);
      });
    });

    test('an answer in time replaces the unknown one', () {
      // Online, the SDK starts like this when it has seen the document missing.
      fakeAsync((async) {
        listen();
        events.add(StubDocumentSnapshot(null, isFromCache: true));
        async.elapse(patience ~/ 2);
        events.add(StubDocumentSnapshot(null));
        async.elapse(patience * 2);

        expect(heard, [null]);
      });
    });

    test('an error in time replaces the unknown answer', () {
      fakeAsync((async) {
        listen();
        events.add(StubDocumentSnapshot(null, isFromCache: true));
        async.elapse(patience ~/ 2);
        events.addError(sdkError('permission-denied'));
        async.elapse(patience * 2);

        expect(heard, [FirestoreErrorCode.permissionDenied]);
      });
    });

    test('nothing waits after cancelling', () {
      fakeAsync((async) {
        listen();
        events.add(StubDocumentSnapshot(null, isFromCache: true));
        async.flushMicrotasks();
        unawaited(subscription.cancel());

        expect(async.pendingTimers, isEmpty);
        // Nobody can wait for the first one outside of this fake time.
        subscription = const Stream<Object?>.empty().listen(null);
      });
    });

    test('a document that is deleted offline is null', () async {
      listen();
      await send([
        StubDocumentSnapshot({'name': 'Chess'}, isFromCache: true),
        StubDocumentSnapshot(null, isFromCache: true),
      ]);

      expect(heard, ['Chess', null]);
    });

    test(
      'a missing document stays null when the device goes offline',
      () async {
        listen();
        await send([
          StubDocumentSnapshot(null),
          StubDocumentSnapshot(null, isFromCache: true),
        ]);

        expect(heard, [null]);
      },
    );

    test('a soft deleted document is null', () async {
      listen(
        filter: const DeletedFilter('isDeleted', DeletedDocuments.exclude),
      );
      await send([
        StubDocumentSnapshot({'name': 'Chess', 'isDeleted': false}),
        StubDocumentSnapshot({'name': 'Chess', 'isDeleted': true}),
        StubDocumentSnapshot({'name': 'Chess', 'isDeleted': false}),
      ]);

      expect(heard, ['Chess', null, 'Chess']);
    });

    test('an error is an event and does not end the stream', () async {
      var isDone = false;
      subscription = watcher
          .watchDocument(
            StubCollection(StubDocument(events: events.stream)),
            'a',
            _name,
          )
          .listen(
            (result) => heard.add(_short(result)),
            onError: (Object error) => fail('$error'),
            onDone: () => isDone = true,
          );
      await send([
        StubDocumentSnapshot({'name': 'Chess'}),
      ]);
      events.addError(sdkError('permission-denied'), StackTrace.current);
      // The same document again: after an error it is news.
      await send([
        StubDocumentSnapshot({'name': 'Chess'}),
      ]);

      expect(heard, ['Chess', FirestoreErrorCode.permissionDenied, 'Chess']);
      expect(isDone, isFalse);

      await events.close();
      await pumpEventQueue();
      expect(isDone, isTrue);
    });

    test('a document that does not fit is an event too', () async {
      listen();
      await send([
        StubDocumentSnapshot({'name': 1}),
        StubDocumentSnapshot({'name': 'Chess'}),
      ]);

      expect(heard, [FirestoreErrorCode.parse, 'Chess']);
    });

    test('cancelling leaves no listener behind', () async {
      listen();
      await pumpEventQueue();
      expect(events.hasListener, isTrue);

      await subscription.cancel();

      expect(events.hasListener, isFalse);
    });

    test('nothing is opened before somebody listens', () async {
      final stream = watcher.watchDocument(
        StubCollection(StubDocument(events: events.stream)),
        'a',
        _name,
      );
      await pumpEventQueue();
      expect(events.hasListener, isFalse);

      subscription = stream.listen(null);
      expect(events.hasListener, isTrue);
    });

    test('two listeners hear the same', () async {
      final stream = watcher.watchDocument(
        StubCollection(StubDocument(events: events.stream)),
        'a',
        _name,
      );
      final other = <Object?>[];
      subscription = stream.listen((result) => heard.add(_short(result)));
      final second = stream.listen((result) => other.add(_short(result)));
      await send([
        StubDocumentSnapshot({'name': 'Chess'}),
        StubDocumentSnapshot({'name': 'Art'}),
      ]);

      expect(heard, ['Chess', 'Art']);
      expect(other, ['Chess', 'Art']);
      await second.cancel();
    });

    test('a paused listener gets everything later', () async {
      listen();
      subscription.pause();
      await send([
        StubDocumentSnapshot({'name': 'Chess'}),
        StubDocumentSnapshot({'name': 'Art'}),
      ]);
      expect(heard, isEmpty);

      subscription.resume();
      await pumpEventQueue();
      expect(heard, ['Chess', 'Art']);
    });

    test('an invalid id is one failure, and the stream ends', () async {
      subscription = const Stream<Object?>.empty().listen(null);
      final results = await watcher
          .watchDocument(
            StubCollection(StubDocument(events: events.stream)),
            'a/b',
            _name,
          )
          .toList();

      expect(results.map(_short), [FirestoreErrorCode.invalidArgument]);
      expect(events.hasListener, isFalse);
    });
  });

  group('a time that the server has not set yet', () {
    final estimate = Timestamp(1, 0);
    final reads = <GetOptions>[];

    StubSnapshot pending(Future<DocumentSnapshot<Json>> Function() local) =>
        StubSnapshot(
          const {'at': null},
          hasPendingWrites: true,
          reference: StubDocument(
            onGet: (options) {
              reads.add(options);
              return local();
            },
          ),
        );

    setUp(reads.clear);

    Future<Object?> first(StubSnapshot snapshot) async => _short(
      await watcher
          .watchDocument(
            StubCollection(StubDocument(events: Stream.value(snapshot))),
            'a',
            (doc) => '${doc.data['at']}',
          )
          .first,
    );

    test('is estimated from the local cache', () async {
      final heard = await first(
        pending(() async => StubDocumentSnapshot({'at': estimate})),
      );

      expect(heard, '1970-01-01 00:00:01.000Z');
      expect(reads.single.source, Source.cache);
      expect(
        reads.single.serverTimestampBehavior,
        ServerTimestampBehavior.estimate,
      );
    });

    test('is null when the cache cannot help', () async {
      expect(
        await first(pending(() async => throw sdkError('unavailable'))),
        'null',
      );
      expect(
        await first(pending(() async => StubDocumentSnapshot(null))),
        'null',
      );
    });

    test('is the only thing that is taken from the cache', () async {
      // The document changed again before it was read.
      final newer = StubDocumentSnapshot({
        'at': estimate,
        'name': 'new',
        'gone': null,
        'map': {'at': estimate, 'name': 'new'},
      });
      final result = await watcher
          .watchDocument(
            StubCollection(
              StubDocument(
                events: Stream.value(
                  StubSnapshot(
                    const {
                      'at': null,
                      'name': 'old',
                      'gone': 1,
                      'map': {'at': null, 'name': 'old'},
                    },
                    hasPendingWrites: true,
                    reference: StubDocument(onGet: (_) async => newer),
                  ),
                ),
              ),
            ),
            'a',
            (doc) => doc.data,
          )
          .first;

      final time = DateTime.utc(1970, 1, 1, 0, 0, 1);
      expect(result.dataOrNull, {
        'at': time,
        'name': 'old',
        'gone': 1,
        'map': {'at': time, 'name': 'old'},
      });
    });

    test('does not change the order of the events', () async {
      final slow = Completer<DocumentSnapshot<Json>>();
      final heard = <Object?>[];
      final subscription = watcher
          .watchDocument(
            StubCollection(
              StubDocument(
                events: Stream.fromIterable([
                  pending(() => slow.future),
                  StubDocumentSnapshot({'at': Timestamp(5, 0)}),
                ]),
              ),
            ),
            'a',
            (doc) => '${doc.data['at']}',
          )
          .listen((result) => heard.add(_short(result)));
      await pumpEventQueue();
      expect(heard, isEmpty);

      slow.complete(StubDocumentSnapshot({'at': estimate}));
      await pumpEventQueue();

      expect(heard, ['1970-01-01 00:00:01.000Z', '1970-01-01 00:00:05.000Z']);
      await subscription.cancel();
    });

    test('is estimated in lists too, for such documents only', () async {
      final results = await watcher
          .watchList(
            StubQuery(
              events: Stream.value(
                StubQuerySnapshot([
                  StubSnapshot(
                    {'at': Timestamp(5, 0)},
                    id: 'b',
                    reference: StubDocument(
                      onGet: (options) async {
                        reads.add(options);
                        return StubDocumentSnapshot({'at': estimate});
                      },
                    ),
                  ),
                  pending(() async => StubDocumentSnapshot({'at': estimate})),
                ]),
              ),
            ),
            (doc) => '${doc.data['at']}',
            path: 'clubs',
          )
          .toList();

      expect(results.single.dataOrNull, [
        '1970-01-01 00:00:05.000Z',
        '1970-01-01 00:00:01.000Z',
      ]);
      expect(reads, hasLength(1));
    });
  });

  group('watchList', () {
    Future<List<Object?>> heard(List<StubQuerySnapshot> snapshots) => watcher
        .watchList(
          StubQuery(events: Stream.fromIterable(snapshots)),
          _name,
          path: 'clubs',
        )
        .map(_short)
        .toList();

    final chess = StubSnapshot({'name': 'Chess'});
    final art = StubSnapshot({'name': 'Art'}, id: 'b');

    test('every change is an event, no match is an empty list', () async {
      expect(
        await heard([
          StubQuerySnapshot([chess]),
          StubQuerySnapshot([chess, art], changed: 1),
          StubQuerySnapshot([], changed: 2),
        ]),
        [
          ['Chess'],
          ['Chess', 'Art'],
          isEmpty,
        ],
      );
    });

    test('a change of the metadata only is no event', () async {
      expect(
        await heard([
          StubQuerySnapshot([chess], isFromCache: true),
          StubQuerySnapshot([chess], changed: 0),
        ]),
        [
          ['Chess'],
        ],
      );
    });

    test('offline and empty is unavailable, until it is known', () {
      fakeAsync((async) {
        final events = StreamController<QuerySnapshot<Json>>();
        final heard = <Object?>[];
        watcher
            .watchList(StubQuery(events: events.stream), _name, path: 'clubs')
            .listen((result) => heard.add(_short(result)));
        events.add(StubQuerySnapshot([], isFromCache: true));
        async.elapse(patience);
        expect(heard, [unavailable]);

        // The list is really empty: only the metadata says so.
        events.add(StubQuerySnapshot([]));
        async.flushMicrotasks();
        expect(heard, [unavailable, isEmpty]);
      });
    });

    test('an answer in time replaces the unknown one', () async {
      expect(
        await heard([
          StubQuerySnapshot([], isFromCache: true),
          StubQuerySnapshot([]),
        ]),
        [isEmpty],
      );
    });

    test('a stream that ends says nothing more', () {
      fakeAsync((async) {
        unawaited(heard([StubQuerySnapshot([], isFromCache: true)]));
        async.flushMicrotasks();

        expect(async.pendingTimers, isEmpty);
      });
    });

    test('a list that becomes empty offline is an empty list', () async {
      expect(
        await heard([
          StubQuerySnapshot([chess]),
          StubQuerySnapshot([], isFromCache: true, changed: 1),
        ]),
        [
          ['Chess'],
          isEmpty,
        ],
      );
    });

    test('an empty list stays empty when the device goes offline', () async {
      expect(
        await heard([
          StubQuerySnapshot([]),
          StubQuerySnapshot([], isFromCache: true),
          StubQuerySnapshot([]),
        ]),
        [isEmpty],
      );
    });

    test('one document that does not fit fails the event', () async {
      expect(
        await heard([
          StubQuerySnapshot([
            chess,
            StubSnapshot({'name': 1}, id: 'b'),
          ]),
        ]),
        [FirestoreErrorCode.parse],
      );
    });

    test('follows a real query', () async {
      final db = FakeFirebaseFirestore();
      final results = <Object?>[];
      final subscription = watcher
          .watchList(
            db.collection('clubs').orderBy('name'),
            _name,
            path: 'clubs',
          )
          .listen((result) => results.add(_short(result)));
      await pumpEventQueue();
      await db.doc('clubs/a').set({'name': 'Chess'});
      await pumpEventQueue();
      await db.doc('clubs/b').set({'name': 'Art'});
      await pumpEventQueue();
      await subscription.cancel();

      expect(results.last, ['Art', 'Chess']);
    });
  });
}
