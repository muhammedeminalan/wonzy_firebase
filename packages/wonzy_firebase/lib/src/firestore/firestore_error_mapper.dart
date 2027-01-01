import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';

/// Turns anything that a Firestore call threw into a [FirestoreError].
FirestoreError toFirestoreError(Object error, StackTrace stackTrace) =>
    switch (error) {
      FirestoreError() => error,
      TransactionAbort(:final reason) => FirestoreError(
        FirestoreErrorCode.abortedByCaller,
        reason: reason,
        cause: error,
        stackTrace: stackTrace,
      ),
      TimeoutException(:final message) => FirestoreError(
        FirestoreErrorCode.timeout,
        message: message,
        cause: error,
        stackTrace: stackTrace,
      ),
      FirebaseException(:final code, :final message) => FirestoreError(
        firestoreErrorCodeOf(code),
        message: message,
        cause: error,
        stackTrace: stackTrace,
      ),
      // The SDK refuses a value that Firestore cannot store.
      ArgumentError() => FirestoreError(
        FirestoreErrorCode.invalidArgument,
        message: '$error',
        cause: error,
        stackTrace: stackTrace,
      ),
      _ => FirestoreError(
        FirestoreErrorCode.unknown,
        message: '$error',
        cause: error,
        stackTrace: stackTrace,
      ),
    };

/// Translates `FirebaseException.code`.
///
/// Never returns a code that only this package uses.
FirestoreErrorCode firestoreErrorCodeOf(String code) => switch (code) {
  'permission-denied' => FirestoreErrorCode.permissionDenied,
  'unauthenticated' => FirestoreErrorCode.unauthenticated,
  'not-found' => FirestoreErrorCode.notFound,
  'already-exists' => FirestoreErrorCode.alreadyExists,
  'aborted' => FirestoreErrorCode.aborted,
  // The SDK gave up waiting for the server. For a caller that is the same.
  'unavailable' || 'deadline-exceeded' => FirestoreErrorCode.unavailable,
  'invalid-argument' => FirestoreErrorCode.invalidArgument,
  'failed-precondition' => FirestoreErrorCode.failedPrecondition,
  'resource-exhausted' => FirestoreErrorCode.resourceExhausted,
  'cancelled' => FirestoreErrorCode.cancelled,
  // 'data-loss', 'internal', 'out-of-range', 'unimplemented', 'unknown' and
  // whatever a later SDK adds.
  _ => FirestoreErrorCode.unknown,
};
