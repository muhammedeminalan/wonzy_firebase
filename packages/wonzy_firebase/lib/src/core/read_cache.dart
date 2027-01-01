import 'dart:async';

import 'package:wonzy_firebase/src/core/fire_clock.dart';
import 'package:wonzy_firebase/src/core/fire_error.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';

/// What a read for a [ReadCache] returns.
///
/// The caller gets `result` in any case. It is kept only when it is a success
/// and `storable` is `true`: leave that `false` when the value may be out of
/// date, for example because it does not come from the server.
typedef CacheLoad<V, E extends FireError> = ({
  FireResult<V, E> result,
  bool storable,
});

/// Keeps the results of reads in memory, for a limited time and up to a
/// limited number.
///
/// Callers share the kept values, so they must not change them.
///
/// A read does not store its result when it was overtaken: by [invalidate], by
/// [clear], or by a later read of the same key that already stored its own. The
/// list of running reads is enough to know this. Nothing is remembered about a
/// key without a value and without a running read, so memory does not grow with
/// the number of keys that were ever used.
final class ReadCache<K, V, E extends FireError> {
  /// Creates an empty cache that keeps a value for [ttl] after it was stored.
  ///
  /// When there are more than [maxEntries] values, the one that was not used
  /// for the longest time goes. Throws an [ArgumentError] when [ttl] or
  /// [maxEntries] is not positive.
  ReadCache({
    required FireClock clock,
    required Duration ttl,
    required int maxEntries,
  }) : _clock = clock,
       _ttl = ttl,
       _maxEntries = maxEntries {
    if (ttl <= Duration.zero) {
      throw ArgumentError.value(ttl, 'ttl', 'must be positive');
    }
    if (maxEntries < 1) {
      throw ArgumentError.value(maxEntries, 'maxEntries', 'must be positive');
    }
  }

  final FireClock _clock;
  final Duration _ttl;
  final int _maxEntries;

  /// The one that was not used for the longest time comes first.
  final _entries = <K, ({V value, DateTime storedAt})>{};

  /// The running reads that may still store their result, oldest first. A key
  /// without one is not in the map.
  final _reads = <K, List<Completer<FireResult<V, E>>>>{};

  /// The kept value of [key], without reading anything.
  V? peek(K key) => _use(key)?.value;

  /// Returns the kept value of [key], or reads it with [fetch].
  ///
  /// While a read of [key] is running, further calls wait for it instead of
  /// starting their own. With [forceRefresh], neither the kept value nor a
  /// running read is used. When the new read does not store anything, the old
  /// value stays.
  ///
  /// Failures come from [fetch] and are never kept. [fetch] should not throw.
  /// If it does, every caller that waits for it gets the error, nothing is
  /// stored, and the next call reads again. [fetch] also has to end at some
  /// point, because the calls that joined it wait as long as it runs.
  Future<FireResult<V, E>> load(
    K key,
    Future<CacheLoad<V, E>> Function() fetch, {
    bool forceRefresh = false,
  }) {
    if (!forceRefresh) {
      if (_use(key) case (:final value, storedAt: _)) {
        return Future.value(FireSuccess(value));
      }
      if (_reads[key] case final running?) return running.last.future;
    }
    final read = Completer<FireResult<V, E>>();
    (_reads[key] ??= []).add(read);
    read.complete(_run(key, fetch, read));
    return read.future;
  }

  /// Forgets the value of [key].
  ///
  /// Running reads of it still return their result, but do not store it, and
  /// later calls do not wait for them.
  ///
  /// Call it after a write has ended, not only before it: a read that runs at
  /// the same time as the write can still return the old value.
  void invalidate(K key) {
    _entries.remove(key);
    _reads.remove(key);
  }

  /// Does what [invalidate] does, for every key. Call it when the user changes,
  /// so that nobody sees the data of someone else.
  void clear() {
    _entries.clear();
    _reads.clear();
  }

  /// The entry of [key], which becomes the one that was used last. Drops it
  /// when its time is over.
  ({V value, DateTime storedAt})? _use(K key) {
    final entry = _entries.remove(key);
    if (entry == null) return null;
    final age = _clock().difference(entry.storedAt);
    // Negative when the clock was set back. The real age is not known then.
    if (age.isNegative || age >= _ttl) return null;
    return _entries[key] = entry;
  }

  Future<FireResult<V, E>> _run(
    K key,
    Future<CacheLoad<V, E>> Function() fetch,
    Completer<FireResult<V, E>> read,
  ) async {
    try {
      final (:result, :storable) = await fetch();
      if (result case FireSuccess(:final data) when storable) {
        _store(key, data, read);
      }
      return result;
    } finally {
      final running = _reads[key];
      running?.remove(read);
      if (running != null && running.isEmpty) _reads.remove(key);
    }
  }

  void _store(K key, V value, Completer<FireResult<V, E>> read) {
    final running = _reads[key];
    final position = running?.indexOf(read) ?? -1;
    if (running == null || position < 0) return; // Overtaken.
    running.removeRange(0, position); // The older reads are overtaken now.
    _entries
      ..remove(key) // Otherwise the key would keep its old place.
      ..[key] = (value: value, storedAt: _clock());
    if (_entries.length > _maxEntries) _entries.remove(_entries.keys.first);
  }
}
