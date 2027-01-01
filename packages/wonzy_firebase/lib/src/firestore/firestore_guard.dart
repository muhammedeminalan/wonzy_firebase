import 'dart:async';

import 'package:wonzy_firebase/src/core/retry_policy.dart';
import 'package:wonzy_firebase/src/firestore/fire_call.dart';
import 'package:wonzy_firebase/src/firestore/fire_config.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error_mapper.dart';
import 'package:wonzy_firebase/src/firestore/write_receipt.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// What a [FireCall] says about the answer.
typedef CallFacts = ({int documentCount, int reads, bool isLocal});

/// Runs SDK calls and turns every outcome into a result.
///
/// The rules are the table in `docs/design.md`, section 4.1.
final class FirestoreGuard {
  /// Creates a guard with the timeouts, retries and listener of a config.
  const FirestoreGuard(this._config);

  final FireConfig _config;

  /// Runs a read.
  ///
  /// When [server] does not answer in time, [cache] is asked once. Its `null`
  /// means that the cache does not know, and the read fails with a timeout.
  /// Leave [cache] out when a partial answer would be wrong.
  Future<FirestoreResult<T>> read<T>(
    Future<T> Function() server, {
    Future<T?> Function()? cache,
  }) async => _reported(
    await runWithRetry(
      _config.retry,
      () => _readOnce(server, cache),
      isTransient: (error) =>
          error.code == FirestoreErrorCode.aborted ||
          error.code == FirestoreErrorCode.unavailable,
    ),
  );

  /// Runs something a single time and without the cache as a second choice.
  ///
  /// For a transaction, whose body the SDK repeats itself, and for a read of
  /// the cache.
  Future<FirestoreResult<T>> once<T>(Future<T> Function() run) async =>
      _reported(await _readOnce(run, null));

  /// Runs a write that the SDK can queue.
  ///
  /// Never repeats it. A write without an answer in time is queued.
  Future<FirestoreResult<WriteReceipt>> write(
    Future<void> Function() action,
  ) async {
    final settled = Future.sync(action).then<FirestoreResult<void>>(
      (_) => const FireSuccess(null),
      onError: (Object error, StackTrace stack) => failure<void>(error, stack),
    );
    final inTime = await settled
        .then<FirestoreResult<void>?>((result) => result)
        .timeout(_config.writeTimeout, onTimeout: () => null);
    return switch (inTime) {
      FireFailure(:final error) => FireFailure(error),
      FireSuccess() => FireSuccess(
        WriteReceipt(status: WriteStatus.confirmed, settled: settled),
      ),
      null => FireSuccess(
        WriteReceipt(status: WriteStatus.queued, settled: settled),
      ),
    };
  }

  /// Runs [call] and tells the observer about it. [path] may have ids.
  ///
  /// [factsOfFailure] is for a call that did something before it failed. A
  /// failure for which [isHidden] is `true` is not worth telling.
  Future<FirestoreResult<T>> observe<T>(
    FireOperation operation,
    String? path,
    Future<FirestoreResult<T>> Function() call,
    CallFacts Function(T data) facts, {
    CallFacts Function()? factsOfFailure,
    bool Function(FirestoreErrorCode code)? isHidden,
  }) async {
    if (_config.observer == null) return call();
    final time = Stopwatch()..start();
    final result = await call();
    final error = result.errorOrNull?.code;
    if (error != null && (isHidden?.call(error) ?? false)) return result;
    tell(operation, path, time.elapsed, switch (result) {
      FireSuccess(:final data) => facts(data),
      FireFailure() => factsOfFailure?.call() ?? noFacts,
    }, error: error);
    return result;
  }

  /// Nothing was returned or written.
  static const CallFacts noFacts = (documentCount: 0, reads: 0, isLocal: false);

  /// Tells the observer about something that has happened. [path] may have ids.
  void tell(
    FireOperation operation,
    String? path,
    Duration duration,
    CallFacts facts, {
    FirestoreErrorCode? error,
  }) {
    final observer = _config.observer;
    if (observer == null) return;
    final call = FireCall(
      operation: operation,
      path: path == null ? null : pathPattern(path),
      duration: duration,
      documentCount: facts.documentCount,
      reads: facts.reads,
      isLocal: facts.isLocal,
      errorCode: error,
    );
    runZonedGuarded(() => observer(call), (_, _) {});
  }

  /// Turns something that was thrown into a failure, and reports it when it is
  /// unexpected.
  FirestoreResult<T> failure<T>(Object error, StackTrace stackTrace) =>
      _reported(FireFailure(toFirestoreError(error, stackTrace)));

  Future<FirestoreResult<T>> _readOnce<T>(
    Future<T> Function() server,
    Future<T?> Function()? cache,
  ) async {
    try {
      return FireSuccess(await server().timeout(_config.readTimeout));
    } on TimeoutException catch (error, stackTrace) {
      if (await _fromCache(cache) case final cached?) return cached;
      return FireFailure(toFirestoreError(error, stackTrace));
    } on Object catch (error, stackTrace) {
      return FireFailure(toFirestoreError(error, stackTrace));
    }
  }

  Future<FirestoreResult<T>?> _fromCache<T>(
    Future<T?> Function()? cache,
  ) async {
    if (cache == null) return null;
    try {
      final data = await cache().timeout(_config.readTimeout);
      return data == null ? null : FireSuccess(data);
    } on Object catch (_) {
      // The cache has no answer. The caller gets the timeout of the server.
      return null;
    }
  }

  FirestoreResult<T> _reported<T>(FirestoreResult<T> result) {
    final listener = _config.onUnexpectedError;
    if (listener != null) {
      if (result case FireFailure(:final error) when error.isUnexpected) {
        // A zone, because the listener may be async and fail later.
        runZonedGuarded(() => listener(error), (_, _) {});
      }
    }
    return result;
  }
}
