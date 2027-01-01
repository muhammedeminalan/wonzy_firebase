// What was written shows in the next read.
// ignore_for_file: unused_result

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';

import '../support/firestore_stubs.dart';

/// What the server has, or `null` while the device is offline.
typedef _World = ({String? server, String? cache});

const FirestoreErrorCode _offline = FirestoreErrorCode.unavailable;

void main() {
  const worlds = <String, _World>{
    'online': (server: 'new', cache: null),
    'offline': (server: null, cache: 'old'),
    'offline without a cache': (server: null, cache: null),
    'stale': (server: 'new', cache: 'old'),
  };
  // The name that the read returns, or why it fails, and whom it asked.
  const expected = <ReadPolicy, Map<String, (Object, List<Source>)>>{
    ReadPolicy.serverFirst: {
      'online': ('new', [Source.serverAndCache]),
      'offline': ('old', [Source.serverAndCache]),
      'offline without a cache': (_offline, [Source.serverAndCache]),
      'stale': ('new', [Source.serverAndCache]),
    },
    ReadPolicy.serverOnly: {
      'online': ('new', [Source.server]),
      'offline': (_offline, [Source.server]),
      'offline without a cache': (_offline, [Source.server]),
      'stale': ('new', [Source.server]),
    },
    ReadPolicy.cacheFirst: {
      'online': ('new', [Source.cache, Source.serverAndCache]),
      'offline': ('old', [Source.cache]),
      'offline without a cache': (
        _offline,
        [Source.cache, Source.serverAndCache],
      ),
      'stale': ('old', [Source.cache]),
    },
    ReadPolicy.cacheOnly: {
      'online': (_offline, [Source.cache]),
      'offline': ('old', [Source.cache]),
      'offline without a cache': (_offline, [Source.cache]),
      'stale': ('old', [Source.cache]),
    },
  };

  /// Answers as the SDK does. `null` stands for an empty answer of the cache.
  ({String? name, bool isFromCache}) answer(_World world, Source source) =>
      switch ((source, world)) {
        (Source.server, (server: null, cache: _)) => throw sdkError(
          'unavailable',
        ),
        (Source.server || Source.serverAndCache, (:final server?, cache: _)) =>
          (name: server, isFromCache: false),
        (_, (server: _, :final cache)) => (name: cache, isFromCache: true),
      };

  String name(FireDoc doc) => doc.data['name']! as String;

  for (final MapEntry(key: policy, value: rows) in expected.entries) {
    for (final MapEntry(key: label, value: (outcome, sources))
        in rows.entries) {
      final world = worlds[label]!;

      void check(FirestoreResult<Object?> result, List<Source> asked) {
        expect(switch (result) {
          FireSuccess(:final data) => data,
          FireFailure(:final error) => error.code,
        }, outcome);
        expect(asked, sources);
      }

      test('${policy.name} $label: a document', () async {
        final asked = <Source>[];
        final reader = FirestoreReader(
          const FirestoreGuard(FireConfig(retry: RetryPolicy.none)),
        );

        final snapshot = await reader.getSnapshot(
          StubCollection(
            StubDocument(
              onGet: (options) async {
                asked.add(options.source);
                final (:name, :isFromCache) = answer(world, options.source);
                if (name == null && options.source == Source.cache) {
                  throw sdkError('unavailable');
                }
                return StubDocumentSnapshot(
                  name == null ? null : {'name': name},
                  isFromCache: isFromCache,
                );
              },
            ),
          ),
          'a',
          policy: policy,
        );

        check(snapshot.map((snapshot) => snapshot.data()!['name']), asked);
      });

      test('${policy.name} $label: a list', () async {
        final asked = <Source>[];
        final reader = FirestoreReader(
          const FirestoreGuard(FireConfig(retry: RetryPolicy.none)),
        );

        final result = await reader.getList(
          StubQuery(
            onGet: (options) async {
              asked.add(options.source);
              final (:name, :isFromCache) = answer(world, options.source);
              return StubQuerySnapshot([
                if (name != null) StubSnapshot({'name': name}),
              ], isFromCache: isFromCache);
            },
          ),
          name,
          policy: policy,
          path: 'clubs',
        );

        check(result.map((names) => names.single), asked);
      });
    }
  }

  test('a document that the cache knows to be missing is an answer', () async {
    final result = await FirestoreReader(const FirestoreGuard(FireConfig()))
        .getDocument(
          StubCollection(
            StubDocument(
              onGet: (_) async => StubDocumentSnapshot(null, isFromCache: true),
            ),
          ),
          'a',
          name,
          policy: ReadPolicy.cacheOnly,
        );

    expect(result, const FireSuccess<String?, FirestoreError>(null));
  });

  for (final (label, policy, cache, outcome, sources) in [
    (
      'cacheOnly does not try again',
      ReadPolicy.cacheOnly,
      () => throw sdkError('unavailable'),
      _offline,
      [Source.cache],
    ),
    (
      'cacheFirst asks the server when the cache does not answer',
      ReadPolicy.cacheFirst,
      () => Completer<DocumentSnapshot<Json>>().future,
      'new',
      [Source.cache, Source.serverAndCache],
    ),
    (
      'cacheFirst does not hide that the read itself is wrong',
      ReadPolicy.cacheFirst,
      () => throw sdkError('invalid-argument'),
      FirestoreErrorCode.invalidArgument,
      [Source.cache],
    ),
  ]) {
    test(label, () {
      fakeAsync((async) {
        final asked = <Source>[];
        FirestoreResult<String?>? result;
        unawaited(
          FirestoreReader(const FirestoreGuard(FireConfig()))
              .getDocument(
                StubCollection(
                  StubDocument(
                    onGet: (options) async {
                      asked.add(options.source);
                      return options.source == Source.cache
                          ? await cache()
                          : StubSnapshot({'name': 'new'});
                    },
                  ),
                ),
                'a',
                name,
                policy: policy,
              )
              .then((value) => result = value),
        );
        async.elapse(const Duration(minutes: 1));

        expect(result?.errorOrNull?.code ?? result?.dataOrNull, outcome);
        expect(asked, sources);
      });
    });
  }

  group('with documents in memory', () {
    late List<Source> asked;
    late String saved;
    late DateTime now;
    late CollectionRef<String> clubs;

    setUp(() {
      asked = [];
      saved = 'first';
      now = DateTime.utc(2030);
      clubs = CollectionRef<String>(
        WonzyFire(
          StubFirestore(
            onCollection: () => StubCollection(
              StubDocument(
                onGet: (options) async {
                  asked.add(options.source);
                  return StubSnapshot({
                    'name': options.source == Source.cache ? 'disk' : saved,
                  }, isFromCache: options.source == Source.cache);
                },
              ),
            ),
          ),
          clock: () => now,
        ),
        path: 'clubs',
        fromDoc: name,
        toMap: (_) => {},
        cache: const FireCache(),
      );
    });

    Future<Object?> read(ReadPolicy policy) async =>
        (await clubs.get('a', policy: policy)).dataOrNull;

    test('only serverOnly does not use them', () async {
      await read(ReadPolicy.serverFirst);
      saved = 'second';
      asked.clear();

      expect(await read(ReadPolicy.serverFirst), 'first');
      expect(await read(ReadPolicy.cacheFirst), 'first');
      expect(await read(ReadPolicy.cacheOnly), 'first');
      expect(asked, isEmpty);
      expect(await read(ReadPolicy.serverOnly), 'second');
      expect(await read(ReadPolicy.cacheOnly), 'second');
      expect(asked, [Source.server]);
    });

    test('an answer of the cache of the SDK does not get there', () async {
      expect(await read(ReadPolicy.cacheFirst), 'disk');
      expect(await read(ReadPolicy.serverFirst), 'first');
    });

    test('after their time the cache of the SDK answers', () async {
      await read(ReadPolicy.serverFirst);
      now = now.add(const Duration(minutes: 5));

      expect(await read(ReadPolicy.cacheOnly), 'disk');
      expect(await read(ReadPolicy.cacheFirst), 'disk');
      expect(await read(ReadPolicy.serverFirst), 'first');
    });
  });

  group('at the same time', () {
    late List<Completer<void>> reads;
    late WonzyFire fire;
    late CollectionRef<String> clubs;
    late StubQuery query;

    setUp(() {
      reads = [];
      Future<void> wait() {
        final read = Completer<void>();
        reads.add(read);
        return read.future;
      }

      query = StubQuery(
        onGet: (_) async {
          await wait();
          return StubQuerySnapshot([
            StubSnapshot({'name': 'Chess'}),
          ]);
        },
      );
      // One object, as equal collections of the SDK are equal.
      final collection = StubCollection(
        StubDocument(
          onGet: (_) async {
            await wait();
            return StubSnapshot({'name': 'Chess'});
          },
          onWrite: (_) async {},
        ),
        query: query,
      );
      fire = WonzyFire(StubFirestore(onCollection: () => collection));
      clubs = CollectionRef<String>(
        fire,
        path: 'clubs',
        fromDoc: name,
        toMap: (_) => {},
      );
    });

    Future<void> answerAll() async {
      for (final read in reads) {
        read.complete();
      }
      await pumpEventQueue();
    }

    test('a document is read once', () async {
      final results = [clubs.get('a'), clubs.get('a')];
      await pumpEventQueue();
      expect(reads, hasLength(1));
      await answerAll();

      expect((await Future.wait(results)).map((r) => r.dataOrNull), [
        'Chess',
        'Chess',
      ]);
    });

    test('equal queries are one read, with a list for each caller', () async {
      final reader = FirestoreReader(const FirestoreGuard(FireConfig()));
      final results = [
        reader.getList(query, name, path: 'clubs'),
        reader.getList(query, name, path: 'clubs'),
      ];
      await pumpEventQueue();
      expect(reads, hasLength(1));
      await answerAll();

      final [first, second] = await Future.wait(results);
      first.dataOrNull!.clear();
      expect(second.dataOrNull, ['Chess']);
    });

    test('another document or query has its own answer', () async {
      final db = FakeFirebaseFirestore();
      await db.doc('clubs/a').set({'name': 'Chess'});
      await db.doc('clubs/b').set({'name': 'Art'});
      final clubs = CollectionRef<String>(
        WonzyFire(db),
        path: 'clubs',
        fromDoc: name,
        toMap: (_) => {},
      );

      final documents = await Future.wait([clubs.get('a'), clubs.get('b')]);
      expect(documents.map((r) => r.dataOrNull), ['Chess', 'Art']);

      final lists = await Future.wait([
        clubs.where((f) => f['name'].isEqualTo('Chess')).getList(),
        clubs.where((f) => f['name'].isEqualTo('Art')).getList(),
      ]);
      expect(lists.map((r) => r.dataOrNull), [
        ['Chess'],
        ['Art'],
      ]);
    });

    test('serverOnly does not wait for a read that is running', () async {
      unawaited(clubs.get('a', policy: ReadPolicy.serverOnly));
      unawaited(clubs.get('a', policy: ReadPolicy.serverOnly));
      await pumpEventQueue();

      expect(reads, hasLength(2));
      await answerAll();
    });

    test('a read does not join one that started before serverOnly', () async {
      final old = clubs.get('a');
      await pumpEventQueue();
      final newest = clubs.get('a', policy: ReadPolicy.serverOnly);
      await pumpEventQueue();
      reads.last.complete();
      await newest;

      unawaited(clubs.get('a'));
      await pumpEventQueue();
      expect(reads, hasLength(3));
      reads.first.complete();
      reads.last.complete();
      await old;
    });

    test('a read after a write does not join one from before', () async {
      unawaited(clubs.get('a'));
      unawaited(clubs.getList());
      await pumpEventQueue();
      expect(reads, hasLength(2));
      await clubs.update('a', (f) => [f['name'].set('Art')]);
      unawaited(clubs.get('a'));
      unawaited(clubs.getList());
      await pumpEventQueue();

      expect(reads, hasLength(4));
      await answerAll();
    });

    test('a read after clearCache does not join one from before', () async {
      unawaited(clubs.get('a'));
      await pumpEventQueue();
      fire.clearCache();
      unawaited(clubs.get('a'));
      await pumpEventQueue();

      expect(reads, hasLength(2));
      await answerAll();
    });
  });
}
