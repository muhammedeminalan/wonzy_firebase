import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// The outcome of a Firestore call.
typedef FirestoreResult<T> = FireResult<T, FirestoreError>;

/// Why a Firestore call failed.
///
/// A minor version can add values, so end a `switch` with `_`.
enum FirestoreErrorCode {
  /// Security Rules rejected the call.
  permissionDenied,

  /// Nobody is signed in, or the session has ended.
  unauthenticated,

  /// The document to change does not exist.
  ///
  /// A read of a missing document is a success with `null` instead.
  notFound,

  /// The document to create exists already.
  alreadyExists,

  /// A transaction lost against other writes too many times.
  aborted,

  /// The server cannot be reached and the local cache has no answer.
  unavailable,

  /// The call itself is wrong, for example an id that contains `/`.
  invalidArgument,

  /// The database is not ready for the call. For a query this usually means a
  /// missing index.
  ///
  /// The message has a link that creates it. It takes some minutes until the
  /// index is ready. Put it into `firestore.indexes.json` too, so that other
  /// Firebase projects get it with `firebase deploy --only firestore:indexes`.
  ///
  /// These queries need one:
  ///
  /// - Filters and orders on several fields, such as
  ///   `where((c) => c.city.isEqualTo('Izmir')).orderBy((c) => c.name...)`.
  ///   Filters with `isEqualTo` only do not. In a collection with soft delete,
  ///   the field `isDeleted` is always one of them.
  /// - `sum` and `average` with any filter: on the fields of the filter and the
  ///   field that they add up. In a collection with soft delete that is always
  ///   the case.
  /// - Every filter and order of a collection group, also on a single field.
  ///   The index has the scope "collection group".
  ///
  /// The emulator does not need any, so try new queries with a real project
  /// before you publish the app.
  failedPrecondition,

  /// A quota is used up.
  resourceExhausted,

  /// The call was cancelled.
  cancelled,

  /// Any other error of the SDK. Look at [FirestoreError.cause].
  unknown,

  /// The server did not answer in time and the local cache has no answer.
  ///
  /// Only this package returns it. Plain writes never do: a late write is
  /// queued. A transaction with this code may still be applied afterwards, so
  /// read the document before you run it again.
  timeout,

  /// A document does not fit the model. [FirestoreError.path] says which one.
  ///
  /// Only this package returns it.
  parse,

  /// The body of a transaction threw a [TransactionAbort].
  ///
  /// Only this package returns it.
  abortedByCaller,
}

/// A failed Firestore call. Switch on [code].
final class FirestoreError extends FireError implements Exception {
  /// Creates an error, for example to return a failure from a fake in a test.
  const FirestoreError(
    this.code, {
    this.message,
    this.path,
    this.reason,
    this.writtenCount,
    this.cause,
    this.stackTrace,
  });

  /// What went wrong.
  final FirestoreErrorCode code;

  @override
  final String? message;

  /// The document that caused the error, when it is known.
  final String? path;

  /// The object given to [TransactionAbort], for
  /// [FirestoreErrorCode.abortedByCaller] only.
  final Object? reason;

  /// How many documents a write to all documents of a query had changed before
  /// it failed. `null` for everything else.
  ///
  /// These changes stay, and nothing tells which documents have them. Run the
  /// call again when it does no harm to change a document twice, as with `set`,
  /// or when its filter leaves out what is done. An `increment` would be added
  /// twice.
  final int? writtenCount;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  @override
  bool get isUnexpected => switch (code) {
    FirestoreErrorCode.invalidArgument ||
    FirestoreErrorCode.failedPrecondition ||
    FirestoreErrorCode.resourceExhausted ||
    FirestoreErrorCode.unknown ||
    FirestoreErrorCode.parse => true,
    FirestoreErrorCode.permissionDenied ||
    FirestoreErrorCode.unauthenticated ||
    FirestoreErrorCode.notFound ||
    FirestoreErrorCode.alreadyExists ||
    FirestoreErrorCode.aborted ||
    FirestoreErrorCode.unavailable ||
    FirestoreErrorCode.cancelled ||
    FirestoreErrorCode.timeout ||
    FirestoreErrorCode.abortedByCaller => false,
  };

  @override
  String toString() {
    final parts = [
      code.name,
      if (path != null) 'path: $path',
      if (reason != null) 'reason: $reason',
      if (writtenCount != null) 'written: $writtenCount',
      if (message != null) 'message: $message',
    ];
    return 'FirestoreError(${parts.join(', ')})';
  }
}

/// Throw this in the body of a transaction to stop it without writing.
///
/// The transaction then fails with [FirestoreErrorCode.abortedByCaller], and
/// [FirestoreError.reason] is the same object as [reason].
final class TransactionAbort implements Exception {
  /// Stops the transaction because of [reason].
  const TransactionAbort(this.reason);

  /// Why the caller stopped, usually a value of an enum in the app.
  final Object reason;

  @override
  String toString() => 'TransactionAbort($reason)';
}
