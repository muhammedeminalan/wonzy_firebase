import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/core.dart';
import 'package:wonzy_firebase/src/core/read_cache.dart';

import '../support/test_error.dart';

const _ttl = Duration(minutes: 5);
const _tick = Duration(microseconds: 1);
const _error = TestError('broken');

typedef _Result = FireResult<int?, TestError>;

/// A read that ends when the test says so.
final class _Read {
  final _end = Completer<CacheLoad<int?, TestError>>();
  bool isStarted = false;

  Future<CacheLoad<int?, TestError>> call() {
    isStarted = true;
    return _end.future;
  }

  void succeed(int? value, {bool storable = true}) =>
      _finish(FireSuccess(value), storable: storable);

  // Storable on purpose: the cache must not keep a failure in any case.
  void fail() => _finish(const FireFailure(_error), storable: true);

  void _finish(_Result result, {required bool storable}) =>
      _end.complete((result: result, storable: storable));
}

void main() {
  late DateTime now;
  late ReadCache<String, int?, TestError> cache;

  ReadCache<String, int?, TestError> createCache({
    Duration ttl = _ttl,
    int maxEntries = 2,
  }) => ReadCache(clock: () => now, ttl: ttl, maxEntries: maxEntries);

  /// Loads [key] with a read that returns [value] at once.
  Future<_Result> load(String key, int? value, {bool forceRefresh = false}) =>
      cache.load(
        key,
        (_Read()..succeed(value)).call,
        forceRefresh: forceRefresh,
      );

  /// Whether [key] has a value, without storing one. Counts as a use.
  ///
  /// Waits for a running read of [key], so there must not be one.
  Future<bool> isKept(String key) async {
    final read = _Read()..succeed(null, storable: false);
    await cache.load(key, read.call);
    return !read.isStarted;
  }

  setUp(() {
    now = DateTime.utc(2027);
    cache = createCache();
  });

  test('a time or a limit that is not positive is a mistake', () {
    expect(() => createCache(ttl: Duration.zero), throwsArgumentError);
    expect(() => createCache(ttl: -_tick), throwsArgumentError);
    expect(() => createCache(maxEntries: 0), throwsArgumentError);
    expect(() => createCache(maxEntries: -1), throwsArgumentError);
    expect(() => createCache(ttl: _tick, maxEntries: 1), returnsNormally);
  });

  group('time to live', () {
    test('a value is kept until its time is over', () async {
      await load('a', 1);

      now = now.add(_ttl - _tick);
      expect(await load('a', 2), const FireSuccess<int?, TestError>(1));

      now = now.add(_tick);
      expect(await load('a', 3), const FireSuccess<int?, TestError>(3));
    });

    test('the time starts when the value is stored', () async {
      final read = _Read();
      final result = cache.load('a', read.call);
      now = now.add(_ttl);
      read.succeed(1);
      await result;

      now = now.add(_ttl - _tick);
      expect(await isKept('a'), isTrue);
    });

    test('a value is dropped when the clock was set back', () async {
      await load('a', 1);
      now = now.subtract(_tick);

      expect(await isKept('a'), isFalse);
    });
  });

  group('limit', () {
    test('the value that was not used for the longest time goes', () async {
      await load('a', 1);
      await load('b', 2);
      await load('a', 0); // Uses the kept value.
      await load('c', 3);

      expect(await isKept('a'), isTrue);
      expect(await isKept('b'), isFalse);
      expect(await isKept('c'), isTrue);
    });

    test('a new value for a kept key counts as a use', () async {
      await load('a', 1);
      await load('b', 2);
      await load('a', 3, forceRefresh: true);
      expect(await isKept('b'), isTrue);

      await load('b', 4, forceRefresh: true);
      await load('a', 5, forceRefresh: true);
      await load('c', 6);

      expect(await isKept('a'), isTrue);
      expect(await isKept('b'), isFalse);
    });
  });

  group('what is kept', () {
    test('a null that was read is a value', () async {
      await load('a', null);

      expect(await load('a', 1), const FireSuccess<int?, TestError>(null));
    });

    test('a result that is not storable is returned but not kept', () async {
      final read = _Read()..succeed(1, storable: false);

      expect(
        await cache.load('a', read.call),
        const FireSuccess<int?, TestError>(1),
      );
      expect(await isKept('a'), isFalse);
    });

    test('a failure is returned but never kept', () async {
      final read = _Read()..fail();

      expect(
        await cache.load('a', read.call),
        const FireFailure<int?, TestError>(_error),
      );
      expect(await isKept('a'), isFalse);
    });
  });

  group('calls at the same time', () {
    test('share one read of the same key', () async {
      final read = _Read();
      final other = _Read();
      final results = [cache.load('a', read.call), cache.load('a', other.call)];
      read.succeed(1);

      expect(await Future.wait(results), const [
        FireSuccess<int?, TestError>(1),
        FireSuccess<int?, TestError>(1),
      ]);
      expect(other.isStarted, isFalse);
    });

    test('share a failure', () async {
      final read = _Read();
      final results = [cache.load('a', read.call), load('a', 2)];
      read.fail();

      expect(await Future.wait(results), const [
        FireFailure<int?, TestError>(_error),
        FireFailure<int?, TestError>(_error),
      ]);
    });

    test('read different keys on their own', () async {
      final read = _Read();
      final pending = cache.load('a', read.call);

      expect(await load('b', 2), const FireSuccess<int?, TestError>(2));
      read.succeed(1);
      expect(await pending, const FireSuccess<int?, TestError>(1));
    });
  });

  group('forceRefresh', () {
    test('reads again and replaces the kept value', () async {
      await load('a', 1);

      expect(
        await load('a', 2, forceRefresh: true),
        const FireSuccess<int?, TestError>(2),
      );
      expect(await load('a', 3), const FireSuccess<int?, TestError>(2));
    });

    test('does not join a running read, but can be joined', () async {
      final old = _Read();
      final refresh = _Read();
      final results = [
        cache.load('a', old.call),
        cache.load('a', refresh.call, forceRefresh: true),
        load('a', 3),
      ];
      refresh.succeed(2);
      old.succeed(1);

      expect(await Future.wait(results), const [
        FireSuccess<int?, TestError>(1),
        FireSuccess<int?, TestError>(2),
        FireSuccess<int?, TestError>(2),
      ]);
    });

    test('leaves the kept value alone when it fails', () async {
      await load('a', 1);
      final refresh = _Read()..fail();

      expect(
        await cache.load('a', refresh.call, forceRefresh: true),
        const FireFailure<int?, TestError>(_error),
      );
      expect(await load('a', 2), const FireSuccess<int?, TestError>(1));
    });
  });

  group('a read that was overtaken', () {
    test('by invalidate returns its result but does not store it', () async {
      final old = _Read();
      final result = cache.load('a', old.call);
      cache.invalidate('a');
      old.succeed(1);

      expect(await result, const FireSuccess<int?, TestError>(1));
      expect(await isKept('a'), isFalse);
    });

    test('by clear returns its result but does not store it', () async {
      final old = _Read();
      final result = cache.load('a', old.call);
      cache.clear();
      old.succeed(1);

      expect(await result, const FireSuccess<int?, TestError>(1));
      expect(await isKept('a'), isFalse);
    });

    for (final (name, overtake) in [
      ('invalidate', () => cache.invalidate('a')),
      ('clear', () => cache.clear()),
    ]) {
      test('by $name is not joined, whichever read ends first', () async {
        for (final isOldFirst in [true, false]) {
          cache = createCache();
          final old = _Read();
          final fresh = _Read();
          final oldResult = cache.load('a', old.call);
          overtake();
          final freshResult = cache.load('a', fresh.call);

          if (isOldFirst) {
            old.succeed(1);
            expect(await oldResult, const FireSuccess<int?, TestError>(1));
            // The end of the old read must not hide the new one.
            final joined = load('a', 3);
            fresh.succeed(2);
            expect(await joined, const FireSuccess<int?, TestError>(2));
          } else {
            fresh.succeed(2);
            await freshResult;
            old.succeed(1);
            await oldResult;
          }

          expect(await freshResult, const FireSuccess<int?, TestError>(2));
          expect(await load('a', 4), const FireSuccess<int?, TestError>(2));
        }
      });
    }

    test('by a newer read does not replace the newer value', () async {
      final old = _Read();
      final oldResult = cache.load('a', old.call);
      await load('a', 2, forceRefresh: true);
      old.succeed(1);

      expect(await oldResult, const FireSuccess<int?, TestError>(1));
      expect(await load('a', 3), const FireSuccess<int?, TestError>(2));
    });

    test('by a newer read is not joined when the newer value ends', () async {
      final old = _Read();
      final oldResult = cache.load('a', old.call);
      await load('a', 2, forceRefresh: true);
      now = now.add(_ttl);

      expect(await load('a', 3), const FireSuccess<int?, TestError>(3));
      old.succeed(1);
      await oldResult;
    });
  });

  group('a read that was not overtaken stores its result', () {
    test('when a newer read of the key is still running', () async {
      final old = _Read();
      final fresh = _Read();
      final oldResult = cache.load('a', old.call);
      final freshResult = cache.load('a', fresh.call, forceRefresh: true);

      old.succeed(1);
      await oldResult;
      expect(await load('a', 3), const FireSuccess<int?, TestError>(1));

      fresh.succeed(2);
      await freshResult;
      expect(await load('a', 3), const FireSuccess<int?, TestError>(2));
    });

    test('when a newer read of the key stored nothing', () async {
      final old = _Read();
      final oldResult = cache.load('a', old.call);
      await cache.load('a', (_Read()..fail()).call, forceRefresh: true);
      old.succeed(1);
      await oldResult;

      expect(await load('a', 2), const FireSuccess<int?, TestError>(1));
    });

    test('when another key was invalidated', () async {
      await load('b', 1);
      final read = _Read();
      final result = cache.load('a', read.call);
      cache.invalidate('b');
      read.succeed(1);
      await result;

      expect(await isKept('a'), isTrue);
      expect(await isKept('b'), isFalse);
    });
  });

  test('invalidate and clear drop kept values', () async {
    await load('a', 1);
    await load('b', 2);

    cache.invalidate('a');
    expect(await isKept('a'), isFalse);
    expect(await isKept('b'), isTrue);

    cache.clear();
    expect(await isKept('b'), isFalse);
  });

  // An error that nobody handles would fail these tests.
  group('a read that throws', () {
    Future<CacheLoad<int?, TestError>> throwAtOnce() =>
        throw StateError('broken');
    Future<CacheLoad<int?, TestError>> throwLater() async =>
        throw StateError('broken');

    for (final (name, fetch) in [
      ('at once', throwAtOnce),
      ('later', throwLater),
    ]) {
      test('$name gives the error to its caller and is over', () async {
        await expectLater(cache.load('a', fetch), throwsStateError);

        expect(await load('a', 1), const FireSuccess<int?, TestError>(1));
        await expectLater(
          cache.load('a', fetch, forceRefresh: true),
          throwsStateError,
        );
        expect(await load('a', 2), const FireSuccess<int?, TestError>(1));
      });
    }

    test('gives the error to every call that joined', () async {
      final gate = Completer<void>();
      final results = [
        cache.load('a', () async {
          await gate.future;
          throw StateError('broken');
        }),
        load('a', 1),
      ];
      gate.complete();

      await Future.wait([
        for (final result in results) expectLater(result, throwsStateError),
      ]);
      await pumpEventQueue();
    });

    test('gives the error to its caller after invalidate', () async {
      final gate = Completer<void>();
      final result = cache.load('a', () async {
        await gate.future;
        throw StateError('broken');
      });
      cache.invalidate('a');
      final fresh = load('a', 1);
      gate.complete();

      await expectLater(result, throwsStateError);
      expect(await fresh, const FireSuccess<int?, TestError>(1));
      expect(await isKept('a'), isTrue);
    });
  });
}
