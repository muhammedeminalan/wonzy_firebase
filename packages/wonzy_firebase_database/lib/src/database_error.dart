import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// The outcome of a Realtime Database call.
typedef DatabaseResult<T> = FireResult<T, DatabaseError>;

/// Why a Realtime Database call failed.
///
/// A minor version can add values, so end a `switch` with `_`.
enum DatabaseErrorCode {
  /// Security Rules rejected the call.
  ///
  /// On iOS and macOS a single read that has no index ends here too, because
  /// the plugin reports both in the same way. The message says so then.
  permissionDenied,

  /// The token of the user has expired or is not valid.
  unauthenticated,

  /// The server cannot be reached, and this device does not have the data.
  unavailable,

  /// The connection broke while a transaction was on its way.
  ///
  /// Nobody knows whether the server has applied it. Read the value before you
  /// run it again.
  disconnected,

  /// A transaction lost against other writes too many times, or this app wrote
  /// to the same place while it was running. Nothing was written.
  aborted,

  /// The write was dropped by `purgeOutstandingWrites` of the SDK.
  cancelled,

  /// A query sorts by a child or a value without `.indexOn` in the Rules.
  ///
  /// Only a single read fails. A stream gets the whole list and sorts it on the
  /// device, which costs the download of everything. iOS and macOS say
  /// [permissionDenied] instead.
  indexNotDefined,

  /// The call itself is wrong, for example a field that contains `.`.
  ///
  /// Nothing was sent.
  invalidArgument,

  /// Any other error of the SDK. Look at [DatabaseError.cause].
  unknown,

  /// The server did not answer in time.
  ///
  /// Writes never return it, except a transaction, which may still be applied
  /// afterwards. So read the value before you run it again.
  timeout,

  /// A child or a value does not fit the model. [DatabaseError.path] says
  /// which one.
  ///
  /// Only this package returns it.
  parse,

  /// The body of a transaction threw a [DatabaseAbort].
  ///
  /// Only this package returns it.
  abortedByCaller,
}

/// A failed Realtime Database call. Switch on [code].
final class DatabaseError extends FireError implements Exception {
  /// Creates an error, for example to return a failure from a fake in a test.
  const DatabaseError(
    this.code, {
    this.message,
    this.path,
    this.reason,
    this.cause,
    this.stackTrace,
  });

  /// What went wrong.
  final DatabaseErrorCode code;

  @override
  final String? message;

  /// The place in the database that the error is about, when it is known.
  final String? path;

  /// The object given to [DatabaseAbort], for
  /// [DatabaseErrorCode.abortedByCaller] only.
  final Object? reason;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  @override
  bool get isUnexpected => switch (code) {
    DatabaseErrorCode.indexNotDefined ||
    DatabaseErrorCode.invalidArgument ||
    DatabaseErrorCode.unknown ||
    DatabaseErrorCode.parse => true,
    DatabaseErrorCode.permissionDenied ||
    DatabaseErrorCode.unauthenticated ||
    DatabaseErrorCode.unavailable ||
    DatabaseErrorCode.disconnected ||
    DatabaseErrorCode.aborted ||
    DatabaseErrorCode.cancelled ||
    DatabaseErrorCode.timeout ||
    DatabaseErrorCode.abortedByCaller => false,
  };

  @override
  String toString() {
    final parts = [
      code.name,
      if (path != null) 'path: $path',
      if (reason != null) 'reason: $reason',
      if (message != null) 'message: $message',
    ];
    return 'DatabaseError(${parts.join(', ')})';
  }
}

/// Throw this in the body of a transaction to stop it without writing.
///
/// The transaction then fails with [DatabaseErrorCode.abortedByCaller], and
/// [DatabaseError.reason] is the same object as [reason].
final class DatabaseAbort implements Exception {
  /// Stops the transaction because of [reason].
  const DatabaseAbort(this.reason);

  /// Why the caller stopped, usually a value of an enum in the app.
  final Object reason;

  @override
  String toString() => 'DatabaseAbort($reason)';
}
