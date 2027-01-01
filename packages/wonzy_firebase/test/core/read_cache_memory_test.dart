import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase/core.dart';
import 'package:wonzy_firebase/src/core/read_cache.dart';

import '../support/test_error.dart';

typedef _Load = CacheLoad<int, TestError>;

const _keyCount = 10000;

/// Far below [_keyCount], and enough for the few comparisons of a call.
const _few = 50;

/// A key with the hash code of every other key.
///
/// A map compares the key it looks for with each key that it holds and that has
/// the same hash code. The number of comparisons therefore shows how many keys
/// the cache remembers, whatever it calls the place where it keeps them.
@immutable
final class _Key {
  const _Key(this.id, this.onCompare);

  final int id;
  final void Function() onCompare;

  @override
  int get hashCode => 0;

  @override
  bool operator ==(Object other) {
    onCompare();
    return other is _Key && other.id == id;
  }
}

_Load _success(int value, {bool storable = true}) =>
    (result: FireSuccess(value), storable: storable);

const _Load _failure = (
  result: FireFailure(TestError('broken')),
  storable: true,
);

void main() {
  late int comparisons;
  late ReadCache<_Key, int, TestError> cache;

  ReadCache<_Key, int, TestError> createCache({int maxEntries = 2}) =>
      ReadCache(
        clock: () => DateTime.utc(2027),
        ttl: const Duration(minutes: 5),
        maxEntries: maxEntries,
      );

  _Key key(int id) => _Key(id, () => comparisons++);

  /// With how many keys a key is compared that is new to the cache.
  Future<int> countComparisons() async {
    comparisons = 0;
    cache.invalidate(key(-1));
    await cache.load(key(-1), () async => _success(0, storable: false));
    return comparisons;
  }

  setUp(() {
    comparisons = 0;
    cache = createCache();
  });

  test('the count of comparisons shows what is remembered', () async {
    cache = createCache(maxEntries: _few);
    for (var id = 0; id < _few; id++) {
      await cache.load(key(id), () async => _success(id));
    }

    expect(await countComparisons(), greaterThanOrEqualTo(_few));
  });

  test('invalidated keys are not remembered', () async {
    for (var id = 0; id < _keyCount; id++) {
      cache.invalidate(key(id));
    }

    expect(await countComparisons(), lessThan(_few));
  });

  test('invalidated keys are not remembered while a slow read runs, and an '
      'overtaken slow read still stores nothing', () async {
    final slow = Completer<_Load>();
    final overtaken = Completer<_Load>();
    final results = [
      cache.load(key(0), () => slow.future),
      cache.load(key(1), () => overtaken.future),
    ];
    for (var id = 1; id <= _keyCount; id++) {
      cache.invalidate(key(id));
    }

    expect(await countComparisons(), lessThan(_few));

    slow.complete(_success(1));
    overtaken.complete(_success(1));
    await Future.wait(results);
    expect(
      await cache.load(key(0), () async => _success(2)),
      const FireSuccess<int, TestError>(1),
    );
    expect(
      await cache.load(key(1), () async => _success(2)),
      const FireSuccess<int, TestError>(2),
    );
  });

  for (final (name, fetch) in <(String, Future<_Load> Function())>[
    ('are stored', () async => _success(1)),
    ('are not storable', () async => _success(1, storable: false)),
    ('fail', () async => _failure),
    ('throw', () async => throw StateError('broken')),
  ]) {
    test('keys of reads that $name are not remembered', () async {
      for (var id = 0; id < _keyCount; id++) {
        final result = cache.load(key(id), fetch);
        if (id.isOdd) cache.invalidate(key(id));
        // Waits for the end, whichever it is.
        await result.then((_) {}, onError: (_) {});
      }

      expect(await countComparisons(), lessThan(_few));
    });
  }
}
