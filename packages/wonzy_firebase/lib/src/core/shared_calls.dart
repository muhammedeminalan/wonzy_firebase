import 'dart:async';

/// Lets everybody who asks for the same thing at the same time wait for one
/// call.
final class SharedCalls<K, V> {
  final _running = <K, Future<V>>{};

  /// Returns the call that is running for [key], or starts one with [call].
  Future<V> join(K key, Future<V> Function() call) async {
    final started = _running[key] ??= call();
    try {
      return await started;
    } finally {
      // After clear, a later call can be running for the same key.
      if (identical(_running[key], started)) forget(key);
    }
  }

  /// Nobody joins the call that is running for [key] any more.
  void forget(K key) => unawaited(_running.remove(key));

  /// Nobody joins the calls that are running any more.
  ///
  /// Call it when something changes that they may not know yet.
  void clear() => _running.clear();
}
