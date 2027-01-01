import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';
import 'package:wonzy_firebase_database/src/database_config.dart';
import 'package:wonzy_firebase_database/src/database_error.dart';
import 'package:wonzy_firebase_database/src/database_error_mapper.dart';
import 'package:wonzy_firebase_database/src/database_receipt.dart';

/// Runs SDK calls and turns every outcome into a result.
///
/// Repeats nothing: the SDK connects again by itself.
final class DatabaseGuard {
  /// Creates a guard for a database with the limits and listener of a config.
  const DatabaseGuard(this._database, this._config);

  final FirebaseDatabase _database;
  final DatabaseConfig _config;

  /// Runs a read of [path]. Throws a [DatabaseError], see [run].
  ///
  /// [deniedHint] is added to the message of a rejected read.
  Future<T> read<T>(
    String path,
    Future<T> Function() action, {
    String? deniedHint,
  }) async {
    try {
      return await action().timeout(_config.readTimeout);
    } on Object catch (error, stackTrace) {
      final mapped = toDatabaseError(error, stackTrace, path: path);
      switch (mapped.code) {
        // Apple platforms report an offline read as a rejected one, Android has
        // no code for it, and the web waits for ever.
        case DatabaseErrorCode.permissionDenied ||
                DatabaseErrorCode.timeout ||
                DatabaseErrorCode.unknown
            when !await isConnected():
          throw _offline(path, error, stackTrace);
        case DatabaseErrorCode.permissionDenied when deniedHint != null:
          throw DatabaseError(
            mapped.code,
            message: '${mapped.message} $deniedHint',
            path: path,
            cause: error,
            stackTrace: stackTrace,
          );
        case _:
          throw mapped;
      }
    }
  }

  /// Runs a write that the SDK can queue.
  ///
  /// Never repeats it. A write without an answer in time is queued.
  Future<DatabaseResult<DatabaseReceipt>> write(
    String? path,
    Future<void> Function() action,
  ) async {
    final settled = Future.sync(action).then<DatabaseResult<void>>(
      (_) => const FireSuccess(null),
      onError: (Object error, StackTrace stackTrace) =>
          failure<void>(error, stackTrace, path: path),
    );
    final inTime = await settled
        .then<DatabaseResult<void>?>((result) => result)
        .timeout(_config.writeTimeout, onTimeout: () => null);
    return switch (inTime) {
      FireFailure(:final error) => FireFailure(error),
      FireSuccess() => FireSuccess(
        DatabaseReceipt(isConfirmed: true, settled: settled),
      ),
      null => FireSuccess(
        DatabaseReceipt(isConfirmed: false, settled: settled),
      ),
    };
  }

  /// Runs [action] and makes a failure of whatever it throws.
  Future<DatabaseResult<T>> run<T>(
    String path,
    Future<T> Function() action,
  ) async {
    try {
      return FireSuccess(await action());
    } on Object catch (error, stackTrace) {
      return failure(error, stackTrace, path: path);
    }
  }

  /// The values of the query that [open] returns.
  ///
  /// Every listener has its own subscription. The SDK shares the connection and
  /// the data.
  Stream<DatabaseResult<T>> watch<T>(
    String path,
    Query Function() open,
    T Function(DataSnapshot snapshot) decode,
  ) => Stream.multi((listener) {
    final Stream<DatabaseEvent> events;
    try {
      events = open().onValue;
    } on Object catch (error, stackTrace) {
      listener.add(failure(error, stackTrace, path: path));
      unawaited(listener.close());
      return;
    }
    // Whether nothing was said so far, also not that it takes long.
    var isWaiting = true;
    late Timer timer;
    void hear(DatabaseResult<T> result) {
      isWaiting = false;
      timer.cancel();
      listener.add(result);
    }

    void wait() => timer = Timer(_config.readTimeout, () async {
      final error = await isConnected()
          ? TimeoutException(null, _config.readTimeout)
          : _offline(path, null, StackTrace.current);
      // The first value, or a pause, may have come in the meantime.
      if (isWaiting && !listener.isPaused) {
        hear(failure(error, StackTrace.current, path: path));
      }
    });

    wait();
    final subscription = events.listen(
      (event) {
        try {
          hear(FireSuccess(decode(event.snapshot)));
        } on Object catch (error, stackTrace) {
          hear(failure(error, stackTrace, path: path));
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        hear(failure(error, stackTrace, path: path));
        // The SDK has removed its listener, so nothing else will come.
        unawaited(listener.close());
      },
      onDone: listener.close,
    );
    listener
      // What comes in a pause is kept, so it is not late.
      ..onPause = () {
        timer.cancel();
        subscription.pause();
      }
      ..onResume = () {
        if (isWaiting) wait();
        subscription.resume();
      }
      ..onCancel = () {
        isWaiting = false;
        timer.cancel();
        return subscription.cancel();
      };
  });

  /// Whether there is a connection, as the SDK sees it now.
  ///
  /// This is a value of the device, so it costs nothing. `true` when the SDK
  /// does not say it, which leaves an error as it is.
  Future<bool> isConnected() async {
    try {
      final event = await _database
          .ref('.info/connected')
          .onValue
          .first
          .timeout(const Duration(seconds: 1));
      return event.snapshot.value != false;
    } on Object {
      return true;
    }
  }

  /// Turns something that was thrown into a failure, and reports it when it is
  /// unexpected.
  DatabaseResult<T> failure<T>(
    Object error,
    StackTrace stackTrace, {
    String? path,
  }) {
    final mapped = toDatabaseError(error, stackTrace, path: path);
    final listener = _config.onUnexpectedError;
    if (listener != null && mapped.isUnexpected) {
      // A zone, because the listener may be async and fail later.
      runZonedGuarded(() => listener(mapped), (_, _) {});
    }
    return FireFailure(mapped);
  }

  static DatabaseError _offline(
    String path,
    Object? cause,
    StackTrace stackTrace,
  ) => DatabaseError(
    DatabaseErrorCode.unavailable,
    message: 'The device is offline, and does not have the data.',
    path: path,
    cause: cause,
    stackTrace: stackTrace,
  );
}
